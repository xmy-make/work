/**
 * Editor.test.ets — 空间造物局核心业务逻辑单元测试（10 条）
 * 覆盖正常、边界、异常三类，对应报告表 5.1 的 T1—T10。
 * 测试对象为纯领域模块，不依赖 UI，便于 Mock 输入与断言。
 */
import { describe, it, expect } from '@ohos/hypium';
import { AddCommand, CommandStack, DeleteCommand, UpdateCommand } from '../main/ets/core/Commands';
import { checkBounds, isObviousOverlap, rotatedBounds } from '../main/ets/core/CollisionDetector';
import { createItem, getTemplate, TEMPLATES, CATALOG } from '../main/ets/core/AppCatalog';
import { cloneItem, FurnitureItem, Plan, planFromJson } from '../main/ets/core/Types';

/** 构造一个干净的空方案，作为每条用例的 Mock 前置条件。 */
function mockPlan(): Plan {
  return { id: 'p-test', name: '测试方案', templateId: 'dorm', items: [], updatedAt: 1000 };
}

/** 构造指定几何的物件，type 固定为 desk（目录中存在）。 */
function mockItem(id: string, x: number, y: number, w: number, h: number): FurnitureItem {
  return { id: id, type: 'desk', x: x, y: y, width: w, height: h, rotation: 0, zIndex: 0 };
}

export default function editorTest() {
  describe('EditorDomainTest', () => {
    // ---------- 正常输入 ----------
    it('T1_addCommand_thenUndo_restoresEmptyPlan', 0, () => {
      const plan: Plan = mockPlan();
      const stack: CommandStack = new CommandStack();
      const item: FurnitureItem = mockItem('f1', 100, 100, 80, 60);
      stack.execute(new AddCommand(plan, item));
      expect(plan.items.length).assertEqual(1);
      expect(plan.items[0].id).assertEqual('f1');
      expect(stack.undo()).assertTrue();
      expect(plan.items.length).assertEqual(0);
    });

    it('T2_moveCommand_undoAndRedo_restoreCoordinates', 0, () => {
      const plan: Plan = mockPlan();
      const before: FurnitureItem = mockItem('f2', 20, 20, 80, 60);
      plan.items.push(before);
      const stack: CommandStack = new CommandStack();
      const after: FurnitureItem = cloneItem(before);
      after.x = 120;
      after.y = 80;
      stack.execute(new UpdateCommand(plan, 'f2', before, after, '移动物件'));
      expect(plan.items[0].x).assertEqual(120);
      stack.undo();
      expect(plan.items[0].x).assertEqual(20);
      expect(plan.items[0].y).assertEqual(20);
      stack.redo();
      expect(plan.items[0].x).assertEqual(120);
      expect(plan.items[0].y).assertEqual(80);
    });

    it('T3_deleteCommand_undo_reinsertAtOriginalIndex', 0, () => {
      const plan: Plan = mockPlan();
      plan.items.push(mockItem('a', 0, 0, 40, 40));
      plan.items.push(mockItem('b', 50, 0, 40, 40));
      plan.items.push(mockItem('c', 100, 0, 40, 40));
      const stack: CommandStack = new CommandStack();
      stack.execute(new DeleteCommand(plan, 'b'));
      expect(plan.items.length).assertEqual(2);
      expect(plan.items[1].id).assertEqual('c');
      stack.undo();
      expect(plan.items.length).assertEqual(3);
      expect(plan.items[1].id).assertEqual('b');
    });

    // ---------- 边界输入 ----------
    it('T4_checkBounds_outOfRightEdge_returnsTrue', 0, () => {
      const canvas = getTemplate('dorm');
      expect(canvas !== null).assertTrue();
      const out: FurnitureItem = mockItem('oob', canvas!.width + 10, 20, 80, 60);
      expect(checkBounds(out, canvas!)).assertTrue();
    });

    it('T5_checkBounds_flushAgainstEdge_returnsFalse', 0, () => {
      const canvas = getTemplate('dorm');
      const flush: FurnitureItem = mockItem('flush', 20, 20, 80, 60);
      expect(checkBounds(flush, canvas!)).assertFalse();
      const atEdge: FurnitureItem = mockItem('edge', canvas!.width - 80, canvas!.height - 60, 80, 60);
      expect(checkBounds(atEdge, canvas!)).assertFalse();
    });

    it('T6_rotatedBounds_90Degree_swapsWidthAndHeight', 0, () => {
      const item: FurnitureItem = mockItem('rot', 100, 100, 80, 40);
      item.rotation = 90;
      const b = rotatedBounds(item);
      expect(Math.abs(b.width - 40) < 0.01).assertTrue();
      expect(Math.abs(b.height - 80) < 0.01).assertTrue();
    });

    it('T7_slightOverlap_belowThreshold_returnsFalse', 0, () => {
      const a: FurnitureItem = mockItem('a', 0, 0, 100, 100);
      const b: FurnitureItem = mockItem('b', 95, 0, 100, 100); // 交叠面积仅 5%
      expect(isObviousOverlap(a, b)).assertFalse();
    });

    // ---------- 异常输入 ----------
    it('T8_obviousOverlap_sameCenter_returnsTrue', 0, () => {
      const a: FurnitureItem = mockItem('a', 100, 100, 80, 60);
      const b: FurnitureItem = mockItem('b', 100, 100, 80, 60);
      expect(isObviousOverlap(a, b)).assertTrue();
    });

    it('T9_planFromJson_malformedOrMissingId_returnsNull', 0, () => {
      expect(planFromJson('{invalid json')).assertNull();
      expect(planFromJson('{"id":"p","name":"x","items":[]}')).assertNull(); // 缺 templateId
    });

    it('T10_updateCommand_missingItem_isSafeNoOp', 0, () => {
      const plan: Plan = mockPlan();
      const stack: CommandStack = new CommandStack();
      const before: FurnitureItem = mockItem('ghost', 0, 0, 40, 40);
      const after: FurnitureItem = cloneItem(before);
      after.x = 999;
      stack.execute(new UpdateCommand(plan, 'not-exist', before, after, '移动物件'));
      expect(plan.items.length).assertEqual(0);
      expect(stack.undoCount).assertEqual(1); // 命令入栈但执行无副作用
      expect(stack.undo()).assertTrue();
      expect(plan.items.length).assertEqual(0);
    });
  });
}
