// Vehículos originales sin marca, trazados en 3D. Sustituyen a las cajas del generador base.
const { fs, path, TMP, hex, mix, sm, vn } = require('./comun.js')
const { smin, smax, rbox, cap, cylY, trace, ISO } = require('./sdf.js')
const S = 4, abs = Math.abs, max = Math.max, min = Math.min
const write = (id, W, H, ox, oy, rgb, cov, pos, ss, ex) => {
  const n = W * S * H * S, rgba = Buffer.alloc(n * 4)
  let x0 = 1e9, y0 = 1e9, x1 = 0, y1 = 0
  for (let p = 0; p < n; p++) if (cov[p]) { for (let c = 0; c < 3; c++) rgba[p * 4 + c] = min(255, rgb[p * 3 + c] / cov[p]); rgba[p * 4 + 3] = cov[p] / ss / ss * 255; const i = p % (W * S), j = p / (W * S) | 0; x0 = min(x0, i); x1 = max(x1, i); y0 = min(y0, j); y1 = max(y1, j) }
  const w = x1 - x0 + 1, h = y1 - y0 + 1, a = Buffer.alloc(w * h * 4), b = Buffer.alloc(w * h * 16)
  for (let j = 0; j < h; j++) { const s = ((y0 + j) * W * S + x0) * 4; rgba.copy(a, j * w * 4, s, s + w * 4); Buffer.from(pos.buffer).copy(b, j * w * 16, s * 4, s * 4 + w * 16) }
  const head = Buffer.from(JSON.stringify({ id, iw: w, ih: h, ox: ox - x0 / S, oy: oy - y0 / S, lista: true, solid: true, flat: false, ...ex })), l = Buffer.alloc(4); l.writeUInt32LE(head.length)
  fs.writeFileSync(path.join(TMP, 'p_' + id + '.raw'), Buffer.concat([l, head, a, b]))
}
const env = (n, D) => { const d = 2 * (n[0] * D[0] + n[1] * D[1] + n[2] * D[2]), rz = D[2] - d * n[2]; return mix(hex('4a4f52'), hex('d6e8f4'), sm(-0.15, 0.7, rz)) }
// materiales: 0 pintura, 1 vidrio, 2 goma, 3 metal, 4 faro, 5 piloto, 6 plástico oscuro, 7 asiento, 8 placa, 9 pintura B
const FIX = { 2: '26262a', 3: 'a9b0b5', 4: 'fff6d8', 5: 'c4241c', 6: '2c2e33', 7: '38302c', 8: 'e9e6da' }
function render(id, map, W, H, ox, oy, colors, ex, front) {
  const ss = 3, n = W * S * H * S, D = ISO.d
  const pos = new Float32Array(n * 4).fill(-1000), cov = new Float32Array(n), A = colors.map(() => new Float32Array(n * 3))
  trace(map, W, H, S, ss, ox, oy, ISO, (p, m, l, x, y, z, nn, sp, ao) => {
    cov[p]++
    pos[p * 4] = x; pos[p * 4 + 1] = y; pos[p * 4 + 2] = z * 19.6; pos[p * 4 + 3] = 3
    const fr = Math.pow(1 - abs(nn[0] * D[0] + nn[1] * D[1] + nn[2] * D[2]), 3), e = env(nn, D)
    colors.forEach((c, i) => {
      let k = m === 0 || m === 9 ? hex(c[m === 0 ? 1 : 2]) : m === 1 ? hex('2a3c46') : hex(FIX[m] || '888888')
      const g = l + (m === 4 || m === 5 ? 0.35 : 0)
      let r = [k[0] * g, k[1] * g, k[2] * (g * 0.88 + 0.12)]
      const rf = m === 1 ? 0.34 + 0.5 * fr : m === 0 || m === 9 ? 0.1 + 0.4 * fr : m === 3 ? 0.3 : 0.03
      r = mix(r, e.map(v => v * (0.5 + 0.5 * ao)), rf * ao)
      const s = Math.pow(sp, m === 1 ? 60 : 40) * (m === 2 || m === 7 ? 0 : 150)
      for (let q = 0; q < 3; q++) A[i][p * 3 + q] += min(255, r[q] + s)
    })
  }, { step: 0.8 })
  colors.forEach((c, i) => write(c[0], W, H, ox, oy, A[i], cov, pos, ss, ex))
}
// perfil convexo en xz, extruido en y con hombros
const poly = (x, z, P) => { let d = -9; for (let i = 0; i < P.length; i++) { const a = P[i], b = P[(i + 1) % P.length], ex = b[0] - a[0], ez = b[1] - a[1], l = Math.hypot(ex, ez); d = max(d, ((z - a[1]) * ex - (x - a[0]) * ez) / l) } return d }
function wheel(x, y, z, r, out) {
  const t = cylY(x, y, z, r, 0.075) - 0.012, q = Math.hypot(x, z)
  if (t < 0.03) { const a = Math.atan2(z, x); out.m2 = q < r * 0.64 ? (q > r * 0.18 && q < r * 0.56 && Math.cos(a * 5) < -0.15 ? 6 : 3) : 2 }
  return q < r * 0.6 ? t + 0.02 * (1 - q / r / 0.6) : t
}
const car = front => (x, y, z, out) => {
  const X = front ? x : 2.7 - x, yy = y - 0.6
  if (X < -0.6 || X > 3.3 || abs(yy) > 1.2 || z > 1.6) return max(-X - 0.1, X - 2.8, abs(yy) - 0.7, z - 1.05, 0.1)
  const w = 0.55 - 0.05 * Math.pow(abs(X - 1.35) / 1.35, 3)
  let lo = smax(poly(X, z, [[0.02, 0.2], [0.0, 0.5], [0.1, 0.6], [0.6, 0.64], [1.9, 0.62], [2.55, 0.52], [2.68, 0.42], [2.68, 0.2]]) , abs(yy) - w + 0.07 * sm(0.4, 0.66, z), 0.1)
  let up = smax(poly(X, z, [[0.42, 0.55], [0.72, 0.9], [0.95, 0.965], [1.42, 0.955], [1.62, 0.88], [2.06, 0.55]]), abs(yy) - 0.52 + 0.3 * max(0, z - 0.58), 0.07)
  const wx = X < 1.35 ? 0.52 : 2.14, wh = Math.hypot(X - wx, z - 0.2)
  lo = smax(lo, -max(wh - 0.25, 0.3 - abs(yy)), 0.03)
  let d = smin(lo, up, 0.03), m = 0
  if (up < 0.012 && z > 0.63) {
    const side = abs(yy) > 0.52 - 0.3 * max(0, z - 0.58) - 0.03
    if (side ? (z < 0.88 && abs(X - 1.24) > 0.025 && X > 0.72 && poly(X, z, [[0.52, 0.6], [0.8, 0.88], [1.6, 0.88], [1.92, 0.6]]) < -0.01) : (z < 0.9 && abs(yy) < 0.4)) m = 1
  }
  if (m === 0) {
    if (z < 0.25) m = 6
    if (X > 2.52 && z > 0.38 && z < 0.5 && abs(yy) > 0.27 && abs(yy) < 0.5) m = 4
    if (X < 0.12 && z > 0.42 && z < 0.55 && abs(yy) > 0.26) m = 5
    if (X > 2.6 && z > 0.36 && z < 0.46 && abs(yy) < 0.24) m = 6
    if ((X > 2.6 || X < 0.05) && z > 0.27 && z < 0.35 && abs(yy) < 0.15) m = 8
    if (abs(yy) > 0.4 && z > 0.28 && z < 0.62) {
      for (const g of [0.76, 1.26, 1.8]) if (abs(X - g) < 0.009) m = 6
      if (abs(z - 0.545) < 0.014 && (abs(X - 0.92) < 0.06 || abs(X - 1.42) < 0.06)) m = 3
    }
  }
  const mir = rbox(X - 1.8, abs(yy) - 0.57, z - 0.66, 0.05, 0.05, 0.035, 0.02); if (mir < d) { d = mir; m = 0 }
  const t = wheel(X - wx, abs(yy) - 0.46, z - 0.2, 0.2, out); if (t < d) { d = t; m = out.m2 ?? 2 }
  out.m = m
  return d
}
const bus = front => (x, y, z, out) => {
  const X = front ? x : 4.2 - x, yy = y - 0.75
  if (X < -0.6 || X > 4.9 || abs(yy) > 1.4 || z > 2) return max(-X - 0.1, X - 4.3, abs(yy) - 0.85, z - 1.75, 0.1)
  let d = rbox(X - 2.1, yy, z - 0.86, 2.08, 0.7, 0.66, 0.11), m = z < 0.55 ? 9 : 0
  const wx = X < 2 ? 0.82 : 3.38
  d = smax(d, -max(Math.hypot(X - wx, z - 0.24) - 0.3, 0.45 - abs(yy)), 0.03)
  const side = abs(yy) > 0.66
  if (side && z > 0.82 && z < 1.32 && X > 0.2 && X < 3.95 && ((X - 0.2) % 0.62) > 0.05) m = 1
  if (side && yy > 0 && X > 3.3 && X < 3.36 && z > 0.3 && z < 1.35) m = 6
  if (!side && X > 4.1 && z > 0.72 && z < 1.34 && abs(yy) < 0.6 && abs(yy) > 0.012) m = 1
  if (!side && X < 0.1 && z > 0.9 && z < 1.3 && abs(yy) < 0.45) m = 1
  if (X > 4.1 && z > 0.42 && z < 0.55 && abs(yy) > 0.4) m = 4
  if (X < 0.1 && z > 0.42 && z < 0.56 && abs(yy) > 0.45) m = 5
  if ((X > 4.1 || X < 0.08) && z > 0.27 && z < 0.37) m = abs(yy) < 0.16 ? 8 : 6
  if (abs(z - 0.55) < 0.012) m = 3
  for (const g of [[1.1, 0.42, 0.3, 0.05], [2.7, 0.3, 0.26, 0.05]]) { const r = rbox(X - g[0], yy, z - 1.52 - g[3], g[1], g[2], g[3], 0.03); if (r < d) { d = r; m = 3 } }
  const t = wheel(X - wx, abs(yy) - 0.6, z - 0.24, 0.24, out); if (t < d) { d = t; m = out.m2 ?? 2 }
  out.m = m
  return d
}
const tor = (x, y, z, R, r) => Math.hypot(Math.hypot(x, z) - R, y) - r
const moto = front => (x, y, z, out) => {
  const X = front ? x : 1.8 - x, Y = y - 0.2; let d = 9, m = 0
  const add = (v, k) => { if (v < d) { d = v; m = k } }
  for (const w of [0.32, 1.48]) { add(tor(X - w, Y, z - 0.25, 0.2, 0.05), 2); add(cylY(X - w, Y, z - 0.25, 0.05, 0.05), 3); const a = Math.atan2(z - 0.25, X - w); if (Math.hypot(X - w, z - 0.25) < 0.19) add(max(abs(Math.sin(a * 5)) * Math.hypot(X - w, z - 0.25) / 5 - 0.008, abs(Y) - 0.012), 3) }
  add(rbox(X - 0.88, Y, z - 0.33, 0.17, 0.09, 0.13, 0.04), 3)
  add(cap(X, Y, z, 0.6, 0, 0.32, 1.2, 0, 0.62, 0.03), 6); add(cap(X, Y, z, 0.32, 0.07, 0.25, 0.8, 0.07, 0.3, 0.025), 6)
  add(smin(cap(X, Y, z, 0.88, 0, 0.62, 1.16, 0, 0.64, 0.1, 0.085), 9, 0.1), 0)
  add(rbox(X - 0.58, Y, z - 0.64, 0.33, 0.085, 0.045, 0.04), 7); add(rbox(X - 0.42, Y, z - 0.53, 0.2, 0.08, 0.05, 0.03), 0)
  for (const s of [-0.075, 0.075]) add(cap(X, Y, z, 1.48, s, 0.25, 1.26, s, 0.76, 0.02), 3)
  add(cap(X, Y, z, 1.22, -0.26, 0.86, 1.22, 0.26, 0.86, 0.018), 3); add(cap(X, abs(Y), z, 1.21, 0.17, 0.86, 1.2, 0.27, 0.855, 0.028), 6)
  add(cap(X, Y, z, 1.3, 0, 0.74, 1.38, 0, 0.73, 0.07, 0.075), X > 1.42 ? 4 : 6)
  add(rbox(X - 0.2, Y, z - 0.56, 0.05, 0.06, 0.03, 0.02), 5)
  add(cap(X, Y, z, 0.3, 0.1, 0.2, 0.95, 0.1, 0.2, 0.035), 3)
  const g = abs(tor(X - 1.48, Y, z - 0.25, 0.27, 0.0)) - 0.018; if (z > 0.38 && abs(Y) < 0.06) add(g + 0.004, 0)
  out.m = m
  return d
}
const bici = front => (x, y, z, out) => {
  const X = front ? x : 1.8 - x, Y = y - 0.2; let d = 9, m = 0
  const add = (v, k) => { if (v < d) { d = v; m = k } }, T = (a, b, r, k) => add(cap(X, Y, z, a[0], a[2] || 0, a[1], b[0], b[2] || 0, b[1], r), k)
  for (const w of [0.38, 1.42]) { const q = Math.hypot(X - w, z - 0.31); add(tor(X - w, Y, z - 0.31, 0.29, 0.018), 2); add(cylY(X - w, Y, z - 0.31, 0.025, 0.05), 3); if (q < 0.28) add(max(abs(Math.sin(Math.atan2(z - 0.31, X - w) * 6)) * q / 6 - 0.005, abs(Y) - 0.008), 3) }
  T([0.38, 0.31], [0.82, 0.29], 0.018, 0); T([0.82, 0.29], [1.27, 0.68], 0.024, 0); T([0.68, 0.72], [1.25, 0.74], 0.02, 0); T([0.82, 0.29], [0.66, 0.8], 0.02, 0); T([0.38, 0.31], [0.68, 0.72], 0.014, 0); T([1.42, 0.31], [1.24, 0.84], 0.018, 3)
  T([1.24, 0.86, -0.22], [1.24, 0.86, 0.22], 0.016, 3); T([1.22, 0.86, -0.27], [1.22, 0.86, -0.18], 0.026, 6); T([1.22, 0.86, 0.18], [1.22, 0.86, 0.27], 0.026, 6)
  add(rbox(X - 0.65, Y, z - 0.83, 0.13, 0.055, 0.028, 0.026), 7); T([0.82, 0.29, 0.05], [0.94, 0.18, 0.08], 0.014, 3); add(cylY(X - 0.82, Y - 0.05, z - 0.29, 0.07, 0.008), 3); add(rbox(X - 0.94, Y - 0.12, z - 0.18, 0.05, 0.04, 0.012, 0.01), 6)
  out.m = m
  return d
}
for (const [s, f] of [['_a', true], ['_b', false]]) {
  render('', car(f), 90, 66, 30, 32, [['v_carro_rojo' + s, 'a8241c'], ['v_carro_azul' + s, '2f5f92'], ['v_carro_blanco' + s, 'dedcd4'], ['v_carro' + s, '2f8a82']], { w: 2.7, d: 1.2 }, f)
  render('', bus(f), 116, 100, 36, 46, [['v_guagua' + s, 'e6b23a', '2f6f68']], { w: 4.2, d: 1.5 }, f)
  render('', moto(f), 60, 48, 16, 28, [['v_motor' + s, 'b3271d'], ...(f ? [['motor_est', '2f5a94']] : [])], { w: 1.8, d: 0.4 }, f)
  render('', bici(f), 60, 48, 16, 28, [['v_bicicleta' + s, 'c8461f'], ...(f ? [['bici_exp', 'c8461f']] : [])], { w: 1.8, d: 0.4 }, f)
}
const C = car(true); render('', (x, y, z, o) => C(x - 0.12, y - 0.35, z, o), 90, 66, 34, 28, [['carro_est', 'a8241c']], { w: 3, d: 2 }, true)
for (const [f, w, d] of [['motor_est', 2, 1], ['bici_exp', 2, 1]]) { // casilla completa para los estacionados
  const p = path.join(TMP, 'p_' + f + '.raw'), b = fs.readFileSync(p), n = b.readUInt32LE(0), h = JSON.parse(b.subarray(4, 4 + n))
  h.w = w; h.d = d; h.ox -= (0.1 - 0.3) * 16; h.oy -= (0.1 + 0.3) * 8 // desplazado a (0.1, 0.3)
  const j = Buffer.from(JSON.stringify(h)), l = Buffer.alloc(4); l.writeUInt32LE(j.length); fs.writeFileSync(p, Buffer.concat([l, j, b.subarray(4 + n)]))
}
console.log('vehiculos OK')
