shader_type spatial;
// The comic's last pass for the picture that has only the enemies you see through in it (SeeThroughPicture): the same light, shadows and lines as over the whole picture, told in a way
// that also says how near each spot is.
#define ALONE
#include "res://assets/shaders/comic/see_through/packed.gdshaderinc"
#include "res://assets/shaders/comic/screen.gdshaderinc"
uniform int layer = 0;   // the drawing layer that only that picture's camera sees: it's in no other picture

void vertex() {
	POSITION = int(CAMERA_VISIBLE_LAYERS) == layer ? vec4(VERTEX.xy, 1.0, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
