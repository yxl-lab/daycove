import { mkdir, readFile, writeFile, copyFile, cp } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { strict as assert } from 'node:assert';

process.chdir(fileURLToPath(new URL('.', import.meta.url)));
const root = 'https://yxl-lab.github.io/daycove/';
const repo = 'https://github.com/yxl-lab/daycove';
const version = '1.0.1';
const release = repo + '/releases/tag/v' + version;
const download = repo + '/releases/download/v' + version + '/Daycove-' + version + '.dmg';
const template = await readFile('page.html', 'utf8');
const icons = await readFile('symbols.svg', 'utf8');
const views = [
  ['overview', '概览', 'Overview', '点开刘海下的小图标，就能看到下次提醒和今天的记录。没有刘海时，点菜单栏里的波浪。', 'Click just below the notch to check the next reminder, pause or log a break. On other Macs, use the wave in the menu bar.'],
  ['water', '喝水', 'Water', '喝了再点一下记录。提示自动收起时，饮水量不会增加。杯量可用毫升或美制液盎司设置。', 'Log a drink with one click. If the prompt fades away, your total stays the same. Set your glass size in mL or US fl oz.'],
  ['eyes', '护眼', 'Eye rest', '默认每 45 分钟留 20 秒给远处的风景。你可以改时间、稍后再休息，或直接跳过。', 'Try 20 seconds looking into the distance every 45 minutes. Adjust the timing, snooze for five minutes or skip a break.'],
  ['stretch', '活动', 'Movement', '每小时留 90 秒活动一下。站起来走几步，或选坐姿舒展，跟着提示放松肩膀和双手。', 'Start with 90 seconds every hour. Take a short walk or choose seated stretches to relax your shoulders and hands.'],
  ['reminders', '设置', 'Schedules', '三类提醒可以分别设置。首次打开默认使用极简模式，所有自动提醒都由你按需开启。', 'Choose your own intervals and durations for each reminder. Daycove starts in Minimal mode with automatic reminders turned off.'],
  ['activity', '回顾', 'Activity', '按日、周或月回顾亲手记下的喝水和休息。计时结束、推迟和跳过分开显示，没有分数和连续打卡。', 'Look back over a day, week or month. Only actions you confirm count. Expired timers, skips and snoozes stay separate. No scores or streaks.']
];

await mkdir('dist/zh', { recursive: true });
await cp('media', 'dist/media', { recursive: true });
for (const file of ['site.css', 'site.js']) await copyFile(file, 'dist/' + file);
for (const lang of ['en', 'zh']) {
  const zh = lang === 'zh';
  const base = zh ? '../' : './';
  const url = root + (zh ? 'zh/' : '');
  const labels = { root, url, base, lang, repo, version, release, download, icons,
    langTag: zh ? 'zh-Hans' : 'en',
    other: zh ? '../?lang=en' : './zh/',
    buttons: views.map(([id, cn, en], i) =>
      '<button type="button" aria-controls="panel-' + id + '" aria-pressed="' + (i === 0) + '" data-view="' + id + '">' +
      (zh ? cn : en) + '</button>').join('\n'),
    gallery: views.map(([id, cn, en, caption, english], i) => {
      const type = ['water','overview'].includes(id) ? 'png' : 'webp';
      const src = base + 'media/' + id + '-' + lang + '.' + type;
      const title = zh ? cn + '界面' : en + ' preview';
      return '<figure id="panel-' + id + '" class="scene ' + id + '"' + (i ? ' hidden' : '') + '>' +
        '<div class="screen"><img loading="lazy" src="' + src + '" alt="' + title + '"></div>' +
        '<figcaption>' + (zh ? caption : english) + '</figcaption></figure>';
    }).join('\n')
  };
  // Short pairs in the page template put each translation beside its counterpart.
  const html = template.replace(/\{\{([^{}]+)\}\}/g, (_, key) => {
    if (Object.hasOwn(labels, key)) return labels[key];
    const pair = key.split('|');
    assert.equal(pair.length, 2, 'Invalid translation pair: ' + key);
    return pair[zh ? 0 : 1];
  });
  const file = 'dist/' + (zh ? 'zh/' : '') + 'index.html';
  await writeFile(file, html);
  assert(!html.includes('{{'));
  assert.equal(html.split('href="' + download + '"').length - 1, 2);
  const ids = Array.from(html.matchAll(/\bid="([^"]+)"/g), m => m[1]);
  assert.equal(ids.length, new Set(ids).size);
  for (const [,target] of html.matchAll(/(?:href="#|aria-controls=")([^"]+)"/g)) {
    assert(ids.includes(target), 'Missing target ' + target);
  }
  for (const [,src] of html.matchAll(/(?:src|href)="(\.[^"]+)"/g)) {
    if (!src.endsWith('/') && !src.includes('?')) {
      const data = await readFile(new URL(src, new URL(file, import.meta.url)));
      assert(data.length, 'Empty asset ' + src);
    }
  }
  console.log('Checked ' + file + ' (' + views.length + ' product views)');
}
await writeFile('dist/sitemap.xml', '<?xml version="1.0" encoding="UTF-8"?>\n' +
  '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>' + root +
  '</loc></url><url><loc>' + root + 'zh/</loc></url></urlset>\n');
