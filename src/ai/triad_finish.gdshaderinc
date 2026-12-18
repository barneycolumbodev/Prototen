// Shared by both intact and perforated materials. The first UV square
// contains the body and wound caps. The second contains the hardware.
// See raw_assets/characters/triad_tripo/{kit,markings}.py.
uniform sampler2D kit_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 cloth_dye : source_color;
uniform vec3 signal_color : source_color;
uniform int fabric;
uniform int insignia;

void street_finish(vec2 uv, vec3 p, vec3 n, out vec3 col, out vec3 orm, out vec3 bump, out vec3 lamp) {
	lamp = vec3(0.0);
	if (uv.x > 1.0) {
		vec2 st = uv - vec2(1.0, 0.0);
		// Each padded tile identifies a surface finish.
		vec2 tile = floor(st * 8.0);
		int id = int(tile.x + 8.0 * tile.y) - 32;
		col = texture(kit_tex, st).rgb;
		bump = vec3(0.5, 0.5, 1.0);
		bool steel = (id >= 1 && id <= 5) || id == 13 || id == 20 || id == 23;
		orm = steel ? vec3(1.0, 0.36, 0.58) : vec3(1.0, 0.68, 0.04);
		if (id == 6) {
			orm = vec3(1.0, 0.18, 0.28);
		} else if (id == 7 || id == 15) {
			col = id == 7 ? signal_color : vec3(1.0);
			lamp = col * (p.y > 1.52 ? 3.6 : 1.8);
		} else if (id == 14) {
			col *= signal_color;
		}
	} else {
		col = texture(base_tex, uv).rgb;
		orm = texture(orm_tex, uv).rgb;
		bump = texture(normal_tex, uv).rgb;
		if (uv.x < 0.95) {
			// Isolate the original cloth by its pigment and position in the
			// rest pose, keeping folds, undershirts, ink and faces independent.
			float x = abs(p.x);
			float peak = max(col.r, max(col.g, col.b));
			float chroma = (peak - min(col.r, min(col.g, col.b))) / (peak + 0.002);
			float y = p.y;
			float sleeve = smoothstep(0.18, 0.27, x) * smoothstep(0.89, 0.95, y);
			float jacket = max(sleeve, smoothstep(0.82, 0.91, y)) * (1.0 - smoothstep(1.5, 1.55, y));
			vec3 hue = col / (peak + 0.001);
			float dye = 0.0;
			float gain = 1.0;
			bool field = fabric == 1 || fabric == 6;
			if (field || fabric == 2) {
				// The field jacket, hood, lining and undershirt form a single
				// matte shell. Preserve the neck tattoo and jaw above its zip.
				float neck = max(smoothstep(0.048, 0.078, x), 1.0 - smoothstep(-0.06, -0.032, p.z));
				float top = mix(1.497, 1.586, neck);
				if (fabric == 6 || hue.g - hue.b > 0.31) {
					top = max(top, 1.549);
				}
				if (fabric == 2 && p.z < 0.015) {
					top = 1.597;
				}
				dye = max(sleeve, smoothstep(0.77, 0.82, y)) * (1.0 - smoothstep(top, top + 0.027, y));
				// Remap old satin, white drawstrings and dark denim to canvas.
				float folds = 0.14 + 0.91 * sqrt(peak);
				float lining = (1.0 - smoothstep(0.15, 0.44, chroma)) * smoothstep(0.25, 0.78, peak);
				peak = mix(peak, folds * (1.0 - lining * 0.51), dye);
				gain = 1.55;
				orm.gb = mix(orm.gb, vec2(0.79, 0.02), dye);
				if (fabric == 6 || fabric == 2) {
					// Charcoal fatigues under the webbing. Suppress racing stripes.
					float leg = smoothstep(0.12, 0.20, y) * (1.0 - smoothstep(0.78, 0.84, y));
					col = mix(col, vec3(0.081, 0.089, 0.094) * (0.2 + sqrt(peak)), leg);
				}
			} else if (fabric == 3) { // fatigues
				dye = smoothstep(0.04, 0.28, hue.g - hue.b) * jacket * smoothstep(-0.12, 0.02, hue.g - hue.r);
				gain = 3.4;
			} else if (fabric == 4) { // singlet
				dye = (1.0 - smoothstep(0.09, 0.31, chroma)) * jacket * (1.0 - sleeve);
				gain = 1.35;
			} else if (fabric == 5) { // hibiscus, leave the red petals
				dye = (1.0 - smoothstep(0.16, 0.56, chroma)) * jacket * smoothstep(0.90, 1.0, y);
				gain = 1.2;
			} else if (fabric == 7) { // black outerwear
				dye = (1.0 - smoothstep(0.18, 0.51, chroma)) * jacket * (1.0 - smoothstep(0.23, 0.38, peak));
				gain = 6.0;
			}
			// Knock down the bright summer shorts, sneakers and base layers.
			float textile = max(jacket, sleeve);
			float light_cloth = smoothstep(0.3, 0.8, peak) * (1.0 - smoothstep(0.19, 0.48, chroma));
			float under = mix(0.25, 0.89, smoothstep(0.1, 0.26, y)) * mix(0.34, 1.0, smoothstep(0.8, 1.02, y));
			if (fabric == 5) {
				under *= mix(1.0, 0.25, smoothstep(0.43, 0.53, y) * (1.0 - smoothstep(0.81, 0.99, y)));
			}
			col *= mix(under, 0.84, textile) * (1.0 - 0.56 * light_cloth);
			col = mix(col, cloth_dye * peak * gain * 0.72, dye);
			orm.g = clamp(orm.g, 0.49, 0.86);
			// Faded weave and rain marks on the jacket. The sample is from
			// the textile panel beside the hardware in the same sheet.
			vec3 cloth = texture(kit_tex, vec2(0.006, 0.881) + fract(uv * 3.0) * vec2(0.238, 0.113)).rgb;
			col *= mix(vec3(1.0), vec3(0.66) + 0.92 * cloth, dye);
			orm.g += (cloth.g - 0.35) * dye * 0.28;
			if (fabric == 8) {
				// Worn horsehide over dark oiled trousers. Keep highlights on
				// the folded sleeves and a rubbed, dry edge on the seams.
				float coat = smoothstep(0.92, 0.982, y);
				vec3 hide = mix(vec3(0.079, 0.069, 0.057), cloth_dye, coat);
				float wear = smoothstep(0.35, 0.66, cloth.g);
				col = hide * (0.14 + 1.02 * sqrt(peak)) * (0.75 + cloth.g);
				col += vec3(0.041, 0.024, 0.009) * wear;
				orm.gb = vec2(mix(0.66, 0.45, coat) + 0.18 * wear, 0.035);
			}
			// Screen print in bind space, continuous over UV seams and cuts.
			vec2 panel = vec2(-p.x, 1.26 - p.y) / 0.325 + 0.5;
			if (fabric != 2 && fabric != 8 && p.z < -0.045 && x < 0.162 && abs(panel.y - 0.5) < 0.488) {
				vec3 print_ink = texture(kit_tex, (panel + vec2(float(insignia), 0.0)) * 0.5).rgb;
				float paint = smoothstep(0.02, 0.30, max(print_ink.r, print_ink.g)) * smoothstep(0.05, 0.55, -n.z);
				col = mix(col, print_ink * (0.49 + peak * 0.36), paint * (fabric == 5 ? 0.35 : (field ? 0.58 : 0.94)));
			}
		}
	}
}
