/**
 * Commands.ets — 可逆编辑命令与命令栈
 * 所有编辑（添加/移动/缩放/旋转/删除）都封装成命令，统一入栈，从而支持撤销与重做。
 */
import { cloneItem, FurnitureItem, Plan } from './Types';

/** 命令接口：execute 执行变更，undo 回退变更。 */
export interface ICommand {
  readonly label: string;
  execute(): void;
  undo(): void;
}

/** 在方案中按 id 查找物件。 */
function findIndex(plan: Plan, id: string): number {
  for (let i: number = 0; i < plan.items.length; i++) {
    if (plan.items[i].id === id) {
      return i;
    }
  }
  return -1;
}

/** 添加物件命令：记录新增物件，undo 时按 id 移除。 */
export class AddCommand implements ICommand {
  readonly label: string = '添加物件';
  private plan: Plan;
  private item: FurnitureItem;

  constructor(plan: Plan, item: FurnitureItem) {
    this.plan = plan;
    this.item = cloneItem(item);
  }

  execute(): void {
    if (findIndex(this.plan, this.item.id) < 0) {
      this.plan.items.push(cloneItem(this.item));
      this.plan.updatedAt = Date.now();
    }
  }

  undo(): void {
    const idx: number = findIndex(this.plan, this.item.id);
    if (idx >= 0) {
      this.plan.items.splice(idx, 1);
      this.plan.updatedAt = Date.now();
    }
  }
}

/**
 * 修改物件几何属性命令（移动/缩放/旋转共用）。
 * 构造时保存变更前后状态；对不存在的 id 安全返回，不产生空操作污染栈。
 */
export class UpdateCommand implements ICommand {
  readonly label: string;
  private plan: Plan;
  private id: string;
  private before: FurnitureItem | null = null;
  private after: FurnitureItem | null = null;

  constructor(plan: Plan, id: string, before: FurnitureItem, after: FurnitureItem, label: string) {
    this.plan = plan;
    this.id = id;
    this.before = cloneItem(before);
    this.after = cloneItem(after);
    this.label = label;
  }

  private apply(snapshot: FurnitureItem | null): void {
    if (snapshot === null) {
      return;
    }
    const idx: number = findIndex(this.plan, this.id);
    if (idx < 0) {
      return; // 异常：物件已被删除，安全忽略
    }
    const target: FurnitureItem = this.plan.items[idx];
    target.x = snapshot.x;
    target.y = snapshot.y;
    target.width = snapshot.width;
    target.height = snapshot.height;
    target.rotation = snapshot.rotation;
    this.plan.updatedAt = Date.now();
  }

  execute(): void {
    this.apply(this.after);
  }

  undo(): void {
    this.apply(this.before);
  }
}

/** 删除物件命令：保存原物件与索引，undo 时按原索引插回。 */
export class DeleteCommand implements ICommand {
  readonly label: string = '删除物件';
  private plan: Plan;
  private index: number = -1;
  private item: FurnitureItem | null = null;

  constructor(plan: Plan, id: string) {
    this.plan = plan;
    const idx: number = findIndex(plan, id);
    if (idx >= 0) {
      this.index = idx;
      this.item = cloneItem(plan.items[idx]);
    }
  }

  execute(): void {
    if (this.item === null) {
      return;
    }
    const idx: number = findIndex(this.plan, this.item.id);
    if (idx >= 0) {
      this.plan.items.splice(idx, 1);
      this.plan.updatedAt = Date.now();
    }
  }

  undo(): void {
    if (this.item === null || this.index < 0) {
      return;
    }
    // 若列表已变短，夹到末尾，保证不越界
    const at: number = Math.min(this.index, this.plan.items.length);
    this.plan.items.splice(at, 0, cloneItem(this.item));
    this.plan.updatedAt = Date.now();
  }
}

/** 命令栈：execute 后入 undo 栈并清空 redo 栈；undo/redo 在两栈间迁移命令。 */
export class CommandStack {
  private undoStack: ICommand[] = [];
  private redoStack: ICommand[] = [];
  private limit: number;

  constructor(limit: number = 100) {
    this.limit = limit > 0 ? limit : 100;
  }

  execute(cmd: ICommand): void {
    cmd.execute();
    this.undoStack.push(cmd);
    if (this.undoStack.length > this.limit) {
      this.undoStack.shift();
    }
    this.redoStack = [];
  }

  undo(): boolean {
    const cmd: ICommand | undefined = this.undoStack.pop();
    if (cmd === undefined) {
      return false;
    }
    cmd.undo();
    this.redoStack.push(cmd);
    return true;
  }

  redo(): boolean {
    const cmd: ICommand | undefined = this.redoStack.pop();
    if (cmd === undefined) {
      return false;
    }
    cmd.execute();
    this.undoStack.push(cmd);
    return true;
  }

  clear(): void {
    this.undoStack = [];
    this.redoStack = [];
  }

  get canUndo(): boolean {
    return this.undoStack.length > 0;
  }

  get canRedo(): boolean {
    return this.redoStack.length > 0;
  }

  get undoCount(): number {
    return this.undoStack.length;
  }

  get redoCount(): number {
    return this.redoStack.length;
  }
}
