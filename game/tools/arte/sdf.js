// Trazador de volúmenes (campos de distancia) con la misma cámara y el mismo sol que el resto del arte.
const { L, ZU } = require('./luz.js')
const len = Math.hypot, max = Math.max, min = Math.min, abs = Math.abs
const smin = (a, b, k) => { const h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * 0.25 }
const smax = (a, b, k) => -smin(-a, -b, k)
const ell = (x, y, z, a, b, c) => { const k0 = len(x / a, y / b, z / c), k1 = len(x / a / a, y / b / b, z / c / c); return k1 < 1e-9 ? -min(a, b, c) : k0 * (k0 - 1) / k1 }
const rbox = (x, y, z, a, b, c, r) => { const u = abs(x) - a + r, v = abs(y) - b + r, w = abs(z) - c + r; return len(max(u, 0), max(v, 0), max(w, 0)) + min(max(u, v, w), 0) - r }
const cap = (x, y, z, ax, ay, az, bx, by, bz, r1, r2 = r1) => { const dx = bx - ax, dy = by - ay, dz = bz - az, px = x - ax, py = y - ay, pz = z - az; const t = min(1, max(0, (px * dx + py * dy + pz * dz) / (dx * dx + dy * dy + dz * dz))); return len(px - dx * t, py - dy * t, pz - dz * t) - r1 - (r2 - r1) * t }
const cylY = (x, y, z, r, h) => { const u = len(x, z) - r, v = abs(y) - h; return min(max(u, v), 0) + len(max(u, 0), max(v, 0)) }
const ISO = { d: [-1, -1, -16 / ZU], o: (u, v) => { const a = u / 16, b = 7; return [(a + b) / 2, (b - a) / 2, (b * 8 - v) / ZU] } }
{ const n = len(...ISO.d); ISO.d = ISO.d.map(v => v / n) }
// map(x,y,z,out) devuelve distancia y deja out.m = material. shade(m,p,n,luz) -> color final
function trace(map, W, H, S, ss, ox, oy, cam, visit, o = {}) {
  const out = { m: 0 }, D = cam.d, e = o.eps || 0.0015, far = o.far || 14, sun = o.sun || L, step = o.step || 0.85
  for (let j = 0; j < H * S; j++) for (let i = 0; i < W * S; i++) for (let s = 0; s < ss * ss; s++) {
    const u = (i + (s % ss + 0.5) / ss) / S - ox, v = (j + (Math.floor(s / ss) + 0.5) / ss) / S - oy, p = cam.o(u, v)
    let t = 0, hit = false
    for (let k = 0; k < 110 && t < far; k++) {
      const d = map(p[0] + D[0] * t, p[1] + D[1] * t, p[2] + D[2] * t, out)
      if (d < e) { hit = true; break }
      t += d * step
    }
    if (!hit) continue
    const m = out.m, x = p[0] + D[0] * t, y = p[1] + D[1] * t, z = p[2] + D[2] * t, q = e * 1.5
    let nx = map(x + q, y, z, out) - map(x - q, y, z, out), ny = map(x, y + q, z, out) - map(x, y - q, z, out), nz = map(x, y, z + q, out) - map(x, y, z - q, out)
    const nl = len(nx, ny, nz) || 1; nx /= nl; ny /= nl; nz /= nl
    const R = o.scale || 1
    let ao = 0
    for (let k = 1; k < 5; k++) { const h = 0.028 * k * k * 0.6 * R; ao += max(0, h - map(x + nx * h, y + ny * h, z + nz * h, out)) / (0.028 * R) / (1 << k) }
    ao = max(0.25, 1 - ao * 0.75)
    const nd = max(0, nx * sun[0] + ny * sun[1] + nz * sun[2])
    let sh = 1
    if (nd > 0) for (let l = 0.02 * R; l < 1.6 * R && sh > 0.02;) { const d = map(x + nx * e * 4 + sun[0] * l, y + ny * e * 4 + sun[1] * l, z + nz * e * 4 + sun[2] * l, out); sh = min(sh, max(0, 10 * d / l)); l += max(0.012 * R, d * 0.9) }
    const amb = 0.5 + 0.14 * nz + 0.06 * -(D[0] * nx + D[1] * ny)
    const hx = sun[0] - D[0], hy = sun[1] - D[1], hz = sun[2] - D[2], hl = len(hx, hy, hz)
    visit(j * W * S + i, m, amb * ao + 0.58 * nd * sh, x, y, z, [nx, ny, nz], max(0, (nx * hx + ny * hy + nz * hz) / hl) * (nd > 0 ? sh : 0), ao)
  }
}
module.exports = { smin, smax, ell, rbox, cap, cylY, trace, ISO }
