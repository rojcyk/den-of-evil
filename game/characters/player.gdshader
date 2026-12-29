shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, diffuse_lambert;

// The traveller is always at the centre of the view and owns its material.
#define PLAYER_SURFACE
#include "res://game/world/paint.gdshaderinc"
