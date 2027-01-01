shader_type spatial;
// Built parts while one of them blocks the view. A shader of its own, as discarding costs phones time even where nothing is cut.
render_mode diffuse_burley, specular_disabled;
#define CUT
#include "piece.gdshaderinc"
