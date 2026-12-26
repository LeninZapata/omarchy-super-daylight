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

test('window edits: move, reject a taken time, keep unknown keys', () => {
  const base = S.defaults();
  base.slots.find((s) => s.time === '22:00').note = 'x';
  const moved = S.withEditedSlot(base, '22:00', { time: '22:30', enabled: true, brightness: 4, temperature: null }).settings;
  assert.equal(moved.slots.length, base.slots.length);
  assert.deepEqual(plain(moved.slots.find((s) => s.time === '22:30')), { time: '22:30', enabled: true, brightness: 4, temperature: null, note: 'x' });
  assert.equal(moved.slots.some((s) => s.time === '22:00'), false);
  const slot = { time: '23:00', enabled: true, brightness: 4, temperature: null };
  assert.equal(S.withEditedSlot(base, '22:00', slot).error, 'repeated');
  assert.equal(S.withEditedSlot(base, '', slot).error, 'repeated');
  assert.equal(S.withEditedSlot(base, '23:00', slot).error, '');
  const full = { ...base, slots: Array.from({ length: 24 }, (_, h) => ({ ...slot, time: S.shiftTime('00:00', h * 60) })) };
  assert.equal(S.withEditedSlot(full, '', { ...slot, time: '10:30' }).error, 'full');
  assert.equal(S.withEditedSlot(full, '10:00', { ...slot, time: '10:30' }).error, '');
});

test('factory list keeps everything else', () => {
  const p = S.withFactorySlots({ ...S.defaults(), enabled: false, slots: [], future: 1 });
  assert.deepEqual([p.enabled, p.future, p.slots.length], [false, 1, 10]);
});

test('times wrap around and new ones find a free place', () => {
  assert.equal(S.shiftTime('23:50', 20), '00:10');
  assert.equal(S.shiftTime('00:00', -5), '23:55');
  assert.equal(S.freeTime([], new Date(2026, 11, 25, 15, 10)), '15:30');
  assert.equal(S.freeTime([{ time: '15:30' }], new Date(2026, 11, 25, 15, 10)), '16:00');
  assert.equal(S.freeTime([], new Date(2026, 11, 25, 23, 40)), '00:00');
});

test('controls stay in range and the swatch is a color', () => {
  assert.deepEqual([S.clampBrightness(0), S.clampBrightness(140), S.clampTemperature(3049), S.clampTemperature(9999)], [1, 100, 3000, 6500]);
  assert.equal(S.tint(null), '#ffffff');
  assert.equal(S.tint(2500), '#ff9f46');
  assert.match(S.tint(4321), /^#[0-9a-f]{6}$/);
});

test('notices are off unless asked for', () => {
  assert.equal(S.parse(text({ slots: [] })).settings.notify, false);
  assert.equal(S.parse(text({ slots: [], notify: 1 })).settings, null);
  assert.equal(S.withNotify(S.defaults(), true).notify, true);
});

test('pause: filled in when missing, checked when present', () => {
  const slots = S.defaults().slots;
  assert.deepEqual(plain(S.parse(text({ slots })).settings.pause), plain(S.defaults().pause));
  assert.equal(S.parse(text({ slots, pause: { minutes: 45 } })).settings.pause.brightness, S.defaults().pause.brightness);
  for (const pause of [null, 5, { minutes: 0 }, { minutes: 481 }, { brightness: 0 }, { temperature: 10 }, { shortcut: 7 }])
    assert.equal(S.parse(text({ slots, pause })).settings, null, text(pause));
  const next = S.withPause(S.defaults(), { minutes: 60, temperature: 4000 });
  assert.deepEqual(plain(next.settings.pause), { ...plain(S.defaults().pause), minutes: 60, temperature: 4000, shortcut: 'SUPER + CTRL + ALT + P' });
  assert.equal(S.withPause(S.defaults(), { minutes: 900 }).settings, null);
  assert.deepEqual([S.stepMinutes(30, 5), S.stepMinutes(12, 5), S.stepMinutes(12, -5), S.stepMinutes(5, -5), S.stepMinutes(480, 5)], [35, 15, 10, 5, 480]);
});
