#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import readline from 'node:readline';
import { listLibraries, listPages, findCover } from './scanner.js';
import { buildPdf } from './pdf.js';

const INPUT_FOLDER = path.resolve('../input');
const HELP = `chapters-to-pdf — merge chapter images into a single PDF

Usage: node src/index.js [library] [options]

  library           Folder name inside ${INPUT_FOLDER}. Omit it to pick one interactively.

Options:
  -i, --input <dir>   Source directory (default: ${INPUT_FOLDER})
  -o, --output <dir>  Target directory (default: ./output)
  --no-toc            Skip the clickable "Introduction" contents pages
  -h, --help          Show this help
`;

function parseArgs(argv) {
  const opts = { input: INPUT_FOLDER, output: 'output', library: null, help: false, toc: true };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--help' || arg === '-h') opts.help = true;
    else if (arg === '--no-toc') opts.toc = false;
    else if (arg === '--input' || arg === '-i') opts.input = argv[++i] ?? die('option --input requires a value');
    else if (arg === '--output' || arg === '-o') opts.output = argv[++i] ?? die('option --output requires a value');
    else if (!opts.library && !arg.startsWith('-')) opts.library = arg;
    else die(`unexpected argument: ${arg}`);
  }
  return opts;
}

function die(message) {
  console.error(`error: ${message}`);
  process.exit(1);
}

/**
 * Buffered line reader. Lines typed/piped while the previous answer is being
 * processed stay in a queue instead of being swallowed between prompts —
 * rl.question() alone loses them on fast or pasted input.
 */
function createLineReader(rl) {
  const lines = [];
  const waiters = [];
  let closed = false;
  rl.on('line', (line) => {
    if (waiters.length) waiters.shift()(line);
    else lines.push(line);
  });
  rl.on('close', () => {
    closed = true;
    while (waiters.length) waiters.shift()(null);
  });
  return {
    ask(prompt) {
      process.stdout.write(prompt);
      if (lines.length) return Promise.resolve(lines.shift());
      if (closed) return Promise.resolve(null);
      return new Promise((resolve) => waiters.push(resolve));
    },
  };
}

async function selectFromMenu(libraries, inputDir) {
  console.log(`Libraries in ${inputDir}:`);
  libraries.forEach((lib, i) => {
    const label = lib.title === lib.name ? lib.name : `${lib.name} — ${lib.title}`;
    console.log(`  ${String(i + 1).padStart(2)}) ${label}  (${lib.chapters.length} chapter${lib.chapters.length === 1 ? '' : 's'})`);
  });

  const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
  const reader = createLineReader(rl);
  rl.once('SIGINT', () => {
    console.log('\ncancelled');
    rl.close();
    process.exit(130);
  });
  try {
    for (;;) {
      const raw = await reader.ask('\nselect a folder to convert (number or name, q to quit): ');
      if (raw === null) {
        console.log('(stdin closed — no selection)');
        return null;
      }
      const answer = raw.trim();
      if (/^(q|quit|exit)$/i.test(answer)) return null;
      if (!answer) continue;
      const index = Number(answer);
      const chosen =
        Number.isInteger(index) && index >= 1 && index <= libraries.length
          ? libraries[index - 1]
          : libraries.find((l) => l.name.toLowerCase() === answer.toLowerCase());
      if (!chosen) {
        console.log(`no match — enter a number 1-${libraries.length}, a folder name, or q`);
        continue;
      }
      return chosen;
    }
  } finally {
    rl.close();
  }
}

const formatSize = (bytes) => `${(bytes / (1024 * 1024)).toFixed(1)} MB`;

const WRITE_CHUNK = 64 * 1024 * 1024; // 64 MiB
function writeFileChunked(file, data) {
  const fd = fs.openSync(file, 'w');
  try {
    for (let offset = 0; offset < data.length; offset += WRITE_CHUNK) {
      const view = data.subarray(offset, Math.min(offset + WRITE_CHUNK, data.length));
      let written = 0;
      while (written < view.length) written += fs.writeSync(fd, view, written, view.length - written, offset + written);
    }
  } finally {
    fs.closeSync(fd);
  }
}

function makeProgressRenderer(totalPages, totalChapters) {
  if (!process.stdout.isTTY) return undefined;
  let lastDraw = 0;
  return (index, total, page) => {
    const now = Date.now();
    if (index !== total && now - lastDraw < 50) return;
    lastDraw = now;
    const percent = total ? Math.round((index / total) * 100) : 100;
    const chapter = page ? page.chapter : '';
    process.stdout.write(`\r  rendering chapter ${chapter}  —  ${index}/${totalPages} pages (${percent}%)${' '.repeat(8)}`);
    if (index === total) process.stdout.write('\r'.padEnd(totalChapters + 80, ' ') + '\r');
  };
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  if (opts.help) {
    console.log(HELP);
    return;
  }

  const inputDir = path.resolve(opts.input);
  if (!fs.existsSync(inputDir) || !fs.statSync(inputDir).isDirectory()) die(`input folder not found: ${inputDir}`);

  const libraries = listLibraries(inputDir);
  if (libraries.length === 0) die(`no folders to select from in ${inputDir}`);

  let library;
  if (opts.library) {
    library =
      libraries.find((l) => l.name.toLowerCase() === opts.library.toLowerCase()) ??
      die(`"${opts.library}" is not a folder in ${inputDir} (available: ${libraries.map((l) => l.name).join(', ')})`);
  } else {
    library = await selectFromMenu(libraries, inputDir);
    if (!library) return;
  }

  if (library.chapters.length === 0) die(`"${library.name}" has no chapter subfolders`);

  const pages = [];
  const emptyChapters = [];
  for (const chapter of library.chapters) {
    const fileNames = listPages(library.dir, chapter);
    if (fileNames.length === 0) emptyChapters.push(chapter);
    for (const name of fileNames) pages.push({ file: path.join(library.dir, chapter, name), chapter, name });
  }
  if (pages.length === 0) die(`no page files found inside ${library.dir}/*/`);

  const cover = findCover(library.dir);

  const outputDir = path.resolve(opts.output);
  fs.mkdirSync(outputDir, { recursive: true });
  const outFile = path.join(outputDir, `${library.name.replace(/[/\\:*?"<>|]/g, '-')}.pdf`);

  console.log(`\n${library.title}: ${library.chapters.length} chapters, ${pages.length} image files${cover ? ' + cover' : ''}`);
  console.log(`→ ${outFile}`);

  const startedAt = Date.now();
  const { bytes, added, skipped, repaired, tocPages, hasCover } = await buildPdf(pages, {
    onProgress: makeProgressRenderer(pages.length, library.chapters.length),
    toc: opts.toc,
    bookTitle: library.title,
    cover,
  });
  writeFileChunked(outFile, bytes);

  const seconds = ((Date.now() - startedAt) / 1000).toFixed(1);
  const coverNote = hasCover ? ' + cover' : '';
  const tocNote = tocPages ? ` + ${tocPages} clickable contents page${tocPages === 1 ? '' : 's'}` : '';
  console.log(`done: ${added - (hasCover ? 1 : 0)} pages${coverNote}${tocNote} → ${path.basename(outFile)} (${formatSize(bytes.length)}, ${seconds}s)`);
  for (const chapter of emptyChapters) console.warn(`  warning: chapter "${chapter}" is empty, skipped`);
  for (const r of repaired) console.warn(`  warning: repaired ${path.relative(inputDir, r.file)}: ${r.error} — re-encoded via sharp`);
  for (const s of skipped) console.warn(`  warning: skipped ${path.relative(inputDir, s.file)}: ${s.reason}`);
}

main().catch((err) => die(err.stack ?? String(err)));
