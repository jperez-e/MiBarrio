shader_type canvas_item;
// Suelo continuo: materiales por casilla con bordes naturales, contén, humedad y nubes.
uniform sampler2DArray capas : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tipos : filter_nearest, repeat_disable;
uniform sampler2D ruido : filter_linear, repeat_enable;
uniform vec2 tam;      // casillas con borde incluido
uniform float borde;
uniform float exterior = 1.0;
uniform float mojado = 0.0;
uniform float nubes = 0.0;
varying highp vec2 celda;

const float ORG_A = 0.5;  // hierba = 0
const float TIERRA = 6.0;

void vertex() { celda = UV * tam - borde; }

float tipo(highp vec2 c) { return floor(texture(tipos, (floor(c) + borde + 0.5) / tam).r * 255.0 + 0.5); }
bool calle(float k) { return k > 1.5 && k < 5.5; }
bool natural(float k) { return k < ORG_A || abs(k - TIERRA) < 0.5; }

void fragment() {
	highp vec2 c = celda;
	vec3 r = texture(ruido, c * 0.31).rgb;
	float k = tipo(c);
	vec3 col;
	if (exterior > 0.5) {
		vec2 fino = texture(ruido, c * 1.7).rg - 0.5;
		float k2 = tipo(c + (r.rg - 0.5) * 0.5 + fino * 0.3);
		if (natural(k) || natural(k2)) k = calle(k) || calle(k2) ? k : k2;
		col = texture(capas, vec3(c / 8.0, k)).rgb;
		vec3 g = texture(ruido, c * 0.043).rgb;
		col *= 0.86 + 0.4 * g.b;
		if (natural(k)) col = mix(col, col * vec3(1.16, 1.04, 0.72), smoothstep(0.5, 0.72, g.r) * 0.6);
		// contén de la acera y cuneta
		vec2 f = fract(c);
		float a = tipo(c + vec2(0.13, 0.0)), b = tipo(c - vec2(0.13, 0.0)), d = tipo(c + vec2(0.0, 0.13)), e = tipo(c - vec2(0.0, 0.13));
		if (!calle(k) && (calle(a) || calle(b) || calle(d) || calle(e))) {
			float m = 1.0;
			if (calle(a)) m = min(m, 1.0 - f.x); if (calle(b)) m = min(m, f.x);
			if (calle(d)) m = min(m, 1.0 - f.y); if (calle(e)) m = min(m, f.y);
			vec3 cont = vec3(0.66, 0.64, 0.59) * (0.82 + 0.3 * r.g);
			col = m < 0.035 ? cont * 0.55 : cont * (m > 0.115 ? 0.72 : 1.0);
		} else if (calle(k) && !(calle(a) && calle(b) && calle(d) && calle(e))) {
			float m = 1.0;
			if (!calle(a)) m = min(m, 1.0 - f.x); if (!calle(b)) m = min(m, f.x);
			if (!calle(d)) m = min(m, 1.0 - f.y); if (!calle(e)) m = min(m, f.y);
			col *= 0.62 + 0.38 * smoothstep(0.0, 0.13, m);
		}
		float n = smoothstep(0.42, 0.62, texture(ruido, c * 0.018 + TIME * vec2(0.0022, -0.0016)).r);
		col *= 1.0 - 0.12 * nubes * n;
		if (mojado > 0.01) {
			float charco = natural(k) ? 0.0 : smoothstep(0.5, 0.56, g.r * 0.6 + r.b * 0.4) * mojado;
			col *= 1.0 - 0.3 * mojado;
			float onda = texture(ruido, c * 2.3 + TIME * vec2(0.4, 0.3)).r;
			col = mix(col, vec3(0.52, 0.6, 0.68) * (0.8 + 0.35 * onda), charco * 0.62);
		}
	} else {
		col = texture(capas, vec3(c / 8.0, k)).rgb;
		// penumbra junto a las paredes y luz más viva en el centro
		vec2 q = min(c, tam - c);
		col *= (0.62 + 0.38 * smoothstep(0.0, 0.7, c.x)) * (0.62 + 0.38 * smoothstep(0.0, 0.7, c.y));
		col *= 0.86 + 0.16 * smoothstep(0.0, 2.5, min(q.x, q.y));
	}
	COLOR = vec4(col, 1.0) * COLOR;
}
