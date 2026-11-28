import { chromium } from 'playwright';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const ICON_SIZES = [16, 20, 24, 30, 32, 36, 40, 48, 60, 64, 72, 80, 96, 128, 256];
const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.join(here, '..', '..');
const icons = path.join(root, 'assets', 'icon');

const luminance = hex => {
    const [red, green, blue] = [0, 2, 4].map(at => parseInt(hex.slice(at, at + 2), 16));
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
};

async function schemes() {
    const source = await readFile(path.join(root, '..', 'islands', 'src', 'schemes.rs'), 'utf8');
    const pattern = /name: "(\w+)".*?glows: \[([^\]]+)\]/g;
    return [...source.matchAll(pattern)].map(([, name, glows]) => {
        const colours = glows.split(',').map(glow => glow.trim().replace('0x', ''));
        colours.sort((a, b) => luminance(b) - luminance(a));
        return { name, colours: colours.join(',') };
    });
}

async function capture(page, set) {
    await mkdir(set.output, { recursive: true });
    const scene = pathToFileURL(path.join(here, 'scene.html'));
    for (const [key, value] of Object.entries(set.query)) {
        scene.searchParams.set(key, value);
    }
    await page.goto(scene.href);
    await page.waitForFunction(() => window.ready === true);
    for (const size of set.sizes) {
        const url = await page.evaluate(edge => window.capture(edge), size);
        const bytes = Buffer.from(url.slice(url.indexOf(',') + 1), 'base64');
        const file = path.join(set.output, `${size}.png`);
        await writeFile(file, bytes);
        console.log(file);
    }
}

async function main() {
    const schemed = (await schemes()).flatMap(scheme => [
        { output: path.join(icons, 'scheme', scheme.name), sizes: ICON_SIZES, query: { colours: scheme.colours } },
        { output: path.join(icons, 'development', 'scheme', scheme.name), sizes: ICON_SIZES, query: { colours: scheme.colours, badge: 'dev' } },
        { output: path.join(icons, 'script', scheme.name), sizes: ICON_SIZES, query: { colours: scheme.colours, document: 'SQL' } },
    ]);
    const sets = [
        { output: icons, sizes: ICON_SIZES, query: {} },
        { output: path.join(icons, 'development'), sizes: ICON_SIZES, query: { badge: 'dev' } },
        ...schemed,
    ];
    const browser = await chromium.launch({ channel: 'msedge', args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
    try {
        const page = await browser.newPage();
        page.on('pageerror', error => console.error(`page: ${error.message}`));
        for (const set of sets) {
            await capture(page, set);
        }
    } finally {
        await browser.close();
    }
}

main().catch(error => {
    console.error(error);
    process.exitCode = 1;
});
