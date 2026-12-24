// Segunda etapa: sol, sombras propias y proyectadas, oclusión ambiental y empaquetado.
const { fs, path, GAME, TMP, png, raw, h2, sm } = require('./comun.js')
const S = 4, ZU = 19.6 // píxeles verticales por casilla
let L = [-0.42, 0.52, 0.745]; { const n = Math.hypot(...L); L = L.map(v => v / n) }
const DIRS = Array.from({ length: 28 }, (_, i) => { const z = 1 - 2 * (i + 0.5) / 28, r = Math.sqrt(1 - z * z), a = i * 2.39996; return [r * Math.cos(a), r * Math.sin(a), z, 0.12 + 0.88 * ((i * 7) % 28) / 28] })
// normales por cara para descartar la mitad trasera
const N = [[0, 1, 0], [1, 0, 0], [0, 0, 1]]

function light(o, sun) {
  const { iw, ih, ox, oy, rgba, pos } = o, n = iw * ih
  const ao = new Float32Array(n).fill(1), sh = new Float32Array(n).fill(1)
  const probe = (x, y, z, self, thick) => {
    const i = Math.floor((ox + (x - y) * 16) * S), j = Math.floor((oy + (x + y) * 8 - z) * S)
    if (i < 0 || j < 0 || i >= iw || j >= ih) return 0
    const k = (j * iw + i) * 4
    if (pos[k] < -900) return 0
    const d = pos[k] + pos[k + 1] - (x + y)
    return d > self && d < thick ? 1 : 0
  }
  for (let j = 0; j < ih; j++) for (let i = 0; i < iw; i++) {
    const p = j * iw + i, k = p * 4
    if (rgba[k + 3] < 8 || pos[k] < -900) continue
    const x = pos[k], y = pos[k + 1], z = pos[k + 2], f = pos[k + 3], rot = h2(i & 3, j & 3), nn = N[f]
    let occ = 0, tot = 0
    for (let d = 0; d < 28; d++) {
      const q = DIRS[d]
      if (nn && q[0] * nn[0] + q[1] * nn[1] + q[2] * nn[2] < 0.08) continue
      for (const R of [0.35, 1.3]) {
        const r = R * (q[3] * 0.6 + rot * 0.4), zz = z + q[2] * r * ZU
        tot++
        if (zz < 0 && z > -0.5) occ += 0.8
        else occ += probe(x + q[0] * r, y + q[1] * r, zz, 0.05, 0.4 + R * 1.2)
      }
    }
    ao[p] = 1 - (nn ? 1 : 0.8) * occ / Math.max(1, tot)
    if (sun && f !== 1) {
      let s = 0
      for (let t = 0.06 + rot * 0.06; t < 3.2 && !s; t += 0.075) s = probe(x + L[0] * t, y + L[1] * t, z + L[2] * t * ZU, 0.06, 5)
      sh[p] = 1 - s
    }
  }
  const blur = (a, r) => { // promedio local que respeta saltos de profundidad
    const b = new Float32Array(n)
    for (let j = 0; j < ih; j++) for (let i = 0; i < iw; i++) {
      const p = j * iw + i, k = p * 4
      if (pos[k] < -900) { b[p] = a[p]; continue }
      let s = 0, w = 0
      for (let v = -r; v <= r; v++) for (let u = -r; u <= r; u++) {
        const x = i + u, y = j + v
        if (x < 0 || y < 0 || x >= iw || y >= ih) continue
        const q = y * iw + x, m = q * 4
        if (Math.abs(pos[m] - pos[k]) + Math.abs(pos[m + 1] - pos[k + 1]) > 0.25 || pos[m + 3] !== pos[k + 3]) continue
        s += a[q]; w++
      }
      b[p] = w ? s / w : a[p]
    }
    return b
  }
  const A = blur(ao, 2), H = sun ? blur(sh, 2) : sh
  for (let p = 0; p < n; p++) {
    const k = p * 4
    if (!rgba[k + 3]) continue
    const g = rgba[k] * 0.3 + rgba[k + 1] * 0.59 + rgba[k + 2] * 0.11
    for (let q = 0; q < 3; q++) rgba[k + q] = g + (rgba[k + q] - g) * 0.88 // colores de pintura vieja, no de plástico
    const a = 0.42 + 0.63 * Math.pow(A[p], 1.15), s = H[p]
    rgba[k] = Math.min(255, rgba[k] * a * (0.56 + 0.47 * s))
    rgba[k + 1] = Math.min(255, rgba[k + 1] * a * (0.61 + 0.41 * s))
    rgba[k + 2] = Math.min(255, rgba[k + 2] * a * (0.74 + 0.25 * s))
  }
  smooth(o)
}
function smooth(o) { // suaviza el borde del recorte
  const { iw, ih, rgba } = o, al = new Uint8Array(iw * ih).map((_, p) => rgba[p * 4 + 3])
  const g = (i, j) => i < 0 || j < 0 || i >= iw || j >= ih ? 0 : al[j * iw + i]
  for (let j = 0; j < ih; j++) for (let i = 0; i < iw; i++) {
    const p = j * iw + i
    if (!al[p]) continue
    const c = (g(i - 1, j) + g(i + 1, j) + g(i, j - 1) + g(i, j + 1)) / 4
    if (c < al[p]) rgba[p * 4 + 3] = al[p] * 0.45 + c * 0.55
  }
}
// sombra sobre el suelo, 1 px por unidad
function shadow(o, column) {
  const pts = [], { pos, iw, ih, rgba } = o
  let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
  for (let j = 0; j < ih; j += 2) for (let i = 0; i < iw; i += 2) {
    const k = (j * iw + i) * 4
    if (pos[k] < -900 || rgba[k + 3] < 90 || pos[k + 2] < 0.6) continue
    for (let z = pos[k + 2]; z > 0; z -= 2) {
      const t = z / ZU / L[2], x = pos[k] - L[0] * t, y = pos[k + 1] - L[1] * t, u = (x - y) * 16, v = (x + y) * 8
      pts.push(u, v); if (u < x0) x0 = u; if (u > x1) x1 = u; if (v < y0) y0 = v; if (v > y1) y1 = v
      if (!column) break
    }
  }
  if (!pts.length) return null
  const M = 6, w = Math.ceil(x1 - x0) + M * 2, h = Math.ceil(y1 - y0) + M * 2, ax = Math.floor(x0) - M, ay = Math.floor(y0) - M
  let a = new Float32Array(w * h)
  for (let i = 0; i < pts.length; i += 2) a[Math.floor(pts[i + 1] - ay) * w + Math.floor(pts[i] - ax)] = 1
  for (let r = 0; r < 3; r++) {
    const b = new Float32Array(w * h)
    for (let y = 1; y < h - 1; y++) for (let x = 1; x < w - 1; x++) { const p = y * w + x; b[p] = (a[p] * 2 + a[p - 1] + a[p + 1] + a[p - w] + a[p + w] + (a[p - w - 1] + a[p - w + 1] + a[p + w - 1] + a[p + w + 1]) * 0.5) / 8 }
    a = b
  }
  const out = new Uint8Array(w * h * 4)
  for (let p = 0; p < w * h; p++) { out[p * 4] = 12; out[p * 4 + 1] = 14; out[p * 4 + 2] = 34; out[p * 4 + 3] = Math.min(1, a[p] * 1.35) * 255 }
  return { w, h, rgba: out, ox: -ax, oy: -ay }
}
function pack(list, W, pad) {
  const by = [...list].sort((a, b) => b.h - a.h)
  let x = 0, y = 0, row = 0
  for (const q of by) { if (x + q.w + pad > W) { x = 0; y += row + pad; row = 0 } q.x = x; q.y = y; x += q.w + pad; row = Math.max(row, q.h) }
  const H = y + row, out = new Uint8Array(W * H * 4)
  for (const q of by) for (let j = 0; j < q.h; j++) out.set(q.rgba.subarray(j * q.w * 4, (j + 1) * q.w * 4), ((q.y + j) * W + q.x) * 4)
  return { W, H, out }
}
module.exports = { light, smooth, shadow, pack, S, ZU, L }

if (require.main === module) {
  const R = v => Math.round(v * 1000) / 1000
  const files = fs.readdirSync(TMP).filter(f => f.endsWith('.raw')).map(f => f.slice(0, -4))
  const sh = [], blg = {}, ints = {}, props = {}, items = []
  const luces = JSON.parse(fs.readFileSync(path.join(TMP, 'luces.json')))
  for (const f of files) {
    const id = f.slice(2), o = raw(f)
    if (f[0] === 'b') {
      const s = shadow(o, true); s.b = id; sh.push(s)
      light(o, true); png(`buildings/${id}.png`, o.iw, o.ih, o.rgba)
      blg[id] = { ox: R(o.ox), oy: R(o.oy), ...luces[id] }
    } else if (f[0] === 'i') {
      light(o, false); png(`interiors/${id}.png`, o.iw, o.ih, o.rgba); ints[id] = { ox: R(o.ox), oy: R(o.oy) }
    } else {
      if (!o.lista) { if (!o.flat) { const s = shadow(o, !o.canopy); if (s) { s.p = id; sh.push(s) } light(o, true) } else smooth(o) }
      else { const s = shadow(o, false); if (s) { s.p = id; sh.push(s) } }
      items.push({ id, w: o.iw, h: o.ih, rgba: o.rgba }); props[id] = { ox: R(o.ox), oy: R(o.oy), w: o.w, d: o.d, solid: o.solid, flat: o.flat }
    }
  }
  const a = pack(items, 4096, 4); png('props/objetos.png', a.W, a.H, a.out)
  for (const q of items) props[q.id].r = [q.x, q.y, q.w, q.h]
  const b = pack(sh, 2048, 2); png('props/sombras.png', b.W, b.H, b.out)
  for (const s of sh) (s.b ? blg[s.b] : props[s.p]).s = [s.x, s.y, s.w, s.h, s.ox, s.oy]
  fs.writeFileSync(path.join(GAME, 'assets/props/meta.json'), JSON.stringify(props))
  fs.writeFileSync(path.join(GAME, 'assets/buildings/meta.json'), JSON.stringify(blg))
  fs.writeFileSync(path.join(GAME, 'assets/interiors/meta.json'), JSON.stringify(ints))
  console.log('luz OK', files.length, 'atlas', a.W, a.H, 'sombras', b.W, b.H)
}
