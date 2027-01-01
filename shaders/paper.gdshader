shader_type canvas_item;
// The old chart's empty sea: paper, its stains, a grid and the navigators' rhumb lines
#include "res://shaders/chart.gdshaderinc"
uniform vec2 cam;
uniform float world_px = 2000.0;
uniform vec2 view = vec2(1600.0, 900.0);
float line(float d, float w) { return 1.0 - smoothstep(w - 0.5, w + 0.5, d); }
void fragment() {
	vec2 s = UV * view - view * 0.5;
	vec2 w = cam + s / world_px;
	float n = noise(w * 60.0) * 0.5 + noise(w * 230.0) * 0.3 + noise(w * 900.0) * 0.2;
	vec3 c = OLD_SEA * (0.95 + 0.10 * n);
	float k = 0.0;
	vec2 g = abs(fract(w * 36.0 + 0.5) - 0.5) / 36.0 * world_px;
	k = max(k, line(min(g.x, g.y), 0.5) * 0.16);
	// sixteen bearings from a rose every sixth of the world
	vec2 cell = (fract(w * 6.0) - 0.5) / 6.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * PI / 8.0;
		k = max(k, line(abs(dot(cell, vec2(sin(a), cos(a)))) * world_px, 0.5) * (i % 2 == 0 ? 0.20 : 0.11));
	}
	COLOR = vec4(mix(c, vec3(0.45, 0.24, 0.16), k), 1.0);
}
