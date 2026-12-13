# 空间造物局——交互式空间布置与方案编辑 App

HarmonyOS 高级应用开发工程师认证期末大作业。学生作为设计师，在二维画布上为宿舍或社团展位摆放、调整物件，形成可反复编辑、可保存恢复的空间方案。

## 功能

- **2 种空间底图**：宿舍空间（360×520）、社团展位（420×360）。
- **8 种物件**：单人床、书桌、椅子、衣柜、书架、沙发、绿植、展台（要求 ≥6）。
- **编辑操作**：点击选中、拖动物件、双指缩放、旋转手势；等效按钮“放大/缩小/旋转”；删除。
- **撤销/重做**：所有编辑封装为命令，命令栈容量 100，支持多步撤销与重做。
- **冲突反馈**：物件越界或明显重叠时红色高亮并给出文字提示；旋转按外接矩形计算，贴边与轻微交叠不误报。
- **方案管理**：命名保存、列表预览（底图、物件数、更新时间）、重新打开继续编辑，支持 ≥3 份方案。
- **数据持久化**：`@ohos.data.preferences` 将方案序列化为 JSON 落盘，关闭应用进程后重启仍可恢复。
- **异常安全**：损坏 JSON、缺失字段、不存在的物件 id 均安全返回，不崩溃。

## 开发环境

- DevEco Studio 5.0（SDK 5.0.5.165，API 17 / 声明兼容 HarmonyOS API 11）
- ArkTS / ArkUI 声明式开发范式
- 测试框架：`@ohos/hypium` 1.0.21、`@ohos/hamock` 1.0.0
- 设备类型：phone / tablet / 2in1

## 目录结构

```
entry/src/main/ets/
  core/Types.ets              数据模型与JSON恢复
  core/AppCatalog.ets         底图与物件目录
  core/Commands.ets           可逆命令与命令栈
  core/CollisionDetector.ets  边界与重叠检测
  data/PlanRepository.ets     preferences 持久化
  pages/Index.ets             方案列表首页
  pages/TemplateSelect.ets    新建空间/底图选择
  pages/Editor.ets            Canvas 画布编辑
entry/src/test/Editor.test.ets  10 条自动化测试
docs/软件需求说明书.md          需求说明书
docs/evidence/test-result.log   测试执行日志
tools/run-tests.mjs             本地逻辑验证脚本
```

## 运行方法

1. 用 DevEco Studio 打开项目根目录（含 `build-profile.json5` 的目录）。
2. 等待依赖同步完成；连接 HarmonyOS 设备或启动模拟器。
3. 点击 Run 安装应用；首次运行进入方案列表。
4. 点击右上角“新建空间”→ 输入名称 → 选择底图 → 创建并进入编辑。
5. 点击“添加物件”选择物件；在画布上点击选中、拖动、双指缩放/旋转；用“撤销/重做”修正；出现红色高亮时调整布局。
6. 点击“保存”回到列表；关闭应用进程后重新打开，方案仍在列表中，点击可继续编辑。

命令行构建（需已安装 DevEco SDK）：

```bash
export DEVECO_SDK_HOME="/f/huawei/DevEco Studio/sdk"   # Windows 下设置对应路径
hvigorw --mode module -p module=entry@default -p product=default assembleHap --no-daemon
```

## 测试

- 单元测试源码：`entry/src/test/Editor.test.ets`（10 条，覆盖正常/边界/异常）。
- 在 DevEco Studio 中右键测试类运行，或通过本地脚本复核纯逻辑断言：

```bash
node tools/run-tests.mjs
```

结果示例（详见 `docs/evidence/test-result.log`）：

```
T1 [PASS] [正常] 添加物件后撤销恢复空方案
...
T10 [PASS] [异常] 不存在的物件更新安全无副作用
总计: 10 条, 通过: 10, 失败: 0
```

## 截图与录屏

全部实证材料已采集并存放于 `docs/evidence/`，均为在 DevEco Studio 模拟器运行本应用的真实画面：

| 文件 | 内容 |
|---|---|
| `01-plan-list.png` | 方案列表（新建前，0 个方案） |
| `02-template-select.png` | 新建空间：命名 + 2 种底图选择 |
| `03-editor-add.png` | 编辑页：8 种物件目录 + 画布 |
| `04-editor-drag.png` | 拖动物件与选中高亮 |
| `05-editor-conflict.png` | 明显重叠红色高亮 + 冲突提示 |
| `06-after-restart.png` | 重启后方案列表，布局完整恢复 |
| `07-editor-bounds.png` | 越界红色高亮 + 提示条 |
| `演示录屏.mp4` | 2.9 MB / 75 秒完整流程录屏 |
| `fig2-1-architecture.png` / `fig3-1-flow.png` | 系统架构图与业务流程图 |
| `test-result.log` | 10 条自动化测试执行结果 |

流程说明见 `docs/evidence/演示录屏说明.md`。

## 作者

徐明阳（20230313221） · GitHub：2422459748@qq.com · 仓库：https://github.com/xmy-make/work
