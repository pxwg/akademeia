// Build-time MathJax v4 NewCM CHTML typesetter for Akademeia.
// Reads Typst-generated HTML from stdin, converts <math> elements via MathJax
// CHTML with only the used NewCM .woff2 subsets inlined as data URIs, injects
// <style data-zk-math> before </head>, and writes HTML to stdout.
// Falls back cleanly to Typst's native MathML if MathJax packages are absent.
import { existsSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { homedir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { standardize } from './standardize.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const inputHtml = readFileSync(0, 'utf8');

if (!inputHtml.includes('<math')) {
  process.stdout.write(inputHtml);
  process.exit(0);
}

const candidateRoots = [
  here,
  ...(process.env.ZETTYPST_SITE ? [process.env.ZETTYPST_SITE] : []),
  join(homedir(), 'zettypst', 'site'),
];

function findPackages() {
  for (const root of candidateRoots) {
    const pkgPath = join(root, 'package.json');
    const nm = join(root, 'node_modules');
    if (!existsSync(nm)) continue;
    try {
      const req = createRequire(existsSync(pkgPath) ? pkgPath : join(nm, '_resolve.js'));
      const mjxPkg = req.resolve('@mathjax/src/package.json');
      const fontPkg = req.resolve('@mathjax/mathjax-newcm-font/package.json');
      const parserPkg = req.resolve('node-html-parser/package.json');
      return {
        mjxBase: join(dirname(mjxPkg), 'mjs'),
        fontDir: join(dirname(fontPkg), 'chtml', 'woff2'),
        fontMod: join(dirname(fontPkg), 'mjs', 'chtml.js'),
        fontDynamic: join(dirname(fontPkg), 'mjs', 'chtml', 'dynamic'),
        parser: req('node-html-parser'),
      };
    } catch {
      // Try next root.
    }
  }
  return null;
}

const pkgs = findPackages();
if (!pkgs) {
  process.stderr.write('akademeia preview: MathJax packages not found; keeping native MathML.\n');
  process.stdout.write(inputHtml);
  process.exit(0);
}

const [
  { mathjax },
  { MathML },
  { CHTML },
  { liteAdaptor },
  { RegisterHTMLHandler },
  { AssistiveMmlHandler },
  fontMod,
] = await Promise.all([
  import(pathToFileURL(join(pkgs.mjxBase, 'mathjax.js')).href),
  import(pathToFileURL(join(pkgs.mjxBase, 'input', 'mathml.js')).href),
  import(pathToFileURL(join(pkgs.mjxBase, 'output', 'chtml.js')).href),
  import(pathToFileURL(join(pkgs.mjxBase, 'adaptors', 'liteAdaptor.js')).href),
  import(pathToFileURL(join(pkgs.mjxBase, 'handlers', 'html.js')).href),
  import(pathToFileURL(join(pkgs.mjxBase, 'a11y', 'assistive-mml.js')).href),
  import(pathToFileURL(pkgs.fontMod).href),
]);
await import(pathToFileURL(join(pkgs.mjxBase, 'util', 'asyncLoad', 'esm.js')).href);

const FontClass = Object.values(fontMod).find(v => typeof v === 'function' && v.NAME);
if (!FontClass) {
  throw new Error('Could not find MathJax CHTML font class');
}
FontClass.OPTIONS.dynamicPrefix = pathToFileURL(pkgs.fontDynamic).href;

const fontURL = '__MJX_FONTS__';
const adaptor = liteAdaptor();
AssistiveMmlHandler(RegisterHTMLHandler(adaptor));
const input = new MathML();
const output = new CHTML({
  fontData: FontClass,
  fontURL,
  displayOverflow: 'scroll',
  matchFontHeight: false,
});
const fail = (_doc, _math, error) => { throw error; };

const { parse } = pkgs.parser;
const ranges = parse(inputHtml).querySelectorAll('math').map(math => math.range);
const slots = ranges.map(([start, end], i) =>
  `<mjx-slot id="s${i}">${standardize(inputHtml.slice(start, end), parse)}</mjx-slot>`);

const typeset = [];
for (let start = 0; start < slots.length; start += 32) {
  const batch = slots.slice(start, start + 32);
  const doc = mathjax.document(`<body>${batch.join('')}</body>`, {
    InputJax: input,
    OutputJax: output,
    compileError: fail,
    typesetError: fail,
  });
  await doc.renderPromise();
  for (let i = 0; i < batch.length; i++) {
    typeset.push(adaptor.innerHTML(adaptor.getElement(`#s${start + i}`, doc.document)));
  }
}

let html = '';
let cursor = 0;
ranges.forEach(([start, end], i) => {
  html += inputHtml.slice(cursor, start) + typeset[i];
  cursor = end;
});
html += inputHtml.slice(cursor);

const sheet = output.chtmlStyles;
let css = sheet ? adaptor.textContent(sheet) : '';
const usedFonts = [...new Set([...css.matchAll(/url\("?([^")]+?\.woff2)"?\)/g)].map(m => m[1].slice(fontURL.length + 1)))];
for (const fontFile of usedFonts) {
  const bytes = readFileSync(join(pkgs.fontDir, fontFile));
  const dataUri = `data:font/woff2;base64,${bytes.toString('base64')}`;
  css = css.replaceAll(`${fontURL}/${fontFile}`, dataUri);
}

if (css) {
  const styleTag = `<style data-zk-math>${css.replace(/<\/style/gi, '<\\/style')}</style>`;
  const headClose = html.indexOf('</head>');
  if (headClose >= 0) {
    html = html.slice(0, headClose) + styleTag + html.slice(headClose);
  }
}

process.stdout.write(html);
