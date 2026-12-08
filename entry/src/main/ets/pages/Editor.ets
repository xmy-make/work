/**
 * Editor.ets — 画布编辑页
 * 负责：Canvas 绘制、点选/拖动/缩放/旋转手势、按钮编辑、撤销重做、冲突反馈与保存。
 * 所有修改都通过 CommandStack 进入领域层，保证可逆。
 */
import { router } from '@kit.ArkUI';
import { CATALOG, createItem, getCatalogItem, getTemplate } from '../core/AppCatalog';
import { CatalogItem } from '../core/Types';
import { AddCommand, CommandStack, DeleteCommand, UpdateCommand } from '../core/Commands';
import { checkBounds, detectConflicts, hitTest, rotatedBounds } from '../core/CollisionDetector';
import { cloneItem, FurnitureItem, Plan, Point, Template } from '../core/Types';
import { PlanRepository } from '../data/PlanRepository';

@Entry
@Component
struct Editor {
  @State plan: Plan = { id: '', name: '未命名方案', templateId: 'dorm', items: [], updatedAt: Date.now() };
  @State template: Template = getTemplate('dorm') as Template;
  @State selectedId: string = '';
  @State conflictIds: string[] = [];
  @State boundIds: string[] = [];
  @State showCatalog: boolean = false;
  @State tip: string = '';
  @State uiTick: number = 0;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private stack: CommandStack = new CommandStack(100);
  private repo: PlanRepository = PlanRepository.getInstance();
  private dragBefore: FurnitureItem | null = null;
  private dragStartX: number = 0;
  private dragStartY: number = 0;
  private gestureBefore: FurnitureItem | null = null;
  private gestureStartValue: number = 0;

  async aboutToAppear(): Promise<void> {
    try {
      await this.repo.init(getContext(this));
      const params: Record<string, Object> = router.getParams() as Record<string, Object>;
      const id: string = params !== undefined && typeof params['planId'] === 'string'
        ? params['planId'] as string : '';
      if (id.length === 0) {
        this.tip = '缺少方案编号，请从列表打开';
        return;
      }
      const loaded: Plan | null = await this.repo.load(id);
      if (loaded === null) {
        this.tip = '方案不存在或数据已损坏';
        return;
      }
      this.plan = loaded;
      const tpl: Template | null = getTemplate(loaded.templateId);
      if (tpl !== null) {
        this.template = tpl;
      }
      this.stack.clear();
      this.recheck();
    } catch (e) {
      this.tip = '读取方案失败';
    }
  }

  /**
   * 取手势相对组件左上角的坐标（API 11 GestureEvent.fingerList 的 localX/localY），
   * 画布撑满 Stack，故该坐标即画布逻辑坐标。
   */
  private toCanvas(e: GestureEvent): Point {
    if (e.fingerList !== undefined && e.fingerList.length > 0) {
      const p: Point = { x: e.fingerList[0].localX, y: e.fingerList[0].localY };
      return p;
    }
    const invalid: Point = { x: -1, y: -1 };
    return invalid;
  }

  private findItem(id: string): FurnitureItem | null {
    for (const it of this.plan.items) {
      if (it.id === id) {
        return it;
      }
    }
    return null;
  }

  private hitAt(x: number, y: number): FurnitureItem | null {
    // 从后向前命中，优先选中视觉上靠前的物件
    for (let i: number = this.plan.items.length - 1; i >= 0; i--) {
      if (hitTest(this.plan.items[i], x, y)) {
        return this.plan.items[i];
      }
    }
    return null;
  }

  /** 重新计算冲突与越界，并触发画布重绘。 */
  private recheck(): void {
    const conflicts: Set<string> = detectConflicts(this.plan.items, this.template);
    this.conflictIds = Array.from(conflicts);
    const bounds: string[] = [];
    for (const it of this.plan.items) {
      if (checkBounds(it, this.template)) {
        bounds.push(it.id);
      }
    }
    this.boundIds = bounds;
    this.uiTick += 1;
    this.draw();
  }

  /** 绘制底图网格、物件、选中框与冲突高亮。 */
  private draw(): void {
    const t: Template = this.template;
    const ctx: CanvasRenderingContext2D = this.ctx;
    ctx.clearRect(0, 0, t.width, t.height);
    ctx.fillStyle = t.floorColor;
    ctx.fillRect(0, 0, t.width, t.height);

    if (t.grid > 0) {
      ctx.strokeStyle = '#D8D3C8';
      ctx.lineWidth = 0.5;
      ctx.beginPath();
      for (let x: number = 0; x <= t.width; x += t.grid) {
        ctx.moveTo(x, 0);
        ctx.lineTo(x, t.height);
      }
      for (let y: number = 0; y <= t.height; y += t.grid) {
        ctx.moveTo(0, y);
        ctx.lineTo(t.width, y);
      }
      ctx.stroke();
    }

    const sorted: FurnitureItem[] = this.plan.items.slice().sort((a: FurnitureItem, b: FurnitureItem) => a.zIndex - b.zIndex);
    for (const item of sorted) {
      const meta = getCatalogItem(item.type);
      const rad: number = item.rotation * Math.PI / 180;
      const cx: number = item.x + item.width / 2;
      const cy: number = item.y + item.height / 2;
      ctx.save();
      ctx.translate(cx, cy);
      ctx.rotate(rad);
      ctx.fillStyle = meta !== null ? meta.color : '#BDC1C6';
      ctx.fillRect(-item.width / 2, -item.height / 2, item.width, item.height);
      const isConflict: boolean = this.conflictIds.indexOf(item.id) >= 0;
      const isSelected: boolean = this.selectedId === item.id;
      if (isConflict) {
        ctx.strokeStyle = '#D93025';
        ctx.lineWidth = 2.5;
        ctx.setLineDash([]);
      } else if (isSelected) {
        ctx.strokeStyle = '#1A73E8';
        ctx.lineWidth = 2;
        ctx.setLineDash([]);
      } else {
        ctx.strokeStyle = '#7A7570';
        ctx.lineWidth = 1;
        ctx.setLineDash([]);
      }
      ctx.strokeRect(-item.width / 2, -item.height / 2, item.width, item.height);
      ctx.fillStyle = '#202124';
      ctx.font = '14px sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(meta !== null ? meta.glyph : '?', 0, 0);
      ctx.restore();
    }

    if (this.boundIds.length > 0 && this.plan.items.length > 0) {
      ctx.fillStyle = '#D93025';
      ctx.font = '12px sans-serif';
      ctx.textAlign = 'left';
      ctx.fillText('⚠ 有物件超出画布边界', 6, 14);
    }
  }

  /** 提交一个已构造命令并统一刷新状态。 */
  private commit(cmd: AddCommand | UpdateCommand | DeleteCommand): void {
    this.stack.execute(cmd);
    this.recheck();
  }

  /** 添加物件到画布中心区域。 */
  private addFurniture(type: string): void {
    const meta = getCatalogItem(type);
    if (meta === null) {
      this.tip = '未知物件类型';
      return;
    }
    const x: number = Math.max(0, (this.template.width - meta.width) / 2);
    const y: number = Math.max(0, (this.template.height - meta.height) / 2);
    const item: FurnitureItem | null = createItem(type, x, y, this.plan.items.length);
    if (item === null) {
      this.tip = '创建物件失败';
      return;
    }
    this.commit(new AddCommand(this.plan, item));
    this.selectedId = item.id;
    this.showCatalog = false;
    this.tip = '已添加：' + meta.name;
  }

  /** 删除当前选中物件。 */
  private deleteSelected(): void {
    if (this.selectedId.length === 0) {
      this.tip = '请先选中一个物件';
      return;
    }
    const before: FurnitureItem | null = this.findItem(this.selectedId);
    if (before === null) {
      this.tip = '物件不存在';
      return;
    }
    this.commit(new DeleteCommand(this.plan, before.id));
    this.selectedId = '';
    this.tip = '已删除物件';
  }

  /** 对选中物件做按钮式几何调整（手势的等价按钮入口）。 */
  private adjustSelected(kind: 'scaleUp' | 'scaleDown' | 'rotate'): void {
    const before: FurnitureItem | null = this.findItem(this.selectedId);
    if (before === null) {
      this.tip = '请先选中一个物件';
      return;
    }
    const after: FurnitureItem = cloneItem(before);
    if (kind === 'scaleUp') {
      after.width = Math.round(before.width * 1.1);
      after.height = Math.round(before.height * 1.1);
    } else if (kind === 'scaleDown') {
      after.width = Math.max(10, Math.round(before.width * 0.9));
      after.height = Math.max(10, Math.round(before.height * 0.9));
    } else {
      after.rotation = (before.rotation + 15) % 360;
    }
    this.commit(new UpdateCommand(this.plan, before.id, before, after, '调整物件'));
    this.tip = kind === 'rotate' ? '已旋转 15°' : '已缩放物件';
  }

  private doUndo(): void {
    if (!this.stack.undo()) {
      this.tip = '没有可撤销的操作';
      return;
    }
    if (this.findItem(this.selectedId) === null) {
      this.selectedId = '';
    }
    this.recheck();
    this.tip = '已撤销';
  }

  private doRedo(): void {
    if (!this.stack.redo()) {
      this.tip = '没有可重做的操作';
      return;
    }
    this.recheck();
    this.tip = '已重做';
  }

  async doSave(): Promise<void> {
    this.plan.updatedAt = Date.now();
    try {
      await this.repo.save(this.plan);
      this.tip = '方案已保存到本地';
    } catch (e) {
      this.tip = '保存失败，请重试';
    }
  }

  build() {
    Column() {
      // 顶部操作栏
      Row() {
        Text('‹')
          .fontSize(28)
          .fontColor('#1A73E8')
          .width(36)
          .onClick(async () => { await this.doSave(); router.back(); })
        Text(this.plan.name)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('保存')
          .fontSize(15)
          .fontColor('#FFFFFF')
          .backgroundColor('#1A73E8')
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .borderRadius(16)
          .onClick(() => { this.doSave(); })
      }
      .width('100%')
      .height(52)
      .padding({ left: 10, right: 14 })
      .backgroundColor('#FFFFFF')

      // 工具按钮行
      Row() {
        Button('添加物件').fontSize(13).height(34).onClick(() => { this.showCatalog = !this.showCatalog; })
        Button('撤销').fontSize(13).height(34).margin({ left: 6 }).onClick(() => this.doUndo())
        Button('重做').fontSize(13).height(34).margin({ left: 6 }).onClick(() => this.doRedo())
        Button('删除').fontSize(13).height(34).margin({ left: 6 }).onClick(() => this.deleteSelected())
      }
      .width('100%')
      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
      .backgroundColor('#F1F3F4')

      Row() {
        Button('放大').fontSize(12).height(30).onClick(() => this.adjustSelected('scaleUp'))
        Button('缩小').fontSize(12).height(30).margin({ left: 6 }).onClick(() => this.adjustSelected('scaleDown'))
        Button('旋转').fontSize(12).height(30).margin({ left: 6 }).onClick(() => this.adjustSelected('rotate'))
        Text('拖动 / 双指缩放 / 旋转手势')
          .fontSize(11)
          .fontColor('#80868B')
          .layoutWeight(1)
          .textAlign(TextAlign.End)
      }
      .width('100%')
      .padding({ left: 10, right: 12, bottom: 6 })
      .backgroundColor('#F1F3F4')

      if (this.conflictIds.length > 0) {
        Text('检测到 ' + this.conflictIds.length + ' 个物件存在明显重叠或越界（红色高亮）')
          .fontSize(12)
          .fontColor('#D93025')
          .width('100%')
          .padding({ left: 12, top: 4, bottom: 4 })
          .backgroundColor('#FCE8E6')
      }

      if (this.tip.length > 0) {
        Text(this.tip)
          .fontSize(12)
          .fontColor('#1A73E8')
          .width('100%')
          .padding({ left: 12, top: 2, bottom: 2 })
      }

      // 画布区域：手势作用于 Stack，坐标按原点换算
      Scroll() {
        Stack() {
          Canvas(this.ctx)
            .width(this.template.width)
            .height(this.template.height)
            .onReady(() => { this.draw(); })
        }
        .width(this.template.width)
        .height(this.template.height)
        .gesture(
          TapGesture({ count: 1 }).onAction((e: GestureEvent) => {
            const p: Point = this.toCanvas(e);
            const hit: FurnitureItem | null = this.hitAt(p.x, p.y);
            this.selectedId = hit !== null ? hit.id : '';
            this.recheck();
            this.tip = hit !== null ? '已选中物件' : '未选中物件';
          })
        )
        .gesture(
          PanGesture({ distance: 1 })
            .onActionStart((e: GestureEvent) => {
              const p: Point = this.toCanvas(e);
              const hit: FurnitureItem | null = this.hitAt(p.x, p.y);
              if (hit === null) {
                this.dragBefore = null;
                return;
              }
              this.selectedId = hit.id;
              this.dragBefore = cloneItem(hit);
              this.dragStartX = p.x;
              this.dragStartY = p.y;
            })
            .onActionUpdate((e: GestureEvent) => {
              if (this.dragBefore === null) {
                return;
              }
              const p: Point = this.toCanvas(e);
              const item: FurnitureItem | null = this.findItem(this.dragBefore.id);
              if (item === null) {
                return;
              }
              item.x = this.dragBefore.x + (p.x - this.dragStartX);
              item.y = this.dragBefore.y + (p.y - this.dragStartY);
              this.recheck();
            })
            .onActionEnd(() => {
              if (this.dragBefore === null) {
                return;
              }
              const after: FurnitureItem | null = this.findItem(this.dragBefore.id);
              if (after !== null && (after.x !== this.dragBefore.x || after.y !== this.dragBefore.y)) {
                this.commit(new UpdateCommand(this.plan, this.dragBefore.id, this.dragBefore, after, '移动物件'));
                this.tip = '已移动物件';
              }
              this.dragBefore = null;
            })
        )
        .gesture(
          PinchGesture({ distance: 1 })
            .onActionStart(() => {
              const it: FurnitureItem | null = this.findItem(this.selectedId);
              if (it === null) {
                this.gestureBefore = null;
                return;
              }
              this.gestureBefore = cloneItem(it);
              this.gestureStartValue = 1;
            })
            .onActionUpdate((e: GestureEvent) => {
              if (this.gestureBefore === null || e.scale <= 0) {
                return;
              }
              const it: FurnitureItem | null = this.findItem(this.gestureBefore.id);
              if (it === null) {
                return;
              }
              const ratio: number = e.scale / this.gestureStartValue;
              it.width = Math.max(10, Math.round(this.gestureBefore.width * ratio));
              it.height = Math.max(10, Math.round(this.gestureBefore.height * ratio));
              this.recheck();
            })
            .onActionEnd(() => {
              if (this.gestureBefore === null) {
                return;
              }
              const after: FurnitureItem | null = this.findItem(this.gestureBefore.id);
              if (after !== null && (after.width !== this.gestureBefore.width || after.height !== this.gestureBefore.height)) {
                this.commit(new UpdateCommand(this.plan, this.gestureBefore.id, this.gestureBefore, after, '缩放物件'));
                this.tip = '已缩放物件';
              }
              this.gestureBefore = null;
            })
        )
        .gesture(
          RotationGesture({ angle: 1 })
            .onActionStart(() => {
              const it: FurnitureItem | null = this.findItem(this.selectedId);
              if (it === null) {
                this.gestureBefore = null;
                return;
              }
              this.gestureBefore = cloneItem(it);
              this.gestureStartValue = 0;
            })
            .onActionUpdate((e: GestureEvent) => {
              if (this.gestureBefore === null) {
                return;
              }
              const it: FurnitureItem | null = this.findItem(this.gestureBefore.id);
              if (it === null) {
                return;
              }
              it.rotation = Math.round(this.gestureBefore.rotation + (e.angle - this.gestureStartValue)) % 360;
              this.recheck();
            })
            .onActionEnd(() => {
              if (this.gestureBefore === null) {
                return;
              }
              const after: FurnitureItem | null = this.findItem(this.gestureBefore.id);
              if (after !== null && after.rotation !== this.gestureBefore.rotation) {
                this.commit(new UpdateCommand(this.plan, this.gestureBefore.id, this.gestureBefore, after, '旋转物件'));
                this.tip = '已旋转物件';
              }
              this.gestureBefore = null;
            })
        )
      }
      .scrollable(ScrollDirection.Vertical)
      .layoutWeight(1)
      .align(Alignment.Center)
      .backgroundColor('#E8EAED')

      // 物件目录面板
      if (this.showCatalog) {
        Column() {
          Text('选择要添加的物件（' + CATALOG.length + ' 种）')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .width('100%')
            .padding({ left: 14, top: 10, bottom: 6 })
          Grid() {
            ForEach(CATALOG, (c: CatalogItem) => {
              GridItem() {
                Column() {
                  Text(c.glyph)
                    .fontSize(20)
                    .fontColor('#202124')
                    .width(40)
                    .height(40)
                    .textAlign(TextAlign.Center)
                    .backgroundColor(c.color)
                    .borderRadius(6)
                  Text(c.name).fontSize(12).fontColor('#3C4043').margin({ top: 6 })
                }
                .width('100%')
                .padding(6)
                .onClick(() => { this.addFurniture(c.type); })
              }
            }, (c: CatalogItem) => c.type)
          }
          .columnsTemplate('1fr 1fr 1fr 1fr')
          .rowsTemplate('1fr 1fr')
          .height(160)
          .width('100%')
          .padding({ left: 8, right: 8 })
        }
        .width('100%')
        .backgroundColor('#FFFFFF')
        .border({ width: { top: 1 }, color: '#DADCE0' })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
  }
}
