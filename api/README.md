# API

Backend service that exposes the downloaded manga library through a structured
HTTP API, enabling client applications ([Flutter](../flutter) app,
[template](../template) WebView) to fetch manga lists, chapters and images
efficiently.

## Features

- Exposes manga list, chapter list and page image endpoints for client apps
- Shares images directly from the downloaded manga folders, served as static files
- Serves the built template UI to open the library in any browser

## Stack

- Node.js (>= 22) + Express, ESM
- `nodemon` for auto-reload during development

## Endpoints

| Method | Path                        | Description                                    |
| ------ | --------------------------- | ---------------------------------------------- |
| GET    | `/list`                     | List of available manga                        |
| GET    | `/chapters/:name`           | Chapter list for a manga                       |
| GET    | `/images/:name/:chapter`    | Page image list for a chapter                  |
| GET    | `/manga/:name/cover.jpg`    | Manga cover image                              |

Static files are served from `public/` — the built [template](../template)
WebView is copied to `public/index.html` by the template build, and manga
folders live under `public/manga`.

## Configuration

- `src/config.js` — folder layout: `PUBLIC_DIR` (`public`), `MANGA_DIR`
  (`public/manga`), cover filename
- `src/helper/index.js` — `PORT` (default `8000`) and host used on boot

## Run

```bash
npm install
npm start          # nodemon src → http://0.0.0.0:8000
```

From the repository root you can also use `npm run api` (or `./start.sh`).
