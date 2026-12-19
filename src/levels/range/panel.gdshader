shader_type spatial;
render_mode diffuse_lambert;

// Four finishes in raw_assets/levels/range/atlas.py. The destructible panels
// span a grid of cells. The penetration lane uses one unit box per sheet,
// with finish and metalness packed in INSTANCE_CUSTOM.rg.
uniform sampler2D finishes : source_color, filter_linear_mipmap;
uniform vec2 cell_size = vec2(1.0);
uniform ivec2 grid = ivec2(0);
uniform int pattern = 0;

varying flat float metal;

void vertex() {
    int tile_id = pattern;
    vec2 sheet = VERTEX.xy / cell_size + 0.5;
    metal = 0.0;
    if (grid.x > 0) {
        vec2 cell = vec2(float(INSTANCE_ID % grid.x), float(INSTANCE_ID / grid.x));
        sheet = (cell + sheet) / vec2(grid);
    } else {
        tile_id = int(round(INSTANCE_CUSTOM.r * 3.0));
        metal = INSTANCE_CUSTOM.g;
    }
    vec2 tile = vec2(float(tile_id % 2), float(tile_id / 2));
    UV = (vec2(520.0, 1416.0) + tile * 256.0 + vec2(sheet.x, 1.0 - sheet.y) * 240.0) / 2048.0;
}

void fragment() {
    ALBEDO = texture(finishes, UV).rgb * COLOR.rgb;
    ROUGHNESS = mix(0.85, 0.45, metal);
    METALLIC = metal;
}
