# Manager

Server-side component responsible for managing manga sources: adding new manga
via links and metadata, automatically checking for available chapters, and
downloading them in bulk into the `../input` library folders consumed by
[to-pdf](../to-pdf/README.md) and the [api](../api/README.md).

## Features

- Downloading chapters and images from different websites, configured per-domain via CSS selectors
- Per-site handling of pagination, scroll-loading and custom image extraction
- Adding new manga via link and metadata, with cover upload
- Automatic checking for available chapters and bulk downloading into the library folders

## Structure

| Package        | What it is                                                            |
| -------------- | --------------------------------------------------------------------- |
| `api/`         | Crawler & manager server — Express + Puppeteer (headless Chrome)      |
| `front/`       | Admin UI — Vue 3 + Vite                                               |
| `package.json` | Workspace-style wrapper; `npm install` here pulls in both sub-packages |

### manager/api (`mread-manager-api`)

Runs on port **3080**.

| Method | Path                          | Description                          |
| ------ | ----------------------------- | ------------------------------------ |
| GET    | `/list`                       | Registered manga                     |
| GET    | `/manga/:dir`                 | Manga info / metadata                |
| GET    | `/manga/:dir/image`           | Cover image                          |
| POST   | `/manga`                      | Add new manga (multipart, cover upload) |
| DELETE | `/manga/:dir`                 | Remove manga                         |
| POST   | `/manga/:dir/chapters`        | Fetch/check available chapters       |
| GET    | `/manga/:dir/download/chapter`| Download chapter images              |

It can also be used as a plain CLI downloader:

```bash
cd api && node . [directory-name] [link to manga]
```

**Configuration:** copy `api/src/config.example.js` to `api/src/config.js` and
describe each source site with CSS selectors — chapter links, image selectors,
and optional extras like `pagination`, `scrollToBottom`, `formatChapter` or a
custom `getImagesFn`. Downloaded libraries go to `../../input` (`MANGA_DIR`).
Environment variables are loaded with `dotenv`.

### manager/front (`mread-manager-front`)

Vue 3 + Vite dev server bound to `0.0.0.0`, used to add manga, trigger chapter
checks and downloads through the manager API.

## Install

Optional — only needed if you work on the manager. From the repository root:

```bash
./init.sh --manager          # installs manager (and therefore api/ + front/ sub-packages)
# or
npm install --prefix ./manager
```

## Run

From the manager folder:

```bash
npm run api      # manager backend  → http://localhost:3080
npm run front    # admin UI dev server
```

Or from the repository root: `npm run manager:api`, `npm run manager:front`
(and `./start.sh --manager-api --manager-front`).
