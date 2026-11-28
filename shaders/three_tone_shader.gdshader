shader_type canvas_item;
// This is a shader that turns everything in the game world
// into three colours:
// a light colour, a dark colour,
// and a median colour that has crosshatching.
// This has to be at the bottom of the scene
// because godot renders things from top to bottom.



// Colour pickers
uniform vec4 light_colour  : source_color = vec4(0.92, 0.92, 0.92, 1.0);
uniform vec4 median_colour : source_color = vec4(0.45, 0.45, 0.45, 1.0);
uniform vec4 dark_colour   : source_color = vec4(0.12, 0.12, 0.12, 1.0);

// Control where the shadows start and end
uniform float shadow_threshold    : hint_range(0.0, 1.0) = 0.35;
uniform float highlight_threshold : hint_range(0.0, 1.0) = 0.65;

// Control the look of the crosshatching.
uniform float hatch_size        : hint_range(2.0, 30.0) = 8.0;
uniform float hatch_thickness_1 : hint_range(0.5, 5.0)  = 1.0;
uniform float hatch_thickness_2 : hint_range(0.5, 5.0)  = 2.0;
uniform float hatch_thickness_3 : hint_range(0.5, 5.0)  = 3.0;

// Captures everything rendered behind this ColorRect
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;



// Pick the hatch thickness based on which of the levels
// the pixel's brightness falls into
// (darkest midtone means thickest hatch).
float get_hatch_thickness(float brightness)
{
    float midtone_step = (highlight_threshold - shadow_threshold)
                            / 3.0;//number of levels

    float thickness = hatch_thickness_1;
    if (brightness < (shadow_threshold + midtone_step))
        thickness = hatch_thickness_3;
    else if (brightness < (shadow_threshold + 2.0 * midtone_step))
        thickness = hatch_thickness_2;

    return thickness;
}



// Assign the final colour of the pixel
// according to the brightness and hatching.
vec4 get_colour(float brightness, bool lies_on_hatch_line)
{
    if (brightness < shadow_threshold)
        return dark_colour;
    else if (brightness > highlight_threshold)
        return light_colour;
    else if (lies_on_hatch_line)
        return median_colour;
    else
        return light_colour;
}



// Fragment is a function that runs for each pixel ("fragment")
// to calculatre its final colour.
void fragment()
{
    // Original colour of the pixel on the screen, before
    // adding any effects.
    vec4 original_colour = texture(screen_texture, SCREEN_UV);
    
    // Calc brightness w/ Rec 601 Luma magic numbers
    // Human eyes are much more sensitive to green light than blue light,
    // so green gets more weight.
    // https://en.wikipedia.org/wiki/Rec._601
    float brightness = dot(original_colour.rgb,
            vec3(0.299, 0.587, 0.114));
    
    // Crosshatching by making diagonal lines with
    // the pixel coordinates.
    float line_1 = mod(FRAGCOORD.x + FRAGCOORD.y, hatch_size);
    float line_2 = mod(FRAGCOORD.x - FRAGCOORD.y, hatch_size);
    float thickness = get_hatch_thickness(brightness);
    
    // Check if the current pixel falls on either diagonal line
    bool lies_on_hatch_line = (line_1 < thickness)
                           || (line_2 < thickness);
    
    // Apply the colour
    COLOR = get_colour(brightness, lies_on_hatch_line);
}
