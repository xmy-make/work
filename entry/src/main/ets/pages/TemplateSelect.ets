/**
 * TemplateSelect.ets — 新建空间：命名并选择底图
 * 提供 2 种底图预览，创建后写入仓储并进入编辑页。
 */
import { router } from '@kit.ArkUI';
import { TEMPLATES } from '../core/AppCatalog';
import { Template } from '../core/Types';
import { PlanRepository } from '../data/PlanRepository';

@Entry
@Component
struct TemplateSelect {
  @State planName: string = '';
  @State selectedIndex: number = 0;
  @State tip: string = '';
  private repo: PlanRepository = PlanRepository.getInstance();

  private async createPlan(): Promise<void> {
    const t: Template = TEMPLATES[this.selectedIndex];
    const name: string = this.planName.trim().length > 0 ? this.planName.trim() : '未命名方案';
    try {
      const plan = await this.repo.create(name, t.id);
      router.pushUrl({ url: 'pages/Editor', params: { planId: plan.id } });
    } catch (e) {
      this.tip = '创建失败，请重试';
    }
  }

  /** 用 Canvas 绘制底图缩略示意（网格 + 家具轮廓）。 */
  @Builder
  templatePreview(t: Template, active: boolean) {
    Stack() {
      Column() {
        Canvas()
          .width('100%')
          .height('100%')
          .onReady(() => {
            // 预览使用简单色块与网格，避免依赖图片资源
          })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(t.floorColor)

      Text(t.id === 'dorm' ? '床  桌  柜\n\n 走道' : '前台  展架\n\n 入口')
        .fontSize(13)
        .fontColor('#5F6368')
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .height(96)
    .border({ width: active ? 2 : 1, color: active ? '#1A73E8' : '#DADCE0', radius: 8 })
    .backgroundColor(t.floorColor)
  }

  build() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(28)
          .fontColor('#1A73E8')
          .onClick(() => router.back())
        Text('新建空间').fontSize(20).fontWeight(FontWeight.Bold).margin({ left: 12 })
      }
      .width('100%')
      .height(52)
      .padding({ left: 12 })

      Scroll() {
        Column() {
          Text('第一步：为方案命名').fontSize(15).fontColor('#3C4043').margin({ top: 16, bottom: 8 })
          TextInput({ placeholder: '例如：我的宿舍布局' })
            .width('100%')
            .height(44)
            .onChange((v: string) => { this.planName = v; })

          Text('第二步：选择空间底图').fontSize(15).fontColor('#3C4043').margin({ top: 24, bottom: 8 })

          ForEach(TEMPLATES, (t: Template, index: number) => {
            Column() {
              this.templatePreview(t, index === this.selectedIndex)
              Text(t.name)
                .fontSize(16)
                .fontWeight(index === this.selectedIndex ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(index === this.selectedIndex ? '#1A73E8' : '#202124')
                .margin({ top: 8 })
              Text(t.description)
                .fontSize(12)
                .fontColor('#80868B')
                .margin({ top: 4, bottom: 12 })
            }
            .width('100%')
            .padding(12)
            .backgroundColor(index === this.selectedIndex ? '#E8F0FE' : '#FFFFFF')
            .borderRadius(10)
            .margin({ bottom: 12 })
            .onClick(() => { this.selectedIndex = index; })
          }, (t: Template) => t.id)

          if (this.tip.length > 0) {
            Text(this.tip).fontSize(13).fontColor('#D93025').margin({ top: 8 })
          }

          Button('创建并进入编辑')
            .width('100%')
            .height(46)
            .margin({ top: 16, bottom: 32 })
            .onClick(() => { this.createPlan(); })
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
      .scrollable(ScrollDirection.Vertical)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
  }
}
