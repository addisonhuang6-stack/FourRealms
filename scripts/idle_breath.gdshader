shader_type canvas_item;

// Keep a single quad and sampling grid. Blend the two registered poses
// in premultiplied space so transparent texels don't leave a dark rim.
render_mode blend_premul_alpha;
instance uniform vec3 breath;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 rest = texture(TEXTURE, UV);
	vec4 inhale = texture(TEXTURE, UV + breath.xy);
	rest.rgb *= rest.a;
	inhale.rgb *= inhale.a;
	vec4 pose = mix(rest, inhale, breath.z);
	COLOR = vec4(pose.rgb * tint.rgb, pose.a) * tint.a;
}
