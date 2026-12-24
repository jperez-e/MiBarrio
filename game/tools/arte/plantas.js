// Vegetación hecha hoja a hoja: miles de láminas orientadas con luz propia y profundidad.
const { fs, path, TMP, hex, mix, sm, h2, vn } = require('./comun.js')
const { L, ZU } = require('./luz.js')
const S = 4, SS = 2, Q = S * SS
let seed = 1
const rnd = () => h2(seed++, 77)
class Plant {
  constructor(id, w, d) { this.id = id; this.w = w; this.d = d; this.W = 150; this.H = 150; const n = this.W * Q * this.H * Q; this.c = new Float32Array(n * 3); this.z = new Float32Array(n).fill(-99); this.p = new Float32Array(n * 3); this.pts = []; this.ox = 75; this.oy = 118; seed = 1 + [...id].reduce((a, ch) => a * 31 + ch.charCodeAt(0) | 0, 7) }
  // elipse orientada en pantalla con profundidad del centro
  leaf(x, y, z, r, asp, ang, col) {
    const sx = (this.ox + (x - y) * 16) * Q, sy = (this.oy + (x + y) * 8 - z) * Q, R = r * Q, c = Math.cos(ang), s = Math.sin(ang), dp = x + y + z / 60
    for (let j = Math.floor(sy - R); j <= sy + R; j++) for (let i = Math.floor(sx - R); i <= sx + R; i++) {
      const u = (i + 0.5 - sx) * c + (j + 0.5 - sy) * s, v = -(i + 0.5 - sx) * s + (j + 0.5 - sy) * c, e = (u / R) ** 2 + (v / R / asp) ** 2
      if (e > 1 || i < 0 || j < 0 || i >= this.W * Q || j >= this.H * Q) continue
      const p = j * this.W * Q + i, k = 1 + 0.14 * (u / R) - (Math.abs(v) < 0.12 * R * asp ? 0.12 : 0)
      if (dp < this.z[p]) continue
      this.z[p] = dp; for (let q = 0; q < 3; q++) this.c[p * 3 + q] = Math.min(255, col[q] * k)
      this.p[p * 3] = x; this.p[p * 3 + 1] = y; this.p[p * 3 + 2] = z
    }
  }
  // ramas y tronco: discos con corteza
  limb(a, b, r0, r1, col) {
    const n = Math.ceil(Math.hypot((b[0] - a[0]) * 16, (b[1] - a[1]) * 16, b[2] - a[2]) * 3)
    for (let i = 0; i <= n; i++) {
      const t = i / n, x = a[0] + (b[0] - a[0]) * t, y = a[1] + (b[1] - a[1]) * t, z = a[2] + (b[2] - a[2]) * t, r = r0 + (r1 - r0) * t
      for (let q = -6; q <= 6; q++) {
        const f = q / 6, k = (0.5 + 0.55 * Math.max(0, -f * 0.6 + Math.sqrt(1 - f * f) * 0.75)) * (0.8 + 0.45 * vn(q * 1.3 + 40, z * 0.7 + x * 9, 999, 3))
        this.leaf(x + f * r / 32, y - f * r / 32, z, Math.max(0.35, r / 5), 1, 0, [col[0] * k, col[1] * k, col[2] * (k * 0.86 + 0.12)])
      }
    }
  }
  // copa: racimos de hojas sobre elipsoides; la luz depende de la posición dentro de la copa
  crown(blobs, n, r, cols, flower) {
    const inside = (x, y, z, sk) => { let o = 0; for (const b of blobs) { const e = ((x - b[0]) / b[3]) ** 2 + ((y - b[1]) / b[3]) ** 2 + ((z - b[2]) / b[4]) ** 2; if (e < sk) o++ } return o }
    for (let i = 0; i < n; i++) {
      const b = blobs[Math.floor(rnd() * blobs.length)], zz = rnd() * 2 - 1, a = rnd() * 6.283, q = Math.sqrt(1 - zz * zz), nx = q * Math.cos(a), ny = q * Math.sin(a), rr = (0.72 + 0.34 * Math.pow(rnd(), 0.6)) * (0.8 + 0.4 * vn(nx * 1.9 + b[0] * 7 + 30, ny * 1.9 + zz * 1.9 + 30, 999, 9))
      const x = b[0] + nx * b[3] * rr, y = b[1] + ny * b[3] * rr, z = b[2] + zz * b[4] * rr
      if (inside(x, y, z, 0.62)) continue
      let oc = 0
      for (let t = 0.12; t < 1.4; t += 0.16) oc += inside(x + L[0] * t, y + L[1] * t, z + L[2] * t * ZU, 0.8) ? 1 : 0
      const nd = Math.max(0, nx * L[0] + ny * L[1] + zz * L[2]), clump = vn(x * 5 + 50, y * 5 + z * 0.28 + 50, 999, 5)
      const k = (0.4 + 0.24 * (zz * 0.5 + 0.5) + 0.62 * nd * Math.exp(-oc * 0.55)) * (0.72 + 0.56 * clump) * (0.86 + 0.28 * rnd())
      const fl = flower && rnd() < flower[1] * (0.35 + 0.9 * clump) && zz > -0.4
      let c = fl ? flower[0][Math.floor(rnd() * flower[0].length)] : cols[Math.floor(rnd() * cols.length)]
      c = nd > 0.4 && oc < 1 ? mix(c, [255, 236, 140], 0.1) : c
      this.leaf(x, y, z, r * (0.7 + 0.6 * rnd()), 0.55, rnd() * 3.14, [c[0] * k, c[1] * k, c[2] * (k * 0.85 + 0.12)])
    }
  }
  save(solid = true, canopy = true) {
    const n = this.W * S * this.H * S, W = this.W * S, H = this.H * S, a = Buffer.alloc(n * 4), pos = new Float32Array(n * 4).fill(-1000)
    let x0 = W, y0 = H, x1 = 0, y1 = 0
    for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
      let cv = 0; const o = [0, 0, 0], p = j * W + i
      for (let v = 0; v < SS; v++) for (let u = 0; u < SS; u++) { const q = (j * SS + v) * W * SS + i * SS + u; if (this.z[q] < -90) continue; cv++; for (let c = 0; c < 3; c++) o[c] += this.c[q * 3 + c]; pos[p * 4] = this.p[q * 3]; pos[p * 4 + 1] = this.p[q * 3 + 1]; pos[p * 4 + 2] = this.p[q * 3 + 2]; pos[p * 4 + 3] = 3 }
      if (!cv) continue
      for (let c = 0; c < 3; c++) a[p * 4 + c] = o[c] / cv
      a[p * 4 + 3] = cv / SS / SS * 255; x0 = Math.min(x0, i); x1 = Math.max(x1, i); y0 = Math.min(y0, j); y1 = Math.max(y1, j)
    }
    const w = x1 - x0 + 1, h = y1 - y0 + 1, A = Buffer.alloc(w * h * 4), B = Buffer.alloc(w * h * 16), P = Buffer.from(pos.buffer)
    for (let j = 0; j < h; j++) { const s = ((y0 + j) * W + x0) * 4; a.copy(A, j * w * 4, s, s + w * 4); P.copy(B, j * w * 16, s * 4, s * 4 + w * 16) }
    const hd = Buffer.from(JSON.stringify({ id: this.id, iw: w, ih: h, ox: this.ox - x0 / S, oy: this.oy - y0 / S, w: this.w, d: this.d, solid, flat: false, lista: true, canopy })), l = Buffer.alloc(4); l.writeUInt32LE(hd.length)
    fs.writeFileSync(path.join(TMP, 'p_' + this.id + '.raw'), Buffer.concat([l, hd, A, B]))
  }
}
const H = a => a.split(' ').map(hex)
const GREEN = H('4d7a2c 5d8a34 3f6a28 6d9638'), DEEP = H('3a6428 47742c 2f5524 54802f')
{ const t = new Plant('framboyan', 1, 1), B = hex('8b7660')
  t.limb([0.5, 0.5, 0], [0.5, 0.5, 20], 2.6, 1.9, B)
  for (const q of [[-0.5, 0.9, 38], [1.4, 0.0, 38], [0.0, -0.3, 42], [0.9, 1.2, 38], [0.5, 0.5, 44]]) t.limb([0.5, 0.5, 18], q, 1.5, 0.6, B)
  t.crown([[0.5, 0.5, 47, 1.0, 10], [-0.35, 0.95, 41, 0.75, 7], [1.35, 0.05, 41, 0.75, 7], [1.1, 1.05, 40, 0.72, 7], [-0.1, -0.15, 45, 0.72, 7]], 7600, 0.95, H('4f7a2e 5f8c36'), [H('d63a1e e4512a c22f1a ee6a34'), 1.15]); t.save() }
{ const t = new Plant('mango', 1, 1), B = hex('6b5540')
  t.limb([0.5, 0.5, 0], [0.52, 0.48, 18], 2.8, 2.0, B); for (const q of [[0, 0.9, 30], [1.1, 0.1, 30], [0.5, 0.5, 34]]) t.limb([0.52, 0.48, 16], q, 1.6, 0.8, B)
  t.crown([[0.5, 0.5, 40, 0.92, 14], [0.0, 0.95, 33, 0.68, 10], [1.05, 0.1, 34, 0.68, 10], [0.9, 0.95, 32, 0.66, 9], [0.2, 0.05, 38, 0.66, 11]], 8200, 1.15, DEEP)
  for (const q of [[0.7, 1.45, 30], [1.35, 0.7, 28], [1.15, 1.2, 38], [1.5, 0.35, 34]]) for (let k = 0; k < 5; k++) t.leaf(q[0] + 0.12, q[1] + 0.12, q[2] - 2 + k * 0.12, 1.7 - k * 0.3, 0.85, 1.2, mix(hex('c7762a'), hex('f0b440'), k / 4)); t.save() }
{ const t = new Plant('arbusto', 1, 1)
  t.crown([[0.35, 0.6, 5, 0.3, 6], [0.68, 0.4, 5, 0.3, 6], [0.5, 0.5, 8, 0.34, 6]], 2600, 0.85, GREEN, [H('d4588a e884aa c2456f'), 0.07]); t.save(true, false) }
{ const t = new Plant('palma', 1, 1), B = hex('97836a'); let top
  for (let i = 0; i < 58; i++) { const f = v => 0.5 + Math.sin(v / 58 * 1.4) * 0.22, a = [f(i), 1 - f(i), i], b = [f(i + 1), 1 - f(i + 1), i + 1]; t.limb(a, b, i < 5 ? 2.5 - i * 0.12 : 1.75 - i * 0.008, i % 4 === 0 ? 1.9 : 1.6, i % 4 === 0 ? hex('6f5c47') : B); top = b }
  for (let a = 0; a < 17; a++) {
    const an = a * 2.4 + 0.3, up = 0.35 + 0.65 * h2(a, 5), len = 1.25 + 0.35 * h2(a, 9), dx = Math.cos(an), dy = Math.sin(an)
    let q = null
    for (let i = 0; i <= 60; i++) {
      const s = i / 60, r = len * s, x = top[0] + dx * r, y = top[1] + dy * r, z = top[2] + 15 * up * s * 1.6 - 34 * s * s * (0.75 + 0.35 * (1 - up))
      if (q) t.limb(q, [x, y, z], 0.55 * (1 - s) + 0.15, 0.5 * (1 - s) + 0.1, hex('8a9a4a'))
      q = [x, y, z]
      if (i < 5 || i % 3 === 0) continue
      const w = 0.34 * Math.sin(Math.min(1, s * 1.08 + 0.08) * Math.PI * 0.93) + 0.04
      for (const sd of [-1, 1]) for (let k = 0; k < 9; k++) {
        const e = k / 8, X = x + (-dy * sd * w + dx * 0.16) * e, Y = y + (dx * sd * w + dy * 0.16) * e, Z = z - 6.5 * e * e * (w / 0.3)
        const lit = 0.52 + 0.3 * up + 0.42 * Math.max(0, dx * L[0] + dy * L[1]) + 0.22 * Math.max(0, -dy * sd * L[0] + dx * sd * L[1]) - 0.2 * e, c = GREEN[(i + a) % 4]
        const sdx = (-dy * sd * w + dx * 0.16 - (dx * sd * w + dy * 0.16)) * 16, sdy = (-dy * sd * w + dx * 0.16 + dx * sd * w + dy * 0.16) * 8 + 9 * e
        t.leaf(X, Y, Z, 0.85, 0.36, Math.atan2(sdy, sdx), [c[0] * lit * 1.08, c[1] * lit * 1.05, c[2] * lit])
      }
    }
  }
  for (const c of [[-0.1, 0.1, -3], [0.12, 0.06, -2.5], [0.05, 0.16, -4.5]]) for (let k = 0; k < 6; k++) t.leaf(top[0] + c[0], top[1] + c[1] + 0.1, top[2] + c[2] + k * 0.18, 2 - k * 0.33, 1, 0, mix(hex('5a4a22'), hex('a08a3a'), k / 5)); t.save() }
const stem = (t, x, y, h, c) => { for (let k = 0; k < h * 2; k++) t.leaf(x, y, k / 2, 0.35, 1, 0, mix(hex('35571f'), c, k / h / 2)) }
{ const t = new Plant('flores', 1, 1), F = H('f0c030 e0699a f6efe0 d8482a a86ac8')
  for (let i = 0; i < 90; i++) { const x = 0.08 + rnd() * 0.84, y = 0.08 + rnd() * 0.84, h = 2 + rnd() * 3; stem(t, x, y, h, GREEN[i % 4]); t.leaf(x, y, h * 0.6, 1.2, 0.35, rnd() * 3, GREEN[i % 3].map(v => v * (0.75 + rnd() * 0.4))) }
  for (let i = 0; i < 26; i++) { const x = 0.12 + rnd() * 0.76, y = 0.12 + rnd() * 0.76, h = 4.5 + rnd() * 3, c = F[i % 5]; stem(t, x, y, h, GREEN[0]); for (let k = 0; k < 6; k++) t.leaf(x + 0.004, y + 0.004, h, 1.15, 0.42, k * 1.05, c.map(v => v * (0.8 + 0.2 * rnd()))); t.leaf(x + 0.03, y + 0.03, h, 0.5, 1, 0, hex('e8a82a')) } t.save(false, false) }
{ const t = new Plant('planta', 1, 1)
  for (let z = 0; z < 8; z += 0.25) t.limb([0.5, 0.5, z], [0.5, 0.5, z + 0.25], 3 + z * 0.12, 3 + z * 0.12, z > 6.6 ? hex('c4714a') : hex('a95f3f'))
  for (let i = 0; i < 30; i++) t.leaf(0.38 + rnd() * 0.24, 0.38 + rnd() * 0.24, 8.4, 0.7, 0.8, 0, hex('3a2a1e'))
  for (let a = 0; a < 26; a++) { const an = a * 2.4, le = 0.28 + 0.24 * h2(a, 3), hh = 11 + 11 * h2(a, 7)
    for (let i = 0; i < 44; i++) { const s = i / 43, r = le * s * s * 1.2, c = GREEN[a % 4], k = 0.55 + 0.5 * s + 0.2 * Math.max(0, Math.cos(an) * L[0] + Math.sin(an) * L[1])
      t.leaf(0.5 + Math.cos(an) * r, 0.5 + Math.sin(an) * r, 8 + hh * s - 6 * s * s * s, 1.25 * Math.sin(Math.PI * Math.min(1, s * 0.92 + 0.1)) + 0.15, 1, 0, c.map(v => v * k)) } } t.save(true, false) }
console.log('plantas OK')
