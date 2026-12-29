import { createRoot } from 'react-dom/client';
import './styles/tokens.css';
import './styles/global.css';
import { App } from './App';

// The strip draws its text on canvas with web fonts. Canvas text does not make the browser fetch a font, so load every
// face the engine draws with first (max 4 s), with Hangul + digits so the Korean unicode-range slices come too.
const CANVAS_FONTS = ["400 20px 'IBM Plex Sans KR'", "500 20px 'IBM Plex Sans KR'", "600 20px 'IBM Plex Sans KR'", "20px 'Jua'",
  "italic 700 20px 'Playfair Display'", "italic 500 20px 'Playfair Display'", "600 20px 'Playfair Display'", "700 20px 'Dancing Script'",
  "700 20px 'Gaegu'", "700 20px 'Mountains of Christmas'", "20px 'Nanum Brush Script'", "20px 'Song Myung'"];
const F = (document as any).fonts;
const SAMPLE = '가나다라 생일 축하 2026.12.28 Moment Cut';
const fonts = F && F.load
  ? Promise.race([Promise.all(CANVAS_FONTS.map((f) => F.load(f, SAMPLE).catch(() => null))).then(() => F.ready), new Promise((r) => setTimeout(r, 4000))])
  : Promise.resolve();
fonts.then(() => createRoot(document.getElementById('root')!).render(<App />));
