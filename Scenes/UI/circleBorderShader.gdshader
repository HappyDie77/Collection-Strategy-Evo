shader_type canvas_item;

uniform vec4 border_color : source_color = vec4(0.05, 0.15, 0.35, 1.0);
uniform float radius : hint_range(0.0, 1.2) = 0.38;
uniform float border_width : hint_range(0.0, 0.7) = 0.05;
uniform float edge_softness : hint_range(0.0005, 0.2) = 0.01;

void fragment() {
	float dist = distance(UV, vec2(0.5));
	float inner_edge = radius - border_width;

	// 1.0 inside center hole, 0.0 outside
	float fill_mask = 1.0 - smoothstep(inner_edge - edge_softness, inner_edge + edge_softness, dist);

	// 1.0 inside full circle, 0.0 outside
	float outer_mask = 1.0 - smoothstep(radius - edge_softness, radius + edge_softness, dist);

	// Keeps only the ring between inner_edge and radius
	float border_mask = clamp(outer_mask - fill_mask, 0.0, 1.0);

	COLOR = vec4(border_color.rgb, border_mask * border_color.a);
}
