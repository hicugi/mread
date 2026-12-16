# Manga to PDF

CLI tool that merges chapter images from a downloaded manga library into a single
`[manga name].pdf` file, so eBook readers can open it and read.

Libraries are folders inside `../input` (the same folder populated by the
[manager](../manager/README.md)): each chapter is a subfolder of images, with
optional `.meta`, `.cover.*` files alongside.

## Features

- Embeds all chapter images into one PDF
- Optional clickable “Introduction” / table of contents — multi-column contents
  pages with links that jump to each chapter's first page
- Cover detection — finds `.cover.jpg` (or other `.cover.*` / `cover.*` variants)
  and embeds it as the first page
- Image repair via Sharp when needed — WebP/GIF and other formats pdf-lib cannot
  embed are decoded and re-encoded on the fly; broken files are skipped and
  reported
- Chunked writing for large files — the finished PDF buffer is flushed to disk in
  64 MiB chunks, so multi-gigabyte books don't blow up the write

## Usage

```bash
node src/index.js [library] [options]
```

`library` is a folder name inside `../input`. Omit it to pick one interactively
from the list of available libraries.

| Option            | Description                                        |
| ----------------- | -------------------------------------------------- |
| `-i, --input <dir>` | Source directory (default: `../input`)           |
| `-o, --output <dir>` | Target directory (default: `./output`)          |
| `--no-toc`        | Skip the clickable “Introduction” contents pages   |
| `-h, --help`      | Show help                                          |

### Examples

```bash
npm start                 # interactive: pick a library, build with TOC
npm start -- berserk      # build ../input/berserk → output/berserk.pdf
npm start -- one-punchman --no-toc
```

## How it works

- `src/scanner.js` — lists libraries/chapters, resolves image files, finds covers
- `src/contents.js` — builds the clickable “Introduction” (table of contents) pages
  using low-level pdf-lib objects; pages are appended first (so link targets
  exist) then re-ordered to the front of the page tree
- `src/pdf.js` — embeds images, repairs unsupported formats via Sharp (loaded
  lazily and optionally), reports added/skipped/repaired page counts
- `src/index.js` — CLI, progress output, chunked file writing

## Output

The result lands in `./output/<library>.pdf`. The run summary reports page count,
skipped/repaired images, TOC pages and final file size.
