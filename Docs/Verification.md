# Daycove 1.0.1 · Release checks

[中文验证记录](#中文验证记录) · [Run the tests](../README.md#build-and-test)

## What changed after walking through 1.0.0

The review followed a first-time user from setup to the end of a break and back to the daily report. These are observations from a development walkthrough with sample data. No external user study was conducted.

| In the first build | In 1.0.1 |
| --- | --- |
| The English water action could be mistaken for recording a drink. The overview had no immediate undo. | The button previews a water nudge. The log action shows the serving size. The overview offers Undo for five seconds. |
| Timer outcomes were cut off in both languages, and the daily chart started below the fold. | The report groups outcomes under the totals. The trend fits in the initial view. Long lists load rows as needed. |
| A long English eye prompt crossed a bright area of the landscape. | A shorter instruction wraps in a narrower, shaded part of the screen. |
| Background timer coalescing could drop quiet reading time. Several wake notifications could arrive almost simultaneously. | Count elapsed time using a suspending clock. Wait for at least one continuous second of clear presence signals on return. |
| A helper process activating could end a full-screen break. | Restrict that behavior to regular apps. Switching away dismisses the break as skipped, without activating an earlier window. |

## Evidence

Local hardware was an Apple M1 MacBook Pro running macOS 15.7.3, with a single 1440 × 900 logical display and no notch. The build used Swift 6.1.2 and Apple Command Line Tools.

| Check | Result |
| --- | --- |
| [Core suite](../Tests/XiYuCoreTests) | 16 tests passed. Independent schedules, collisions, one-shot snoozes, skip, long delays, shifted and negative display coordinates, journal outcomes, duplicate events, local calendar boundaries, DST and storage. |
| [Session checks](../Tests/SessionChecks/main.swift) | 27 checks passed against the real session with shortened timers and the main run loop. Covers pauses, leaving mid-break, quiet reading, timer expiry, volume, settings and language changes. |
| [Presence checks](../Tests/PresenceChecks/main.swift) | 19 checks passed using process-local notifications, a simulated machine state and a controlled monotonic clock. Includes overlapping pause reasons, duplicate notifications, renewed interruptions, and 999 ms versus one second. |
| [View walkthrough](../Tests/PreviewChecks/main.swift) | Rendered nine SwiftUI views in offscreen AppKit windows. Checked Minimal on first launch, toggling schedules, pause and resume, Chinese and English, Companion, logging, snoozing an eye break, skipping a stretch, confirming water and clearing sample data. The two manual/confirmed drink entries added up to 500 mL. Rechecked both reports after layout changes. |
| Local DMG | Verified SHA-256, disk image integrity, the link to Applications, version 1.0.1, the ad hoc code signature and both arm64 and x86_64 slices. Copied the app to a clean test directory, ejected the image and launched the copy via Launch Services on Apple silicon. Confirmed the process stayed up and quit the test copy. |

### What was exercised on screen

An earlier development build was exercised through its actual Mac window with shortened intervals. The three reminder actions, overview via the menu bar fallback, pause and resume, countdown dismissal, and a six-second eye/movement collision were observed. The two breaks appeared separately.

The final app launched locally, but desktop automation permission was unavailable for a second click-through. The final walkthrough rendered the actual views and invoked session actions in an isolated process. It did not exercise every native mouse target or window transition. In particular, skip and snooze were verified programmatically.

### Hardware and system checks still open

- Locking a real account and putting the Mac to sleep were not performed. The [public signals](../Sources/XiYuApp/PresenceMonitor.swift) make lock detection a best effort. See [Apple Developer Forums](https://developer.apple.com/forums/thread/850327). For a physical check, note the remaining time, lock for longer than that interval, then unlock. Repeat with sleep. Check that no backlog appears and that an interrupted break is never marked complete.
- A physical notch, external monitor hot-plug, full-screen Spaces, real Intel hardware and macOS 13 were unavailable. Layout calculations and executable architecture checks cover only part of that surface. On a suitable Mac, try changing the primary display during a break and switching to another app. Check for stranded panels or focus changes after expiry.
- Web-downloaded, quarantined first launch on a second Mac remains untested. The build is ad hoc signed and has no Apple notarization. Follow the [first-launch guidance](../README.md#get-started).

## 中文验证记录

在无刘海的 M1 MacBook Pro 上完成本地构建和启动验证。系统为 macOS 15.7.3，Swift 6.1.2，单屏逻辑分辨率为 1440 × 900。

- 早期开发版在真实窗口试用了三类提醒、菜单栏概览入口、暂停与恢复、到点收起。把护眼和活动间隔同时设为 6 秒，观察到两种提醒分开出现。
- 1.0.0 走查发现英文喝水操作容易与记录混淆，概览缺少撤销，双语回顾有文字截断，英文远眺提示与亮色背景重合。1.0.1 区分了提醒和记录，补上水量与撤销入口，压缩回顾首屏，缩短护眼文案，并改善长时间阅读、唤醒和切换应用时的计时行为。
- 1.0.1 通过核心测试 16 项、会话检查 27 项、系统状态检查 19 项。以示例数据渲染了 9 个真实 SwiftUI 界面，覆盖首次启动、开关与暂停、切换语言和外观、稍后护眼、跳过伸展、确认喝水、查看和清空记录。更新后复查了两种语言的回顾页面。
- 核对了 DMG 校验值、应用程序快捷方式、版本、两种处理器架构和临时签名。从只读挂载的安装包复制到独立测试目录，推出映像后正常启动并退出。最终版没有获得桌面自动操作权限，无法逐一实点复测。跳过、稍后及最终版流程通过会话操作和离屏界面验证。
- 锁屏与睡眠使用进程内模拟信号，未实际锁定用户设备。没有实测物理刘海、外接屏热插拔、全屏空间、Intel 真机、macOS 13，以及另一台 Mac 从浏览器下载后的首次系统拦截流程。公开系统信号无法保证识别所有锁屏状态。
