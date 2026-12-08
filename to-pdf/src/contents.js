import { PageSizes, PDFArray, PDFDict, PDFName, PDFNull, PDFNumber, StandardFonts, rgb } from 'pdf-lib';

const [PAGE_W, PAGE_H] = PageSizes.A4;
const MARGIN = { top: 58, bottom: 52, left: 56, right: 56 };
const TITLE_SIZE = 22;
const TEXT_SIZE = 20;
const LINE_HEIGHT = 30;
const TITLE_BLOCK = 96; // vertical space consumed by the heading + subtitle on page 1
const COLUMNS = 6;
const COL_GAP = 14;
const COL_W = (PAGE_W - MARGIN.left - MARGIN.right - (COLUMNS - 1) * COL_GAP) / COLUMNS;

const num = (n) => PDFNumber.of(Math.round(n * 1000) / 1000);
const arrOf = (ctx, items) => {
  const a = PDFArray.withContext(ctx);
  for (const item of items) a.push(item);
  return a;
};
const LINK = rgb(0.1, 0.28, 0.62);
const FAINT = rgb(0.55, 0.55, 0.55);
const INK = rgb(0.08, 0.08, 0.1);

/** Rows per column on the heading page / on plain continuation pages. */
function rowBudget() {
  const first = Math.floor((PAGE_H - MARGIN.top - TITLE_BLOCK - MARGIN.bottom) / LINE_HEIGHT);
  const other = Math.floor((PAGE_H - MARGIN.top - MARGIN.bottom) / LINE_HEIGHT);
  return { first, other };
}

/**
 * Prepend an "Introduction" section: every chapter listed in multiple columns
 * (filled top-to-bottom, then left-to-right); each item carries a full-cell
 * /Link annotation that jumps to the chapter's first page.
 *
 * The contents pages must be appended first (targets must exist to reference),
 * then re-ordered to the front of the page tree. Capacity per page is fixed
 * (rows x columns), so the page count K is computable before drawing.
 *
 * @param doc   PDFDocument with all image pages already appended, in order
 * @param chapters [{ title, startIndex, page }] one per chapter that has pages;
 *               startIndex is the 0-based index of its first page among image pages
 * @param bookTitle subtitle line under the heading (e.g. the .meta name)
 * @param insertAt page-tree index the contents block lands at after reordering
 *               (1 to keep a cover page ahead of the contents; default 0)
 * @returns number of contents pages inserted
 */
export async function prependContents(doc, chapters, bookTitle, insertAt = 0) {
  if (!chapters.length) return 0;
  const font = await doc.embedFont(StandardFonts.Helvetica);
  const bold = await doc.embedFont(StandardFonts.HelveticaBold);
  const { first, other } = rowBudget();

  const remaining = Math.max(0, chapters.length - first * COLUMNS);
  const K = 1 + Math.ceil(remaining / (other * COLUMNS));
  if (K < 1) return 0;

  const tocPages = [];
  for (let i = 0; i < K; i += 1) tocPages.push(doc.addPage([PAGE_W, PAGE_H]));

  let cursor = 0;
  tocPages.forEach((page, i) => {
    let top;
    if (i === 0) {
      const tw = bold.widthOfTextAtSize(bookTitle, TITLE_SIZE);
      page.drawText(bookTitle, { x: (PAGE_W - tw) / 2, y: PAGE_H - MARGIN.top - TITLE_SIZE, size: TITLE_SIZE, font: bold, color: INK });

      const sub = `${chapters.length} chapters`;
      const sw = font.widthOfTextAtSize(sub, 11);
      page.drawText(sub, { x: (PAGE_W - sw) / 2, y: PAGE_H - MARGIN.top - TITLE_SIZE - 20, size: 11, font, color: FAINT });
      top = PAGE_H - MARGIN.top - TITLE_BLOCK;
    } else {
      top = PAGE_H - MARGIN.top;
    }

    const rows = i === 0 ? first : other;
    for (let c = 0; c < COLUMNS && cursor < chapters.length; c += 1) {
      const x = MARGIN.left + c * (COL_W + COL_GAP);
      for (let r = 0; r < rows && cursor < chapters.length; r += 1, cursor += 1) {
        const chapter = chapters[cursor];
        const y = top - r * LINE_HEIGHT;
        page.drawText(chapter.title, { x, y, size: TEXT_SIZE, font, color: LINK });
        addGoToLink(doc, page, chapter.page, [x - 3, y - 3.5, x + COL_W + 3, y + TEXT_SIZE + 2.5]);
      }
    }
  });

  moveToFront(doc, K, insertAt);
  return K;
}

/** Register a borderless, non-highlighting link annotation jumping to targetPage. */
function addGoToLink(doc, sourcePage, targetPage, [x0, y0, x1, y1]) {
  const ctx = doc.context;
  const dest = arrOf(ctx, [targetPage.ref, PDFName.of('XYZ'), PDFNull, PDFNull, PDFNull]);

  const action = PDFDict.withContext(ctx);
  action.set(PDFName.of('S'), PDFName.of('GoTo'));
  action.set(PDFName.of('D'), dest);

  const annot = PDFDict.withContext(ctx);
  annot.set(PDFName.of('Type'), PDFName.of('Annot'));
  annot.set(PDFName.of('Subtype'), PDFName.of('Link'));
  annot.set(PDFName.of('Rect'), arrOf(ctx, [num(x0), num(y0), num(x1), num(y1)]));
  annot.set(PDFName.of('Border'), arrOf(ctx, [num(0), num(0), num(0)]));
  annot.set(PDFName.of('H'), PDFName.of('N'));
  annot.set(PDFName.of('Dest'), dest);
  annot.set(PDFName.of('A'), action);

  const annots = annotsArray(doc, sourcePage);
  annots.push(ctx.register(annot));
}

function annotsArray(doc, page) {
  const leaf = doc.context.lookup(page.ref, PDFDict);
  let annots = leaf.get(PDFName.of('Annots'));
  if (!annots) {
    annots = PDFArray.withContext(doc.context);
    leaf.set(PDFName.of('Annots'), annots);
  }
  return annots;
}

/** Reorder the page tree so the K pages created last become the K pages
 *  starting at position `at` (0 by default; 1 to keep a cover ahead). */
function moveToFront(doc, K, at = 0) {
  const pagesDict = doc.catalog.lookup(PDFName.of('Pages'), PDFDict);
  const kids = pagesDict.lookup(PDFName.of('Kids'), PDFArray);
  const split = kids.size() - K;
  const moved = [];
  for (let i = 0; i < K; i += 1) moved.push(kids.get(split + i));
  for (let i = 0; i < K; i += 1) kids.remove(split);
  for (let i = 0; i < K; i += 1) kids.insert(at + i, moved[i]);
}
