import { firefox } from "playwright";  // Or 'chromium' or 'firefox'.

const wait = (timeout) => new Promise((ok) => setTimeout(ok, timeout));

export const openPage = async (url, evaluateProps, options = {}) => {
  const browser = await firefox.launch({ headless: process.env.HEADLESS != "false" });
  const context = await browser.newContext();
  const page = await context.newPage();

  options.page = page;

  await page.setViewportSize({
    width: 1240,
    height: 8000,
  });

  if (options.onResponse !== undefined) {
    page.on("response", options.onResponse);
  }

  const gotoOptions = {
    waitUntil: "domcontentloaded",
    timeout: 2 * 60 * 1000,
  };
  if (options.gotoOptions != undefined) {
    Object.assign(gotoOptions, options.gotoOptions);
  }
  await page.goto(url, gotoOptions);

  let result = await page.evaluate(...evaluateProps);

  for (let i=0; i < 30 && options.waitForAppear && !result.length; i++) {
    await wait(1000);
    result = await page.evaluate(...evaluateProps);
  }

  if (options.nextPageClick !== undefined) {
    result = new Set(result);

    while (true) {
      const nextPageInfo = await page.evaluate(options.nextPageCheck).catch(() => null);
      if (nextPageInfo === null) continue;

      const { current, total } = nextPageInfo;
      if (options.update !== undefined) {
        options.update("checking next page", { current, total });
      }

      if (current === total) break;

      await page.keyboard.press("ArrowRight");
      const items = await page.evaluate(...evaluateProps);

      for (const item of items) {
        result.add(item);
      }

      await wait(1000);
    }

    result = Array.from(result);
  }

  result = result.map((s) => s.trim()).map(encodeURI);

  const isShouldBeClosed = process.env.CLOSE != "false";

  if (options.close !== undefined) {
    if (isShouldBeClosed) {
      options.close().then(() => browser.close());
    }

    return result;
  }

  if (isShouldBeClosed) {
    await browser.close();
  }
  return result;
};
