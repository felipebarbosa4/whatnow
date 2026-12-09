"use strict";

// Optional layout and keyboard check in an installed Chromium browser.
const { pathToFileURL } = require("node:url");
const assert = require("node:assert/strict");
const path = require("node:path");

const [browserPath, playwrightPath] = process.argv.slice(2);
if (!browserPath || !playwrightPath) {
  throw new Error("Provide a Chromium executable and the playwright-core package directory.");
}
const { chromium } = require(path.resolve(playwrightPath));
const root = path.join(__dirname, "..");

async function check() {
  const browser = await chromium.launch({ executablePath: browserPath, headless: true });
  try {
    const page = await browser.newPage({ viewport: { width: 320, height: 660 }, colorScheme: "dark" });
    const errors = [];
    page.on("pageerror", (error) => errors.push(error.message));
    await page.goto(pathToFileURL(path.join(root, "docs", "preview", "index.html")).href);
    const cue = page.locator("#wn-cue");
    const details = page.locator("#wn-compact");
    const planner = page.locator("#wn-planner");
    assert.equal(await cue.innerText(), "Booty Bay\nCheck weekly quest");
    assert.equal(await details.isVisible(), false);
    assert.equal(await planner.isVisible(), false);
    await cue.hover();
    assert.equal(await details.isVisible(), false);
    await page.keyboard.press("Tab");
    await page.keyboard.press("Tab");
    assert.equal(await page.evaluate(() => document.activeElement.id), "wn-cue");
    await page.keyboard.press("Enter");
    assert.equal(await details.isVisible(), true);
    assert.equal(await page.locator("#wn-next").isVisible(), true);
    assert.equal(await page.evaluate(() => document.activeElement.id), "wn-collapse");
    await page.keyboard.press("Enter");
    assert.equal(await details.isVisible(), false);
    assert.equal(await page.evaluate(() => document.activeElement.id), "wn-cue");

    await page.locator("#wn-combat").check();
    assert.equal(await cue.innerText(), "Waiting");
    await page.locator("#wn-combat").uncheck();
    await cue.click();
    await page.locator("#wn-advance").click();
    await page.locator("#wn-collapse").click();
    assert.equal(await cue.innerText(), "Review professions");
    await page.reload();
    await page.addStyleTag({ content: "#whatnow-preview { font-size: 28px !important; }" });
    await page.locator("#wn-cue-destination").evaluate((node) => {
      node.textContent = "Summit of Eternity in the Eastern Mountains";
    });
    assert.equal(await cue.evaluate((node) => getComputedStyle(node).fontSize), "28px");
    assert.equal(await cue.evaluate((node) => node.scrollWidth <= node.clientWidth), true);
    assert.equal(await cue.evaluate((node) => node.scrollHeight <= node.clientHeight), true);
    assert.equal(await page.evaluate(() => document.body.scrollWidth <= window.innerWidth), true);
    await page.screenshot({ path: path.join(root, "build", "preview-compact.png") });
    assert.deepEqual(errors, []);
    console.log("PASS rendered preview at 320 px with keyboard, 200% text, long destination, and hidden details");
  } finally {
    await browser.close();
  }
}

check().catch((error) => { console.error(error); process.exitCode = 1; });
