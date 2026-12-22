// Print a book's paged HTML to PDF with Playwright's Chromium (called by tools/book_pdf.py).
const path = require("path");
const { chromium } = require("playwright");

(async () => {
  const [src, out] = process.argv.slice(2);
  const browser = await chromium.launch();
  const page = await browser.newPage();
  page.on("pageerror", (e) => console.error("[page error]", e.message));
  await page.goto("file://" + path.resolve(src), { waitUntil: "load", timeout: 120000 });
  await page.waitForFunction(() => window.__bookReady === true, null, { timeout: Number(process.env.BOOK_TIMEOUT_MS || 1800000), polling: 1000 });
  const errors = await page.evaluate(() => window.__bookErrors);
  const pages = await page.evaluate(() => document.querySelectorAll(".pagedjs_page").length);
  await page.pdf({ path: out, preferCSSPageSize: true, printBackground: true, outline: true, tagged: true });
  await browser.close();
  console.log(`pages=${pages}`);
  if (errors.length) {
    console.error(errors.join("\n"));
    process.exit(1);
  }
})().catch((e) => { console.error(e); process.exit(1); });
