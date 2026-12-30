import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, writeFileSync, rmSync, symlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { addLoader, openArchive, readEntry } from '../add-loader.mjs';

const CLAUDE_ENTRY = '.vite/build/launcher.js';
const LOADER_ENTRY = 'loader/plugin-loader.cjs';

function archiveOf(main) {
  const data = [];
  let offset = 0;
  const add = (text) => {
    const contents = Buffer.from(text);
    const entry = { size: contents.length, offset: String(offset) };
    data.push(contents);
    offset += contents.length;
    return entry;
  };
  const header = Buffer.from(JSON.stringify({
    files: {
      '.vite': { files: { build: { files: { 'launcher.js': add('launch()') } } } },
      'package.json': add(JSON.stringify({ name: 'claude', version: '1.2.3', main })),
      'native.node': { size: 5, unpacked: true },
      'last.txt': add('größe'),
    },
  }));
  const padded = Math.ceil(header.length / 4) * 4;
  const head = Buffer.alloc(16 + padded);
  [4, 8 + padded, 4 + padded, header.length].forEach((value, index) => head.writeUInt32LE(value, index * 4));
  header.copy(head, 16);
  return Buffer.concat([head, ...data]);
}

function loaderDir(t) {
  const dir = mkdtempSync(join(tmpdir(), 'add-loader-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  mkdirSync(join(dir, 'plugin-host'));
  writeFileSync(join(dir, 'plugin-loader.cjs'), 'boot()');
  writeFileSync(join(dir, 'plugin-host', 'main.cjs'), 'host()');
  return dir;
}

const text = (archive, bytes, path) => readEntry(archive, bytes, path)?.toString();

test('adds the loader, starts from it and keeps every other file', (t) => {
  const source = archiveOf(CLAUDE_ENTRY);
  const result = addLoader(source, loaderDir(t));
  const archive = openArchive(result);
  const manifest = JSON.parse(text(archive, result, 'package.json'));

  assert.deepEqual([manifest.name, manifest.version, manifest.main], ['claude', '1.2.3', LOADER_ENTRY]);
  assert.equal(text(archive, result, LOADER_ENTRY), 'boot()');
  assert.equal(text(archive, result, 'loader/plugin-host/main.cjs'), 'host()');
  assert.equal(text(archive, result, CLAUDE_ENTRY), 'launch()');
  assert.equal(text(archive, result, 'last.txt'), 'größe');
  assert.deepEqual(archive.header.files['native.node'], { size: 5, unpacked: true });

  const before = source.subarray(openArchive(source).dataStart);
  const after = result.subarray(archive.dataStart, archive.dataStart + before.length);
  assert.ok(before.equals(after), 'the original contents moved or changed');
});

test('refuses an archive that does not start from the launcher of Claude', (t) => {
  const dir = loaderDir(t);
  assert.throws(() => addLoader(addLoader(archiveOf(CLAUDE_ENTRY), dir), dir), /starts from/);
  assert.throws(() => addLoader(archiveOf('index.js'), dir), /starts from/);
});

test('refuses what is not an archive', (t) => {
  const dir = loaderDir(t);
  assert.throws(() => addLoader(Buffer.from('not an archive at all'), dir), /asar/);
  const cut = Buffer.from([4, 0, 0, 0, 0xff, 0xff, 0xff, 0xff, 0, 0, 0, 0, 0, 0, 0, 0]);
  assert.throws(() => addLoader(cut, dir), /asar/);
});

test('refuses a loader directory it cannot put into the archive as it is', (t) => {
  const empty = mkdtempSync(join(tmpdir(), 'add-loader-empty-'));
  t.after(() => rmSync(empty, { recursive: true, force: true }));
  assert.throws(() => addLoader(archiveOf(CLAUDE_ENTRY), empty), /plugin-loader\.cjs/);

  const linked = loaderDir(t);
  symlinkSync('plugin-loader.cjs', join(linked, 'link.cjs'));
  assert.throws(() => addLoader(archiveOf(CLAUDE_ENTRY), linked), /neither a file nor a directory/);
});
