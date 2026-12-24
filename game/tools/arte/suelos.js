// Texturas de suelo de 8x8 casillas que se repiten sin costura (512 px).
const { png, fbm, vn, h2, hex, mix, sm, mod } = require('./comun.js')
const N = 512, T = 64
const K = ['hierba', 'acera', 'asfalto', 'raya_x', 'raya_y', 'cebra_x', 'tierra', 'adoquin', 'cancha', 'mosaico', 'mosaico2', 'madera', 'ceramica', 'ajedrez', 'cemento', 'marmol', 'alfombra_of']
const mul = (c, k) => [c[0] * k, c[1] * k, c[2] * k]
const F = (x, y, f, o = 4, s = 0) => fbm(x / N * f, y / N * f, f, o, s)
const asf = (x, y) => {
  const g = h2(x, y), a = F(x, y, 5, 4, 1), p = sm(0.6, 0.63, F(x, y, 3, 3, 9))
  let c = mix(hex('5a595b'), hex('706e6d'), a); c = mul(c, 0.86 + 0.26 * g + (h2(x >> 1, y >> 1) > 0.94 ? 0.16 : 0)); c = mix(c, hex('4b4a4d'), p * 0.5)
  return Math.abs(F(x, y, 4, 4, 5) - 0.5) < 0.0022 ? mul(c, 0.72) : c
}
const paint = (x, y, c, col) => mix(c, mul(hex(col), 0.88 + 0.16 * h2(x, y)), 0.9 - 0.75 * sm(0.52, 0.7, F(x, y, 24, 3, 3)))
const tile = (x, y, sz, gap) => { const u = mod(x, sz), v = mod(y, sz), e = Math.min(u, v, sz - 1 - u, sz - 1 - v); return { u: u / sz, v: v / sz, e, g: e < gap, i: Math.floor(mod(x, N) / sz), j: Math.floor(mod(y, N) / sz), b: u < gap + 1.5 || v < gap + 1.5 ? 1.07 : (sz - 1 - u < gap + 1.5 || sz - 1 - v < gap + 1.5 ? 0.9 : 1) } }
const M = {
  acera: (x, y) => { const t = tile(x, y, 64, 1.5), c = mul(mix(hex('bab09f'), hex('d2c8b6'), F(x, y, 6)), (0.94 + 0.1 * h2(t.i, t.j)) * (0.95 + 0.1 * h2(x, y)) * t.b); return t.g ? hex('6f675a') : mix(c, hex('7d7466'), 0.5 * sm(0.58, 0.75, F(x, y, 9, 4, 4))) },
  asfalto: asf,
  raya_x: (x, y) => { const c = asf(x, y), v = mod(y, T), u = mod(x, T); return v > 28.5 && v < 35 && u < 40 ? paint(x, y, c, 'd9b04a') : c },
  raya_y: (x, y) => { const c = asf(x, y), v = mod(x, T), u = mod(y, T); return v > 28.5 && v < 35 && u < 40 ? paint(x, y, c, 'd9b04a') : c },
  cebra_x: (x, y) => { const c = asf(x, y); return mod(x, 32) < 17 ? paint(x, y, c, 'dcd8cc') : c },
  tierra: (x, y) => { const g = h2(x >> 1, y >> 1); return mul(mix(hex('84603f'), hex('b08a5f'), F(x, y, 8, 5, 2)), (0.92 + 0.14 * h2(x, y)) * (g > 0.985 ? 1.3 : g < 0.02 ? 0.7 : 1)) },
  adoquin: (x, y) => { const r = Math.floor(y / 16), t = tile(x + (r % 2) * 16, y, 16, 0), u = mod(x + (r % 2) * 16, 32), v = mod(y, 16), e = Math.min(u, 31 - u, v, 15 - v), i = Math.floor(mod(x + (r % 2) * 16, N) / 32), q = h2(i, r + 40); if (e < 1) return mul(hex('6d5a4a'), 0.8 + 0.3 * h2(x, y)); return mul(mix(hex('9a5a42'), hex('b97b5c'), q), (0.86 + 0.24 * F(x, y, 32, 3, q * 9 | 0)) * (v < 3 || u < 3 ? 1.1 : v > 12 || u > 28 ? 0.86 : 1)) },
  cancha: (x, y) => mix(mul(mix(hex('2f6f68'), hex('3a7f77'), F(x, y, 5)), 0.93 + 0.13 * h2(x, y)), hex('6d7b72'), 0.35 * sm(0.6, 0.8, F(x, y, 12, 4, 6))),
  mosaico: (x, y) => { const t = tile(x, y, 64, 1), u = Math.abs(t.u - 0.5) * 2, v = Math.abs(t.v - 0.5) * 2, r = Math.hypot(u, v), a = Math.atan2(v, u); let c = hex('dfd2b6'); const p = 0.52 + 0.16 * Math.cos(4 * a); if (r < p) c = hex('4d8580'); if (r < p - 0.1) c = hex('dfd2b6'); if (r < 0.3 + 0.08 * Math.cos(4 * a)) c = hex('b75a40'); if (u + v > 1.62) c = hex('b75a40'); if (u + v > 1.78) c = hex('4d8580'); if (r < 0.09) c = hex('e6b95c'); return t.g ? hex('a3957c') : mul(c, (0.92 + 0.12 * F(x, y, 20)) * (0.97 + 0.05 * h2(t.i, t.j)) * t.b) },
  mosaico2: (x, y) => { const t = tile(x, y, 32, 0.8), o = (t.i + t.j) % 2, d = Math.abs(t.u - 0.5) + Math.abs(t.v - 0.5); const c = o ? (d < 0.24 ? hex('5f9688') : hex('cfd9cc')) : (d < 0.24 ? hex('cf9d4e') : hex('e2d6bb')); return t.g ? hex('9c947f') : mul(c, (0.92 + 0.12 * F(x, y, 20)) * t.b) },
  madera: (x, y) => { const r = Math.floor(y / 16), v = mod(y, 16), o = Math.floor(h2(r, 3) * 128), u = mod(x + o, 256), q = h2(Math.floor(mod(x + o, N) / 256), r); if (v < 0.9 || u < 1.2) return hex('4a2f1e'); const gr = fbm(x / N * 6 + r * 1.7, y / N * 130, 9999, 4, r % 7); return mul(mix(hex('7f5433'), hex('b17f52'), 0.25 + q * 0.4 + (gr - 0.5) * 0.9), (v < 2.4 ? 1.12 : v > 14 ? 0.88 : 1) * (0.97 + 0.05 * h2(x, y))) },
  ceramica: (x, y) => { const t = tile(x, y, 64, 1.2); return t.g ? hex('a7aaa3') : mul(mix(hex('d3d6d0'), hex('e6e8e2'), F(x, y, 7)), t.b * (0.98 + 0.03 * h2(t.i, t.j))) },
  ajedrez: (x, y) => { const t = tile(x, y, 32, 0.6), c = (t.i + t.j) % 2 ? hex('3f4d55') : hex('dcd3c0'); return t.g ? hex('88857c') : mul(c, (0.9 + 0.16 * F(x, y, 14)) * t.b) },
  cemento: (x, y) => { const c = mul(mix(hex('827d74'), hex('a39d92'), F(x, y, 5, 5)), 0.95 + 0.1 * h2(x, y)); return Math.abs(F(x, y, 3, 4, 8) - 0.5) < 0.004 ? mul(c, 0.7) : mix(c, hex('5f5b54'), 0.45 * sm(0.6, 0.75, F(x, y, 7, 4, 3))) },
  marmol: (x, y) => { const t = tile(x, y, 64, 0.8), f = F(x, y, 4, 5, 2 + (t.i * 3 + t.j) % 5), w = Math.pow(1 - Math.abs(Math.sin((x / 512 * 4 + f * 5) * Math.PI)), 6); return t.g ? hex('b0a999') : mul(mix(hex('ece8e0'), hex('a9a297'), w * 0.6), t.b * 0.99) },
  alfombra_of: (x, y) => { const t = tile(x, y, 64, 0), n = h2(x, y); return mul((t.i + t.j) % 2 ? hex('4b6374') : hex('526c7e'), 0.82 + 0.3 * n + 0.08 * Math.sin((t.i + t.j) % 2 ? x * 1.57 : y * 1.57)) },
}
function hierba() { // miles de briznas, claras las de encima
  const o = new Float32Array(N * N * 3)
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const c = mix(hex('3f6126'), hex('577a34'), F(x, y, 6)); for (let k = 0; k < 3; k++) o[(y * N + x) * 3 + k] = c[k] * (0.85 + 0.25 * h2(x, y)) }
  for (let i = 0; i < 30000; i++) {
    const x = h2(i, 1) * N, y = h2(i, 2) * N, a = -2.36 + (h2(i, 3) - 0.5) * 1.5, l = 4 + h2(i, 4) * 6, d = F(x, y, 5, 4, 3), dry = sm(0.62, 0.8, F(x, y, 7, 4, 7))
    const c = mix(mix(hex('52792e'), hex('8fb052'), 0.15 + 0.6 * h2(i, 5) + (d - 0.5) * 0.7), hex('a89b56'), dry * 0.7), g = 0.72 + 0.4 * i / 30000
    for (let t = 0; t < l; t += 0.6) { const p = (mod(Math.floor(y + Math.sin(a) * t), N) * N + mod(Math.floor(x + Math.cos(a) * t), N)) * 3, k = g * (0.75 + 0.4 * t / l); for (let q = 0; q < 3; q++) o[p + q] = Math.min(255, c[q] * k) }
  }
  return o
}
const G = hierba(); M.hierba = (x, y) => { const p = (y * N + x) * 3; return [G[p], G[p + 1], G[p + 2]] }
for (const k of K) { const o = new Uint8Array(N * N * 4); for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const c = M[k](x, y), p = (y * N + x) * 4; for (let q = 0; q < 3; q++) o[p + q] = Math.max(0, Math.min(255, c[q])); o[p + 3] = 255 } png(`tiles/${k}.png`, N, N, o) }
{ const o = new Uint8Array(256 * 256 * 4); for (let y = 0; y < 256; y++) for (let x = 0; x < 256; x++) { const p = (y * 256 + x) * 4; o[p] = fbm(x / 32, y / 32, 8, 4, 1) * 255; o[p + 1] = fbm(x / 32, y / 32, 8, 4, 11) * 255; o[p + 2] = fbm(x / 64, y / 64, 4, 5, 21) * 255; o[p + 3] = 255 } png('tiles/ruido.png', 256, 256, o) }
console.log('suelos OK')
