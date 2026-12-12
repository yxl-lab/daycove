# Daycove website

[English](https://yxl-lab.github.io/daycove/?lang=en) · [简体中文](https://yxl-lab.github.io/daycove/zh/)

From the repository root, use Node 22 or later. No package installation is required.

```sh
node website/build.mjs
python3 -m http.server 8080 --bind 127.0.0.1 --directory website/dist
```

Open `http://127.0.0.1:8080/`. The root page follows the browser’s language on first visit. A visitor's language choice is kept only in local storage. The site loads its images, styles, and scripts locally. There are no trackers.

The build writes two static pages and checks the internal links, image paths and download links. In `page.html` each `{{中文|English}}` pair supplies the copy for the two pages. Content and labels for the gallery live in `build.mjs`. The previews use in-memory sample data. The app icon comes from [the macOS icon generator](../scripts/generate-icon.swift). The [cover illustration](media/cover.webp) was generated using OpenAI's built-in image generation tool with [this prompt](../Design/Website/hero-prompt.txt).

When a new release is available, set `version` in `build.mjs` to the published release number. Verify both the DMG and its checksum in GitHub Releases. Changes to this directory on main trigger [the website workflow](../.github/workflows/pages.yml), which publishes only `website/dist` to GitHub Pages.
