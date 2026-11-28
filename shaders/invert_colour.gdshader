shader_type canvas_item;

void vertex() {
	// Called for every vertex the material is visible on.
}

void fragment() {
    vec4 tex_colour = texture(TEXTURE, UV);
    COLOR = vec4(
        1.0 - tex_colour.rgb,
        tex_colour.a // keep transparency
    );
	// Called for every pixel the material is visible on.
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
