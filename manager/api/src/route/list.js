import path from 'path';
import fs from 'fs/promises';

import { MANGA_DIR, MANGA_META_FILENAME, MANGA_COOVER } from "../config.js";
import metaConverter from "../helper/metaConverter.js";
import { getMangaImage } from "../helper/manga.js";

export async function getMangaList(req, res) {
  const items = await fs.readdir(MANGA_DIR);
  const dirs = items.filter((name) => name[0] !== '.');

  const list = [];

  for (const dir of dirs) {
    const metaFile = path.join(MANGA_DIR, dir, MANGA_META_FILENAME);
    try {
      const metaResponse = await fs.readFile(metaFile);
      const body = String();
      const { name } = metaConverter.decode(body);

      list.push({
        name,
        alias: dir,
        image: getMangaImage(req, dir),
      });
    } catch {}
  }

  res.send({ items: list });
}

