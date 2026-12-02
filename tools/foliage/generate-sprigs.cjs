// Run with Node.js. The optional argument selects an existing output directory.
const fs = require("node:fs");
const path = require("node:path");
const zlib = require("node:zlib");

const tileSize = 320;
const size = tileSize * 2;
const image = Buffer.alloc(size * size * 4);
let column = 0;
let row = 0;
let seed = 78277;

function random() {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
  return seed / 4294967296;
}

function blendPixel(x, y, color, alpha) {
  if (x < 0 || x >= tileSize || y < 0 || y >= tileSize || alpha < 0.005) return;
  const offset = 4 * ((row * tileSize + y) * size + column * tileSize + x);
  const oldAlpha = image[offset + 3] / 255;
  const resultAlpha = alpha + (1 - alpha) * oldAlpha;
  for (let k = 0; k < 3; k++) {
    image[offset + k] = (color[k] * alpha + image[offset + k] * oldAlpha * (1 - alpha)) / resultAlpha;
  }
  image[offset + 3] = resultAlpha * 255;
}

function blade(cx, cy, rx, ry, angle, color) {
  const cos = Math.cos(angle);
  const sin = Math.sin(angle);
  const dx = Math.ceil(Math.abs(rx * cos) + Math.abs(ry * sin)) + 1;
  const dy = Math.ceil(Math.abs(rx * sin) + Math.abs(ry * cos)) + 1;
  for (let y = Math.floor(cy - dy); y <= cy + dy; y++) {
    for (let x = Math.floor(cx - dx); x <= cx + dx; x++) {
      const u = ((x - cx) * cos + (y - cy) * sin) / rx;
      const v = (-(x - cx) * sin + (y - cy) * cos) / ry;
      const edge = Math.abs(v) / (Math.max(0.002, 1 - u * u) ** 0.75);
      if (edge >= 1 || Math.abs(u) >= 1) continue;
      const shade = 0.87 + 0.17 * (1 - v) * 0.5 + 0.12 * (1 - Math.abs(u)) * (1 - Math.abs(v));
      const alpha = Math.min(1, (1 - edge) * ry, (1 - Math.abs(u)) * rx);
      blendPixel(x, y, color.map(value => value * shade), alpha);
    }
  }
}

function stem(start, end, color, width) {
  const dx = end[0] - start[0];
  const dy = end[1] - start[1];
  blade((start[0] + end[0]) / 2, (start[1] + end[1]) / 2,
    Math.hypot(dx, dy) / 2 + 1, width, Math.atan2(dy, dx), color);
}

function broadleaf() {
  for (let i = 0; i < 29; i++) {
    const angle = random() * 6.283;
    const radius = 35 + random() * 90;
    const x = 160 + Math.cos(angle) * radius;
    const y = 157 + Math.sin(angle) * radius * 0.87;
    stem([158, 202], [x, y], [81, 79, 52], 1.9);
  }
  const leaves = [];
  for (let i = 0; i < 2200; i++) {
    const angle = random() * 6.283;
    const radius = Math.sqrt(random());
    const span = 119 + 12 * Math.cos(5 * angle) + 8 * Math.sin(7 * angle + 0.4);
    const x = 158 + Math.cos(angle) * radius * span;
    const y = 158 + Math.sin(angle) * radius * span * 0.9;
    leaves.push({depth: Math.sqrt(1 - radius * radius), x, y, angle});
  }
  leaves.sort((a, b) => a.depth - b.depth);
  for (const {depth, x, y, angle} of leaves) {
    const value = 0.43 + 0.32 * depth + 0.24 * (1 - (x - 30) / 256) + 0.24 * random();
    const tilt = angle * 0.7 + random() * 2.6;
    blade(x, y, 6 + random() * 5, 2.8 + random() * 2.6, tilt, [116 * value, 152 * value, 72 * value]);
  }
}

function conifer() {
  for (let i = 0; i < 47; i++) {
    const t = i / 48;
    const y = 280 - 235 * t;
    const span = (56 + 36 * Math.sin(t * 3.14)) * (1 - t * 0.82);
    for (const side of [-1, 1]) {
      const tipX = 160 + side * span * (0.85 + random() * 0.35);
      const tipY = y - 20 - 22 * t;
      stem([160, y], [tipX, tipY], [84, 91, 60], 1.8);
      for (let j = 0; j < 20; j++) {
        const x = 160 + (tipX - 160) * (j / 20);
        const baseY = y + (tipY - y) * (j / 20);
        for (const direction of [-1, 1]) {
          const end = [x + side * (8 + random() * 7), baseY + direction * (8 + random() * 8) - 3];
          stem([x, baseY], end, [61 + 40 * random(), 101 + 48 * random(), 64 + 30 * random()], 1.3);
        }
      }
    }
  }
  stem([160, 291], [160, 54], [84, 91, 57], 2);
}

function grass(flowers) {
  for (let i = 0; i < 56; i++) {
    const rootX = 94 + random() * 128;
    const height = 43 + random() * 155;
    const x = rootX + (random() - 0.5) * 108;
    const y = 277 - height;
    const middle = [rootX + 0.27 * (x - rootX), 275 - height * 0.62];
    const shade = 0.7 + 0.42 * random();
    stem([rootX, 284], middle, [103 * shade, 121 * shade, 63 * shade], 2);
    stem(middle, [x, y], [125 * shade, 147 * shade, 74 * shade], 1.55);
    if (!flowers || i % 3 !== 0) continue;
    const petals = i % 2 ? [224, 189, 133] : [216, 168, 158];
    for (let j = 0; j < 5; j++) {
      const angle = j * 6.283 / 5;
      blade(x + 3.4 * Math.cos(angle), y + 3.4 * Math.sin(angle), 3.6, 2.2, angle, petals);
    }
    blade(x, y, 2.4, 2, 0, [217, 162, 67]);
  }
}

function pngChunk(type, payload) {
  const chunk = Buffer.alloc(payload.length + 12);
  chunk.writeUInt32BE(payload.length);
  chunk.write(type, 4);
  payload.copy(chunk, 8);
  let crc = 0xffffffff;
  for (const byte of chunk.subarray(4, -4)) {
    crc ^= byte;
    for (let bit = 0; bit < 8; bit++) {
      crc = crc & 1 ? 0xedb88320 ^ (crc >>> 1) : crc >>> 1;
    }
  }
  chunk.writeUInt32BE((crc ^ 0xffffffff) >>> 0, chunk.length - 4);
  return chunk;
}

broadleaf();
column = 1;
conifer();
row = 1;
column = 0;
grass(false);
column = 1;
grass(true);

const header = Buffer.alloc(13);
header.writeUInt32BE(size);
header.writeUInt32BE(size, 4);
header[8] = 8;
header[9] = 6;
const stride = size * 4;
const scanlines = Buffer.alloc((stride + 1) * size);
for (let y = 0; y < size; y++) {
  image.copy(scanlines, y * (stride + 1) + 1, y * stride, (y + 1) * stride);
}
const target = path.join(process.argv[2] || ".", "foliage_sprigs.png");
fs.writeFileSync(target, Buffer.concat([
  Buffer.from("89504e470d0a1a0a", "hex"), pngChunk("IHDR", header),
  pngChunk("IDAT", zlib.deflateSync(scanlines)), pngChunk("IEND", Buffer.alloc(0)),
]));
