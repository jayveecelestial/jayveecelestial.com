import { test, expect, type Page } from '@playwright/test';

// Screenshot tests: an unintended visual change fails CI. Baselines are Linux renders made
// in CI (fonts render differently elsewhere), so these run only on Linux, in the Chromium
// projects: desktop (chromium) and phone (mobile).
// After an intended change, refresh them: see "Screenshot tests" in the README.
test.skip(({ browserName }) => browserName !== 'chromium' || process.platform !== 'linux', 'Linux Chromium baselines only');

async function settle(page: Page) {
  await page.route('**/_vercel/insights/**', (r) => r.fulfill({ contentType: 'text/javascript', body: '' }));
}

async function ready(page: Page) {
  await page.evaluate(() => document.fonts.ready);
  await page.waitForFunction(() => [...document.images].every((i) => i.complete));
}

// The footer year changes every January; it isn't part of the design.
const masks = (page: Page) => [page.locator('#year')];

test('plain view', async ({ page }) => {
  await settle(page);
  await page.goto('/?view=plain');
  await ready(page);
  await expect(page).toHaveScreenshot('plain.png', { fullPage: true, mask: masks(page) });
});

test('title card', async ({ page }) => {
  await settle(page);
  await page.goto('/');
  const card = page.locator('#title');
  await expect(card).toBeVisible();
  await ready(page);
  await expect(card).toHaveScreenshot('title-card.png');
});

test('404 page', async ({ page }) => {
  await settle(page);
  await page.goto('/no-such-page');
  await ready(page);
  await expect(page).toHaveScreenshot('404.png', { fullPage: true, mask: masks(page) });
});
