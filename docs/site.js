import { mount } from './play/index.js?v=3';
import { draw, sample } from './play/rig.js?v=3';
import { makeToy } from './play/yarn.js?v=3';
import { installLanguage, labelSound } from './i18n.js?v=5';

const stage = document.querySelector('.stage');
const actions = [...document.querySelectorAll('[data-act]')];
const sound = document.querySelector('#sound');
const pet = mount(document.querySelector('#cat'), {
  onAction(action) {
    for (const button of actions) button.classList.toggle('active', button.dataset.act === action);
    if (action === 'play') stage.classList.add('played');
  }
});
function setAudio(on) {
  sound.setAttribute('aria-pressed', String(on));
  labelSound(sound, on);
  pet.setMuted(!on);
}
sound.addEventListener('click', () => {
  const enable = sound.getAttribute('aria-pressed') === 'false';
  setAudio(enable);
  if (enable) pet.act('meow');
});
for (const button of actions) {
  button.addEventListener('click', () => {
    if (button.dataset.act === 'meow') setAudio(true);
    pet.act(button.dataset.act);
  });
}

// Draw the action guide with the same skeleton as the playground.
const yarn = makeToy();
const posters = {
  run:   { x: 145, y: 121, scale: 1.25, yaw: 1.13, phase: .74 },
  both:  { x: 121, y: 113, scale: 1.24, yaw: .95, phase: .39 },
  meow:  { x: 148, y: 132, scale: .89, yaw: -.28, phase: .44 },
  sleep: { x: 155, y: 122, scale: 1.36, yaw: -.81, phase: .2 },
};
function drawPosters(cat) {
  for (const canvas of document.querySelectorAll('[data-pose]')) {
    const c = canvas.getContext('2d');
    const key = canvas.dataset.pose;
    const info = posters[key];
    c.setTransform(2, 0, 0, 2, 0, 0);
    c.clearRect(0, 0, 300, 158);
    draw(c, { ...info, cat, pose: sample(key, info.phase, {seated: true}), tailLag: 0, headTurn: 0, loud: 1 });
    if (key === 'both') yarn.draw(c, 194, 112, .83);
    if (key === 'run') {
      c.lineCap = 'round';
      c.lineWidth = 2.4;
      c.strokeStyle = '#39302b';
      for (const [x,y,dx] of [[46,78,25],[57,89,14],[45,100,16]]) {
        c.beginPath();
        c.moveTo(x,y); c.lineTo(x+dx,y-1); c.stroke();
      }
    }
  }
}

drawPosters('lumi');
const cats = [...document.querySelectorAll('.switcher button')];
for (const choice of cats) {
  choice.addEventListener('click', () => {
    const name = choice.dataset.cat;
    pet.setCat(name);
    for (const button of cats) button.setAttribute('aria-pressed', String(button === choice));
    for (const label of document.querySelectorAll('.petname')) label.textContent = choice.textContent;
    drawPosters(name);
  });
}

const movie = document.querySelector('#movie');
const video = movie.querySelector('video');
document.querySelector('#trailer').addEventListener('click', () => {
  if (!video.src) video.src = movie.querySelector('a').href;
  setAudio(false);
  movie.showModal();
  video.currentTime = 0;
  video.play().catch(() => {});
});
movie.addEventListener('close', () => video.pause());
movie.addEventListener('click', e => {
  if (e.target === movie) movie.close();
});

const modal = document.querySelector('dialog[aria-labelledby="pay-name"]');
for (const button of document.querySelectorAll('[data-pay]')) {
  button.addEventListener('click', () => {
    modal.dataset.payId = button.dataset.pay;
    const code = button.querySelector('img');
    const image = modal.querySelector('img');
    image.src = code.src;
    image.alt = code.alt;
    modal.querySelector('h3').textContent = button.textContent.trim();
    modal.querySelector('a').href = code.src;
    modal.showModal();
  });
}
modal.addEventListener('click', event => {
  if (event.target === modal) modal.close();
});

installLanguage();
