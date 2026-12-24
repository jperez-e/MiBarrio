shader_type canvas_item;
// Copas y palmas mecidas por la brisa; la base queda fija.
uniform float fuerza = 1.0;
varying float fase;
void vertex() {
	fase = MODEL_MATRIX[3].x * 0.031 + MODEL_MATRIX[3].y * 0.017;
	float alto = max(0.0, -VERTEX.y - 60.0) / 250.0;
	VERTEX.x += (sin(TIME * 1.1 + fase) * 5.0 + sin(TIME * 2.7 + fase * 2.0) * 2.0) * alto * alto * fuerza;
}
