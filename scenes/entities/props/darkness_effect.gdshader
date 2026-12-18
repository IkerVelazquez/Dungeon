shader_type canvas_item;

uniform vec2 player_position = vec2(0.5, 0.5);
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float max_darkness : hint_range(0.0, 1.0) = 0.9; // Tope del 90%
uniform float vision_radius : hint_range(0.01, 1.0) = 0.14;
uniform float softness : hint_range(0.001, 0.1) = 0.02;

void fragment() {
	vec2 diff = UV - player_position;

	// Compensación para que sea un círculo real.
	float aspect = (
		SCREEN_PIXEL_SIZE.y /
		SCREEN_PIXEL_SIZE.x
	);

	diff.x *= aspect;

	float dist = length(diff);

	float mask = smoothstep(
		vision_radius,
		vision_radius + softness,
		dist
	);

	float alpha = mask * darkness * max_darkness;

	COLOR = vec4(
		0.0,
		0.0,
		0.0,
		alpha
	);
}