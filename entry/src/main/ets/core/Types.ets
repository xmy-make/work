/**
 * Types.ets — 空间造物局核心数据模型
 * 作者：徐明阳（20230313221）
 * 说明：纯数据结构定义，不依赖 UI，便于单元测试与 JSON 持久化。
 */

/** 画布/底图模板：宽高使用 vp 逻辑像素，编辑页按比例映射到屏幕。 */
export interface Template {
  id: string;
  name: string;
  width: number;
  height: number;
  /** 绘制用底色 */
  floorColor: string;
  /** 网格边长，0 表示不绘制网格 */
  grid: number;
  /** 底图说明 */
  description: string;
}

/** 可用物件目录项（静态元数据） */
export interface CatalogItem {
  type: string;
  name: string;
  width: number;
  height: number;
  color: string;
  /** 单字/符号标记，画在物件中心 */
  glyph: string;
}

/** 画布上的物件实例：位置以左上角为锚点，尺寸可缩放，rotation 单位为度。 */
export interface FurnitureItem {
  id: string;
  type: string;
  x: number;
  y: number;
  width: number;
  height: number;
  rotation: number;
  zIndex: number;
}

/** 一份可保存、可重新打开的空间方案。 */
export interface Plan {
  id: string;
  name: string;
  templateId: string;
  items: FurnitureItem[];
  updatedAt: number;
}

/** 矩形，用于冲突检测与命中判断 */
export interface Rect {
  x: number;
  y: number;
  width: number;
  height: number;
}

/** 二维坐标点（避免 ArkTS 禁止的匿名对象字面量类型） */
export interface Point {
  x: number;
  y: number;
}

/** 生成简单唯一 id：时间戳 + 递增序号，避免同毫秒内碰撞。 */
let idSeq: number = 0;
export function makeId(prefix: string): string {
  idSeq = (idSeq + 1) % 100000;
  return prefix + Date.now().toString(36) + '-' + idSeq.toString(36);
}

/** 深拷贝物件，防止命令栈持有被后续操作篡改的引用。 */
export function cloneItem(item: FurnitureItem): FurnitureItem {
  return {
    id: item.id,
    type: item.type,
    x: item.x,
    y: item.y,
    width: item.width,
    height: item.height,
    rotation: item.rotation,
    zIndex: item.zIndex
  };
}

/** 深拷贝方案。 */
export function clonePlan(plan: Plan): Plan {
  return {
    id: plan.id,
    name: plan.name,
    templateId: plan.templateId,
    items: plan.items.map((it: FurnitureItem) => cloneItem(it)),
    updatedAt: plan.updatedAt
  };
}

/** 从 JSON 字符串安全恢复方案；字段缺失或类型错误时返回 null，不抛异常。 */
export function planFromJson(json: string): Plan | null {
  try {
    const raw: object = JSON.parse(json) as object;
    const o = raw as Record<string, Object>;
    if (typeof o['id'] !== 'string' || typeof o['name'] !== 'string' ||
        typeof o['templateId'] !== 'string' || !Array.isArray(o['items'])) {
      return null;
    }
    const items: FurnitureItem[] = [];
    for (const value of o['items'] as Object[]) {
      const i = value as Record<string, Object>;
      if (typeof i['id'] !== 'string' || typeof i['type'] !== 'string' ||
          typeof i['x'] !== 'number' || typeof i['y'] !== 'number' ||
          typeof i['width'] !== 'number' || typeof i['height'] !== 'number') {
        continue; // 跳过损坏的物件记录，保证其余数据可用
      }
      items.push({
        id: i['id'] as string,
        type: i['type'] as string,
        x: i['x'] as number,
        y: i['y'] as number,
        width: i['width'] as number,
        height: i['height'] as number,
        rotation: typeof i['rotation'] === 'number' ? i['rotation'] as number : 0,
        zIndex: typeof i['zIndex'] === 'number' ? i['zIndex'] as number : items.length
      });
    }
    return {
      id: o['id'] as string,
      name: o['name'] as string,
      templateId: o['templateId'] as string,
      items: items,
      updatedAt: typeof o['updatedAt'] === 'number' ? o['updatedAt'] as number : Date.now()
    };
  } catch (e) {
    return null;
  }
}
