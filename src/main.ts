import '@fontsource/dela-gothic-one/latin-400.css';
import '@fontsource-variable/bricolage-grotesque/index.css';
import '@fontsource/covered-by-your-grace/latin-400.css';
import './ui/styles.css';
import { sound } from './core/audio';
import { settings } from './core/save';
import { mount } from './ui/dom';
import { titleScreen } from './ui/app';

document.body.classList.toggle('still', settings.still);
mount(document.getElementById('app')!);
window.addEventListener('pointerdown', () => sound.unlock());
window.addEventListener('keydown', () => sound.unlock());
setInterval(() => sound.tick(), 60);

// Canvas text needs the fonts in hand, but a slow font shouldn't hold up the game.
const fonts = ['20px "Dela Gothic One"', '20px "Covered By Your Grace"', '800 20px "Bricolage Grotesque Variable"'].map((f) => document.fonts.load(f));
void Promise.race([Promise.all(fonts), new Promise((r) => setTimeout(r, 1500))]).catch(() => undefined).then(titleScreen);
