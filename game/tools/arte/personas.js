// Personas originales modeladas en 3D. Genera capas por prenda, tono y peinado que el juego combina.
// Uso: node personas.js cuerpo|pelo|retrato   (sin argumento, todo)
const { fs, path, GAME, png, hex, mix, sm, h2, vn } = require('./comun.js')
const { smin, smax, ell, rbox, cap, trace, ISO } = require('./sdf.js')
const abs = Math.abs, max = Math.max, min = Math.min, len = Math.hypot
const SKINS = 'f0c8a2 dca67c c48a5a a56c42 7d4c30 57341f'.split(' ').map(hex), HAIRS = '1c1514 3d2519 6a3e22 a67a3c 9c9895 7c3450 2c5478'.split(' ').map(hex)
const SHIRTS = '2f8c80 cf4c2a e6e2d8 d98f34 3c64a0 c24c78 6a52ac 65883f 303238 b23c38'.split(' ').map(hex), PANTS = '33496f 45454d 80633f 625236 292a34 8f4736'.split(' ').map(hex)
const STY = ['corto', 'degradado', 'afro', 'rizos', 'trenzas', 'largo', 'mono', 'corto_l', 'gorra']
// --- cabeza en su propio espacio: x al frente, y a la izquierda, z arriba, media altura = 1 ---
const skull = (x, y, z) => smin(ell(x + 0.08, y, z - 0.22, 0.82, 0.68, 0.8), ell(x - 0.1, y, z + 0.4, 0.56, 0.48, 0.58), 0.34)
function face(x, y, z, o, mood, gaze) { // piel, ojos y boca. materiales: 0 piel 5 iris 6 blanco 7 labios 8 cejas 10 dientes 11 pupila
  let d = skull(x, y, z), m = 0; const ay = abs(y)
  if (d > 0.6) { o.m = 0; return d }
  d = smin(d, ell(x - 0.46, ay - 0.34, z + 0.2, 0.24, 0.2, 0.2), 0.2)            // pómulos
  d = smin(d, ell(x - 0.62, ay - 0.24, z - 0.31, 0.15, 0.26, 0.09), 0.14)          // arco de las cejas
  d = smax(d, -ell(x - 0.88, ay - 0.27, z - 0.1, 0.2, 0.2, 0.13), 0.12)            // cuencas
  d = smin(d, cap(x, y, z, 0.68, 0, 0.2, 0.84, 0, -0.14, 0.055, 0.085), 0.1)          // nariz
  d = smin(d, ell(x - 0.8, ay - 0.095, z + 0.19, 0.085, 0.065, 0.065), 0.06)
  d = smax(d, -ell(x - 0.86, ay - 0.06, z + 0.27, 0.05, 0.035, 0.03), 0.03)
  const zs = z + (mood === 'feliz' ? -0.95 : mood === 'triste' ? 0.45 : -0.5) * y * y
  d = smin(d, ell(x - 0.6, y, z + 0.5, 0.13, 0.27, 0.15), 0.1)
  d = smin(d, ell(x - 0.02, ay - 0.69, z - 0.02, 0.13, 0.06, 0.2), 0.04)            // orejas
  d = smax(d, -ell(x - 0.05, ay - 0.75, z - 0.03, 0.06, 0.035, 0.11), 0.03)
  d = smin(d, cap(x, y, z, -0.18, 0, -0.55, -0.3, 0, -1.7, 0.36, 0.42), 0.1)       // cuello
  // párpados y globo ocular
  const ex = x - 0.53, ey = ay - 0.27, ez = z - 0.08, eb = len(ex, ey, ez) - 0.158, open = mood === 'feliz' ? 0.065 : 0.085
  const lid = max(len(ex, ey, ez) - 0.18, -max(ez - open - 0.02 * (0.2 - ey), -ez - open * 0.8)); d = smin(d, lid, 0.02)
  if (eb < d) { d = eb; const s = Math.sign(y) || 1, g = (ex * gaze[0] + (ey * s) * gaze[1] + ez * gaze[2]) / 0.158; m = g > 0.975 ? 11 : g > 0.905 ? 5 : 6 }
  const w = mood === 'feliz' ? 0.27 : 0.21, up = ell(x - 0.685, y, zs + 0.445, 0.085, w, 0.05), lo = ell(x - 0.68, y, zs + 0.555, 0.09, w * 0.86, 0.062)
  if (mood === 'feliz') { const t = ell(x - 0.695, y, zs + 0.5, 0.075, w * 0.8, 0.045); if (t < d) { d = t; m = 10 } }
  if (up < d) { d = up; m = 7 } if (lo < d) { d = lo; m = 7 }
  const br = z - 0.335 - 0.2 * min(ay - 0.11, 0.2) + 0.35 * max(0, ay - 0.34) - (mood === 'triste' ? 0.07 - 0.35 * (ay - 0.11) : mood === 'feliz' ? 0.03 : 0)
  if (ay > 0.11 && ay < 0.45 && abs(br) < 0.04 - 0.03 * sm(0.3, 0.46, ay) && x > 0.4 && d < 0.02) m = 8
  o.m = m; return d
}
const line = x => max(-0.55, x < 0.55 ? 0.6 - 1.05 * (0.55 - x) : 0.6)
function hair(st, x, y, z) {
  const sk = ell(x + 0.08, y, z - 0.22, 0.82, 0.68, 0.8), ay = abs(y), ln = (line(x) - z) * 0.7
  const R = 0.05 * (vn(y * 16 + 90, x * 5 + z * 5 + 90, 9999, 2) - 0.5)
  const curl = (f, a) => a * (vn(x * f + 90, y * f + 90, 9999, 4) + vn(y * f + 60, z * f + 90, 9999, 5) + vn(z * f + 70, x * f + 60, 9999, 6) - 1.5)
  switch (st) {
    case 'corto': return smax(sk - 0.05 - 0.07 * sm(0.3, 0.9, z) + R + curl(12, 0.02), ln + 0.05, 0.04)
    case 'degradado': return smax(sk - 0.02 - 0.09 * sm(0.35, 0.75, z) + curl(14, 0.02), max(ln, (0.05 - z) * 0.7), 0.04)
    case 'afro': return smax(ell(x + 0.16, y, z - 0.5, 1.12, 1.12, 1.05) + curl(9, 0.09), max((0.62 - z) * 0.8 - max(0, 0.42 - x) * 1.6, -0.45 - z), 0.12)
    case 'rizos': return smax(sk - 0.2 + curl(6.5, 0.15), max((line(x - 0.04) - 0.1 - z) * 0.7, -0.75 - z), 0.06)
    case 'trenzas': { let d = smax(sk - 0.05 + 0.03 * abs(Math.sin(y * 17)), ln, 0.03); for (let i = 0; i < 7; i++) { const a = 1.55 + i * 0.53, px = Math.cos(a) * 0.72 - 0.12, py = Math.sin(a) * 0.72; d = min(d, cap(x, y, z, px, py, 0.1, px * 1.05 - 0.05, py * 1.08, -1.35, 0.085 + 0.022 * Math.sin(z * 26), 0.06)) } return d }
    case 'largo': case 'corto_l': { const b = st === 'largo' ? -1.55 : -0.72, tp = smax(sk - 0.13 + R, ln - 0.05, 0.05), wv = 0.05 * Math.sin(z * 5 + y * 3)
      const bk = smax(ell(x + 0.36 + wv, y, z + 0.1, 0.55, 0.8 + 0.05 * Math.sin(z * 4), 1.9) + R, max(b - z, z - 0.55, x - 0.16 + 0.3 * max(0, -z) * 0.4), 0.12); return smin(tp, bk, 0.1) }
    case 'mono': return min(smax(sk - 0.07 + R, ln, 0.04), ell(x + 0.45, y, z - 1.08, 0.36, 0.36, 0.32) + 0.04 * Math.sin(Math.atan2(y, x + 0.45) * 5 + z * 9))
    case 'gorra': return smax(sk - 0.05 + R, max((-0.45 - z), z - 0.3, x - 0.12), 0.04)
  }
  return 9
}
const hat = (x, y, z) => min(smax(ell(x + 0.08, y, z - 0.3, 0.92, 0.79, 0.86), (0.42 - z), 0.04), smax(ell(x - 0.75, y, z - 0.44 - 0.12 * y * y * -1, 0.68, 0.6, 0.6), abs(z - 0.46 + 0.16 * y * y + 0.06 * (x - 0.6)) - 0.028, 0.02) + (x < 0.4 ? 9 : 0), len(x + 0.1, y, z - 1.16) - 0.07)
const beard = (x, y, z) => { const b = smax(skull(x, y, z) - 0.065 + 0.03 * (vn(y * 14 + 60, z * 14 + x * 9 + 60, 9999, 8)), max((z + 0.28 - 0.5 * max(0, 0.45 - x)) * 0.8, 0.02 - x), 0.05); return max(b, -ell(x - 0.75, y, z + 0.5, 0.3, 0.2, 0.085)) }
const glass = (x, y, z) => { const ay = abs(y), q = len(ay - 0.27, (z - 0.07) * 1.15); return min(len(q - 0.2, x - 0.83 + 0.25 * ay * ay) - 0.026, cap(x, ay, z, 0.84, 0, 0.12, 0.82, 0.08, 0.12, 0.022), cap(x, ay, z, 0.78, 0.46, 0.1, 0.0, 0.74, 0.12, 0.022)) }
// --- cuerpo, metros: x al frente ---
const HZ = 1.585, HS = 0.128
function pose(f) { // 0 quieto, 1..8 pasos, 9 montado
  if (f === 9) return { bob: 0, th: [1.25, 1.25], kn: [1.35, 1.35], ar: [0.95, 0.95], el: [0.25, 0.25] }
  if (f === 0) return { bob: 0, th: [0.02, -0.02], kn: [0.04, 0.04], ar: [0.03, -0.02], el: [0.16, 0.16] }
  const p = (f - 1) / 8 * Math.PI * 2, s = a => Math.sin(a)
  return { bob: Math.round((0.012 * Math.cos(p * 2)) * 60) / 60, th: [0.46 * s(p), 0.46 * s(p + Math.PI)], kn: [0.12 + 0.75 * max(0, Math.cos(p)), 0.12 + 0.75 * max(0, -Math.cos(p))], ar: [-0.42 * s(p), 0.42 * s(p)], el: [0.35, 0.35] }
}
function body(f, dress) {
  const P = pose(f), J = []
  for (let i = 0; i < 2; i++) {
    const s = i ? -1 : 1, hx = 0, hz = 0.9 + P.bob, a = P.th[i], b = a - P.kn[i], kx = hx + Math.sin(a) * 0.42, kz = hz - Math.cos(a) * 0.42, ax = kx + Math.sin(b) * 0.4, az = kz - Math.cos(b) * 0.4
    const ey = s * 0.235, sa = P.ar[i], sz = 1.37 + P.bob, ex = Math.sin(sa) * 0.27, ez = sz - Math.cos(sa) * 0.27, fa = sa + P.el[i], wx = ex + Math.sin(fa) * 0.23, wz = ez - Math.cos(fa) * 0.23
    J.push({ s, hz, kx, kz, ax, az, b, ey, sz, ex, ez, wx, wz })
  }
  return (x, y, z, o) => {
    let d = 9, m = 0; const add = (v, k) => { if (v < d) { d = v; m = k } }, bz = z - P.bob
    // torso y ropa
    let t = smin(ell(x + 0.005, y, bz - 1.24, 0.118, 0.178, 0.27), ell(x, y, bz - 1.03, 0.108, 0.15, 0.17), 0.1)
    t = smin(t, cap(x, abs(y), bz, -0.01, 0.05, 1.41, -0.01, 0.165, 1.365, 0.058, 0.062), 0.06)
    t += 0.004 * Math.sin(bz * 42 + y * 12) * sm(1.2, 0.95, bz)
    for (const j of J) { const mx = j.ex * 0.62, mz = j.sz + (j.ez - j.sz) * 0.62; t = smin(t, cap(x, y, z, 0, j.s * 0.185, j.sz, mx, j.s * 0.225, mz, 0.056, 0.058), 0.03) }
    if (dress) { const u = sm(1.05, 0.52, bz), r = 0.125 + 0.13 * u, a = Math.atan2(y, x); t = smin(t, max((len(x / 0.86, y) - r - 0.012 * u * Math.sin(a * 9)) * 0.8, bz - 1.1, 0.52 - bz), 0.05) }
    else t = max(t, 0.9 - bz)
    add(t, 1)
    for (const j of J) {
      add(cap(x, y, z, j.ex * 0.5, j.s * 0.215, j.sz + (j.ez - j.sz) * 0.5, j.ex, j.ey, j.ez, 0.042, 0.037), 0)
      add(smin(cap(x, y, z, j.ex, j.ey, j.ez, j.wx, j.s * 0.225, j.wz, 0.037, 0.027), ell(x - j.wx - 0.012, y - j.s * 0.222, z - j.wz + 0.055, 0.035, 0.022, 0.058), 0.03), 0)
      const hy = j.s * 0.085, L = dress ? 0 : 2, w = dress ? 0.82 : 1
      add(smin(cap(x, y, z, 0, hy, j.hz, j.kx, hy, j.kz, 0.082 * w, 0.06 * w), cap(x, y, z, j.kx, hy, j.kz, j.ax, hy, j.az + (dress ? 0 : 0.02), 0.06 * w, dress ? 0.034 : 0.052), 0.04) + (dress ? 0 : 0.003 * Math.sin(z * 55)), L)
      // zapato girado con la pierna
      const c = Math.cos(j.b), s = Math.sin(j.b), fx = x - j.ax, fz = z - j.az, u = fx * c + fz * s, v = -fx * s + fz * c
      const sh = smin(ell(u - 0.055, y - hy, v + 0.045, 0.12, 0.046, 0.045), ell(u, y - hy, v + 0.02, 0.05, 0.046, 0.06), 0.03); add(max(sh, -v - 0.078), v < -0.058 ? 13 : 3)
    }
    if (!dress) { const p = ell(x, y, z - 0.92 - P.bob, 0.108, 0.158, 0.115); add(p, bz > 0.885 && bz < 0.915 ? 9 : 2) }
    const h = face(x / HS - 0.12, y / HS, (z - HZ - P.bob) / HS, o, '', [0.94, 0, -0.1]) * HS; if (h < d) { d = h; m = o.m }
    o.m = m; return d
  }
}
const FIXC = { 5: hex('3a2214'), 6: hex('efe9e0'), 7: null, 8: null, 9: hex('2c211a'), 10: hex('f7f2e8'), 11: hex('0e0a09'), 13: hex('d8d4ca') }
const tint = (c, l) => [c[0] * l, c[1] * l, c[2] * (l * 0.88 + 0.12 * Math.min(l, 1))]
const over = (a, ab, n) => { const o = Buffer.alloc(n * 4); for (let p = 0; p < n; p++) { const c = a[p * 4 + 3]; if (!c) continue; for (let q = 0; q < 3; q++) o[p * 4 + q] = max(0, min(255, a[p * 4 + q] / c)); o[p * 4 + 3] = min(255, ab(p) * 255) } return o }
const DIR = path.join(GAME, 'assets/personas'); fs.mkdirSync(DIR, { recursive: true })
const S = 4, SS = 3, W = 24, H = 36, CO = 10
// giro del modelo dentro de la cámara isométrica y escala metros -> casillas
const K = 0.86, turn = (map, ang, bz = 0) => { const c = Math.cos(ang), s = Math.sin(ang); return (x, y, z, o) => { const X = x / K, Y = y / K; return map(X * c + Y * s, -X * s + Y * c, z / K - bz, o) * K } }
const ANG = [0.42, -Math.PI / 2 - 0.42] // de frente hacia la derecha; de espaldas hacia la derecha
const OX = 12, OY = 34
function acc(n) { return { a: new Float32Array(n * 4) } }
function frame(map, ox, oy, visit, W_ = W, H_ = H, cam = ISO, o = {}) { trace(map, W_, H_, S, SS, ox, oy, cam, visit, { eps: 0.002, step: 0.75, ...o }) }
function cuerpo() {
  const n = W * CO * S * H * 2 * S
  for (const dress of [false, true]) {
    const raw = [] // [píxel, material, luz, brillo]
    for (let r = 0; r < 2; r++) for (let f = 0; f < CO; f++) frame(turn(body(f, dress), ANG[r]), OX, OY, (p, m, l, x, y, z, nn, sp) => {
      const i = p % (W * S), j = p / (W * S) | 0; raw.push((r * H * S + j) * W * CO * S + f * W * S + i, m, l, sp)
    })
    const G = m => m === 1 ? 1 : (m === 2 || m === 3 || m === 9 || m === 13) ? 2 : 0
    const cov = [0, 1, 2].map(() => new Float32Array(n)); for (let q = 0; q < raw.length; q += 4) cov[G(raw[q + 1])][raw[q]] += 1 / SS / SS
    // orden de dibujo: piel, pantalón, camisa; cada capa se normaliza por lo que tapan las de encima
    const al = [p => cov[0][p] / max(1e-4, 1 - cov[1][p] - cov[2][p]), p => cov[1][p], p => cov[2][p] / max(1e-4, 1 - cov[1][p])]
    const lay = (g, name, col) => { const a = new Float32Array(n * 4); for (let q = 0; q < raw.length; q += 4) { const m = raw[q + 1]; if (G(m) !== g) continue; const c = tint(col(m), raw[q + 2]), s = Math.pow(raw[q + 3], 30) * (g === 0 ? 22 : 6), p = raw[q] * 4; for (let k = 0; k < 3; k++) a[p + k] += c[k] + s; a[p + 3]++ } png(`personas/${name}.png`, W * CO * S, H * 2 * S, over(a, al[g], n)) }
    const D = dress ? 'v' : 'n'
    SKINS.forEach((s, i) => lay(0, `piel_${D}${i}`, m => m === 7 ? mix(s, hex('8c3a34'), 0.5) : m === 8 ? hex('241814') : FIXC[m] || s))
    SHIRTS.forEach((s, i) => lay(1, `camisa_${D}${i}`, () => s))
    ;(dress ? [PANTS[0]] : PANTS).forEach((s, i) => lay(2, `pantalon_${D}${i}`, m => m === 13 ? hex('d8d4ca') : m === 3 ? hex(i === 4 ? '4a3022' : 'c9c4b8') : m === 9 ? hex('2c211a') : s))
  }
  console.log('cuerpo OK')
}
const headMap = (fn, mat, mask) => (x, y, z, o) => { const X = x / HS - 0.12, Y = y / HS, Z = (z - HZ) / HS; const d = fn(X, Y, Z) * HS * 0.8, b = mask(x, y, z, X, Y, Z, o); if (d < b) { o.m = mat; return d } o.m = 0; return b }
const bodyMask = (x, y, z, X, Y, Z, o) => min(face(X, Y, Z, o, '', [1, 0, 0]) * HS, cap(x, abs(y), z, 0, 0, 1.38, 0, 0.17, 1.36, 0.085, 0.06), ell(x, y, z - 1.2, 0.12, 0.18, 0.3))
function capas(list, W_, H_, ox, oy, cam, views, mask, out, opt, bobs) {
  for (const [name, fn, cols, gloss] of list) {
    const n = W_ * S * H_ * S, V = views.map(v => { const raw = []; frame(v(headMap2(fn, mask)), ox, oy, (p, m, l, x, y, z, nn, sp) => { if (m === 99) raw.push(p, l, sp) }, W_, H_, cam, opt); return raw })
    cols.forEach((c, i) => out(name + i, V.map(raw => { const a = new Float32Array(n * 4); for (let q = 0; q < raw.length; q += 3) { const k = tint(c, raw[q + 1] * 0.9 + 0.16), s = Math.pow(raw[q + 2], 14) * gloss, p = raw[q] * 4; for (let e = 0; e < 3; e++) a[p + e] += k[e] + s; a[p + 3]++ } const cv = p => a[p * 4 + 3] / SS / SS; return over(a, cv, n) })))
  }
}
let headMap2 = (fn, mask) => headMap(fn, 99, mask)
const LISTA = () => [...STY.map(s => ['pelo_' + s + '_', (x, y, z) => hair(s, x, y, z), HAIRS, s === 'afro' || s === 'rizos' || s === 'degradado' ? 10 : 34]), ['barba_', beard, HAIRS, 6], ['lentes_', glass, [hex('1d1c20')], 90]]
const CAPC = SHIRTS.map((c, i) => i === 2 ? hex('b23c38') : c.map(v => v * 0.85))
function pelo() {
  const list = [...LISTA(), ['gorra_', hat, CAPC, 10]]
  capas(list, W, H, OX, OY, ISO, ANG.map(a => m => turn(m, a)), bodyMask, (name, V) => {
    const w = W * S, h = H * S, o = Buffer.alloc(w * CO * h * 2 * 4) // se repite en cada fotograma con su vaivén
    for (let r = 0; r < 2; r++) for (let f = 0; f < CO; f++) { const dy = -Math.round(pose(f).bob * K * 19.6 * S); for (let j = 0; j < h; j++) { const t = j + dy; if (t < 0 || t >= h) continue; V[r].copy(o, ((r * h + t) * w * CO + f * w) * 4, j * w * 4, (j + 1) * w * 4) } }
    png(`personas/${name}.png`, w * CO, h * 2, o)
  }, {})
  console.log('pelo OK')
}
// --- retratos: misma cabeza, de cerca ---
const RS = 56, az = 0.42, el = 0.06, ZM = 14.6
const fw = [Math.cos(el) * Math.cos(az), -Math.cos(el) * Math.sin(az), Math.sin(el)], rt = [Math.sin(az), Math.cos(az), 0], up = [-Math.sin(el) * Math.cos(az), Math.sin(el) * Math.sin(az), Math.cos(el)]
const CAM = { d: fw.map(v => -v), o: (u, v) => { const a = u / ZM, b = -v / ZM; return [0, 1, 2].map(i => fw[i] * 5 + rt[i] * a + up[i] * b) } }
const SUN = (() => { const v = [0.62, 0.42 - 0.95, 0.62], n = len(...v); return v.map(q => q / n) })()
const RO = { eps: 0.004, step: 0.7, sun: SUN, scale: 6, far: 9 }
const bust = dress => (x, y, z) => { let t = smin(ell(x + 0.35, y, z + 2.6, 0.85, 1.75, 1.0), cap(x, abs(y), z, -0.3, 0.3, -1.62, -0.35, 1.45, -2.05, 0.3, 0.42), 0.35); t = smax(t, -ell(x - (dress ? 0.25 : 0.12), y, z + 1.42, dress ? 0.75 : 0.62, dress ? 0.62 : 0.5, dress ? 0.55 : 0.34), 0.06); return t + 0.012 * Math.sin(y * 9 + z * 5) }
function retrato() {
  const n = RS * S * RS * S, OXr = 28.5, OYr = 24.5, G = [fw[0], fw[1], fw[2]]
  const chest = (x, y, z) => smin(cap(x, y, z, -0.3, 0, -1.5, -0.3, 0, -2.6, 0.42, 0.74), ell(x + 0.35, y, z + 2.7, 0.72, 1.5, 0.94), 0.3)
  for (const mood of ['', 'feliz', 'triste']) {
    const raw = []
    frame((x, y, z, o) => { const f = face(x, y, z, o, mood, G), c = chest(x, y, z); if (c < f) { o.m = 0; return smin(f, c, 0.1) } return o.m === 0 ? smin(f, c, 0.1) : f }, OXr, OYr, (p, m, l, x, y, z, nn, sp) => raw.push(p, m, l, sp, x, y, z), RS, RS, CAM, RO)
    SKINS.forEach((s, i) => { const a = new Float32Array(n * 4); for (let q = 0; q < raw.length; q += 7) { const m = raw[q + 1], X = raw[q + 4], Y = abs(raw[q + 5]), Z = raw[q + 6]; let c = m === 7 ? mix(s, hex('97403a'), 0.45) : m === 8 ? mix(s, hex('1d1311'), 0.85) : FIXC[m] || s; if (m === 0) { c = mix(c, mix(s, hex('c4483a'), 0.4), 0.4 * sm(0.3, 0, len(Y - 0.36, Z + 0.18)) * (X > 0.2 ? 1 : 0)); c = c.map(v => v * (0.97 + 0.06 * vn(Y * 22 + 50, Z * 22 + 50, 9999, 3))) } const k = tint(c, raw[q + 2] * 0.82 + 0.24), g = Math.pow(raw[q + 3], m === 5 || m === 11 || m === 6 ? 90 : 22) * (m === 5 || m === 11 || m === 6 ? 230 : m === 7 ? 40 : 26), p = raw[q] * 4; for (let e = 0; e < 3; e++) a[p + e] += k[e] + g; a[p + 3]++ } png(`personas/r_piel_${mood}${i}.png`, RS * S, RS * S, over(a, p => a[p * 4 + 3] / SS / SS, n)) })
  }
  headMap2 = (fn, mask) => (x, y, z, o) => { const d = fn(x, y, z) * 0.8, b = mask(x, y, z, o); if (d < b) { o.m = 99; return d } o.m = 0; return b }
  const one = (name, V) => png(`personas/r_${name}.png`, RS * S, RS * S, V[0]), mk = (x, y, z, o) => min(face(x, y, z, o, '', G), chest(x, y, z)), id = [m => m]
  capas([['camisa_n', bust(false), SHIRTS, 5], ['camisa_v', bust(true), SHIRTS, 5]], RS, RS, OXr, OYr, CAM, id, mk, one, RO)
  capas([...LISTA(), ['gorra_', hat, CAPC, 8]], RS, RS, OXr, OYr, CAM, id, (x, y, z, o) => min(mk(x, y, z, o), bust(false)(x, y, z)), one, RO)
  console.log('retrato OK')
}
const q = process.argv[2]
if (!q || q === 'cuerpo') cuerpo(); if (!q || q === 'pelo') pelo(); if (!q || q === 'retrato') retrato()
