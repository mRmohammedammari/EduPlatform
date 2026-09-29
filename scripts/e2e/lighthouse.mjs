import fs from 'node:fs/promises';
import lighthouse from 'lighthouse';
import { launch } from 'chrome-launcher';
import { chromium } from '@playwright/test';

const baseUrl = process.env.EDUPLATFORM_BASE_URL ?? 'http://localhost:5297';
const urls = [`${baseUrl}/`, `${baseUrl}/explore`];
const outputDirectory = process.env.LIGHTHOUSE_OUTPUT ?? 'TestResults/lighthouse';

await fs.mkdir(outputDirectory, { recursive: true });
const chrome = await launch({
    chromePath: chromium.executablePath(),
    chromeFlags: ['--headless', '--no-sandbox', '--disable-dev-shm-usage']
});

try {
    for (const url of urls) {
        const result = await lighthouse(url, {
            port: chrome.port,
            output: 'json',
            onlyCategories: ['performance', 'accessibility', 'best-practices', 'seo']
        });
        const scores = Object.fromEntries(Object.entries(result.lhr.categories)
            .map(([name, category]) => [name, Math.round((category.score ?? 0) * 100)]));
        const fileName = url.endsWith('/explore') ? 'explore.json' : 'home.json';
        await fs.writeFile(`${outputDirectory}/${fileName}`, JSON.stringify({ url, scores }, null, 2));
        console.log(`${url}: ${JSON.stringify(scores)}`);

        if ((scores.accessibility ?? 0) < 80 || (scores.performance ?? 0) < 40) {
            throw new Error(`Lighthouse scores below threshold for ${url}.`);
        }
    }
} finally {
    try {
        await chrome.kill();
    } catch (error) {
        if (error.code !== 'EPERM') {
            throw error;
        }
        console.warn('Chrome temporary directory cleanup was locked by Windows; audit results are still valid.');
    }
}
