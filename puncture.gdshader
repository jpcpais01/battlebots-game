shader_type spatial;
render_mode unshaded, cull_disabled;

// Only ruptured pieces need fragment rejection. Keep early depth tests
// on every clean or merely dented plate in the ring.
#define OPEN_SEAMS
#include "res://metal_surface.gdshaderinc"
