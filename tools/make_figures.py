# -*- coding: utf-8 -*-
"""生成报告所需架构图与业务流程图（Python 3.8 + PIL）。"""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs', 'evidence')
os.makedirs(OUT, exist_ok=True)

FONT_CANDIDATES = [
    r'C:\Windows\Fonts\msyh.ttc',
    r'C:\Windows\Fonts\simhei.ttf',
    r'C:\Windows\Fonts\simsun.ttc',
]

def font(size):
    for p in FONT_CANDIDATES:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()

def center_text(d, box, text, f, fill):
    x0, y0, x1, y1 = box
    bbox = d.textbbox((0, 0), text, font=f)
    w, h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text((x0 + (x1 - x0 - w) / 2, y0 + (y1 - y0 - h) / 2 - bbox[1]), text, font=f, fill=fill)

def card(d, box, title, subtitle, fill, border='#5F6368', tcolor='#202124'):
    x0, y0, x1, y1 = box
    d.rounded_rectangle(box, radius=10, fill=fill, outline=border, width=2)
    center_text(d, (x0, y0 + 8, x1, y0 + 40), title, font(19), tcolor)
    if subtitle:
        center_text(d, (x0, y0 + 42, x1, y1 - 6), subtitle, font(13), '#5F6368')

def arrow(d, x1, y1, x2, y2, color='#5F6368'):
    d.line([(x1, y1), (x2, y2)], fill=color, width=3)
    import math
    a = math.atan2(y2 - y1, x2 - x1)
    L = 12
    for off in (0.5, -0.5):
        d.line([(x2, y2), (x2 - L * math.cos(a + off), y2 - L * math.sin(a + off))], fill=color, width=3)

# ---------- 图 2.1 系统架构图 ----------
W, H = 1000, 640
img = Image.new('RGB', (W, H), '#FFFFFF')
d = ImageDraw.Draw(img)
d.text((30, 18), '图2.1  系统架构图（红框 = 本人负责模块）', font=font(22), fill='#202124')

layers = [
    (70, '界面层', '#E8F0FE', [
        ('Index', '方案列表 / 新建 / 删除'),
        ('TemplateSelect', '命名 + 2 种底图选择'),
        ('Editor', 'Canvas 画布 + 操作按钮'),
    ]),
    (200, '交互层', '#FEF7E0', [
        ('TapGesture', '点击选中'),
        ('PanGesture', '拖动'),
        ('Pinch/Rotation', '缩放 / 旋转'),
    ]),
    (330, '领域层', '#E6F4EA', [
        ('Types / AppCatalog', '模型 + 2 底图 8 物件'),
        ('Commands', '可逆命令 + 命令栈'),
        ('CollisionDetector', '边界 + 明显重叠检测'),
    ]),
    (460, '数据层', '#FCE8E6', [
        ('PlanRepository', '方案 JSON 序列化 / 索引'),
        ('preferences', '落盘 / 重启恢复'),
    ]),
]

for y, name, color, items in layers:
    d.rounded_rectangle((40, y, 960, y + 110), radius=12, fill=color, outline='#DADCE0', width=1)
    d.text((52, y + 10), name, font=font(17), fill='#3C4043')
    n = len(items)
    cw = 280
    gap = (900 - n * cw) / (n + 1)
    for i, (t, s) in enumerate(items):
        x0 = 50 + gap + i * (cw + gap)
        card(d, (x0, y + 40, x0 + cw, y + 100), t, s, '#FFFFFF', border='#D93025')

# 层间箭头
for y in (180, 310, 440):
    arrow(d, 500, y, 500, y + 20)
    d.text((512, y - 2), '调用 / 事件', font=font(12), fill='#5F6368')

d.text((60, 600), '本人负责：四层全部模块的设计、实现与集成（红框），独立学生。', font=font(16), fill='#D93025')
img.save(os.path.join(OUT, 'fig2-1-architecture.png'))

# ---------- 图 3.1 业务流程图 ----------
W, H = 1000, 600
img = Image.new('RGB', (W, H), '#FFFFFF')
d = ImageDraw.Draw(img)
d.text((30, 18), '图3.1  模块业务流程图（拖动物件为例）', font=font(22), fill='#202124')

steps = [
    (60, 70, 260, 130, '用户按下并拖动', '命中测试：选中物件'),
    (360, 70, 560, 130, 'PanGesture 更新', '实时改坐标并重绘'),
    (660, 70, 860, 130, '松手 onActionEnd', '构造 UpdateCommand'),
    (660, 250, 860, 310, 'CommandStack.execute', '入撤销栈、清空重做栈'),
    (360, 250, 560, 310, 'CollisionDetector', '越界 + 明显重叠检测'),
    (60, 250, 260, 310, '冲突结果 → 红色高亮', '@State 驱动 Canvas 重绘'),
    (60, 430, 260, 490, '点击保存', 'PlanRepository.save → JSON'),
    (360, 430, 560, 490, '重启 → list/load', '恢复方案继续编辑'),
]
for x0, y0, x1, y1, t, s in steps:
    card(d, (x0, y0, x1, y1), t, s, '#F8F9FA')

# 蛇形连接：左→右，向下，右→左，向下，左→右
for (x1, y1, x2, y2) in [
    (260, 100, 360, 100),   # 1 -> 2
    (560, 100, 660, 100),   # 2 -> 3
    (760, 130, 760, 250),   # 3 -> 4（向下）
    (660, 280, 560, 280),   # 4 -> 5（向左）
    (360, 280, 260, 280),   # 5 -> 6（向左）
    (160, 310, 160, 430),   # 6 -> 7（向下）
    (260, 460, 360, 460),   # 7 -> 8
]:
    arrow(d, x1, y1, x2, y2)

# 补充底部说明
d.text((60, 550), '边界情况：拖出画布 → 检测越界 → 红色高亮 → 用户撤销回到合法位置。', font=font(15), fill='#B3261E')
img.save(os.path.join(OUT, 'fig3-1-flow.png'))
print('figures saved to', OUT)
