// Render .writ files as syntax-highlighted SVGs, light and dark, for the README.
// Highlighting uses the grammar of the VS Code extension (writ-lang/writ-vscode).
//
//   cd scripts/render-code-images && npm install
//   node render.mjs OUT_DIR FILE.writ...      # writes OUT_DIR/NAME-light.svg, NAME-dark.svg
//
// WRIT_GRAMMAR: path to writ.tmLanguage.json (default: a writ-vscode checkout
// beside this repository).
import { createHighlighter } from 'shiki';
import fs from 'node:fs';
import path from 'node:path';

const here = path.dirname(new URL(import.meta.url).pathname);
const grammarPath = process.env.WRIT_GRAMMAR
  ?? path.resolve(here, '../../../writ-vscode/syntaxes/writ.tmLanguage.json');
const [outDir, ...files] = process.argv.slice(2);
if (!outDir || files.length === 0) {
  console.error('usage: node render.mjs OUT_DIR FILE.writ...');
  process.exit(2);
}

const grammar = JSON.parse(fs.readFileSync(grammarPath, 'utf8'));
const hl = await createHighlighter({
  themes: ['github-light', 'github-dark'],
  langs: [{ ...grammar, name: 'writ' }],
});
const modes = [
  ['light', 'github-light', '#d0d7de'],
  ['dark', 'github-dark', '#30363d'],
];

// Every token is placed at its column, so alignment holds whatever monospace
// font the reader's system supplies.
const FONT = 14;                 // px
const CHAR = FONT * 0.6;         // monospace advance
const LINE = FONT * 1.5;
const PAD_X = 20, PAD_Y = 16;
const FAMILY = "ui-monospace, SFMono-Regular, Menlo, Consolas, 'DejaVu Sans Mono', 'Liberation Mono', monospace";

const esc = (t) => t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

function svg(code, theme, border) {
  const { tokens, bg, fg } = hl.codeToTokens(code, { lang: 'writ', theme });
  const cols = Math.max(...code.split('\n').map((l) => l.length));
  const w = Math.ceil(PAD_X * 2 + cols * CHAR);
  const h = Math.ceil(PAD_Y * 2 + tokens.length * LINE);
  const lines = tokens.map((line, i) => {
    const y = (PAD_Y + i * LINE + FONT * 1.05).toFixed(1);
    let col = 0;
    const spans = line.map((t) => {
      const x = (PAD_X + col * CHAR).toFixed(1);
      col += t.content.length;
      if (!t.content.trim()) return '';
      return `<tspan x="${x}" fill="${t.color ?? fg}">${esc(t.content)}</tspan>`;
    }).join('');
    return spans ? `  <text y="${y}" xml:space="preserve">${spans}</text>` : '';
  }).filter(Boolean).join('\n');
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" font-family="${FAMILY}" font-size="${FONT}">
  <rect x="0.5" y="0.5" width="${w - 1}" height="${h - 1}" rx="8" fill="${bg}" stroke="${border}"/>
${lines}
</svg>
`;
}

for (const file of files) {
  const code = fs.readFileSync(file, 'utf8').replace(/\n+$/, '');
  const name = path.basename(file).replace(/\.writ$/, '');
  for (const [mode, theme, border] of modes) {
    const out = path.join(outDir, `${name}-${mode}.svg`);
    fs.writeFileSync(out, svg(code, theme, border));
    console.log(out);
  }
}
