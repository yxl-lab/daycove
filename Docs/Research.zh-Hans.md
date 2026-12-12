# Daycove · 息屿的调研依据

核对日期：2026 年 12 月 13 日。息屿是在 Mac 本地运行的日常提醒工具。以下间隔只是可调整的体验起点，并非医学阈值；倒计时结束也不能证明用户真的休息、喝水或活动。三类自动提醒均由用户自行开启。

## 健康建议如何影响默认值

| 场景 | 来源与证据边界 | 息屿的处理 |
| --- | --- | --- |
| 远眺休息 | [美国眼科学会](https://www.aao.org/eye-health/tips-prevention/what-is-eye-strain)、[美国验光协会](https://www.aoa.org/healthy-eyes/eye-and-vision-conditions/computer-vision-syndrome)及[国家卫健委的护眼科普](https://www.nhc.gov.cn/xcs/nwwd/202005/e31a5ec288624e8d8c4fd4c5752ff876.shtml)都介绍了“20 分钟看约 6 米外 20 秒”。但精确间隔的证据有限：一项[30 名年轻受试者的短时平板阅读研究](https://doi.org/10.1097/OPX.0000000000001971)未发现不同 20 秒休息间隔能减轻自报症状；该研究也不足以否定其他休息方式。 | 预填**工作 45 分钟、远眺 20 秒**，均可调整。提示“看向远处”，不要让用户盯着倒计时；可选择更短间隔，但不宣称 45/20 已获医学验证。 |
| 喝水 | [国家疾控局的科普](https://www.ndcpa.gov.cn/jbkzzx/c100040/common/content/content_2104761364364300288.html)针对温和气候、低活动量给出成人饮水参考，也强调按个体情况调整；[NHS](https://www.nhs.uk/live-well/eat-well/food-guidelines-and-food-labels/water-drinks-nutrition/)与[CDC](https://www.cdc.gov/healthy-weight-growth/water-healthy-drinks/)指出需求随环境、活动和身体情况变化。没有来源要求每 30 分钟喝一次。部分人（如患有[慢性肾病](https://www.niddk.nih.gov/health-information/kidney-disease/chronic-kidney-disease-ckd/healthy-eating-adults-chronic-kidney-disease)）还需遵守医生设定的饮水量。 | 预填**30 分钟**，仅作刘海附近或菜单栏的轻提示；不规定一杯水的量、不设置饮水达标压力，也不把关闭提示当作已饮水。 |
| 起身与伸展 | 英国[HSE](https://www.hse.gov.uk/Msd/dse/work-routine.htm)认为频繁的短休息更合适，以每小时 5–10 分钟为例，也强调由用户选择时机；美国[OSHA](https://www.osha.gov/etools/computer-workstations/work-process)建议每小时离开电脑任务约 5 分钟，起身、走动或伸展。[WHO](https://iris.who.int/bitstream/handle/10665/336656/9789240015128-eng.pdf#page=48)建议减少久坐，用任何强度的身体活动替代部分久坐时间。 | 预填**60 分钟、90 秒**，定位为“开始活动”的短提示，而非完整的运动处方。文案给出站立、走几步或坐姿换姿势等选择；时长可改，不声称 90 秒等同于上述 5 分钟休息或每周运动建议。 |

这些资料支持适时休息和改变姿势，却不能给每个人确定统一的提醒频率，也不能证明软件倒计时能治疗视疲劳。持续眼部不适或需要限水时，应以个体医疗建议为准。

## 公开竞品与体验边界

| 产品 | 公开页面所述 | 对息屿的启发 |
| --- | --- | --- |
| [MD Studio《休息一下》](https://apps.apple.com/cn/app/%E4%BC%91%E6%81%AF%E4%B8%80%E4%B8%8B-%E7%BC%93%E8%A7%A3%E7%96%B2%E5%8A%B3%E6%8F%90%E9%86%92%E5%B7%A5%E5%85%B7/id1457158844?mt=12) | App Store 介绍护眼、站立提醒、菜单栏倒计时、结束提示音及自动锁屏；版本记录提到可调时长、跳过、暂停、淡入和焦点恢复。其“医学证明有效”属于产品宣传，不能为息屿的 45/20 默认值作证。 | 保留清楚的跳过与稍后操作，到时自动收起；不强制锁屏，不默认播放声音，也不从商店文案推断源码。 |
| [Time Out](https://dejal.com/timeout/) 与 [Stretchly](https://github.com/hovancik/stretchly) | 前者有短/长休息、离席处理、规则和多屏主题；后者在托盘显示休息建议，提供短/长休息及稍后、跳过。 | 三类提醒独立设置，但同一时刻只显示一种；睡眠与锁屏时停表，回来不连弹。安静阅读仍属于用屏工作，不能按“鼠标没动”自动停止计时。 |
| [Doja](https://www.doja.pet/) 与 [Finch](https://finchcare.com/about-finch) | Doja 的 Mac 像素猫在窗口上活动，也提示喝水、伸展；其主角是配酒红项圈和金铃的桃橘色虎斑猫。Finch 则把移动端自我关怀目标转为小鸟的冒险进度。 | 橘猫只作为**可选**外观，轮廓、斑纹、配饰和动作都应原创；极简图标与计时模式无需角色也能完整使用。不用宠物安危、连续签到或奖励催促休息。 |

FlowBeat 的喝水、护眼和工间操体验只来自**用户提供的行为参考**；本调研未核实已授权的本地源码，不能把体验说成源码事实。其他产品的公开页面也不授予复用代码、图像或文案的许可。[世界知识产权组织](https://www.wipo.int/en/web/copyright/protection)区分一般创意与具体表达；仅凭网页对照不能保证设计“无 IP 冲突”。

## 对产品的具体建议

1. 护眼界面先提示用户把视线移向屏幕外，再展示倒计时；把 45 分钟写作个人节奏，不包装成最优或医学标准。
2. 90 秒工间操是行动开头，允许用户继续走动；动作提示保持轻柔，并给坐姿替代选项。
3. 三类提醒分别开关与调节，保留暂停、恢复、稍后和跳过；护眼与活动不叠弹，唤醒后不补发提醒。
4. 橘猫默认不出现，用户主动选择才显示。保持本地设置与零遥测，用自愿反馈检验打扰程度，不把点击次数解释为健康改善。
