import { readFileSync, readdirSync, renameSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const CLAUDE_ENTRY = '.vite/build/launcher.js';
const LOADER_ENTRY = 'loader/plugin-loader.cjs';

export function openArchive(bytes) {
  if (bytes.length < 16 || bytes.readUInt32LE(0) !== 4) throw new Error('not an asar archive');
  const headerSize = bytes.readUInt32LE(4);
  const jsonLength = bytes.readUInt32LE(12);
  const dataStart = 8 + headerSize;
  if (dataStart > bytes.length || 16 + jsonLength > dataStart) throw new Error('the asar header is damaged');
  return { header: JSON.parse(bytes.toString('utf8', 16, 16 + jsonLength)), dataStart };
}

export function readEntry({ header, dataStart }, bytes, path) {
  let entry = header;
  for (const part of path.split('/')) {
    if (!entry.files || !Object.hasOwn(entry.files, part)) return null;
    entry = entry.files[part];
  }
  if (typeof entry.offset !== 'string' || typeof entry.size !== 'number') return null;
  const start = dataStart + Number(entry.offset);
  if (!(start + entry.size <= bytes.length)) throw new Error('the asar header is damaged');
  return bytes.subarray(start, start + entry.size);
}

export function addLoader(bytes, loaderDir) {
  const archive = openArchive(bytes);
  const manifestText = readEntry(archive, bytes, 'package.json');
  if (!manifestText) throw new Error('the asar archive has no package.json');
  const manifest = JSON.parse(manifestText.toString('utf8'));
  if (manifest.main !== CLAUDE_ENTRY) {
    throw new Error(`the app starts from ${JSON.stringify(manifest.main)}, not from ${CLAUDE_ENTRY}, which is where the loader hands over to`);
  }
  manifest.main = LOADER_ENTRY;

  const appended = [];
  let offset = bytes.length - archive.dataStart;
  const add = (contents) => {
    const entry = { size: contents.length, offset: String(offset) };
    appended.push(contents);
    offset += contents.length;
    return entry;
  };
  const addDir = (dir) => {
    const files = {};
    for (const item of readdirSync(dir, { withFileTypes: true })) {
      const path = join(dir, item.name);
      if (item.isDirectory()) files[item.name] = addDir(path);
      else if (item.isFile()) files[item.name] = add(readFileSync(path));
      else throw new Error(`${path} is neither a file nor a directory`);
    }
    return { files };
  };

  archive.header.files['package.json'] = add(Buffer.from(JSON.stringify(manifest, null, 2)));
  const loader = addDir(loaderDir);
  if (!Object.hasOwn(loader.files, 'plugin-loader.cjs')) throw new Error(`${loaderDir} has no plugin-loader.cjs`);
  archive.header.files.loader = loader;

  const json = Buffer.from(JSON.stringify(archive.header));
  const padded = Math.ceil(json.length / 4) * 4;
  const head = Buffer.alloc(16 + padded);
  [4, 8 + padded, 4 + padded, json.length].forEach((value, index) => head.writeUInt32LE(value, index * 4));
  json.copy(head, 16);
  return Buffer.concat([head, bytes.subarray(archive.dataStart), ...appended]);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [archive, loaderDir] = process.argv.slice(2);
  if (!archive || !loaderDir) {
    console.error('usage: add-loader.mjs <app.asar> <loader directory>');
    process.exit(2);
  }
  writeFileSync(`${archive}.new`, addLoader(readFileSync(archive), loaderDir));
  renameSync(`${archive}.new`, archive);
}
