shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// camera-facing health bar: uniform ratio 0..1
uniform float ratio = 1.0;
uniform vec4 fill_col : source_color = vec4(0.2, 0.9, 0.4, 1.0);
uniform vec4 back_col : source_color = vec4(0.04, 0.06, 0.1, 0.85);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float edge = 0.035;
	float border = step(UV.x, edge * 0.5) + step(1.0 - edge * 0.5, UV.x) + step(UV.y, 0.14) + step(0.86, UV.y);
	vec4 c = UV.x <= ratio ? fill_col : back_col;
	c.rgb = mix(c.rgb, vec3(0.75, 0.9, 1.0), clamp(border, 0.0, 1.0) * 0.8);
	ALBEDO = c.rgb;
	ALPHA = mix(c.a, 1.0, clamp(border, 0.0, 1.0));
}
