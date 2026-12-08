/**
 * push-via-api.mjs — 当 github.com 的 git 传输被网络阻断时，
 * 使用 GitHub REST Git Data API 将本地 main 分支的提交历史逐条重放到远端。
 * 凭据从 git credential helper 读取，脚本不打印令牌。
 */
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const OWNER = 'xmy-make';
const REPO = 'work';
const API = 'https://api.github.com';
const ROOT = process.cwd();

function credential() {
  const out = execFileSync('git', ['credential', 'fill'], {
    input: 'protocol=https\nhost=github.com\n\n', encoding: 'utf8'
  });
  const get = (k) => out.split('\n').find(l => l.startsWith(k + '='))?.slice(k.length + 1) ?? '';
  return { user: get('username'), pass: get('password') };
}
const { user, pass } = credential();
const auth = 'Basic ' + Buffer.from(`${user}:${pass}`).toString('base64');

async function api(url, method = 'GET', body) {
  const res = await fetch(API + url, {
    method,
    headers: {
      Authorization: auth,
      Accept: 'application/vnd.github+json',
      'User-Agent': 'space-studio-push',
      ...(body ? { 'Content-Type': 'application/json' } : {})
    },
    body: body ? JSON.stringify(body) : undefined
  });
  const text = await res.text();
  let data;
  try { data = JSON.parse(text); } catch { data = text; }
  if (!res.ok) {
    throw new Error(`${method} ${url} -> ${res.status}: ${typeof data === 'object' ? JSON.stringify(data).slice(0, 500) : data}`);
  }
  return data;
}

function git(args) {
  return execFileSync('git', args, { cwd: ROOT, encoding: 'utf8' }).replace(/\n$/, '');
}

async function createBlob(filePath) {
  const content = fs.readFileSync(path.join(ROOT, filePath));
  const b64 = content.toString('base64');
  const r = await api(`/repos/${OWNER}/${REPO}/git/blobs`, 'POST', { content: b64, encoding: 'base64' });
  return r.sha;
}

async function main() {
  const remoteRef = await api(`/repos/${OWNER}/${REPO}/git/ref/heads/main`);
  let parentSha = remoteRef.object.sha;
  // 支持从指定基线重放（用于修正中断的推送）
  if (process.env.RESET_TO) {
    parentSha = process.env.RESET_TO;
    await api(`/repos/${OWNER}/${REPO}/git/refs/heads/main`, 'PATCH', { sha: parentSha, force: true });
    console.log(`已将远端 main 重置到 ${parentSha}`);
  }
  const parentCommit = await api(`/repos/${OWNER}/${REPO}/git/commits/${parentSha}`);
  let treeSha = parentCommit.tree.sha;

  // 远端初始 commit 的 README 保留，作为历史起点；后续提交在此基础上叠加。
  const commits = git(['log', '--reverse', '--format=%H%x1f%s']).split('\n').filter(Boolean);
  console.log(`本地提交数: ${commits.length}`);

  for (const line of commits) {
    const [sha, ...msgParts] = line.split('\x1f');
    const message = msgParts.join('\x1f') || sha;
    // 取本次提交相对父提交的文件变更
    const isRoot = git(['rev-list', '--parents', '-n', '1', sha]).split(/\s+/).length === 1;
    let changed;
    if (isRoot) {
      changed = git(['-c', 'core.quotePath=false', 'ls-tree', '-r', '--name-only', '-z', sha])
        .split('\0').filter(Boolean).map(f => ({ status: 'A', path: f }));
    } else {
      const parent = git(['rev-parse', sha + '^']).split('\n')[0];
      const parts = git(['-c', 'core.quotePath=false', 'diff', '--name-status', '-z', parent, sha])
        .split('\0').filter(Boolean);
      changed = [];
      for (let i = 0; i + 1 < parts.length; i += 2) {
        changed.push({ status: parts[i], path: parts[i + 1] });
      }
    }
    const treeEntries = [];
    for (const { status, path: filePath } of changed) {
      if (status.startsWith('D')) {
        treeEntries.push({ path: filePath, mode: '100644', type: 'blob', sha: null });
      } else {
        const blobSha = await createBlob(filePath);
        treeEntries.push({ path: filePath, mode: '100644', type: 'blob', sha: blobSha });
      }
    }
    if (treeEntries.length === 0) {
      continue; // 空提交跳过
    }
    const tree = await api(`/repos/${OWNER}/${REPO}/git/trees`, 'POST', {
      base_tree: treeSha,
      tree: treeEntries
    });
    treeSha = tree.sha;
    const commit = await api(`/repos/${OWNER}/${REPO}/git/commits`, 'POST', {
      message,
      tree: treeSha,
      parents: [parentSha]
    });
    parentSha = commit.sha;
    console.log(` pushed ${sha.slice(0, 7)} -> ${commit.sha.slice(0, 7)}  ${message}`);
  }

  await api(`/repos/${OWNER}/${REPO}/git/refs/heads/main`, 'PATCH', { sha: parentSha, force: false });
  console.log(`完成：远端 main = ${parentSha}`);
}

main().catch(e => { console.error('PUSH FAILED:', e.message); process.exitCode = 1; });
