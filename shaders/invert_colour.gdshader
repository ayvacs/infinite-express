shader_type canvas_item;
// This is a shader that inverts the colour
// of any image its applied to.


// Fragment means run this function
// on each pixel.
void fragment()
{
    // Invert the colour of each px by applying 1-COLOUR
    vec4 tex_colour = texture(TEXTURE, UV);
    COLOR = vec4(
        1.0 - tex_colour.rgb,
        tex_colour.a); // keep transparency
}
