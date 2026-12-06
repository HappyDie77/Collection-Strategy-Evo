shader_type canvas_item;

uniform vec4 border_color : source_color = vec4(0.06, 0.06, 0.07, 1.0);
uniform float border_thickness : hint_range(0.005, 0.15) = 0.035;
uniform float border_margin : hint_range(0.0, 0.1) = 0.01;
uniform float corner_radius : hint_range(0.0, 0.15) = 0.015;

// Crack & chip controls
uniform float crack_scale : hint_range(4.0, 40.0) = 14.0;
uniform float crack_width : hint_range(0.005, 0.15) = 0.045;
uniform float edge_chipping : hint_range(0.0, 0.025) = 0.008;
uniform float crack_seed : hint_range(0.0, 100.0) = 1.0;
uniform float edge_softness : hint_range(0.0005, 0.01) = 0.002;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p + crack_seed) * 43758.5453123);
}

// Returns distance to nearest Voronoi cell border (0.0 right on a crack line)
float voronoi_cracks(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);

	vec2 mg, mr;
	float md = 8.0;

	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash2(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}

	md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = hash2(n + g);
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return md;
}

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float aspect = (1.0 / fwidth(UV.x)) / max(1.0 / fwidth(UV.y), 1.0);
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);

	// 1. Voronoi crack network
	vec2 crack_uv = p * crack_scale;
	// Subtle domain warp so crack lines look jagged instead of straight polygons
	crack_uv += (hash2(floor(crack_uv * 2.0)) - 0.5) * 0.12;
	float crack_dist = voronoi_cracks(crack_uv);

	// 0.0 inside crack (transparent gap), 1.0 solid border
	float crack_mask = smoothstep(crack_width * 0.4, crack_width, crack_dist);

	// 2. Rectangular border SDF with slight chipped edges
	vec2 half_bounds = vec2(0.5 * aspect, 0.5) - vec2(border_margin + border_thickness * 0.5);
	float chip = (1.0 - crack_dist) * edge_chipping;
	float box_sdf = abs(sd_rounded_box(p, half_bounds, corner_radius)) - (border_thickness * 0.5 - chip);

	float border_mask = 1.0 - smoothstep(-edge_softness, edge_softness, box_sdf);

	// 3. Carve cracks out of the solid black border
	float final_alpha = border_mask * crack_mask * border_color.a;

	COLOR = vec4(border_color.rgb, final_alpha);
}
