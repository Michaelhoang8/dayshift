import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { ORDERS, inOrder, reached, read, score } from './calls.mjs';
import { facts, page } from './build.mjs';

const text = (p) => readFileSync(new URL(p, import.meta.url), 'utf8').replaceAll('\r\n', '\n'), people = read(text('people.csv'));

test("the score follows the app's own rules", () => {
  assert.equal(score({ months: 1, owed: 1 }), 15);                       // 30 of 120 days, nothing for a dollar
  assert.equal(score({ months: 2, owed: 100 }), 45);                     // 30 + half of 30
  assert.equal(score({ months: 4, owed: 10000 }), 94);                   // everything, and close to write-off
  assert.equal(score({ months: 8, owed: 1e6 }), 94);                     // both parts stop growing
  const apex = text('../force-app/main/default/classes/LoanPriority.cls');
  for (const line of ['Math.min(dpd, 120) / 120 * 60', 'Math.min(Math.log10(Math.max(pastDue, 1)) / 4, 1) * 30', 'if (dpd >= 100)']) assert.ok(apex.includes(line), line);
});

test('each order puts the right person first, and level people keep their places', () => {
  const [a, b, c] = [{ months: 3, owed: 100 }, { months: 1, owed: 900 }, { months: 3, owed: 200 }];
  assert.deepEqual(inOrder([a, b, c], 'months'), [a, c, b]);
  assert.deepEqual(inOrder([a, b, c], 'owed'), [b, c, a]);
  assert.deepEqual(inOrder([a, b, c], 'both'), [b, c, a]);
});

test('running totals', () => assert.deepEqual(reached([{ months: 1, owed: 5, missed: true }, { months: 3, owed: 9, missed: false }, { months: 2, owed: 7, missed: true }], 'months'), [[0, 0], [1, 7], [2, 12]]));

test('call everyone and every order ends in the same place', () => {
  const ends = Object.keys(ORDERS).map((k) => reached(people, k).at(-1)), f = facts(people);
  for (const e of ends) assert.deepEqual(e, [f.missed, f.money]);
  assert.ok(people.every((p) => p.months >= 1 && p.owed > 0));
});

test('what the page says is true', () => {
  const f = facts(people);
  assert.ok(f.app.who > Math.max(f.months.who, f.owed.who, f.both.who, f.luck));
  assert.ok(f.app.share >= 2 * f.months.share && f.both.share > f.app.share);
  assert.equal(text('../docs/who-first.html'), page());
});
