// Utilidades compartidas: PNG, ruido repetible y lectura de los volcados de Godot.
const fs = require('fs'), zlib = require('zlib'), path = require('path')
const GAME = path.join(__dirname, '..', '..')
const TMP = path.join(GAME, '..', 'arte_tmp')
const crcT = new Uint32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0 })
const crc = b => { let c = 0xffffffff; for (const x of b) c = crcT[(c ^ x) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0 }
function png(file, w, h, rgba) {
  const raw = Buffer.alloc((w * 4 + 1) * h)
  for (let y = 0; y < h; y++) {
    raw[y * (w * 4 + 1)] = 1
    for (let x = 0; x < w * 4; x++) raw[y * (w * 4 + 1) + 1 + x] = (rgba[y * w * 4 + x] - (x >= 4 ? rgba[y * w * 4 + x - 4] : 0)) & 255
  }
  const ch = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(t, 4); d.copy(b, 8); b.writeUInt32BE(crc(b.subarray(4, 8 + d.length)), 8 + d.length); return b }
  const ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = 6
  fs.writeFileSync(path.join(GAME, 'assets', file), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), ch('IHDR', ih), ch('IDAT', zlib.deflateSync(raw, { level: 6 })), ch('IEND', Buffer.alloc(0))]))
}
function raw(id) {
  const b = fs.readFileSync(path.join(TMP, id + '.raw')), n = b.readUInt32LE(0), h = JSON.parse(b.subarray(4, 4 + n))
  const c = h.iw * h.ih * 4, p = b.buffer.slice(b.byteOffset + 4 + n + c, b.byteOffset + 4 + n + c * 5)
  return { ...h, rgba: new Uint8Array(b.subarray(4 + n, 4 + n + c)), pos: new Float32Array(p) }
}
const h2 = (x, y) => { let n = (Math.imul(x, 374761393) + Math.imul(y, 668265263)) | 0; n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967296 }
const sm = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
const mod = (a, n) => ((a % n) + n) % n
// ruido de valor con periodo entero per; fbm mantiene la repetición
function vn(x, y, per, seed = 0) {
  const xi = Math.floor(x), yi = Math.floor(y), f = x - xi, g = y - yi, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g)
  const H = (a, b) => h2(mod(a, per) + seed * 101, mod(b, per) + seed * 57)
  return (H(xi, yi) * (1 - u) + H(xi + 1, yi) * u) * (1 - v) + (H(xi, yi + 1) * (1 - u) + H(xi + 1, yi + 1) * u) * v
}
function fbm(x, y, per, oct = 4, seed = 0) { let s = 0, a = 0.5, n = 0; for (let i = 0; i < oct; i++) { s += a * vn(x, y, per, seed + i); n += a; x *= 2; y *= 2; per *= 2; a *= 0.5 } return s / n }
const hex = s => [parseInt(s.slice(0, 2), 16), parseInt(s.slice(2, 4), 16), parseInt(s.slice(4, 6), 16)]
const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t]
module.exports = { fs, path, GAME, TMP, png, raw, h2, sm, mod, vn, fbm, hex, mix }
