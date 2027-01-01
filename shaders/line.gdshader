shader_type canvas_item;
// Lines stored as points in a texture. Each is widened here, so it is the same width and perfectly sharp at every zoom.
#include "res://shaders/chart.gdshaderinc"
uniform sampler2D points : filter_nearest, repeat_disable;
uniform int first = 0;
uniform int count = 0;
uniform float width = 1.5;
uniform vec4 ink = vec4(0.2, 0.15, 0.1, 1.0);
uniform int kind = 0;             // 0 plain ink, 1 ink over the sea's own colour (engraved water lines), 2 on the old charts
varying vec2 local;
varying flat vec2 pa;
varying flat vec2 pb;
varying flat float half_w;
varying flat float scale;
vec4 pt(int i) { return texelFetch(points, ivec2(i % 1024, i / 1024), 0); }
void vertex() {
	int seg = VERTEX_ID / 4;
	int corner = VERTEX_ID % 4;
	vec4 a = vec4(0.0), b = vec4(0.0);
	bool ok = seg < count;
	if (ok) { a = pt(first + seg); b = pt(first + seg + 1); ok = a.x > -5.0 && b.x > -5.0; }
	scale = length(MODEL_MATRIX[0].xy);
	half_w = (width + a.z) * 0.5;
	pa = a.xy; pb = b.xy;
	vec2 d = b.xy - a.xy;
	float l = length(d);
	d = l > 0.0 ? d / l : vec2(1.0, 0.0);
	vec2 n = vec2(-d.y, d.x);
	float r = (half_w + 1.0) / max(scale, 1e-6);
	vec2 p = corner < 2 ? a.xy - d * r : b.xy + d * r;
	p += (corner == 0 || corner == 3) ? -n * r : n * r;
	VERTEX = ok ? p : vec2(-9.0);
	local = p;
}
void fragment() {
	vec2 d = pb - pa, q = local - pa;
	float t = clamp(dot(q, d) / max(dot(d, d), 1e-20), 0.0, 1.0);
	float dist = length(q - d * t) * scale;
	float a = clamp(half_w - dist + 0.5, 0.0, 1.0);
	vec2 w = origin + local * span;
	if (kind == 2) COLOR = vec4(ink.rgb, ink.a * a);
	else if (kind == 1 && (local.x < -0.004 || local.y < -0.004 || local.x > 1.004 || local.y > 1.004)) discard;
	else if (kind == 1) COLOR = vec4(mix(sea_colour(local), ink.rgb, ink.a), a * surveyed(w));
	else COLOR = vec4(ink.rgb, ink.a * a * surveyed(w));
}
