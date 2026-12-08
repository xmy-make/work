/**
 * PlanRepository.ets — 方案持久化仓储
 * 使用 @ohos.data.preferences 将 Plan 序列化为 JSON 落盘；
 * 关闭应用进程后重新打开，可从磁盘恢复方案列表与内容。
 */
import { preferences } from '@kit.ArkData';
import { Context } from '@kit.AbilityKit';
import { Plan, makeId, planFromJson } from '../core/Types';

const STORE_NAME: string = 'space_studio_plans';
const KEY_INDEX: string = 'plan_index';

/** 全局单例仓储。 */
export class PlanRepository {
  private static instance: PlanRepository = new PlanRepository();
  private store: preferences.Preferences | null = null;

  static getInstance(): PlanRepository {
    return PlanRepository.instance;
  }

  /** 在 EntryAbility / 页面 aboutToAppear 中注入上下文，异步打开首选项。 */
  async init(context: Context): Promise<void> {
    if (this.store !== null) {
      return;
    }
    try {
      this.store = await preferences.getPreferences(context, STORE_NAME);
    } catch (e) {
      this.store = null;
    }
  }

  /** 是否已就绪。 */
  isReady(): boolean {
    return this.store !== null;
  }

  /** 读取方案 id 索引；文件损坏时返回空数组而非抛异常。 */
  private async readIndex(): Promise<string[]> {
    if (this.store === null) {
      return [];
    }
    try {
      const raw: string = await this.store.get(KEY_INDEX, '[]') as string;
      const arr: Object = JSON.parse(raw);
      if (!Array.isArray(arr)) {
        return [];
      }
      const ids: string[] = [];
      for (const v of arr as Object[]) {
        if (typeof v === 'string') {
          ids.push(v as string);
        }
      }
      return ids;
    } catch (e) {
      return [];
    }
  }

  private async writeIndex(ids: string[]): Promise<void> {
    if (this.store === null) {
      return;
    }
    try {
      await this.store.put(KEY_INDEX, JSON.stringify(ids));
      await this.store.flush();
    } catch (e) {
      // 写入失败时保持内存可用，不使应用崩溃
    }
  }

  /** 创建一个空方案并立即落盘，返回新方案。 */
  async create(name: string, templateId: string): Promise<Plan> {
    const plan: Plan = {
      id: makeId('p-'),
      name: name,
      templateId: templateId,
      items: [],
      updatedAt: Date.now()
    };
    await this.save(plan);
    return plan;
  }

  /** 保存或更新方案：写 JSON + 维护索引。 */
  async save(plan: Plan): Promise<void> {
    if (this.store === null) {
      return;
    }
    try {
      await this.store.put('plan_' + plan.id, JSON.stringify(plan));
      const ids: string[] = await this.readIndex();
      if (ids.indexOf(plan.id) < 0) {
        ids.push(plan.id);
      }
      await this.writeIndex(ids);
    } catch (e) {
      // 异常输入不应导致崩溃
    }
  }

  /** 按 id 读取方案；不存在或数据损坏返回 null。 */
  async load(id: string): Promise<Plan | null> {
    if (this.store === null) {
      return null;
    }
    try {
      const raw: string = await this.store.get('plan_' + id, '') as string;
      if (raw.length === 0) {
        return null;
      }
      return planFromJson(raw);
    } catch (e) {
      return null;
    }
  }

  /** 列出全部方案，按 updatedAt 降序（最近编辑在前）。 */
  async list(): Promise<Plan[]> {
    const ids: string[] = await this.readIndex();
    const plans: Plan[] = [];
    for (const id of ids) {
      const p: Plan | null = await this.load(id);
      if (p !== null) {
        plans.push(p);
      }
    }
    plans.sort((a: Plan, b: Plan) => b.updatedAt - a.updatedAt);
    return plans;
  }

  /** 删除方案及其索引项。 */
  async remove(id: string): Promise<void> {
    if (this.store === null) {
      return;
    }
    try {
      await this.store.delete('plan_' + id);
      const ids: string[] = await this.readIndex();
      const next: string[] = ids.filter((v: string) => v !== id);
      await this.writeIndex(next);
    } catch (e) {
      // 删除异常安全返回
    }
  }
}
