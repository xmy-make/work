/**
 * Index.ets — 方案列表首页（应用入口）
 * 展示已保存方案的列表预览；支持新建、重新打开继续编辑与删除。
 */
import { router } from '@kit.ArkUI';
import { FurnitureItem, Plan } from '../core/Types';
import { getTemplate } from '../core/AppCatalog';
import { PlanRepository } from '../data/PlanRepository';

@Entry
@Component
struct Index {
  @State plans: Plan[] = [];
  @State ready: boolean = false;
  @State tip: string = '';
  private repo: PlanRepository = PlanRepository.getInstance();

  async aboutToAppear(): Promise<void> {
    try {
      await this.repo.init(getContext(this));
      await this.refresh();
    } catch (e) {
      this.tip = '存储初始化失败，方案可能无法保存';
    }
  }

  /** 每次进入页面重新读取磁盘，保证“退出重启→恢复修改”可被验证。 */
  async refresh(): Promise<void> {
    const list: Plan[] = await this.repo.list();
    this.plans = list;
    this.ready = true;
  }

  async openPlan(plan: Plan): Promise<void> {
    const fresh: Plan | null = await this.repo.load(plan.id);
    if (fresh === null) {
      this.tip = '方案数据已损坏，无法打开';
      return;
    }
    router.pushUrl({ url: 'pages/Editor', params: { planId: fresh.id } });
  }

  async deletePlan(plan: Plan): Promise<void> {
    await this.repo.remove(plan.id);
    await this.refresh();
    this.tip = '已删除方案：' + plan.name;
  }

  formatTime(ts: number): string {
    const d: Date = new Date(ts);
    const m: string = (d.getMonth() + 1).toString().padStart(2, '0');
    const day: string = d.getDate().toString().padStart(2, '0');
    const h: string = d.getHours().toString().padStart(2, '0');
    const min: string = d.getMinutes().toString().padStart(2, '0');
    return m + '-' + day + ' ' + h + ':' + min;
  }

  build() {
    Column() {
      // 顶部标题栏
      Column() {
        Text('空间造物局')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#202124')
        Text('交互式空间布置与方案编辑')
          .fontSize(13)
          .fontColor('#80868B')
          .margin({ top: 4 })
      }
      .width('100%')
      .padding({ top: 20, bottom: 16, left: 20 })

      Row() {
        Text('我的方案（' + this.plans.length + '）')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
        Blank()
        Text('+ 新建空间')
          .fontSize(15)
          .fontColor('#FFFFFF')
          .backgroundColor('#1A73E8')
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
          .borderRadius(18)
          .onClick(() => router.pushUrl({ url: 'pages/TemplateSelect' }))
      }
      .width('100%')
      .padding({ left: 20, right: 20, bottom: 12 })

      if (this.tip.length > 0) {
        Text(this.tip)
          .fontSize(12)
          .fontColor('#D93025')
          .padding({ left: 20, right: 20, bottom: 8 })
      }

      Scroll() {
        Column() {
          if (!this.ready) {
            Text('正在读取本地方案…').fontSize(14).fontColor('#80868B').margin({ top: 60 })
          } else if (this.plans.length === 0) {
            Column() {
              Text('还没有方案').fontSize(17).fontColor('#3C4043').margin({ bottom: 8 })
              Text('点击右上角“新建空间”，选择底图开始设计。')
                .fontSize(13)
                .fontColor('#80868B')
                .textAlign(TextAlign.Center)
            }
            .width('100%')
            .padding({ top: 80 })
          } else {
            ForEach(this.plans, (p: Plan) => {
              Row() {
                // 列表预览：底图色块 + 物件数量角标
                Stack() {
                  Column()
                    .width(56)
                    .height(64)
                    .backgroundColor(getTemplate(p.templateId)?.floorColor ?? '#F1F3F4')
                    .border({ width: 1, color: '#DADCE0', radius: 6 })
                  Column() {
                    ForEach(p.items.slice(0, 4), (item: FurnitureItem) => {
                      Row()
                        .width(12)
                        .height(10)
                        .backgroundColor('#8AB4F8')
                        .borderRadius(2)
                        .margin({ top: 2, left: 2 })
                    }, (item: FurnitureItem) => item.id)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .position({ x: 6, y: 8 })
                }
                .width(64)
                .height(72)

                Column() {
                  Text(p.name)
                    .fontSize(16)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#202124')
                  Text((getTemplate(p.templateId)?.name ?? '未知底图') + ' · ' + p.items.length + ' 个物件')
                    .fontSize(12)
                    .fontColor('#5F6368')
                    .margin({ top: 4 })
                  Text('更新于 ' + this.formatTime(p.updatedAt))
                    .fontSize(11)
                    .fontColor('#9AA0A6')
                    .margin({ top: 4 })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                .padding({ left: 14 })

                Text('删除')
                  .fontSize(12)
                  .fontColor('#D93025')
                  .padding({ left: 10, right: 10, top: 8, bottom: 8 })
                  .onClick(() => { this.deletePlan(p); })
              }
              .width('100%')
              .padding(14)
              .backgroundColor('#FFFFFF')
              .borderRadius(10)
              .margin({ bottom: 10 })
              .onClick(() => { this.openPlan(p); })
            }, (p: Plan) => p.id)
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 32 })
      }
      .layoutWeight(1)
      .scrollable(ScrollDirection.Vertical)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F8F9FA')
  }
}
