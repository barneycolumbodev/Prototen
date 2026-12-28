shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 waves[4];
uniform float clock;
uniform float flash = 0.0;
uniform float streaks = 1.0;
uniform sampler2D chop : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D froth : filter_linear_mipmap, repeat_enable;
varying vec3 surface;
varying vec3 slope;

void vertex() {
	// About 80 cm between vertices along the hull. Stretch the same sheet
	// out into the rain, where the whitecaps vanish into the horizon.
	vec2 rim = max((abs(VERTEX.xz) - vec2(41.0, 57.0)) / 23.0, vec2(0.0));
	VERTEX.xz += sign(VERTEX.xz) * rim * rim * rim * 820.0;
	slope = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 w = waves[i];
		float a = dot(VERTEX.xz,w.xy) - clock * w.z;
		float h = w.w * sin(a);
		VERTEX.y += h;
		slope.xy += w.xy * (w.w * cos(a));
		slope.z += h * length(w.xy);
	}
	surface = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec2 p = surface.xz;
	vec3 eye = CAMERA_POSITION_WORLD - surface;
	float d = length(eye);
	eye /= d;
	vec2 a = p * 0.053 - vec2(0.068,0.112)*clock;
	vec2 b = p.yx * 0.173 - vec2(0.235,-0.041)*clock;
	vec2 rough = texture(chop,a).rg*2.0-1.0;
	vec2 ripples = texture(chop,b).gr*2.0-1.0;
	vec2 bend = slope.xy * (1.0-smoothstep(40.0,82.0,d)) + rough*.37 + ripples*.18;
	vec3 n = normalize(vec3(-bend.x,1.0,-bend.y));
	float facing = clamp(dot(n,eye),0.0,1.0);
	vec3 refl = reflect(-eye,n);
	float fresnel = pow(1.0-facing,3.0);
	vec3 sky = mix(vec3(.14,.192,.242),vec3(.028,.051,.078),smoothstep(.0,.78,refl.y));
	float silver = pow(max(dot(refl,normalize(vec3(.73,.21,.56))),0.0),22.0);
	sky += vec3(.32,.37,.4)*silver;
	vec3 water = mix(vec3(.002,.01,.018),vec3(.006,.049,.061),smoothstep(-.1,.75,slope.z));
	water = mix(water,sky,.09+.85*fresnel);

	// Bow wave, aerated water along the strakes and a spreading stern wake.
	float edge = abs(p.x) - 16.0;
	float side = abs(edge) + max(-p.y-38.0,0.0);
	float run = max(p.y-38.0,0.0);
	float noise1 = texture(froth, a*.59+rough*.056).r;
	float noise2 = texture(froth, b*.66+ripples*.03).r;
	float filaments = noise1*.64+noise2*.36;
	float foam = smoothstep(.56,.87,slope.z+filaments*.76-.28);
	float wake = exp(-.23 * abs(side-.23*run)) * exp(-run*.023);
	wake += smoothstep(38.0,41.0,p.y) * exp(-run*.027) * (1.0-smoothstep(7.0,17.0,abs(p.x)));
	wake += exp(-.39*abs(p.y+38.0)) * (1.0-smoothstep(15.0,22.0,abs(p.x)));
	foam += smoothstep(.63,1.05,filaments+wake*.59+rough.y*.09);
	// The port lamps are sodium, the starboard lamps cold white.
	vec3 lamp = p.x < 0.0 ? vec3(1.0,.49,.19) : vec3(.64,.83,1.0);
	float pool = exp(-.13*abs(edge)) * (1.0-smoothstep(33.0,48.0,abs(p.y)));
	float gloss = pow(max(dot(refl,normalize(vec3(-sign(p.x),1.1,.0))),.0),14.0);
	water += streaks*lamp*pool*(.023+.87*gloss);
	water = mix(water,vec3(.28,.385,.45)+.25*lamp*pool,clamp(foam,0.0,1.0)*(.45+noise2*.53));
	float haze = 1.0-exp(-.021*max(0.0,d-16.0));
	ALBEDO = mix(water,vec3(.078,.103,.14),haze)*(1.0+flash*1.7);
}
