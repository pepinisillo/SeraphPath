shader_type canvas_item;
// Trama de puntos de manga: los puntos crecen desde un lado de la pantalla y se pierden en el otro.
uniform vec4 fondo : source_color = vec4(0.035, 0.035, 0.043, 1.0);
uniform vec4 tinta : source_color = vec4(0.17, 0.18, 0.21, 1.0);
uniform vec2 tam = vec2(1152.0, 648.0);
uniform vec2 desde = vec2(1.0, 1.0); // esquina (en fracción) donde los puntos son más grandes
uniform float alcance = 0.95;
uniform float paso = 9.0;

void fragment() {
	vec2 p = UV * tam;
	vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p / paso;
	vec2 celda = floor(q) + 0.5;
	vec2 centro = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * celda * paso / tam;
	float v = clamp(1.0 - distance(centro * vec2(1.4, 1.0), desde * vec2(1.4, 1.0)) / alcance + 0.03 * sin(TIME * 0.6 + centro.x * 5.0), 0.0, 1.0);
	float r = v * 0.62;
	COLOR = mix(fondo, tinta, smoothstep(r, r - 0.12, length(q - celda)) * step(0.02, v));
}
