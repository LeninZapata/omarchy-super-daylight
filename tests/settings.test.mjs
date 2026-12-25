// Settings.js: valores de fábrica, validación y cambios.
import test from 'node:test';
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const S = load('Settings.js');
const text = (o) => JSON.stringify(o);

test('factory list is valid, sorted and never brightens through the night', () => {
  const p = S.parse(text(S.defaults()));
  assert.equal(p.error, '');
  const on = plain(p.settings.slots).filter((s) => s.enabled);
  assert.deepEqual(on.map((s) => s.time), ['00:00', '06:00', '09:00', '18:00', '21:00', '22:00', '23:00']);
  const night = [...on.slice(3), on[0]].map((s) => s.brightness);
  assert.deepEqual(night, [...night].sort((a, b) => b - a));
});

test('a broken file yields no settings at all', () => {
  const slot = { time: '10:00', enabled: true, brightness: 50, temperature: 4000 };
  const bad = (change) => S.parse(text({ slots: [{ ...slot, ...change }] }));
  assert.equal(S.parse('{oops').settings, null);
  assert.equal(S.parse('[]').settings, null);
  assert.equal(S.parse(text({ enabled: 'yes' })).settings, null);
  for (const change of [{ time: '24:00' }, { time: '9:00' }, { enabled: 1 }, { brightness: 0 }, { brightness: 101 },
    { brightness: 5.5 }, { temperature: 999 }, { temperature: 6501 }, { temperature: undefined }]) {
    assert.equal(bad(change).settings, null, text(change));
    assert.notEqual(bad(change).error, '');
  }
  assert.match(S.parse(text({ slots: [slot, slot] })).error, /repeated/);
  assert.equal(S.parse(text({ slots: Array(25).fill(slot) })).settings, null);
  assert.equal(bad({ temperature: null }).error, '');
});

test('missing keys get defaults, unknown ones survive', () => {
  const p = S.parse(text({ slots: [], future: { a: 1 } }));
  assert.equal(p.settings.enabled, true);
  assert.deepEqual(plain(p.settings.future), { a: 1 });
  assert.equal(p.settings.slots.length, 0);
});

test('change, add and remove a slot without touching the rest', () => {
  const base = S.parse(text(S.defaults())).settings;
  const before = text(base);
  const changed = S.withSlot(base, S.slotFromText('21:00', 'off', '15', 'none')).settings;
  assert.deepEqual(plain(changed.slots.find((s) => s.time === '21:00')), { time: '21:00', enabled: false, brightness: 15, temperature: null });
  assert.equal(changed.slots.length, base.slots.length);
  const added = S.withSlot(base, S.slotFromText('22:30', 'on', '3', '2700')).settings;
  assert.deepEqual(plain(added.slots.map((s) => s.time)).slice(-3), ['22:00', '22:30', '23:00']);
  assert.equal(text(S.withoutSlot(added, '22:30').settings), before);
  assert.match(S.withoutSlot(base, '22:30').error, /no slot/);
  assert.equal(text(base), before);
});

test('console text is validated', () => {
  const base = S.defaults();
  for (const args of [['25:00', 'on', '10', '3000'], ['10:00', 'maybe', '10', '3000'], ['10:00', 'on', '10%', '3000'],
    ['10:00', 'on', '10', 'warm'], ['10:00', 'on', '', '3000'], ['10:00', 'on', '10', '9000']])
    assert.equal(S.withSlot(base, S.slotFromText(...args)).settings, null, args.join(' '));
});
