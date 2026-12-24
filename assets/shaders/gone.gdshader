shader_type spatial;
render_mode unshaded, shadows_disabled;
// Switches one surface of a mesh off: every triangle collapses to nothing.
void vertex() { VERTEX = vec3(0.0); }
