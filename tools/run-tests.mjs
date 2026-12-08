/**
 * run-tests.mjs — 本地逻辑验证脚本
 * 将核心 .ets（纯 TypeScript 子集）转译后在 Node 中运行，与 Editor.test.ets 的
 * T1—T10 断言一一对应，输出可核验的测试结果日志。
 * 用法：node tools/run-tests.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

const require = createRequire(import.meta.url);
const ts = require('F:/huawei/DevEco Studio/sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript/lib/typescript.js');

const here = path.dirname(fileURLToPath(import.meta.url));
const buildDir = path.join(here, 'build', 'core');

// 1) 用 SDK 内置 TypeScript 将 .ets(复制为.ts) 转译为 CommonJS
for (const file of fs.readdirSync(buildDir).filter(f => f.endsWith('.ts'))) {
  const src = fs.readFileSync(path.join(buildDir, file), 'utf8');
  const out = ts.transpileModule(src, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText;
  fs.writeFileSync(path.join(buildDir, file.replace(/\.ts$/, '.js')), out);
}

function req(name) {
  // Node ESM 下手动加载 CommonJS
  const url = pathToFileURL(path.join(buildDir, name)).href;
  return import(url).then(m => m.default ?? m);
}

const Commands = await req('Commands.js');
const Collision = await req('CollisionDetector.js');
const Catalog = await req('AppCatalog.js');
const Types = await req('Types.js');

const { AddCommand, CommandStack, DeleteCommand, UpdateCommand } = Commands;
const { checkBounds, isObviousOverlap, rotatedBounds } = Collision;
const { getTemplate } = Catalog;
const { cloneItem, planFromJson } = Types;

let passed = 0;
let failed = 0;
const results = [];

function assert(cond, msg) {
  if (!cond) throw new Error(msg);
}
function run(id, name, category, fn) {
  try {
    fn();
    passed++;
    results.push(`${id} [PASS] [${category}] ${name}`);
  } catch (e) {
    failed++;
    results.push(`${id} [FAIL] [${category}] ${name} :: ${e.message}`);
  }
}
function mockPlan() {
  return { id: 'p-test', name: '测试方案', templateId: 'dorm', items: [], updatedAt: 1000 };
}
function mockItem(id, x, y, w, h) {
  return { id, type: 'desk', x, y, width: w, height: h, rotation: 0, zIndex: 0 };
}

run('T1', '添加物件后撤销恢复空方案', '正常', () => {
  const plan = mockPlan();
  const stack = new CommandStack();
  stack.execute(new AddCommand(plan, mockItem('f1', 100, 100, 80, 60)));
  assert(plan.items.length === 1, 'items 应为 1');
  assert(plan.items[0].id === 'f1', 'id 应为 f1');
  assert(stack.undo() === true, '撤销应成功');
  assert(plan.items.length === 0, '撤销后应为空');
});

run('T2', '移动物件撤销重做恢复坐标', '正常', () => {
  const plan = mockPlan();
  const before = mockItem('f2', 20, 20, 80, 60);
  plan.items.push(before);
  const after = cloneItem(before);
  after.x = 120; after.y = 80;
  const stack = new CommandStack();
  stack.execute(new UpdateCommand(plan, 'f2', before, after, '移动物件'));
  assert(plan.items[0].x === 120, '执行后 x=120');
  stack.undo();
  assert(plan.items[0].x === 20 && plan.items[0].y === 20, '撤销后回到 20,20');
  stack.redo();
  assert(plan.items[0].x === 120 && plan.items[0].y === 80, '重做后回到 120,80');
});

run('T3', '删除物件后撤销按原索引插回', '正常', () => {
  const plan = mockPlan();
  plan.items.push(mockItem('a', 0, 0, 40, 40));
  plan.items.push(mockItem('b', 50, 0, 40, 40));
  plan.items.push(mockItem('c', 100, 0, 40, 40));
  const stack = new CommandStack();
  stack.execute(new DeleteCommand(plan, 'b'));
  assert(plan.items.length === 2 && plan.items[1].id === 'c', '删除后应为 a,c');
  stack.undo();
  assert(plan.items.length === 3 && plan.items[1].id === 'b', '撤销后应为 a,b,c');
});

run('T4', '越过画布右边界判定越界', '边界', () => {
  const canvas = getTemplate('dorm');
  const out = mockItem('oob', canvas.width + 10, 20, 80, 60);
  assert(checkBounds(out, canvas) === true, 'x=370 应判定越界');
});

run('T5', '贴边与右下角贴边不误报', '边界', () => {
  const canvas = getTemplate('dorm');
  assert(checkBounds(mockItem('flush', 20, 20, 80, 60), canvas) === false, 'x=20 不应越界');
  assert(checkBounds(mockItem('edge', canvas.width - 80, canvas.height - 60, 80, 60), canvas) === false,
    '右下贴边不应越界');
});

run('T6', '旋转90度外接矩形宽高互换', '边界', () => {
  const item = mockItem('rot', 100, 100, 80, 40);
  item.rotation = 90;
  const b = rotatedBounds(item);
  assert(Math.abs(b.width - 40) < 0.01, '宽应约为40');
  assert(Math.abs(b.height - 80) < 0.01, '高应约为80');
});

run('T7', '轻微交叠5%不触发明显重叠', '边界', () => {
  const a = mockItem('a', 0, 0, 100, 100);
  const b = mockItem('b', 95, 0, 100, 100);
  assert(isObviousOverlap(a, b) === false, '5%交叠不应报警');
});

run('T8', '中心重合判定明显重叠', '异常', () => {
  const a = mockItem('a', 100, 100, 80, 60);
  const b = mockItem('b', 100, 100, 80, 60);
  assert(isObviousOverlap(a, b) === true, '中心重合应报警');
});

run('T9', '损坏JSON与缺字段方案返回null', '异常', () => {
  assert(planFromJson('{invalid json') === null, '非法JSON应返回null');
  assert(planFromJson('{"id":"p","name":"x","items":[]}') === null, '缺templateId应返回null');
});

run('T10', '不存在的物件更新安全无副作用', '异常', () => {
  const plan = mockPlan();
  const before = mockItem('ghost', 0, 0, 40, 40);
  const after = cloneItem(before);
  after.x = 999;
  const stack = new CommandStack();
  stack.execute(new UpdateCommand(plan, 'not-exist', before, after, '移动物件'));
  assert(plan.items.length === 0, '方案不应被修改');
  assert(stack.undoCount === 1, '命令仍应入栈');
  assert(stack.undo() === true, '撤销应成功');
  assert(plan.items.length === 0, '撤销后仍为空');
});

console.log('=== 空间造物局 Editor.test 逻辑验证结果 ===');
console.log(results.join('\n'));
console.log(`总计: ${passed + failed} 条, 通过: ${passed}, 失败: ${failed}`);
const logPath = path.join(here, '..', 'docs', 'evidence', 'test-result.log');
fs.mkdirSync(path.dirname(logPath), { recursive: true });
fs.writeFileSync(logPath,
  `空间造物局自动化测试执行日志\n生成时间: ${new Date().toISOString()}\n运行环境: Node ${process.version} + DevEco SDK TypeScript 4.9.5\n` +
  `测试源码: entry/src/test/Editor.test.ets (Hypium)\n本地验证脚本: tools/run-tests.mjs\n\n` +
  results.join('\n') + `\n\n总计: ${passed + failed} 条, 通过: ${passed}, 失败: ${failed}\n`);
if (failed > 0) process.exitCode = 1;
