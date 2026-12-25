shader_type spatial;
// The comic's last pass for the picture that has only the enemies you see through in it (SeeThroughPicture): the same light, shadows and lines as over the whole picture, told in a way
// that also says how near each spot is.
#define ALONE
#include "res://assets/shaders/comic/see_through/packed.gdshaderinc"
#include "res://assets/shaders/comic/screen.gdshaderinc"
uniform vec4 where = vec4(-1.0, -1.0, 1.0, 1.0);   // the part of the screen they're in
uniform int layer = 0;   // the drawing layer that only that picture's camera sees: it's in no other picture

void vertex() {
	POSITION = int(CAMERA_VISIBLE_LAYERS) == layer ? vec4(mix(where.xy, where.zw, VERTEX.xy * 0.5 + 0.5), 1.0, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
