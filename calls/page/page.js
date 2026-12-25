
const PEOPLE = read(CSV);
const $ = (id) => document.getElementById(id), CALLS = 5, money = (x) => `$${Math.round(x).toLocaleString('en-CA')}`, plural = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`;
let seed = 11, hand = [], picked = new Set(), games = 0;
const rand = (n) => { seed = (seed * 48271) % 2147483647; return Math.floor((seed / 2147483647) * n); };
$('holes').innerHTML = Array.from({ length: 10 }, (_, i) => { const a = ((i * 29 - 40) * Math.PI) / 180; return `<circle cx="${215 + 50 * Math.cos(a)}" cy="${212 + 50 * Math.sin(a)}" r="10"/>`; }).join('');

function deal() {
  hand = []; picked = new Set();
  const seen = new Set();
  while (hand.length < 12) { const p = PEOPLE[rand(PEOPLE.length)]; if (p.owed >= 100 && !seen.has(p)) { seen.add(p); hand.push(p); } }
  $('cards').replaceChildren(...hand.map((p, i) => {
    const b = document.createElement('button'); b.className = 'card'; b.type = 'button'; b.setAttribute('aria-pressed', 'false');
    b.innerHTML = `<span class="tab"><span>Person ${String.fromCharCode(65 + i)}</span></span><span class="b">owes<strong>${money(p.owed)}</strong>${plural(p.months, 'month')} behind</span>`;
    b.onclick = () => { if (picked.has(i)) picked.delete(i); else if (picked.size < CALLS) picked.add(i); b.setAttribute('aria-pressed', picked.has(i)); count(); };
    return b;
  }));
  $('ask').textContent = 'Pick five'; $('go').textContent = 'Ring them'; $('go').onclick = ring; $('tally').replaceChildren(); count();
}
const count = () => { const n = CALLS - picked.size; $('go').disabled = n > 0; $('left').textContent = n ? `${plural(n, 'more call')} to choose` : "That's your five."; };

function result(list) { const m = list.filter((p) => p.missed); return [m.length, m.reduce((a, p) => a + p.owed, 0)]; }
function ring() {
  games++;
  $('phone').classList.remove('ring'); void $('phone').getBoundingClientRect(); $('phone').classList.add('ring'); $('dial').style.transform = `rotate(${games * 360}deg)`;
  [...$('cards').children].forEach((b, i) => { b.disabled = true; const s = document.createElement('span'); s.className = `stamp ${hand[i].missed ? 'no' : 'yes'}`; s.textContent = hand[i].missed ? 'Missed it' : 'Paid'; b.append(s); });
  const all = result(hand), box = (name, [who, sum], you) => { const d = document.createElement('div'), b = document.createElement('b'); if (you) d.className = 'you'; b.textContent = `${who} of ${all[0]}`; d.append(name, b, `${money(sum)} of ${money(all[1])}`); return d; };
  $('ask').textContent = `${all[0]} of the twelve missed the next payment`;
  $('tally').replaceChildren(box('You reached', result([...picked].map((i) => hand[i])), true), ...['app', 'months', 'both'].map((k) => box(ORDERS[k].name, result(inOrder(hand, k).slice(0, CALLS)))));
  $('go').textContent = 'Twelve more'; $('go').onclick = deal; $('left').textContent = '';
}

// Everyone
const runs = Object.fromEntries(Object.keys(ORDERS).map((k) => [k, reached(PEOPLE, k)])), end = runs.app.at(-1), COLOUR = { app: '#dc5320', months: '#5c6620', owed: '#8a4a14', both: '#a93512' };
$('race').innerHTML = '<div class="lane head"><span>Order the list by</span><span>People reached who didn’t pay</span><span>Their share of the money</span></div>' + Object.entries(ORDERS).map(([k, o]) => `<div class="lane" id="l-${k}" style="--c:${COLOUR[k]}"><span>${o.name}</span><div class="track"><i></i><b></b></div><div class="track"><i></i><b></b></div></div>`).join('');
function race() {
  const n = Math.min(Number($('n').value), PEOPLE.length);
  $('nSays').textContent = n.toLocaleString('en-CA');
  for (const k of Object.keys(ORDERS)) { const [who, sum] = runs[k][n - 1], [a, b] = $(`l-${k}`).querySelectorAll('.track'), w = (who / end[0]) * 100, m = (sum / end[1]) * 100; a.firstChild.style.width = `max(74px,${w}%)`; a.lastChild.textContent = who.toLocaleString('en-CA'); b.firstChild.style.width = `max(74px,${m}%)`; b.lastChild.textContent = `${Math.round(m)}%`; }
}
$('n').oninput = race;
race(); deal();
