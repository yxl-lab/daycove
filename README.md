# Daycove · 息屿

**[Download for Mac · v1.0.1 DMG](https://github.com/yxl-lab/daycove/releases/download/v1.0.1/Daycove-1.0.1.dmg)** · [Website](https://yxl-lab.github.io/daycove/?lang=en) · [App preview](https://yxl-lab.github.io/daycove/?lang=en#preview) · [Website source](website/) · [简体中文](README.zh-Hans.md)

[![Visit the Daycove website. An orange tabby looks out over a sunny cove.](Docs/Images/website-en.jpg)](https://yxl-lab.github.io/daycove/?lang=en)

Daycove gently reminds you to drink water, rest your eyes and move. Click the tab below your Mac’s notch or the wave in the menu bar to see what’s next. Your settings and activity stay on your Mac.

**macOS 13+ · Apple silicon and Intel · English and Simplified Chinese · Free and open source**

## Get started

1. Download the **.dmg** from [Releases](https://github.com/yxl-lab/daycove/releases/latest). Open it and drag Daycove to **Applications**.
2. Launch Daycove and try **Rest eyes**. You can start an individual break with all automatic reminders off. Turn on the switches you want and adjust their intervals.
3. Close the window to keep Daycove running. Click the notch tab or menu bar wave to see what’s next, pause everything, log a break or quit. Opening the app again brings back the window.

**First launch.** This build uses an ad hoc signature. It has no Developer ID signature or Apple notarization. If macOS blocks it, check that you downloaded the release you intended and trust its source. After the first launch attempt, look in **System Settings → Privacy & Security → Open Anyway**. See [Apple’s instructions](https://support.apple.com/en-us/102445). You can also build from source below.

To check the download, put the DMG and its matching SHA-256 file in the same folder and run this there, using your version number.

```sh
shasum -a 256 -c Daycove-1.0.1.dmg.sha256
```

## A break on your terms

<img src="Docs/Images/reminders-en.png" width="676" alt="Daycove in Minimal mode with three separate reminder switches, all off">

| Reminder | Starting schedule | What you’ll see |
| --- | --- | --- |
| Water | Every 30 minutes | A small six-second prompt near the top of the screen. Set your usual glass size in mL or US fl oz. |
| Eye rest | Every 45 minutes | A 20-second full-screen break. Pick something far away to look at while the timer runs. |
| Movement | Every hour | 90 seconds of gentle prompts. Choose seated movements in Settings if you prefer. |

The schedules start **off**. All intervals and durations are editable. Breaks close on their own, never lock the Mac, and offer **Done**, **Snooze 5 min** and **Skip**. Only one reminder appears at a time. Reading quietly counts as work time. You can set reminder hours, including overnight shifts.

**Minimal** is the default. Choose **Settings → Appearance → Companion** for an orange tabby who joins you on breaks. Switching changes the art and keeps your timers and activity.

<img src="Docs/Images/water-en.png" width="440" alt="Companion mode water prompt with an orange tabby and a button to log 250 mL">

### Look back without a score

Use **+** to record something you already did. Undo an accidental tap right away or remove an entry later. **Activity** shows daily, weekly and monthly views. A timer ending does not prove you took a break. Only confirmed or manually logged actions count toward your totals. Snoozes, skips and expired timers are labeled separately. There are no streaks or daily quotas.

<img src="Docs/Images/activity-en.png" width="676" alt="Daily activity with sample logs, timer outcomes and a chart">

<details>
<summary>Settings in dark mode</summary>

<img src="Docs/Images/settings-en.png" width="676" alt="Appearance, language, drink size, seated movement and reminder hours">

</details>

Screens here are rendered from the app with sample data. Daycove is a general wellness tool. The starting schedules are adjustable design choices. See the [research and product comparison](Docs/Research.md) and [companion design notes](Design/Companion/README.md).

## What stays on your Mac

No account, server, telemetry, ads or subscriptions. Preferences use macOS user defaults. The activity journal lives at `~/Library/Application Support/Daycove/health-journal.json`. It is a local file readable by your account. Clear it in Settings. No in-app encryption is provided.

Daycove pauses during system sleep and when it detects a locked or inactive session. Detection uses public macOS signals and checks for the login window using process and window geometry information. It does not inspect window titles, capture your screen or track your typing. Lock detection is best effort. See [verification and limitations](Docs/Verification.md).

## Build and test

Use a Mac with Swift 6.1 or later and a macOS SDK. The Command Line Tools are sufficient. There are no third-party dependencies. The Swift package and module names retain the internal name `XiYu`.

```sh
git clone https://github.com/yxl-lab/daycove.git
cd daycove
./scripts/build-app.sh
open dist/Daycove.app
```

Quit Daycove before starting a separate, temporary preview. With `--quick`, the three schedules still start off. Enable them individually to try 8, 12 and 18 second intervals and a five-second snooze. The preview discards its activity and settings when you quit.

```sh
open -n dist/Daycove.app --args --quick
```

```sh
swift run --disable-sandbox --configuration release XiYuCoreTests
./scripts/test-presence.sh
./scripts/test-session.sh
./scripts/render-previews.sh
./scripts/package-release.sh --universal
```

Previews require a graphical Mac session. The packaging script creates an ad hoc test app, DMG and checksum under `dist/`. Use `--output-dir` for a second build of the same version.

Maintainers can follow the [Developer ID signing and notarization guide](Docs/Signing.md#english) for public downloads. Tags run tests only. GitHub Actions also checks each newly published installer on a fresh Mac.

## Website

The [English](https://yxl-lab.github.io/daycove/?lang=en) and [Chinese](https://yxl-lab.github.io/daycove/zh/) pages share a [template](website/page.html) and [media library](website/media/). See the [website guide](website/README.md) for local previews and [GitHub Pages deployment](.github/workflows/pages.yml).

[MIT license](LICENSE) · [Report a problem](https://github.com/yxl-lab/daycove/issues) — please omit private activity data from reports.
