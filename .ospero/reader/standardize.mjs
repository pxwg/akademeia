// Restate Typst MathML conventions in standard MathML before MathJax typesetting
// (migrated from zettypst/site/src/math/standardize.mjs).

const cells = row => row.childNodes.filter(node => node.rawTagName === 'mtd');
const classesOf = element => (element.getAttribute('class') ?? '').split(/\s+/);

export const literalCode = {
  name: 'literal-code',
  apply(math) {
    for (const code of math.querySelectorAll('code')) {
      const text = code.text.replace(/[&<>]/g, char => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[char]));
      code.replaceWith('<mtext mathvariant="monospace">' + text + '</mtext>');
    }
  },
};

export const operatorNames = {
  name: 'operator-names',
  apply(math) {
    for (const mo of math.querySelectorAll('mo')) {
      if (mo.getAttribute('form') !== 'prefix' || !/^\p{L}[\p{L}\p{N}]*$/u.test(mo.text)) continue;
      const variant = mo.text.length === 1 ? ' mathvariant="normal"' : '';
      mo.replaceWith(`<mi${variant}>${mo.text}</mi>`);
    }
  },
};

export const operatorSpacing = {
  name: 'operator-spacing',
  apply(math) {
    for (const mo of math.querySelectorAll('mo')) {
      mo.removeAttribute('lspace');
      mo.removeAttribute('rspace');
    }
  },
};

export const breakAfterOperators = {
  name: 'break-after-operators',
  apply(math) {
    for (const mo of math.querySelectorAll('mo')) mo.setAttribute('linebreakstyle', 'after');
  },
};

export const stretchyOverline = {
  name: 'stretchy-overline',
  apply(math) {
    for (const mo of math.querySelectorAll('mover > mo')) {
      if (mo.text !== '̅') continue;
      mo.set_content('‾');
      mo.setAttribute('stretchy', 'true');
    }
  },
};

export const alignedColumns = {
  name: 'aligned-columns',
  apply(math) {
    for (const table of math.querySelectorAll('mtable')) {
      if (!classesOf(table).includes('aligned')) continue;
      const rows = table.querySelectorAll('mtr');
      const columns = Math.max(0, ...rows.map(row => cells(row).length));
      table.setAttribute(
        'columnalign',
        Array.from({ length: columns }, (_, i) => (i % 2 ? 'left' : 'right')).join(' '),
      );
      table.setAttribute('columnspacing', '0em');
      for (const row of rows) {
        cells(row).forEach((cell, i) => {
          const first = cell.childNodes.find(node => node.rawTagName);
          if (i % 2 === 1 && first?.rawTagName === 'mo') cell.insertAdjacentHTML('afterbegin', '<mi></mi>');
        });
      }
    }
  },
};

export const tableAlignment = {
  name: 'table-alignment',
  apply(math) {
    for (const table of math.querySelectorAll('mtable')) {
      const classes = classesOf(table);
      if (classes.includes('cases')) {
        table.setAttribute('columnalign', 'left');
        table.setAttribute('columnspacing', '1em');
      } else if (classes.includes('left-align')) {
        table.setAttribute('columnalign', 'left');
      } else if (classes.includes('right-align')) {
        table.setAttribute('columnalign', 'right');
      }
    }
  },
};

export const multilineEquations = {
  name: 'multiline-equations',
  apply(math) {
    for (const table of math.querySelectorAll('mtable')) {
      if (!classesOf(table).includes('multiline-equation')) continue;
      table.setAttribute('displaystyle', 'true');
      table.setAttribute('rowspacing', '0.5em');
    }
  },
};

export const rules = [
  literalCode,
  operatorNames,
  operatorSpacing,
  breakAfterOperators,
  stretchyOverline,
  alignedColumns,
  tableAlignment,
  multilineEquations,
];

export function standardize(mathml, parse, selected = rules) {
  const math = parse(mathml).querySelector('math');
  for (const rule of selected) rule.apply(math);
  return math.toString();
}
