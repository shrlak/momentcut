// design/tokens.json → design/tokens/tokens.css (design source) and apple/MomentCut/Design/Tokens.swift (the app).
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url)), repo = join(here, '../..');
const t = JSON.parse(readFileSync(join(here, '../tokens.json'), 'utf8'));
const kebab = (s) => s.replace(/([A-Z0-9]+)/g, (m) => '-' + m.toLowerCase());
const channels = (hex) => { const n = hex.slice(1).match(/../g).map((h) => parseInt(h, 16)); return [...n.slice(0, 3), n[3] ?? 255]; };
for (const [name, c] of Object.entries(t.color)) for (const mode of ['light', 'dark'])
  if (!/^#([0-9A-F]{6}|[0-9A-F]{8})$/i.test(c[mode])) throw new Error(`color.${name}.${mode} is not a hex colour: ${c[mode]}`);

const vars = (mode) => Object.entries(t.color).map(([k, c]) => `  --${kebab(k)}: ${c[mode]};`).join('\n');
const px = (group, prefix) => Object.entries(t[group]).map(([k, v]) => `  --${prefix}-${kebab(k)}: ${v}px;`).join('\n');
const type = (device) => Object.entries(t.type).map(([k, v]) => `  --type-${k}: ${v.weight} ${v[device][0]}px/${v[device][1]}px '${t.font.family}', sans-serif;`).join('\n');
const css = `/* Made by design/tokens/build.mjs from design/tokens.json. Do not edit. */
:root {
${vars('light')}
${px('space', 'space')}
${px('radius', 'radius')}
${px('size', 'size')}
  --margin: ${t.margin.phone}px;
  --gutter: ${t.gutter.phone}px;
${type('phone')}
}
.ipad, .mac {
  --margin: ${t.margin.wide}px;
  --gutter: ${t.gutter.wide}px;
${type('wide')}
}
.mac {
${type('mac')}
}
.dark {
${vars('dark')}
}
`;

const swiftColor = (hex) => { const [r, g, b, a] = channels(hex); return `(0x${[r, g, b].map((v) => v.toString(16).padStart(2, '0').toUpperCase()).join('')}, ${+(a / 255).toFixed(3)})`; };
const numbers = (group) => Object.entries(t[group]).map(([k, v]) => `        static let ${k}: CGFloat = ${v}`).join('\n');
const swift = `// Made by design/tokens/build.mjs from design/tokens.json. Do not edit.
import SwiftUI

enum Tokens {
    enum Colors {
${Object.entries(t.color).map(([k, c]) => `        /// ${c.use}\n        static let ${k} = Color(light: ${swiftColor(c.light)}, dark: ${swiftColor(c.dark)})`).join('\n')}
    }
${['space', 'margin', 'gutter', 'radius', 'size'].map((g) => `    enum ${g[0].toUpperCase() + g.slice(1)} {\n${numbers(g)}\n    }`).join('\n')}
    enum Fonts {
        static let family = "${t.font.family}"
        static let brand = "${t.font.brand}"
    }
    enum Motion {
        static let spring = Animation.spring(response: ${t.motion.springResponse}, dampingFraction: ${t.motion.springDamping})
        static let press = Animation.easeOut(duration: ${t.motion.press})
        static let fade = Animation.easeInOut(duration: ${t.motion.fade})
    }
    enum TypeStyle: CaseIterable {
        case ${Object.keys(t.type).join(', ')}

        struct Values { let phone: CGFloat; let wide: CGFloat; let mac: CGFloat; let weight: Font.Weight; let style: Font.TextStyle }
        var values: Values {
            switch self {
${Object.entries(t.type).map(([k, v]) => `            case .${k}: Values(phone: ${v.phone[0]}, wide: ${v.wide[0]}, mac: ${v.mac[0]}, weight: .${{ 400: 'regular', 500: 'medium', 600: 'semibold', 700: 'bold' }[v.weight]}, style: .${v.style})`).join('\n')}
            }
        }
    }
}
`;
mkdirSync(join(repo, 'apple/MomentCut/Design'), { recursive: true });
writeFileSync(join(here, 'tokens.css'), css);
writeFileSync(join(repo, 'apple/MomentCut/Design/Tokens.swift'), swift);
console.log(`tokens: ${Object.keys(t.color).length} colours, ${Object.keys(t.type).length} text styles → tokens.css, Tokens.swift`);
