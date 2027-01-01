shader_type spatial;
// Houses, walls and boulders while one of them blocks the view, see SeeThrough.
render_mode diffuse_burley, specular_disabled;
#define CUT
#include "stylized.gdshaderinc"
