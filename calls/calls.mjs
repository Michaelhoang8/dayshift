// Who do you call first? Four ways to put a list of late people in order.
export const score = (p) => {                       // the app's own score: force-app/.../LoanPriority.cls, for a card
  const days = Math.min(p.months * 30, 120);
  return Math.floor(Math.min(100, Math.max(1, (days / 120) * 60 + Math.min(Math.log10(Math.max(p.owed, 1)) / 4, 1) * 30 + (p.months * 30 >= 100 ? 4 : 0))) + 0.5);
};
export const ORDERS = {
  app: { name: "The app's score", by: score },
  months: { name: 'Longest behind first', by: (p) => p.months },
  owed: { name: 'Biggest bill first', by: (p) => p.owed },
  both: { name: 'Months behind × bill', by: (p) => p.months * p.owed },
};
// Highest first. People level with each other keep the order they came in.
export const inOrder = (people, how) => people.map((p, i) => [ORDERS[how].by(p), i, p]).sort((a, b) => b[0] - a[0] || a[1] - b[1]).map((x) => x[2]);

// Running totals: after n calls, how many of the people reached didn't pay, and how much did those people owe?
export function reached(people, how) {
  let who = 0, money = 0;
  return inOrder(people, how).map((p) => { if (p.missed) { who++; money += p.owed; } return [who, money]; });
}
export const read = (csv) => csv.trim().split(/\r?\n/).slice(1).map((l) => l.split(',').map(Number)).map(([months, owed, missed]) => ({ months, owed, missed: missed === 1 }));
