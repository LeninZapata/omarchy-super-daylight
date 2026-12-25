// Binds.js: la combinación de la pausa y quién la ocupa.
import test from 'node:test';
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const B = load('Binds.js');

test('chords are normalized', () => {
  assert.equal(B.chord('alt+super ctrl + p'), 'SUPER + CTRL + ALT + P');
  assert.equal(B.chord('win + F5'), 'SUPER + F5');
  for (const bad of ['', 'SUPER', 'SUPER + CTRL', 'A + B', 'SUPER + "x', null]) assert.equal(B.chord(bad), '', String(bad));
});

test('a shortcut needs a real modifier and a free key', () => {
  const taken = B.takenBy(JSON.stringify([
    { modmask: 68, key: 'P', description: 'Power' }, { modmask: 76, key: 'p', description: B.DESC }]));
  assert.deepEqual(plain(taken), { 'SUPER + CTRL + P': true });
  assert.equal(B.problem('SUPER + CTRL + ALT + P', taken), '');
  assert.equal(B.problem('CTRL + SUPER + P', taken), 'taken');
  assert.equal(B.problem('SHIFT + P', taken), 'noModifier');
  assert.equal(B.problem('P', taken), 'noModifier');
  assert.equal(B.problem('SUPER', taken), 'invalid');
  assert.equal(B.takenBy('oops'), null);
});

test('a key press becomes a chord', () => {
  const all = 0x10000000 | 0x04000000 | 0x08000000;
  assert.equal(B.chordFromEvent({ key: 0x50, modifiers: all }), 'SUPER + CTRL + ALT + P');
  assert.equal(B.chordFromEvent({ key: 0x01000038, modifiers: 0x10000000 }), 'SUPER + F9');
  assert.equal(B.chordFromEvent({ key: 0x01000022, modifiers: all }), '');   // solo Super todavía
});
