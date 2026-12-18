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
    const cueSizes = () => cue.locator("span").evaluateAll((rows) =>
      rows.map((row) => getComputedStyle(row).fontSize));
    assert.deepEqual(await cueSizes(), ["13px", "17px"]);
    await page.addStyleTag({ content: "#whatnow-preview { font-size: 28px !important; }" });
    await page.locator("#wn-cue-destination").evaluate((node) => {
      node.textContent = "Summit of Eternity in the Eastern Mountains";
    });
    assert.deepEqual(await cueSizes(), ["26px", "34px"]);
    const target = await cue.locator("#wn-cue-destination").boundingBox();
    const action = await cue.locator("#wn-cue-label").boundingBox();
    assert.ok(target.height > 32 && target.y + target.height <= action.y);
    assert.equal(await cue.evaluate((node) => node.scrollWidth <= node.clientWidth), true);
    assert.equal(await cue.evaluate((node) => node.scrollHeight <= node.clientHeight), true);
    assert.equal(await page.evaluate(() => document.body.scrollWidth <= window.innerWidth), true);
    await page.screenshot({ path: path.join(root, "build", "preview-compact.png") });
    const waypoint = page.locator("#wn-waypoint");
    for (const width of [320, 960]) {
      await page.setViewportSize({ width, height: 660 });
      await page.reload();
      assert.equal(await waypoint.isVisible(), false);
      await cue.click();
      await page.locator("#wn-demo-arrow").click();
      assert.equal(await waypoint.isVisible(), true);
      assert.equal(await waypoint.locator("img").evaluate((image) => image.decode().then(() => image.naturalWidth)), 128);
      const reading = waypoint.locator(".r-waypoint-distance");
      assert.equal(await reading.innerText(), "200 yd");
      const readingBox = await reading.boundingBox();
      assert.equal(await details.isVisible(), false);
      assert.equal(await cue.innerText(), "Booty Bay\nGo to destination");
      const arrowBox = await waypoint.boundingBox();
      const cardBox = await cue.boundingBox();
      assert.ok(readingBox.y >= arrowBox.y + 64);
      assert.ok(arrowBox.y + arrowBox.height < cardBox.y);
      assert.equal(await cue.locator("#wn-waypoint").count(), 0);
      if (width === 960) {
        await page.screenshot({ path: path.join(root, "build", "preview-floating-waypoint.png") });
      }
      await page.locator("#wn-combat").check();
      assert.equal(await waypoint.isVisible(), false);
      await page.locator("#wn-combat").uncheck();
      assert.equal(await waypoint.isVisible(), true);
    }
    assert.deepEqual(errors, []);
    console.log("PASS rendered preview with keyboard, 200% text, hidden details, and waypoint distance at 320 and 960 px");
  } finally {
    await browser.close();
  }
}

check().catch((error) => { console.error(error); process.exitCode = 1; });
