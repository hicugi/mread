import fs from 'node:fs';
import { PDFDocument } from 'pdf-lib';
import { prependContents } from './contents.js';

/** Identify an image by its magic bytes — page files usually have no
 *  extension in this dataset. Returns 'jpeg' | 'png' | 'webp' | 'gif' | null. */
export function detectImage(buf) {
  if (buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'jpeg';
  if (
    buf.length >= 8 &&
    buf[0] === 0x89 &&
    buf[1] === 0x50 &&
    buf[2] === 0x4e &&
    buf[3] === 0x47 &&
    buf[4] === 0x0d &&
    buf[5] === 0x0a &&
    buf[6] === 0x1a &&
    buf[7] === 0x0a
  ) {
    return 'png';
  }
  if (buf.length >= 12 && buf.toString('ascii', 0, 4) === 'RIFF' && buf.toString('ascii', 8, 12) === 'WEBP') return 'webp';
  if (buf.length >= 3 && buf.toString('ascii', 0, 3) === 'GIF') return 'gif';
  return null;
}

const canEmbed = (kind) => kind === 'jpeg' || kind === 'png';

/** Formats pdf-lib cannot embed natively; decoded via sharp when available. */
const needsDecode = new Set(['webp', 'gif']);

/** Lazily loaded decoder for WebP/GIF; null if sharp is not installed. */
let sharpPromise;
async function getSharp() {
  if (sharpPromise === undefined) sharpPromise = import('sharp').then((m) => m.default).catch(() => null);
  return sharpPromise;
}

/** Re-encode a WebP/GIF buffer into an embeddable JPEG (or PNG when it has
 *  transparency). Animated inputs use their first frame. */
async function transcode(buffer) {
  const sharp = await getSharp();
  if (!sharp) return { error: 'requires the sharp package (npm i sharp)' };
  const img = sharp(buffer, { animated: false });
  const meta = await img.metadata();
  const withAlpha = meta.hasAlpha === true || meta.channels === 4;
  const out = withAlpha ? await img.png().toBuffer() : await img.jpeg({ quality: 90 }).toBuffer();
  return { buffer: out, kind: withAlpha ? 'png' : 'jpeg' };
}

/**
 * Merge pages into a single PDF. Each page gets the pixel size of its image
 * and the image fills the page edge to edge.
 *
 * @param {{file: string, chapter: string, name: string}[]} pages ascending order
 * @param {{onProgress?: Function, toc?: boolean, bookTitle?: string, cover?: string}} [options]
 *   toc: prepend a clickable "Introduction" chapter listing (default true)
 *   cover: image file to embed as the first page, before the chapters
 * @returns {Promise<{bytes: Uint8Array, added: number, skipped: {file: string, reason: string}[], repaired: {file: string, error: string}[], tocPages: number, hasCover: boolean}>}
 */
export async function buildPdf(pages, { onProgress, toc = true, bookTitle, cover } = {}) {
  const doc = await PDFDocument.create();
  const skipped = [];
  const repaired = [];
  const chapters = [];
  let lastChapter = null;
  let added = 0;

  // Cover first, but not registered as a chapter — the contents pages still
  // list only the real chapters. If it fails to embed, it is simply skipped.
  const hasCover = Boolean(cover) && Boolean(await addImagePage(doc, cover, skipped, repaired));
  if (hasCover) added += 1;

  for (let i = 0; i < pages.length; i += 1) {
    const page = pages[i];
    onProgress?.(i, pages.length, page);

    const pdfPage = await addImagePage(doc, page.file, skipped, repaired);
    if (!pdfPage) continue;
    if (page.chapter !== lastChapter) {
      chapters.push({ title: page.chapter, startIndex: added, page: pdfPage });
      lastChapter = page.chapter;
    }
    added += 1;
  }

  onProgress?.(pages.length, pages.length, pages[pages.length - 1] ?? null);
  const tocPages = toc ? await prependContents(doc, chapters, bookTitle, hasCover ? 1 : 0) : 0;
  return { bytes: await doc.save({ useObjectStreams: true }), added, skipped, repaired, tocPages, hasCover };
}

/**
 * Read one image file, transcode it when pdf-lib cannot embed the format, and
 * add it as a full-bleed page sized to its pixels. Returns the created PDFPage,
 * or null if the file could not be embedded (reason recorded in skipped).
 */
async function addImagePage(doc, file, skipped, repaired) {
  const page = { file };
  try {
    let buffer = fs.readFileSync(file);
    let kind = detectImage(buffer);
    if (needsDecode.has(kind)) {
      const transcoded = await transcode(buffer);
      if (transcoded.error) {
        skipped.push({ file, reason: `${kind.toUpperCase()} ${transcoded.error}` });
        return null;
      }
      ({ buffer, kind } = transcoded);
    }
    if (!canEmbed(kind)) {
      skipped.push({ file, reason: kind ? `${kind.toUpperCase()} cannot be embedded` : 'not a recognized image' });
      return null;
    }
    const image = await embeddableImage(doc, buffer, kind, page, skipped, repaired);
    if (!image) return null;
    const pdfPage = doc.addPage([image.width, image.height]);
    pdfPage.drawImage(image, { x: 0, y: 0, width: image.width, height: image.height });
    return pdfPage;
  } catch (err) {
    skipped.push({ file, reason: err.message });
    return null;
  }
}

/** Embed the page image; on a pdf-lib parse failure, retry through sharp —
 *  it tolerates truncated/damaged JPEGs that pdf-lib rejects. */
async function embeddableImage(doc, buffer, kind, page, skipped, repaired) {
  try {
    return kind === 'jpeg' ? await doc.embedJpg(buffer) : await doc.embedPng(buffer);
  } catch (embedErr) {
    const fixed = await transcode(buffer);
    if (fixed.error) {
      skipped.push({ file: page.file, reason: String(embedErr.message) });
      return null;
    }
    const image = fixed.kind === 'jpeg' ? await doc.embedJpg(fixed.buffer) : await doc.embedPng(fixed.buffer);
    repaired.push({ file: page.file, error: String(embedErr.message) });
    return image;
  }
}
