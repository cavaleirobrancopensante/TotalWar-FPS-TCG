shader_type canvas_item;
// Flat areas: 0 sea, 1 land, 2 lake, 3 old land
#include "res://shaders/chart.gdshaderinc"
uniform int kind = 0;
varying vec2 local;
varying flat float world_px;
void vertex() { local = VERTEX; world_px = length(MODEL_MATRIX[0].xy) / span; }
void fragment() {
	vec2 w = origin + local * span;
	if (kind == 3) {
		float n = noise(w * 420.0) * 0.5 + noise(w * 1700.0) * 0.5;
		COLOR = vec4(OLD_LAND * (0.94 + 0.10 * n), 1.0);
	} else if (local.x < 0.0 || local.y < 0.0 || local.x > 1.0 || local.y > 1.0) {
		discard;                 // the overlap belongs to the next tile, which has its own relief
	} else {
		vec3 c = kind == 1 ? near_detail(land_colour(local), w, world_px) : kind == 2 ? vec3(0.52, 0.665, 0.655) : sea_colour(local);
		COLOR = vec4(c, surveyed(w));
	}
}
