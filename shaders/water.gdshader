shader_type canvas_item;
// Open water from above. world = where the screen's corner is, in metres; scale = pixels in a metre
uniform vec2 world;
uniform float scale = 8.0;
uniform vec2 view = vec2(1600.0, 900.0);
uniform vec2 wind = vec2(1.0, 0.0);
uniform float t = 0.0;
float hash(vec2 p) { uvec2 q = uvec2(ivec2(floor(p))); uint h = q.x * 374761393u + q.y * 668265263u; h = (h ^ (h >> 13u)) * 1274126177u; return float((h ^ (h >> 16u)) & 0xFFFFu) / 65535.0; }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = world + UV * view / scale;
	vec2 d = normalize(wind), n = vec2(-d.y, d.x);
	vec2 q = vec2(dot(p, d), dot(p, n));
	float big = noise(q * vec2(0.055, 0.018) - vec2(t * 0.20, 0.0)) * 0.6 + noise(q * vec2(0.13, 0.05) - vec2(t * 0.42, 3.0)) * 0.4;
	float small = noise(q * vec2(0.55, 0.16) - vec2(t * 0.9, 0.0));
	vec3 c = mix(vec3(0.255, 0.415, 0.455), vec3(0.400, 0.565, 0.580), big);
	c += (small - 0.5) * 0.045;
	float cap = smoothstep(0.80, 0.90, noise(q * vec2(0.42, 0.11) - vec2(t * 0.55, 0.0)) * 0.62 + big * 0.42);
	c = mix(c, vec3(0.88, 0.91, 0.87), cap * 0.5 * clamp(length(wind) / 16.0, 0.2, 1.3));
	COLOR = vec4(c, 1.0);
}
