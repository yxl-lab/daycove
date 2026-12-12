const languageLink = document.querySelector('.language');
const lang = document.documentElement.lang.startsWith('zh') ? 'zh' : 'en';
try { localStorage.setItem('daycove.locale', lang); } catch {}
function followSection() {
  languageLink.hash = location.hash;
}
followSection();
addEventListener('hashchange', followSection);

const views = Array.from(document.querySelectorAll('[data-view]'));
function showView(name) {
  for (const button of views) {
    const selected = button.dataset.view === name;
    button.setAttribute('aria-pressed', String(selected));
    document.getElementById(button.getAttribute('aria-controls')).hidden = !selected;
  }
}

for (const button of views) {
  button.addEventListener('click', () => showView(button.dataset.view));
}
for (const link of document.querySelectorAll('[data-show]')) {
  link.addEventListener('click', () => showView(link.dataset.show));
}

const zoom = document.querySelector('dialog');
document.querySelector('.expand').addEventListener('click', () => {
  const image = document.querySelector('figure:not([hidden]) img').cloneNode();
  image.loading = 'eager';
  zoom.querySelector('.zoom').replaceChildren(image);
  zoom.showModal();
});
zoom.addEventListener('click', event => {
  if (event.target === zoom || event.target.closest('.close')) zoom.close();
});
