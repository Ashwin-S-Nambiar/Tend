import './site.css';
import { startPips } from './pip.ts';

startPips();

const root = document.documentElement;
const tabs = document.querySelectorAll<HTMLButtonElement>('[data-set]');
const mark = () => {
  for (const b of tabs) {
    b.setAttribute('aria-pressed', String(b.dataset.set === root.dataset.os));
  }
};
for (const b of tabs) {
  b.addEventListener('click', () => {
    root.dataset.os = b.dataset.set;
    mark();
  });
}
mark();

const track = document.querySelector<HTMLElement>('.track');
const moments = [...document.querySelectorAll('.moment')];
const shots = document.querySelectorAll<HTMLElement>('.shot');
const go = (step: string) => {
  if (!track || track.dataset.step === step) return;
  track.dataset.step = step;
  for (const s of shots) s.toggleAttribute('data-on', s.dataset.i === step);
};
const watch = new IntersectionObserver(
  (entries) => {
    for (const e of entries) {
      if (e.isIntersecting) go(String(moments.indexOf(e.target)));
    }
  },
  { rootMargin: '-50% 0px -50% 0px' },
);
addEventListener(
  'scroll',
  () => {
    if (track && track.dataset.step !== '0') {
      if (track.getBoundingClientRect().top > innerHeight / 2) go('0');
    }
  },
  { passive: true },
);
for (const m of moments) watch.observe(m);

const top = document.querySelector<HTMLElement>('.top');
const get = top?.querySelector<HTMLElement>('.btn');
const offers = new Set<Element>();
const near = new IntersectionObserver(
  (entries) => {
    for (const e of entries)
      offers[e.isIntersecting ? 'add' : 'delete'](e.target);
    top?.style.setProperty('--get', `${(get?.offsetWidth ?? 0) + 8}px`);
    top?.toggleAttribute('data-quiet', offers.size > 0);
  },
  { rootMargin: '-64px 0px 0px 0px' },
);
for (const n of document.querySelectorAll('.cta, #install, .foot')) {
  near.observe(n);
}
const dark = new Set<Element>();
const edge = new IntersectionObserver(
  (entries) => {
    for (const e of entries)
      dark[e.isIntersecting ? 'add' : 'delete'](e.target);
    top?.toggleAttribute('data-dark', dark.size > 0);
  },
  { rootMargin: '-40px 0px -94% 0px' },
);
for (const n of document.querySelectorAll('.scene[data-scene="night"]')) {
  edge.observe(n);
}

type Release = { assets?: { name: string; browser_download_url: string }[] };

fetch('https://api.github.com/repos/Ashwin-S-Nambiar/Tend/releases/latest')
  .then((r) => (r.ok ? (r.json() as Promise<Release>) : null))
  .then((release) => {
    if (!release?.assets) return;
    for (const [os, ext] of [
      ['android', '.apk'],
      ['iphone', '.ipa'],
    ]) {
      const url = release.assets.find((a) =>
        a.name.endsWith(ext ?? ''),
      )?.browser_download_url;
      if (url) {
        for (const a of document.querySelectorAll<HTMLAnchorElement>(
          `[data-download="${os}"]`,
        )) {
          if (os === 'android' || a.closest('#install')) a.href = url;
        }
      } else if (os === 'iphone') {
        document
          .querySelector('#install [data-ipa-note]')
          ?.removeAttribute('hidden');
      }
    }
  })
  .catch(() => {});
