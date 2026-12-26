// Schedule.js: horario vigente, qué falta por aplicar y las horas de hyprsunset.
import test from 'node:test';
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const S = load('Settings.js');
const C = load('Schedule.js');
const at = (h, m = 0, d = 25, s = 0) => new Date(2026, 11, d, h, m, s);
const settings = S.defaults();
const M = ['HDMI-A-1'];

test('current slot is the last enabled one that has passed', () => {
  const cur = (d) => C.current(settings.slots, d).start;
  assert.equal(cur(at(21, 7)), '2026-12-25T21:00');
  assert.equal(cur(at(21, 0)), '2026-12-25T21:00');
  assert.equal(cur(at(20, 59)), '2026-12-25T18:00');
  assert.equal(cur(at(15, 30)), '2026-12-25T09:00');   // 12:00 y 15:00 apagadas
  assert.equal(cur(at(4)), '2026-12-25T00:00');         // 03:00 apagada
});

test('before the first slot of the day, yesterday rules', () => {
  const only = [{ time: '21:00', enabled: true, brightness: 5, temperature: null }];
  assert.equal(C.current(only, at(8)).start, '2026-12-24T21:00');
  assert.equal(C.current(only, new Date(2027, 0, 1, 8)).start, '2026-12-31T21:00');
  assert.equal(C.next(only, at(22)).start, '2026-12-26T21:00');
  assert.equal(C.next(settings.slots, at(15)).start, '2026-12-25T18:00');
});

test('nothing to do when off or with no enabled slot', () => {
  assert.equal(C.target(S.withEnabled(settings, false), at(12)), null);
  assert.equal(C.target({ enabled: true, slots: [] }, at(12)), null);
  const p = C.pending({ source: 'x' }, null, 's', M);
  assert.deepEqual([p.temperature, p.brightness.length], [false, 0]);
});

test('applied once, then left alone until the next slot', () => {
  const goal = C.target(settings, at(21, 7));
  const first = C.pending(null, goal, 's1', M);
  assert.deepEqual([first.temperature, plain(first.brightness)], [true, M]);
  const done = { session: 's1', source: goal.source, temperature: goal.temperature, brightness: { 'HDMI-A-1': goal.brightness } };
  const same = C.pending(done, C.target(settings, at(21, 40)), 's1', M);
  assert.deepEqual([same.temperature, same.brightness.length], [false, 0]);
  const later = C.pending(done, C.target(settings, at(22)), 's1', M);
  assert.deepEqual([later.temperature, later.brightness.length], [true, 1]);
});

test('new session, equal values in a new slot, new monitor and edits are applied', () => {
  const goal = C.target(settings, at(0, 5, 26));
  const done = { session: 's1', source: goal.source, temperature: goal.temperature, brightness: { 'HDMI-A-1': goal.brightness } };
  assert.equal(C.pending(done, goal, 's2', M).temperature, true);
  assert.equal(C.pending({ ...done, source: 'slot:2026-12-25T23:00' }, goal, 's1', M).brightness.length, 1);
  assert.deepEqual(plain(C.pending(done, goal, 's1', ['HDMI-A-1', 'DP-1']).brightness), ['DP-1']);
  assert.deepEqual(plain(C.pending(done, { ...goal, brightness: goal.brightness + 1 }, 's1', M).brightness), M);
});

test('"no tint" already applied is not the same as pending', () => {
  const goal = C.target(settings, at(10));
  const base = { session: 's', source: goal.source, brightness: { 'HDMI-A-1': 30 } };
  assert.equal(C.pending(base, goal, 's', M).temperature, true);
  assert.equal(C.pending({ ...base, temperature: null }, goal, 's', M).temperature, false);
});

test('state file: anything odd starts over', () => {
  assert.equal(C.parseState(''), null);
  assert.equal(C.parseState('{"session":"a"}'), null);
  assert.equal(C.parseState('{"session":"a","source":"b","brightness":{}}').source, 'b');
});

test('hyprsunset profile times', () => {
  const conf = 'profile {\n    time = 07:00\n    identity = true\n}\n# time = 20:00\nprofile {\n  time=9:5 # x\n}';
  assert.deepEqual(plain(C.profileTimes(conf)), ['07:00', '09:05']);
  const times = ['07:00'];
  assert.equal(C.crossed(times, at(6, 59, 25, 58), at(7, 0, 25, 3)), true);
  assert.equal(C.crossed(times, at(7, 0, 25, 0), at(7, 0, 25, 5)), false);
  assert.equal(C.crossed(times, at(6, 0), at(6, 59)), false);
  assert.equal(C.crossed(times, at(23, 0, 24), at(9, 0, 25)), true);
  assert.equal(C.crossed(times, at(6, 0, 22), at(5, 0, 25)), true);
});

test('a pause rules until it ends, then the slot in force at that moment', () => {
  const until = at(21, 10).getTime();
  const during = C.target(settings, at(21, 5), until);
  assert.match(during.source, /^pause:/);
  assert.equal(during.brightness, settings.pause.brightness);
  assert.equal(C.target(settings, at(21, 5, 25, 30), until).source, during.source);
  assert.equal(C.target(settings, at(21, 10), until).source, 'slot:2026-12-25T21:00');   // empezó a las 20:40
  assert.equal(C.target(S.withEnabled(settings, false), at(21, 5), until), null);
  assert.equal(C.target(settings, at(2), until).source, 'slot:2026-12-25T00:00');        // el reloj saltó atrás
  assert.equal(C.minutesLeft(until, at(21, 9, 25, 30).getTime()), 1);
});

test('a pause survives in state.json only within the same session', () => {
  const until = at(21, 10).getTime(), now = at(21).getTime();
  const applied = { session: 'a', source: 'slot:x', brightness: {} };
  const raw = C.serializeState(applied, 'a', until);
  assert.equal(C.parsePause(raw, 'a', now), until);
  assert.equal(C.parsePause(raw, 'b', now), null);
  assert.equal(C.parsePause(raw, 'a', until + 1), null);
  assert.equal(C.parsePause(C.serializeState(applied, 'a', null), 'a', now), null);
  assert.equal(C.parsePause(C.serializeState(null, 'a', until), 'a', now), until);
  assert.deepEqual(plain(C.parseState(raw)), applied);
});

test('notices: one per change, none when nothing was in force before', () => {
  assert.equal(C.notice(null, 'slot:a'), '');
  assert.equal(C.notice('slot:a', 'slot:a'), '');
  assert.equal(C.notice('slot:a', 'slot:b'), 'slot');
  assert.equal(C.notice('slot:a', 'pause:x'), 'pause');
  assert.equal(C.notice('pause:x', 'slot:a'), 'pauseOver');
});

test('turning off goes back to a normal screen', () => {
  assert.deepEqual(plain(C.offTarget(settings)), { source: 'off', brightness: settings.pause.brightness, temperature: null });
});
