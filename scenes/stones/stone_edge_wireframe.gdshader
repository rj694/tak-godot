shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, depth_test_always, shadows_disabled;

// Material properties
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 edge_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float edge_width : hint_range(0.0, 20.0) = 1.0;
uniform float edge_smoothness : hint_range(0.0, 0.1) = 0.01;

// Barycentric coordinates for edge detection
varying vec3 barycentric;

void vertex() {
	// Assign barycentric coordinates based on vertex ID for edge detection
	int vertex_id = VERTEX_ID % 3;
	if (vertex_id == 0) {
		barycentric = vec3(1.0, 0.0, 0.0);
	} else if (vertex_id == 1) {
		barycentric = vec3(0.0, 1.0, 0.0);
	} else {
		barycentric = vec3(0.0, 0.0, 1.0);
	}
}

void fragment() {
	// Calculate distance to nearest edge using barycentric coordinates
	vec3 d = fwidth(barycentric);
	vec3 edge_distance = smoothstep(vec3(0.0), d * edge_width, barycentric);
	float min_distance = min(min(edge_distance.x, edge_distance.y), edge_distance.z);
	
	// Smooth edge transition
	float edge_factor = 1.0 - smoothstep(0.0, edge_smoothness, min_distance);
	
	// Mix base color with edge color
	ALBEDO = mix(albedo.rgb, edge_color.rgb, edge_factor);
	ALPHA = albedo.a;
}