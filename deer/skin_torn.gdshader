shader_type spatial;
render_mode cull_disabled;      // he is a closed skin, so this only matters if something goes wrong: better the far side of him than a hole
// the same skin with a bite out of one ear. Kept apart so that no other deer has anything in his shader that could take a piece off him
#define TORN
#include "res://deer/skin.gdshaderinc"
