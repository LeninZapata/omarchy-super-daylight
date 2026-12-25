// Los idiomas tienen las mismas claves y toda clave que pide el código existe.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const dir = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const read = (l) => JSON.parse(fs.readFileSync(path.join(dir, 'i18n', l + '.json'), 'utf8'));
const en = read('en');

test('same keys and placeholders in every language', () => {
  for (const f of fs.readdirSync(path.join(dir, 'i18n'))) {
    const other = read(f.replace('.json', ''));
    assert.deepEqual(Object.keys(other), Object.keys(en), f);
    for (const k in en) assert.deepEqual(other[k].match(/%\d/g), en[k].match(/%\d/g), f + ' ' + k);
  }
});

test('every key used in QML exists', () => {
  const src = fs.readdirSync(dir).filter((f) => f.endsWith('.qml')).map((f) => fs.readFileSync(path.join(dir, f), 'utf8')).join('\n');
  const literal = [...src.matchAll(/"((?:plugin|value|bar|window|slot|editor|hint|key|pause|notify)\.[A-Za-z.]+[A-Za-z])"/g)].map((m) => m[1]);
  assert.ok(literal.length > 20);
  for (const k of literal) assert.ok(k in en, k);
});
