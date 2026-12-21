import { initFirebase, contentState } from './data.js';
import { renderLayout } from './layout.js';
import { t, observeReveal } from './ui.js';

export async function boot() {
  document.documentElement.lang = localStorage.getItem('mb-lang') || 'bn';
  renderLayout(document.body.dataset.page || '');
  window.addEventListener('mb:lang', () => renderLayout(document.body.dataset.page || ''));
  await initFirebase();
  const status = document.getElementById('content-status');
  if (status) {
    const live = contentState.live;
    status.className = `notice${live ? '' : ' warn'}`;
    status.textContent = live ? t('liveNotice') : t('demoNotice');
  }
  observeReveal();
  return contentState;
}

export function mount(html, target = '#content') {
  const node = document.querySelector(target);
  if (node) node.innerHTML = html;
  observeReveal();
}
