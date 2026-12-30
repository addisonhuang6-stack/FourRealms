shader_type canvas_item;
render_mode unshaded;

// The field is in map coordinates, shared by adjacent chunks and diagonals.
// R = elevation, G = exposed rock, B = wet footprint, A = distance to bank.
uniform sampler2D field : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform float grass_span;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec4 land(vec2 p) {
	return texture(field, p / vec2(textureSize(field, 0)));
}

vec3 noise3(vec2 p) {
	return texture(grain, p / 128.0).rgb - 0.5;
}

// Bend the height contours at several scales. Sharp incisions in the local
// height field give the entire slope a common lighting direction.
float crags(vec2 p) {
	vec3 broad = noise3(p * 0.74);
	vec3 mid = noise3(p * 2.06);
	vec3 fine = noise3(p * 5.45);
	vec2 q = p + broad.rg * 0.92 + mid.rg * 0.27 + fine.rg * 0.082;
	float relief = land(q).r * 24.0;
	float fault = abs(broad.b + mid.b * 0.36 + fine.b * 0.14);
	return relief - fault * 1.12 + mid.r * 0.19 + fine.g * 0.08;
}

vec3 stone(vec2 p, float h, vec3 turf, vec3 scatter, float coverage) {
	float scale = clamp(length(fwidth(p)) * 0.66, 0.064, 0.38);
	float z = crags(p);
	vec2 slope = (vec2(crags(p+vec2(scale,0.0)), crags(p+vec2(0.0,scale))) - z) / scale;
	vec3 normal = normalize(vec3(-slope * 1.1, 1.0));
	vec3 sun = normalize(vec3(-0.94, 0.46, 0.64));
	float lit = dot(normal,sun);
	float ridge = land(p + sun.xy * 2.5).r * 24.0;
	float shade = 1.0 - smoothstep(0.35, 2.9, ridge - h);
	float diffuse = (0.22+0.78*smoothstep(-0.43,0.98,lit))*(0.52+0.48*shade);
	float sunlit = floor(diffuse*8.0+0.5)/8.0;
	vec3 warm = vec3(0.735,0.667,0.55);
	vec3 cold = vec3(0.071,0.097,0.167);
	float seam = sin(z * 15.0 + p.x * 1.8 + scatter.g*3.0);
	float grit = 0.12*scatter.r + 0.055*scatter.g + 0.035*seam;
	vec3 rock = mix(cold,warm,sunlit) + grit;
	float line = z + 5.4 * normal.z - 0.9*lit + scatter.r*1.45 + scatter.b;
	float snow = smoothstep(12.2,13.0,line);
	snow *= 1.0 - 0.77*smoothstep(1.4,3.0,length(slope));
	vec3 ice = mix(vec3(0.27,0.37,0.52),vec3(1.0,0.985,0.905),sunlit+0.1) + grit*0.4;
	rock = mix(rock,ice,snow);
	vec3 moss = mix(vec3(0.15,0.215,0.123),vec3(0.55,0.58,0.247),diffuse)+grit;
	float talus = smoothstep(2.0,4.6,z + (1.0 - normal.z)*1.65 + scatter.g);
	rock = mix(moss,rock,talus);
	return mix(turf, rock, smoothstep(0.03,0.74,coverage + 0.18*scatter.r));
}

vec3 shore(vec2 p, vec3 soil, vec4 area, vec3 detail) {
	float tide = area.b + detail.r*0.17 + detail.g*0.09;
	float depth = clamp(area.a*1.52 + detail.b*0.06,0.0,1.0);
	vec3 shallows = vec3(0.295,0.715,0.647);
	vec3 deep = vec3(0.075,0.285,0.392);
	vec3 water = mix(shallows,deep,pow(depth,0.65));
	vec2 screen = vec2(p.x-p.y,p.x+p.y);
	float wave = noise3(screen*vec2(2.4,12.4)).g + 0.42*noise3(screen*vec2(6.0,19.0)).b;
	water += wave*0.076 + detail.r*0.043;
	water += smoothstep(0.47,0.54,wave)*vec3(0.29,0.33,0.29);
	vec3 sand = mix(vec3(0.47,0.415,0.266),vec3(0.878,0.797,0.554),smoothstep(0.08,0.48,tide))+detail.b*0.135;
	vec3 bank = mix(soil,sand,smoothstep(0.09,0.29,tide));
	float foam = 1.0-smoothstep(0.0,0.093,abs(tide-0.59));
	return mix(bank,water,smoothstep(0.47,0.56,tide)) + foam*vec3(.40,.33,.28);
}

void fragment() {
	if (UV.x > 1.5) {
		vec2 p = UV - vec2(2.0,0.0);
		vec4 area = land(p);
		vec3 detail = noise3(p*13.0) + 0.56*noise3(p*5.23) + 0.46*noise3(p*1.32);
		vec3 ground = texture(TEXTURE,fract(p)*vec2(grass_span,1.0)).rgb * tint.rgb;
		if (area.g>0.001) {
			ground = stone(p,area.r*24.0,ground,detail,area.g);
		}
		if (area.b>0.001) {
			ground = shore(p,ground,area,detail);
		}
		COLOR = vec4(ground,1.0);
	} else {
		COLOR = tint * texture(TEXTURE,UV);
	}
}
