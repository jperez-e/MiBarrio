// Muestra volcados sobre gris: node ver.js salida.png id...
const { raw, png, GAME } = require('./comun.js')
const ids = process.argv.slice(3), o = ids.map(raw), W = o.reduce((a, q) => a + q.iw + 10, 0), H = Math.max(...o.map(q => q.ih)), out = new Uint8Array(W * H * 4)
for (let p = 0; p < W * H; p++) out.set([120, 128, 118, 255], p * 4)
let x = 0
for (const q of o) { for (let j = 0; j < q.ih; j++) for (let i = 0; i < q.iw; i++) { const s = (j * q.iw + i) * 4, d = (j * W + x + i) * 4, a = q.rgba[s + 3] / 255; for (let c = 0; c < 3; c++) out[d + c] = out[d + c] * (1 - a) + q.rgba[s + c] * a } x += q.iw + 10 }
png('../shots/' + process.argv[2], W, H, out)
