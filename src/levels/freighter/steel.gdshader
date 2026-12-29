shader_type spatial;
// Painted steel under work lights. As on the docks, UV2 is irradiance and
// each vertex carries the material layer in alpha. The hottest reflection
// on the deck follows the eye even between the three box probes.
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray orm_arr : filter_linear_mipmap, repeat_enable;
uniform sampler2D lightmap : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D hash_tex : filter_nearest, repeat_enable;
uniform float puddles;
uniform float rain;
uniform float ripple_amount = 1.0;
uniform float lm_gain = 1.0;
uniform float emission_gain = 1.0;
uniform int debug_view = 0;
#include "res://src/levels/chinatown/bounce.gdshaderinc"
varying vec3 world;
varying vec3 norm;
varying flat float layer;
varying float emit;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	norm = (MODEL_MATRIX * vec4(NORMAL,0.0)).xyz;
	layer = floor(COLOR.a*255.0+.5);
	emit = CUSTOM0.x;
}

// Approximate the rectangular panels, stretched along the viewing direction.
// Project the mirror ray onto their height. The other fixtures and the
// superstructure are in the static reflection probes.
float glare(vec3 ray, vec3 panel, float wet) {
	vec3 to = panel-world;
	vec3 half_dir = normalize(to) - ray;
	float a = dot(half_dir,half_dir);
	float w = mix(.024,.004,wet);
	float h = w/(a+w);
	return h*h*(.14+1.3*wet);
}

void fragment() {
	vec3 uvw = vec3(UV,layer);
	vec3 alb = texture(albedo_arr,uvw).rgb * COLOR.rgb*2.0;
	vec3 orm = texture(orm_arr,uvw).rgb;
	vec3 nm = texture(normal_arr,uvw).rgb;
	vec3 bake = texture(lightmap,UV2).rgb;
	vec3 light = bounced_light(bake*bake*8.0*lm_gain);
	vec3 energy = alb*light*mix(.2,1.0,orm.r);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD-world);
	float rough = orm.g * (1.0 - rain*.48);
	float gloss = .22;
	// Only plate and walkways collect standing water. Hard ceilings and
	// cargo roofs shelter the floor of the two orange-lit passages.
	if (norm.y>.92 && world.y<2.65 && layer<4.0) {
		vec2 p = world.xz;
		bool sheltered = world.y < .1 && (
			(abs(p.x-7.65)<1.23 && abs(abs(p.y)-11.9)<3.0)
			|| (abs(p.x)<10. && p.y>32.0)
			|| (abs(p.x+7.65)<1.26 && abs(p.y)<4.0));
		float f = texture(noise_tex,p*.016).r*.73 + texture(noise_tex,p*.11).r*.27;
		float film = rain*smoothstep(.69-puddles*.42,.87-puddles*.42,f);
		if (sheltered) { film = 0.; }
		vec2 ripple = vec2(0.);
		if (film>.12 && ripple_amount>0.) {
			vec2 g = p*3.6;
			vec4 seed = texelFetch(hash_tex,ivec2(mod(floor(g),64.)),0);
			vec2 local = fract(g)-.5-(seed.gb-.5)*.34;
			float r = length(local);
			float t = fract(TIME*1.43+seed.r);
			float ring = sin((r-.43*t)*83.)*(1.-smoothstep(.0,.094,abs(r-.43*t)));
			ripple = ring*(1.-t)*local*.49*film*ripple_amount;
		}
		rough = mix(rough,.109,film);
		nm.xy = mix(nm.xy,vec2(.5),film*.77)+ripple;
		gloss = mix(.17,.54,film);
		vec3 n = normalize(vec3((nm.x-.5)*1.2,1.,(nm.y-.5)*1.2));
		vec3 ray = reflect(-to_eye,n);
		vec3 projected = world + ray*min(50.,8./max(.05,ray.y));
		float side = sign(projected.x);
		float end = sign(projected.z);
		float glint = glare(ray,vec3(side*8.,11.,end*1.9),film);
		glint += glare(ray,vec3(side*6.2,8.,end*17.32),film);
		glint += glare(ray,vec3(side*6.7,8.,32.),film);
		glint += glare(ray,vec3(side*3.3,6.,-34.),film);
		float grazing = pow(clamp(1.-to_eye.y,.0,1.),3.);
		float lit = smoothstep(.02,.43,dot(light,vec3(.3,.5,.2)));
		energy *= .78-.33*film;
		energy += (vec3(.046,.084,.115)*film*grazing + glint*vec3(.59,.81,1.))*lit;
	}
	// Keep real-time muzzle flashes and reflections. Ambient and direct
	// light are already present in the bake.
	ALBEDO = alb*.13;
	ROUGHNESS = rough;
	METALLIC = orm.b*.25;
	NORMAL_MAP = nm;
	SPECULAR = gloss;
	EMISSION = energy + alb*emit*emission_gain;
	if (debug_view==1) { EMISSION = alb; }
	if (debug_view==2) { EMISSION = light*.5; }
}
