// Render .writ files as syntax-highlighted PNGs, light and dark, for the README.
// Highlighting uses the grammar of the VS Code extension (writ-lang/writ-vscode).
//
//   cd scripts/render-code-images && npm install
//   node render.mjs OUT_DIR FILE.writ...      # writes OUT_DIR/NAME-light.png, NAME-dark.png
//
// WRIT_GRAMMAR: path to writ.tmLanguage.json (default: a writ-vscode checkout
// beside this repository). CHROME: a Chromium binary, if Playwright's is not installed.
import { createHighlighter } from 'shiki';
import { chromium } from 'playwright-core';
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

const browser = await chromium.launch({ executablePath: process.env.CHROME });
for (const file of files) {
  const code = fs.readFileSync(file, 'utf8').replace(/\n+$/, '');
  const name = path.basename(file).replace(/\.writ$/, '');
  for (const [mode, theme, border] of modes) {
    const page = await browser.newPage({ deviceScaleFactor: 2 });
    await page.setContent(`<html><body style="margin:0;background:transparent">
      <style>pre{margin:0;padding:16px 20px;font:13.5px/1.5 'DejaVu Sans Mono',Menlo,Consolas,monospace}</style>
      <div id="c" style="display:inline-block;border:1px solid ${border};border-radius:8px;overflow:hidden">
      ${hl.codeToHtml(code, { lang: 'writ', theme })}</div></body></html>`);
    const out = path.join(outDir, `${name}-${mode}.png`);
    await page.locator('#c').screenshot({ path: out, omitBackground: true });
    await page.close();
    console.log(out);
  }
}
await browser.close();
