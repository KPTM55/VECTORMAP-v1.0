import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { execSync } from 'node:child_process';

function toJpegDataUrl(absPath) {
  try {
    const buf = execSync(`convert "${absPath}" -resize 1024x -quality 60 jpg:-`, {
      stdio: ['ignore', 'pipe', 'ignore'],
      maxBuffer: 10 * 1024 * 1024,
    });
    return `data:image/jpeg;base64,${buf.toString('base64')}`;
  } catch {
    const raw = fs.readFileSync(absPath);
    return `data:image/jpeg;base64,${raw.toString('base64')}`;
  }
}

export function buildOfflineEditor(rootDir = process.cwd(), { syncPublic = false } = {}) {
  const distDir = path.join(rootDir, 'dist');
  const indexPath = path.join(distDir, 'index.html');
  if (!fs.existsSync(indexPath)) {
    throw new Error(`Missing built index.html at ${indexPath}`);
  }

  let html = fs.readFileSync(indexPath, 'utf8');

  const scriptMatch = html.match(/<script\s+type="module"[^>]*src="([^"]+)"[^>]*><\/script>/i);
  const styleMatch = html.match(/<link\s+rel="stylesheet"[^>]*href="([^"]+)"[^>]*>/i);
  if (!scriptMatch || !styleMatch) {
    throw new Error('Could not locate compiled JS/CSS bundle references in dist/index.html');
  }

  const jsRel = scriptMatch[1].replace(/^\//, '');
  const cssRel = styleMatch[1].replace(/^\//, '');
  let js = fs.readFileSync(path.join(distDir, jsRel), 'utf8');
  let css = fs.readFileSync(path.join(distDir, cssRel), 'utf8');

  // Inline built-in background images as compressed JPEG data URLs so file:// works offline
  const bgReplacements = [
    '/src/assets/images/bg_precision_grid_1798600616922.jpg',
    '/src/assets/images/bg_ergonomic_zone_1798600617499.jpg',
  ];
  for (const relUrl of bgReplacements) {
    const absImg = path.join(rootDir, relUrl.replace(/^\//, ''));
    if (fs.existsSync(absImg)) {
      const dataUrl = toJpegDataUrl(absImg);
      js = js.replaceAll(relUrl, dataUrl);
    }
  }

  // Safely escape closing tags for inline embedding
  js = js.replace(/<\/script/gi, '<\\/script');
  css = css.replace(/<\/style/gi, '<\\/style');

  // Inline SVG favicon if present
  const iconSvgPath = path.join(rootDir, 'public', 'icon.svg');
  const iconDataUrl = fs.existsSync(iconSvgPath)
    ? `data:image/svg+xml;base64,${fs.readFileSync(iconSvgPath).toString('base64')}`
    : null;

  // Strip online-only / PWA tags that fail or warn when opened directly from file://
  html = html
    .replace(/<link\s+rel="manifest"[^>]*>/gi, '')
    .replace(/<script\s+id="vite-plugin-pwa:register-sw"[^>]*><\/script>/gi, '')
    .replace(/<link\s+rel="apple-touch-icon"[^>]*>/gi, '')
    .replace(/<link\s+rel="preconnect"[^>]*>/gi, '')
    .replace(/<link[^>]*href="https:\/\/fonts\.googleapis\.com[^"]*"[^>]*>/gi, '');

  if (iconDataUrl) {
    html = html.replace(
      /<link\s+rel="icon"[^>]*href="\/icon\.svg"[^>]*>/i,
      `<link rel="icon" type="image/svg+xml" href="${iconDataUrl}" />`,
    );
  } else {
    html = html.replace(/<link\s+rel="icon"[^>]*>/gi, '');
  }

  // Inline CSS and JS (use replacer functions so '$' in minified JS is never treated as a regex backreference)
  html = html.replace(styleMatch[0], () => `<style>${css}</style>`);
  html = html.replace(scriptMatch[0], () => `<script type="module">${js}</script>`);

  const outHtmlPath = path.join(distDir, 'VectorMap_Editor.html');
  fs.writeFileSync(outHtmlPath, html, 'utf8');

  const gz = zlib.gzipSync(Buffer.from(html, 'utf8'), { level: 9 });
  const b64Wrapped = gz
    .toString('base64')
    .replace(/(.{120})/g, '$1\r\n')
    .trimEnd();

  const outB64Path = path.join(distDir, 'VectorMap_Editor.html.gz.b64');
  fs.writeFileSync(outB64Path, b64Wrapped, 'utf8');

  if (syncPublic) {
    const publicDir = path.join(rootDir, 'public');
    fs.mkdirSync(publicDir, { recursive: true });
    fs.writeFileSync(path.join(publicDir, 'VectorMap_Editor.html.gz.b64'), b64Wrapped, 'utf8');
  }

  return {
    htmlBytes: Buffer.byteLength(html, 'utf8'),
    gzBytes: gz.length,
    b64Bytes: Buffer.byteLength(b64Wrapped, 'utf8'),
  };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const syncPublic = process.argv.includes('--sync-public');
  const stats = buildOfflineEditor(process.cwd(), { syncPublic });
  console.log('Offline editor built:', stats);
}
