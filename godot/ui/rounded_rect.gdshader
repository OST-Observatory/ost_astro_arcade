// Rounds the corners of a TextureRect like the theme's StyleBox radius (UiTheme.RADIUS),
// without distorting the picture or changing how the texture is stretched.
// The mask is computed from the LOCAL drawing position (pixels) of the rectangle, NOT from
// the texture UV, so it stays correct in every STRETCH_* mode (KEEP_ASPECT_COVERED crops
// the texture, so the visible corners do not sit at texture-UV (0,0)/(1,1)).
shader_type canvas_item;

uniform float radius : hint_range(0.0, 400.0) = 28.0;
uniform vec2 rect_size = vec2(100.0, 100.0);

varying vec2 local_pos;   // pixels, (0,0) top-left of the control

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// Signed distance to the rounded box, in pixels (E. Gibson's rounded-box SDF).
	vec2 half = rect_size * 0.5;
	vec2 d = abs(local_pos - half) - (half - vec2(radius));
	float dist = length(max(d, 0.0)) - radius;
	COLOR.a *= 1.0 - smoothstep(-1.0, 1.0, dist);
}
