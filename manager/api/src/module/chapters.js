import { MANGA_CHAPTERS, domain } from "../config.js";
import { openPage } from "../module/browser.js";

/**
 * @param {string} regx
 * @param {function} handler
**/
export const getChapters = async (link) => {
  const { origin, chapters } = domain.get(link);
  const isString = typeof chapters === "string";

  const evaluate = (sel) => {
    const res = Array.from(document.querySelectorAll(sel), (a) => a.getAttribute("href"));
    console.log(sel, res);
    return res;
  }

  const selector = isString ? chapters : chapters.selector;
  const browserOptions = {
    activateScroll: true,
    gotoOptions: {
      waitUntil: "domcontentloaded",
    },
    waitForAppear: chapters?.waitForAppear ?? false,
  };

  let data = await openPage(link, [evaluate, selector], browserOptions);
  data = data.map((v) => v.trim());

  if (!isString) {
    if (chapters.attachDomain) {
      data = data.map((v) => [origin, v].join(""));
    }
  }

  return data;
}

