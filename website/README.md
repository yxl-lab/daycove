# Daycove website

[English website](https://yxl-lab.github.io/daycove/?lang=en) · [中文官网](https://yxl-lab.github.io/daycove/zh/) · [Download Daycove](https://github.com/yxl-lab/daycove/releases/latest) · [中文开发说明](#中文开发说明)

## Local preview

From the repository root, use Node 22 or later. No package installation is required.

```sh
node website/build.mjs
python3 -m http.server 8080 --bind 127.0.0.1 --directory website/dist
```

Open `http://127.0.0.1:8080/`. The root page follows the browser’s language on first visit. A visitor's language choice is kept only in local storage. The site loads its images, styles, and scripts locally. There are no trackers.

The build writes two static pages and checks the internal links, image paths and download links. In `page.html` each `{{中文|English}}` pair supplies the copy for the two pages. Content and labels for the gallery live in `build.mjs`. The previews use in-memory sample data. The app icon comes from [the macOS icon generator](../scripts/generate-icon.swift). The [cover illustration](media/cover.webp) was generated using OpenAI's built-in image generation tool with [this prompt](../Design/Website/hero-prompt.txt).

## Publishing

After publishing a new Mac release, update `version` in [build.mjs](build.mjs) and the versioned DMG links in both project READMEs. Verify the DMG and its checksum in [GitHub Releases](https://github.com/yxl-lab/daycove/releases/latest). Changes to this directory on main trigger [the website workflow](../.github/workflows/pages.yml), which publishes only `website/dist` to GitHub Pages.

## 中文开发说明

[中文官网](https://yxl-lab.github.io/daycove/zh/)和[英文官网](https://yxl-lab.github.io/daycove/?lang=en)共用一份 [HTML 模板](page.html)。模板里每组 `{{中文|English}}` 对应同一处文案。六组应用预览的说明在 [build.mjs](build.mjs)，图片在 [media](media/)。

使用 Node.js 22 或更高版本，在仓库根目录运行[本地预览命令](#local-preview)，然后打开 `http://127.0.0.1:8080/zh/`。无需安装 npm 依赖。首次访问根页面时会根据浏览器语言选择中英文，手动选择的语言只保存在当前浏览器中。

发布新版应用后，同步修改 `build.mjs` 中的 `version` 和项目两份 README 的 DMG 直链，并核对下载文件和 SHA-256。将官网改动推送到主分支后，[部署工作流](../.github/workflows/pages.yml)会检查链接，并将生成的 `website/dist` 发布到 GitHub Pages。
