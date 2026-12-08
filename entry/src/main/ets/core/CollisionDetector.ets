/**
 * CollisionDetector.ets — 画布边界与明显重叠检测
 * 说明：贴边（误差 <= 1vp）不报越界；交叠面积不超过较小物件面积的 30% 不报警。
 */
import { FurnitureItem, Point, Rect, Template } from './Types';

/** 边界容差 vp：处理浮点误差，贴边不误报。 */
const EPS: number = 1;
/** 明显重叠阈值：交叠面积 / 较小物件面积 > 0.30 才报警。 */
const OVERLAP_RATIO: number = 0.30;

/** 将角度归一化到 [0,360)。 */
export function normAngle(deg: number): number {
  let a: number = deg % 360;
  if (a < 0) {
    a += 360;
  }
  return a;
}

/**
 * 计算旋转后的外接矩形（AABB）。
 * 以物件中心为旋转中心：新宽 = |w·cosθ| + |h·sinθ|，新高 = |w·sinθ| + |h·cosθ|。
 */
export function rotatedBounds(item: FurnitureItem): Rect {
  const rad: number = normAngle(item.rotation) * Math.PI / 180;
  const c: number = Math.abs(Math.cos(rad));
  const s: number = Math.abs(Math.sin(rad));
  const w: number = Math.abs(item.width) * c + Math.abs(item.height) * s;
  const h: number = Math.abs(item.width) * s + Math.abs(item.height) * c;
  const cx: number = item.x + item.width / 2;
  const cy: number = item.y + item.height / 2;
  return { x: cx - w / 2, y: cy - h / 2, width: w, height: h };
}

/** 判断物件是否越出画布边界；完全在界内或贴边返回 false。 */
export function checkBounds(item: FurnitureItem, canvas: Template): boolean {
  const b: Rect = rotatedBounds(item);
  return b.x < -EPS || b.y < -EPS ||
    b.x + b.width > canvas.width + EPS ||
    b.y + b.height > canvas.height + EPS;
}

/** 计算两个矩形的交叠面积；无交叠返回 0。 */
function overlapArea(a: Rect, b: Rect): number {
  const left: number = Math.max(a.x, b.x);
  const top: number = Math.max(a.y, b.y);
  const right: number = Math.min(a.x + a.width, b.x + b.width);
  const bottom: number = Math.min(a.y + a.height, b.y + b.height);
  const w: number = right - left;
  const h: number = bottom - top;
  if (w <= 0 || h <= 0) {
    return 0;
  }
  return w * h;
}

/**
 * 判断两个物件是否“明显重叠”。
 * 使用旋转后外接矩形近似，轻微交叠（比例 <= 30%）视为正常，避免误报。
 */
export function isObviousOverlap(a: FurnitureItem, b: FurnitureItem): boolean {
  const ra: Rect = rotatedBounds(a);
  const rb: Rect = rotatedBounds(b);
  const inter: number = overlapArea(ra, rb);
  if (inter <= 0) {
    return false;
  }
  const smaller: number = Math.min(ra.width * ra.height, rb.width * rb.height);
  if (smaller <= 0) {
    return false;
  }
  return inter / smaller > OVERLAP_RATIO;
}

/** 返回存在明显冲突（越界或重叠）的物件 id 集合，便于画布高亮。 */
export function detectConflicts(items: FurnitureItem[], canvas: Template): Set<string> {
  const conflicts: Set<string> = new Set<string>();
  for (let i: number = 0; i < items.length; i++) {
    if (checkBounds(items[i], canvas)) {
      conflicts.add(items[i].id);
    }
    for (let j: number = i + 1; j < items.length; j++) {
      if (isObviousOverlap(items[i], items[j])) {
        conflicts.add(items[i].id);
        conflicts.add(items[j].id);
      }
    }
  }
  return conflicts;
}

/** 命中测试：点是否被物件（旋转后外接矩形）覆盖。 */
export function hitTest(item: FurnitureItem, px: number, py: number): boolean {
  const b: Rect = rotatedBounds(item);
  return px >= b.x && px <= b.x + b.width && py >= b.y && py <= b.y + b.height;
}

/** 将坐标夹到画布可用范围内，用于拖动时兜底。 */
export function clampToCanvas(x: number, y: number, item: FurnitureItem, canvas: Template): Point {
  const b: Rect = rotatedBounds(item);
  const dx: number = b.x - item.x;
  const dy: number = b.y - item.y;
  let nx: number = x;
  let ny: number = y;
  if (b.x < 0) {
    nx = x - b.x;
  }
  if (b.y < 0) {
    ny = y - b.y;
  }
  const maxX: number = canvas.width - b.width - dx;
  const maxY: number = canvas.height - b.height - dy;
  if (nx > maxX) {
    nx = maxX;
  }
  if (ny > maxY) {
    ny = maxY;
  }
  const result: Point = { x: nx, y: ny };
  return result;
}
