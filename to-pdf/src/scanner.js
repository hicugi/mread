import fs from 'node:fs';
import path from 'node:path';

const isDigit = (c) => c >= '0' && c <= '9';

/**
 * Compare strings so that embedded numbers sort by value ("2" before "10",
 * "1-2" before "1-10"). Used for chapter folders and page files, which are
 * often named like 0, 1, 2, ... 18 with no extension.
 */
export function naturalCompare(a, b) {
  let i = 0;
  let j = 0;
  while (i < a.length && j < b.length) {
    const ca = a[i];
    const cb = b[j];
    if (isDigit(ca) && isDigit(cb)) {
      let ia = i;
      let ib = j;
      while (ia < a.length && isDigit(a[ia])) ia += 1;
      while (ib < b.length && isDigit(b[ib])) ib += 1;
      const na = a.slice(i, ia).replace(/^0+/, '') || '0';
      const nb = b.slice(j, ib).replace(/^0+/, '') || '0';
      if (na.length !== nb.length) return na.length - nb.length;
      if (na !== nb) return na < nb ? -1 : 1;
      i = ia;
      j = ib;
    } else {
      if (ca !== cb) return ca < cb ? -1 : 1;
      i += 1;
      j += 1;
    }
  }
  return a.length - i - (b.length - j);
}

/** Title stored in the optional ./.meta file (e.g. "name: Onepunchman"). */
function readMetaTitle(dir) {
  try {
    const meta = fs.readFileSync(path.join(dir, '.meta'), 'utf8');
    const match = meta.match(/^\s*name\s*:\s*(.+)$/im);
    return match ? match[1].trim() : null;
  } catch {
    return null;
  }
}

/** Immediate, non-hidden subdirectories of a directory, naturally sorted. */
function subdirectories(dir) {
  return fs
    .readdirSync(dir, { withFileTypes: true })
    .filter((e) => e.isDirectory() && !e.name.startsWith('.'))
    .map((e) => e.name)
    .sort(naturalCompare);
}

/** One entry per selectable library folder inside the input directory. */
export function listLibraries(inputDir) {
  return subdirectories(inputDir).map((name) => {
    const dir = path.join(inputDir, name);
    const chapters = subdirectories(dir);
    return {
      name,
      dir,
      title: readMetaTitle(dir) ?? name,
      chapters,
    };
  });
}

/**
 * Cover image stored at the library folder root. The download step saves it as
 * a hidden dotfile (e.g. .cover.jpg) alongside .meta and .chapters. Prefers
 * .cover.jpg, then any other .cover.<ext>, then a non-hidden cover.<ext>.
 * Returns its path, or null when the library has no cover.
 */
export function findCover(libDir) {
  let files;
  try {
    files = fs
      .readdirSync(libDir, { withFileTypes: true })
      .filter((e) => e.isFile())
      .map((e) => e.name);
  } catch {
    return null;
  }
  const pick = (re) => files.find((n) => re.test(n));
  const name =
    pick(/^\.cover\.jpe?g$/i) ??
    pick(/^\.cover\./i) ??
    pick(/^cover\.jpe?g$/i) ??
    pick(/^cover\.(png|webp|gif)$/i);
  return name ? path.join(libDir, name) : null;
}

/** Image-candidate file names inside a chapter folder, ascending. Dotfiles
 *  such as .done are skipped, as are nested directories. */
export function listPages(libDir, chapter) {
  const dir = path.join(libDir, chapter);
  return fs
    .readdirSync(dir, { withFileTypes: true })
    .filter((e) => e.isFile() && !e.name.startsWith('.'))
    .map((e) => e.name)
    .sort(naturalCompare);
}
