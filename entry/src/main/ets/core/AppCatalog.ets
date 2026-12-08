/**
 * AppCatalog.ets — 底图模板与物件目录
 * 提供 2 种空间底图、8 种可用物件（题目要求至少 2 / 6）。
 */
import { CatalogItem, FurnitureItem, Template, makeId } from './Types';

/** 两种空间底图：宿舍与社团展位。画布逻辑尺寸 360x520 / 420x360。 */
export const TEMPLATES: Template[] = [
  {
    id: 'dorm',
    name: '宿舍空间',
    width: 360,
    height: 520,
    floorColor: '#F5F1E8',
    grid: 20,
    description: '单人宿舍：靠墙摆放床、书桌与衣柜，注意留出走道。'
  },
  {
    id: 'booth',
    name: '社团展位',
    width: 420,
    height: 360,
    floorColor: '#EDF3F7',
    grid: 20,
    description: '社团展位：前台、展示架与座椅围合，留出参观入口。'
  }
];

/** 8 种物件，覆盖题目所需的床/桌/椅等常见宿舍与展位物件。 */
export const CATALOG: CatalogItem[] = [
  { type: 'bed',       name: '单人床',   width: 90,  height: 190, color: '#8AB4F8', glyph: '床' },
  { type: 'desk',      name: '书桌',     width: 110, height: 60,  color: '#D9A066', glyph: '桌' },
  { type: 'chair',     name: '椅子',     width: 45,  height: 45,  color: '#C58AF9', glyph: '椅' },
  { type: 'wardrobe',  name: '衣柜',     width: 70,  height: 120, color: '#81C995', glyph: '柜' },
  { type: 'bookshelf', name: '书架',     width: 80,  height: 40,  color: '#F6BF65', glyph: '书' },
  { type: 'sofa',      name: '沙发',     width: 120, height: 70,  color: '#F28B82', glyph: '沙' },
  { type: 'plant',     name: '绿植',     width: 40,  height: 40,  color: '#7CB342', glyph: '植' },
  { type: 'stand',     name: '展台',     width: 80,  height: 60,  color: '#4FC3D9', glyph: '展' }
];

/** 按 id 取底图，未找到返回 null。 */
export function getTemplate(id: string): Template | null {
  for (const t of TEMPLATES) {
    if (t.id === id) {
      return t;
    }
  }
  return null;
}

/** 按 type 取目录项，未找到返回 null。 */
export function getCatalogItem(type: string): CatalogItem | null {
  for (const c of CATALOG) {
    if (c.type === type) {
      return c;
    }
  }
  return null;
}

/** 依据目录创建新物件实例；未知类型返回 null，避免生成“幽灵物件”。 */
export function createItem(type: string, x: number, y: number, zIndex: number): FurnitureItem | null {
  const c: CatalogItem | null = getCatalogItem(type);
  if (c === null) {
    return null;
  }
  return {
    id: makeId('f-'),
    type: c.type,
    x: x,
    y: y,
    width: c.width,
    height: c.height,
    rotation: 0,
    zIndex: zIndex
  };
}
