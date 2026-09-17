import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const patch = readFileSync(new URL('../patches/appload/0007-hide-arcade-owned-inkling-tile.patch', import.meta.url), 'utf8');
const added = patch.split('\n').filter(line => line.startsWith('+') && !line.startsWith('+++')).map(line => line.slice(1)).join('\n');
const functionSource = added.slice(added.indexOf('function shelfApplications'), added.indexOf('model:'));
const shelfApplications = runInNewContext(`(${functionSource.trim()})`);

test('Arcade owns the Inkling tile without changing the launch library', () => {
  const library = ['chat', 'inkling', 'paper-arcade', 'paperterm'].map(id => Object.freeze({ id }));
  Object.freeze(library);
  const shelf = shelfApplications(library);
  assert.deepEqual(Array.from(shelf, app => app.id), ['chat', 'paper-arcade', 'paperterm']);
  assert.equal(library[1].id, 'inkling');
  assert.equal(shelf[0], library[0]);
});

test('standalone Inkling remains visible without Arcade, including empty shelves', () => {
  for (const ids of [[], ['inkling'], ['chat', 'inkling'], ['paper-arcade', 'chat']]) {
    assert.deepEqual(Array.from(shelfApplications(ids.map(id => ({ id }))), app => app.id), ids);
  }
});

test('filter is attached only to the shelf model', () => {
  assert.equal((patch.match(/^-.*library\.applications$/gm) || []).length, 1);
  assert.match(patch, /^\+\s+model: shelfApplications\(library\.applications\)$/m);
});
