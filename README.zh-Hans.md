# 息屿 · Daycove

**[下载 Mac 版 · v1.0.1 DMG](https://github.com/yxl-lab/daycove/releases/download/v1.0.1/Daycove-1.0.1.dmg)** · [息屿官网](https://yxl-lab.github.io/daycove/zh/) · [应用预览](https://yxl-lab.github.io/daycove/zh/#preview) · [官网源码](website/) · [English](README.md)

[![访问息屿官网。橘猫坐在一杯水旁，望向晨光里的海湾。](Docs/Images/website-zh.jpg)](https://yxl-lab.github.io/daycove/zh/)

息屿在工作间隙提醒你喝水、远眺、起身活动。点击 Mac 刘海下方的小图标，就能查看下一次提醒和今天的记录。没有刘海时，点菜单栏里的波浪图标。设置和记录都留在本机。

**支持 macOS 13 及以上 · Apple 芯片和 Intel 通用 · 简体中文与英文 · 免费开源**

## 安装后试一次

1. 在 [GitHub 发布页](https://github.com/yxl-lab/daycove/releases/latest) 下载 **.dmg**，双击打开，将息屿拖到「应用程序」。
2. 启动后，点「立即休息」就能体验一次护眼倒计时。三类自动提醒默认都关闭。想定时收到哪一类，就打开对应开关。
3. 关掉设置窗口后，息屿会留在顶部。随时可以展开概览、暂停提醒、记录一次活动或退出。再次打开应用可回到设置窗口。

**首次打开可能遇到系统拦截。** 本版使用临时签名，尚无 Apple Developer ID 签名和公证。如果你已核对文件且信任来源，首次尝试打开后，可在「系统设置 → 隐私与安全性」中找到「仍要打开」。详见 [Apple 官方说明](https://support.apple.com/zh-cn/102445)。也可以按照下文从源码构建。

核对下载文件时，把 DMG 和配套的 SHA-256 文件放进同一目录，在该目录运行以下命令。版本号应与下载文件一致。

```sh
shasum -a 256 -c Daycove-1.0.1.dmg.sha256
```

## 选择自己的节奏

<img src="Docs/Images/reminders-zh.png" width="676" alt="开启陪伴模式后的提醒安排示例，喝水、护眼和起身活动可以分别设置">

| 提醒 | 预填间隔 | 提醒体验 |
| --- | --- | --- |
| 喝水 | 30 分钟 | 屏幕顶部轻提示 6 秒。每次记录的水量可以调整，支持毫升和美制液盎司。 |
| 护眼 | 45 分钟 | 全屏休息 20 秒，把目光从屏幕移向远处。 |
| 起身活动 | 60 分钟 | 用 90 秒站起来走几步，或选择坐姿舒展。 |

间隔和时长都能改。护眼和活动倒计时会自动收起，可以随时点「已完成」「5 分钟后提醒」或「跳过本次」。不会强制锁屏，同时只出现一条提醒。安静阅读也计时。可以限定工作时段，支持跨午夜的班次。

首次启动是**极简模式**。想让橘猫陪你喝水、远眺和伸展，可以打开「偏好设置 → 外观 → 陪伴模式」。切换外观会保留提醒、计时进度和记录。

<img src="Docs/Images/overview-zh.png" width="366" alt="陪伴模式的展开概览，可暂停、记录、撤销或进入健康回顾">

## 回顾今天，也能看一周或一个月

在概览里点「＋」可以补记，误点后可立即撤销，过后也能在记录中删除。「健康回顾」将主动确认、计时结束、推迟和跳过分开显示。只有你确认或补记的行为计入完成次数和饮水量。没有连续打卡、达标率或健康评分。

<img src="Docs/Images/activity-zh.png" width="676" alt="健康回顾的深色模式示例，展示今日记录和趋势">

以上配图来自应用实际界面的离屏渲染，使用示例数据。预填时间方便试用，可以按个人需要调整。息屿用于日常提醒，不提供诊疗建议。详见[调研与依据](Docs/Research.zh-Hans.md)和[橘猫设计记录](Design/Companion/README.md)。

## 数据留在本机

无需账号和服务器，没有遥测、广告或订阅。偏好设置存于 macOS 用户偏好中，记录保存在 `~/Library/Application Support/Daycove/health-journal.json`。本机当前账户可读取该文件，应用没有额外加密。可在「偏好设置」清空记录。

系统睡眠或检测到锁屏、会话离开时，息屿会暂停计时。应用使用公开的系统信号，并根据进程和窗口位置、尺寸等信息辅助判断登录窗口。它不读取窗口标题、不截图、不跟踪输入。锁屏判断存在系统限制，详见[验证范围](Docs/Verification.md#中文验证记录)。

## 从源码运行

在装有 Swift 6.1 或更新版本及 macOS SDK 的 Mac 上构建即可。支持 Apple 命令行工具，无第三方依赖。工程和模块保留内部名称 `XiYu`。

```sh
git clone https://github.com/yxl-lab/daycove.git
cd daycove
./scripts/build-app.sh
open dist/Daycove.app
```

想快速体验时，先退出普通版，再运行以下命令。按需打开三项开关，就能用 8 秒、12 秒、18 秒的间隔试用，稍后提醒为 5 秒。退出后不保留体验时的设置或记录。

```sh
open -n dist/Daycove.app --args --quick
```

运行测试、渲染示例和生成通用安装包可使用以下命令。

```sh
swift run --disable-sandbox --configuration release XiYuCoreTests
./scripts/test-presence.sh
./scripts/test-session.sh
./scripts/render-previews.sh
./scripts/package-release.sh --universal
```

界面渲染需要 Mac 图形会话。临时签名的测试版应用、DMG 与校验文件输出到 `dist/`。同版本安装包已存在时脚本会停止，可用 `--output-dir` 另选目录。

维护者发布官网安装包前，请查看 [Developer ID 签名和公证指南](Docs/Signing.md)。推送标签只会触发测试和构建。每次正式发布后，GitHub Actions 会在新的 Mac 环境中重新下载并验证安装包。

## 产品官网

[中文官网](https://yxl-lab.github.io/daycove/zh/)和[英文官网](https://yxl-lab.github.io/daycove/?lang=en)共用一套[页面模板](website/page.html)和[图片素材](website/media/)。本地预览方法见[官网开发说明](website/README.md)，站点通过 [GitHub Pages 自动部署](.github/workflows/pages.yml)。

[MIT 开源协议](LICENSE) · [反馈问题](https://github.com/yxl-lab/daycove/issues)（请勿上传私人健康记录）
