// Packs the page, the people and the lettering into one file: node calls/build.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { reached, read } from './calls.mjs';

const here = (p) => new URL(p, import.meta.url), text = (p) => readFileSync(here(p), 'utf8').replaceAll('\r\n', '\n');
const font = (n) => readFileSync(here(`fonts/${n}.woff2`)).toString('base64');

export function facts(people) {
  const missed = people.filter((p) => p.missed), money = missed.reduce((a, p) => a + p.owed, 0), at = (how) => { const [who, sum] = reached(people, how)[999]; return { who, share: Math.round((sum / money) * 100) }; };
  const rate = (m) => { const x = people.filter((p) => p.months === m); return Math.round((x.filter((p) => p.missed).length / x.length) * 100); };
  return { people: people.length, missed: missed.length, money, app: at('app'), months: at('months'), owed: at('owed'), both: at('both'), luck: Math.round((missed.length / people.length) * 1000), one: rate(1), two: rate(2), three: rate(3) };
}

export function page() {
  const csv = text('people.csv').trim(), f = facts(read(csv)), n = (x) => x.toLocaleString('en-CA');
  const put = {
    FAT: font('caprasimo-latin-400-normal'), TEXT: font('poppins-latin-500-normal'), BOLD: font('poppins-latin-700-normal'),
    CODE: (text('calls.mjs') + text('page/page.js')).replaceAll('export ', ''), PEOPLE: JSON.stringify(csv),
    COUNT: n(f.people), MISSED: n(f.missed), APPWHO: f.app.who, APPSHARE: f.app.share, MONTHSWHO: f.months.who, MONTHSSHARE: f.months.share, OWEDWHO: f.owed.who, OWEDSHARE: f.owed.share, BOTHWHO: f.both.who, BOTHSHARE: f.both.share, LUCK: f.luck, ONE: f.one, TWO: f.two, THREE: f.three,
  };
  return text('page/source.html').replace(/@@([A-Z]+)@@/g, (_, k) => { if (!(k in put)) throw new Error(k); return put[k]; });
}

if (process.argv[1]?.endsWith('build.mjs')) { writeFileSync(here('../docs/who-first.html'), page()); console.log(facts(read(text('people.csv')))); }
