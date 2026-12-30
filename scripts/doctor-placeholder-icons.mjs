// Generates the temporary greyscale launcher icons for the RelaxMet Doctor app.
//
// The final brand logo is supplied by the owner; until then the Doctor app must
// not ship an invented identity, so these icons are a neutral "image" mark on a
// light grey board. Run: node scripts/doctor-placeholder-icons.mjs
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';

const OUT_DIR = 'doctor/android/app/src/main/res';
const DENSITIES = [
  ['mipmap-mdpi', 48],
  ['mipmap-hdpi', 72],
  ['mipmap-xhdpi', 96],
  ['mipmap-xxhdpi', 144],
  ['mipmap-xxxhdpi', 192],
];

const BACKGROUND = [231, 233, 232];
const FOREGROUND = [151, 160, 156];
const SAMPLES = 4;

const crcTable = (() => {
  const table = new Int32Array(256);
  for (let n = 0; n < 256; n += 1) {
    let c = n;
    for (let k = 0; k < 8; k += 1) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c;
  }
  return table;
})();

function crc32(buffer) {
  let crc = -1;
  for (const byte of buffer) crc = crcTable[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  return (crc ^ -1) >>> 0;
}

function chunk(type, data) {
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length);
  const typeBuffer = Buffer.from(type, 'ascii');
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([typeBuffer, data])));
  return Buffer.concat([length, typeBuffer, data, crc]);
}

function encodePng(size, rgba) {
  const signature = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0);
  ihdr.writeUInt32BE(size, 4);
  ihdr[8] = 8;
  ihdr[9] = 6;
  const raw = Buffer.alloc(size * (size * 4 + 1));
  for (let y = 0; y < size; y += 1) {
    raw[y * (size * 4 + 1)] = 0;
    rgba.copy(raw, y * (size * 4 + 1) + 1, y * size * 4, (y + 1) * size * 4);
  }
  return Buffer.concat([
    signature,
    chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

function inRoundedRect(x, y, x0, y0, x1, y1, radius) {
  if (x < x0 || x > x1 || y < y0 || y > y1) return false;
  const cx = Math.min(Math.max(x, x0 + radius), x1 - radius);
  const cy = Math.min(Math.max(y, y0 + radius), y1 - radius);
  return (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2 || (x >= x0 + radius && x <= x1 - radius) || (y >= y0 + radius && y <= y1 - radius);
}

function inCircle(x, y, cx, cy, radius) {
  return (x - cx) ** 2 + (y - cy) ** 2 <= radius ** 2;
}

function inTriangle(x, y, a, b, c) {
  const sign = (p, q, r) => (p[0] - r[0]) * (q[1] - r[1]) - (q[0] - r[0]) * (p[1] - r[1]);
  const d1 = sign([x, y], a, b);
  const d2 = sign([x, y], b, c);
  const d3 = sign([x, y], c, a);
  const hasNegative = d1 < 0 || d2 < 0 || d3 < 0;
  const hasPositive = d1 > 0 || d2 > 0 || d3 > 0;
  return !(hasNegative && hasPositive);
}

function colourAt(size, px, py) {
  const s = size;
  const board = inRoundedRect(px, py, 0.04 * s, 0.04 * s, 0.96 * s, 0.96 * s, 0.22 * s);
  if (!board) return null;

  const frame = inRoundedRect(px, py, 0.26 * s, 0.28 * s, 0.74 * s, 0.72 * s, 0.08 * s);
  const inner = inRoundedRect(px, py, 0.315 * s, 0.335 * s, 0.685 * s, 0.665 * s, 0.05 * s);
  const frameStroke = frame && !inner;

  const sun = inCircle(px, py, 0.395 * s, 0.415 * s, 0.048 * s);
  const mountain = inTriangle(
    px,
    py,
    [0.345 * s, 0.645 * s],
    [0.47 * s, 0.47 * s],
    [0.60 * s, 0.645 * s],
  );
  const hill = inTriangle(
    px,
    py,
    [0.47 * s, 0.645 * s],
    [0.575 * s, 0.53 * s],
    [0.685 * s, 0.645 * s],
  );

  const glyph = frameStroke || sun || mountain || hill;
  return glyph ? FOREGROUND : BACKGROUND;
}

function render(size) {
  const rgba = Buffer.alloc(size * size * 4);
  for (let y = 0; y < size; y += 1) {
    for (let x = 0; x < size; x += 1) {
      let r = 0;
      let g = 0;
      let b = 0;
      let hits = 0;
      let samples = 0;
      for (let sy = 0; sy < SAMPLES; sy += 1) {
        for (let sx = 0; sx < SAMPLES; sx += 1) {
          const px = x + (sx + 0.5) / SAMPLES;
          const py = y + (sy + 0.5) / SAMPLES;
          samples += 1;
          const colour = colourAt(size, px, py);
          if (colour) {
            hits += 1;
            r += colour[0];
            g += colour[1];
            b += colour[2];
          }
        }
      }
      const offset = (y * size + x) * 4;
      if (hits === 0) {
        rgba[offset] = 0;
        rgba[offset + 1] = 0;
        rgba[offset + 2] = 0;
        rgba[offset + 3] = 0;
      } else {
        rgba[offset] = Math.round(r / hits);
        rgba[offset + 1] = Math.round(g / hits);
        rgba[offset + 2] = Math.round(b / hits);
        rgba[offset + 3] = Math.round((hits / samples) * 255);
      }
    }
  }
  return encodePng(size, rgba);
}

for (const [folder, size] of DENSITIES) {
  const directory = path.join(OUT_DIR, folder);
  fs.mkdirSync(directory, { recursive: true });
  const file = path.join(directory, 'ic_launcher.png');
  fs.writeFileSync(file, render(size));
  console.log(`wrote ${file} (${size}px)`);
}
