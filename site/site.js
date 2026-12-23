const video = document.querySelector('#demo-video');
const motion = window.matchMedia('(prefers-reduced-motion: reduce)');
// 减少动态时保持封面；视频由访客主动播放。
if (!motion.matches) video.play().catch(() => {});
motion.addEventListener('change', event => {
  if (event.matches) video.pause();
});
document.querySelector('#watch').addEventListener('click', () => {
  video.play().catch(() => {});
});
const copy = document.querySelector('#copy-code');
const status = document.querySelector('#copy-status');
let clearStatus;
copy.addEventListener('click', async () => {
  clearTimeout(clearStatus);
  try {
    await navigator.clipboard.writeText(document.querySelector('#code').textContent);
    status.textContent = translated('已复制', 'Copied');
  } catch (_) {
    status.textContent = translated('请选中代码后复制', 'Select the code to copy it.');
  }
  clearStatus = setTimeout(() => { status.textContent = ''; }, 2500);
});

document.querySelector('#toggle-video').addEventListener('click', () => {
  if (video.paused) video.play().catch(() => {});
  else video.pause();
});

const chapters = [...document.querySelectorAll('[data-video-start]')];
chapters.forEach(button => button.addEventListener('click', () => {
  const seek = () => {
    video.currentTime = Number(button.dataset.videoStart);
    video.play().catch(() => {});
  };
  if (video.readyState >= 1) seek();
  else video.addEventListener('loadedmetadata', seek, { once: true });
}));
// 章节状态跟随实际播放位置，便于直接查看页面滚动片段。
video.addEventListener('timeupdate', () => {
  chapters.forEach((button, index) => {
    const active = index === (video.currentTime >= 11.5 ? 1 : 0);
    button.setAttribute('aria-pressed', String(active));
  });
});

document.addEventListener('vividlanguagechange', () => { status.textContent = ''; });
