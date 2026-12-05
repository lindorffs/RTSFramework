shader_type sky;

// --- SETTINGS YOU CAN TWEAK IN INSPECTOR ---
uniform vec3 sky_color : source_color = vec3(0.0, 0.0, 0.02); // Very dark blue/black space background
uniform vec3 star_color : source_color = vec3(0.9, 0.95, 1.0); // Slightly blue-white stars

// Layer 1: Tiny, dense background stars
uniform float layer1_scale : hint_range(50.0, 500.0) = 200.0;
uniform float layer1_intensity : hint_range(0.1, 5.0) = 2.0;

// Layer 2: Sparse, brighter stars
uniform float layer2_scale : hint_range(10.0, 200.0) = 50.0;
uniform float layer2_intensity : hint_range(0.1, 5.0) = 3.0;
// -------------------------------------------

// A standard pseudo-random function. It takes a 2D coordinate and 
// spits out a seemingly random number between 0.0 and 1.0.
float random(vec2 uv) {
    return fract(sin(dot(uv.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

// This generates the star pattern
float generate_stars(vec2 uv, float scale, float intensity) {
    // 1. Scale the space coordinates up to create a dense grid
    vec2 scaled_uv = uv * scale;
    
    // 2. 'floor' snaps coordinates to integers, creating a grid of blocks.
    // We get a single random number for that whole block.
    float base_noise = random(floor(scaled_uv));
    
    // 3. The Threshold Trick:
    // Squaring a number between 0 and 1 makes it smaller.
    // Raising it to a high power (like 20.0) makes everything except 
    // the values very close to 1.0 drop to almost zero.
    // This turns a noisy grey image into mostly black with tiny bright specks.
    float star_specks = pow(base_noise, 20.0);
    
    return star_specks * intensity;
}

void sky() {
    // EYEDIR is provided by Godot. It's the 3D direction relative to the camera.
    // We convert this 3D direction into 2D spherical coordinates (UVs).
    vec2 sky_uv = vec2(atan(EYEDIR.z, EYEDIR.x) / (2.0 * PI), acos(EYEDIR.y) / PI);

    // Generate the two layers
    float stars1 = generate_stars(sky_uv, layer1_scale, layer1_intensity);
    //float stars2 = generate_stars(sky_uv + vec2(0.5), layer2_scale, layer2_intensity); // Offset layer 2 so they don't overlap

    // Combine the layers
    float total_stars = clamp(stars1, 0.0, 1.0);
    
    // Mix the background space color with the star color based on the star map
    vec3 final_sky = mix(sky_color, star_color, total_stars);
    
    COLOR = final_sky;
}