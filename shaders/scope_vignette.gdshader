shader_type canvas_item;

uniform float inner_radius : hint_range(0.0, 1.0) = 0.38;
uniform float softness : hint_range(0.0, 0.2) = 0.06;
uniform float aspect_ratio = 1.777;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	uv.x *= aspect_ratio;
	float d = length(uv);
	float alpha = smoothstep(inner_radius - softness, inner_radius + softness, d);
	COLOR = vec4(0.0, 0.0, 0.0, alpha);
}
