shader_type canvas_item;
// A little grain and a darker edge over the whole map, like paper under a lamp
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void fragment() {
	float g = hash(floor(FRAGCOORD.xy)) - 0.5;
	vec2 d = UV - 0.5;
	float v = smoothstep(0.35, 0.85, length(d * vec2(1.0, 0.9)));
	COLOR = vec4(vec3(0.16, 0.10, 0.05), v * 0.42 + g * 0.05 + 0.025);
}
