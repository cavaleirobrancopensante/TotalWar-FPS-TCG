// Shared by every layer of the map: where we are in the world, what has been surveyed, and the two looks.
uniform vec2 origin;              // this tile's corner in the world, 0..1
uniform float span = 1.0;         // this tile's size in the world
uniform sampler2D survey : filter_linear, repeat_enable;
uniform sampler2D relief_sea : filter_linear_mipmap, repeat_disable;
uniform sampler2D relief_land : filter_linear_mipmap, repeat_disable;
uniform vec4 uv_fit = vec4(0.0, 0.0, 1.0, 1.0);   // where this tile sits in its relief picture

const vec3 OLD_SEA = vec3(0.867, 0.808, 0.671);
const vec3 OLD_LAND = vec3(0.808, 0.722, 0.561);
const vec3 INK = vec3(0.23, 0.17, 0.12);

float hash(vec2 p) {              // whole-number arithmetic, so it does not fall apart far from zero
	uvec2 q = uvec2(ivec2(floor(p)));
	uint h = q.x * 374761393u + q.y * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float((h ^ (h >> 16u)) & 0xFFFFu) / 65535.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// 1 where the land has been surveyed, 0 where we only have the empire's old charts
float surveyed(vec2 w) {
	float s = texture(survey, w).r + (noise(w * 900.0) - 0.5) * 0.16 + (noise(w * 3600.0) - 0.5) * 0.08;
	return smoothstep(0.44, 0.52, s);
}
vec3 sea_colour(vec2 local) {
	float d = texture(relief_sea, local * uv_fit.zw + uv_fit.xy).r;
	vec3 c = mix(vec3(0.290, 0.435, 0.475), vec3(0.443, 0.592, 0.600), smoothstep(0.05, 0.50, d));
	return mix(c, vec3(0.655, 0.765, 0.722), smoothstep(0.45, 0.95, d));
}
vec3 land_colour(vec2 local) {
	vec3 c = texture(relief_land, local * uv_fit.zw + uv_fit.xy).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(g), c, 0.72);
	c = mix(c, c * c, 0.42);
	return c * vec3(1.10, 1.03, 0.88);
}
// Past the satellite data the map invents its own small detail: always the same in the same place.
vec3 near_detail(vec3 c, vec2 w, float world_px) {
	float a = smoothstep(60000.0, 260000.0, world_px);
	if (a <= 0.0) return c;
	float n = noise(w * 21000.0) * 0.5 + noise(w * 67000.0) * 0.32 + noise(w * 190000.0) * 0.18;
	c *= 1.0 + (n - 0.5) * 0.34 * a;
	float green = clamp((c.g - c.r) * 9.0 + 0.35, 0.0, 1.0);
	float b = smoothstep(220000.0, 700000.0, world_px);
	if (b > 0.0) {                                    // woods, tree by tree
		vec2 q = mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82)) * (w * 150000.0), id = floor(q), f = fract(q) - 0.5;
		float wood = noise(w * 30000.0 + 7.0) * 0.65 + noise(w * 90000.0) * 0.35;
		vec2 j = vec2(hash(id), hash(id + vec2(3.0, 71.0))) - 0.5;
		float keep = step(0.66 - green * 0.16, wood) * step(0.18, hash(id + vec2(91.0, 7.0)));
		float r = 0.17 + 0.13 * hash(id + vec2(53.0, 29.0));
		float aa = 150000.0 / world_px;
		float sh = 1.0 - smoothstep(r - aa, r + aa, length(f - j * 0.62 - vec2(0.09, 0.10)));
		float tr = 1.0 - smoothstep(r - aa, r + aa, length(f - j * 0.62));
		c = mix(c, c * 0.62, sh * keep * b * 0.8);
		c = mix(c, vec3(0.37, 0.46, 0.27) * (0.85 + 0.3 * hash(id + vec2(17.0, 41.0))), tr * keep * b * 0.85);
	}
	return c;
}
