class_name Fx

const WATER := preload("res://materials/water.tres")
const STREAM := preload("res://materials/water_stream.gdshader")
const POOL := preload("res://materials/water_pool.gdshader")
const G := Vector3(0, -9.8, 0)


## Stretched water drops that line up with their velocity.
static func drops(amount: int, life: float, dir: Vector3, spread: float, vmin: float, vmax: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.top_level = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 3.2
	m.radial_segments = 8
	m.rings = 4
	m.material = WATER
	p.mesh = m
	return p


static func stream_material(fan := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = STREAM
	m.set_shader_parameter("edge_fade", 1.0 if fan else 0.0)
	return m


static func pool_material(blobby := true, seed := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = POOL
	m.set_shader_parameter("wobble", 1.0 if blobby else 0.0)
	m.set_shader_parameter("seed", seed)
	return m


## Tube along a ballistic arc starting at the origin with velocity v; ends at floor_y (relative).
static func stream_mesh(v: Vector3, radius: float, floor_y: float) -> ArrayMesh:
	var pts: Array[Vector3] = []
	var t := 0.0
	var p := Vector3.ZERO
	while p.y > floor_y and pts.size() < 40:
		pts.append(p)
		t += 0.025
		p = v * t + 0.5 * G * t * t
	pts.append(Vector3(p.x, floor_y, p.z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	var rings: Array = []
	for i in pts.size():
		var fwd := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := fwd.cross(Vector3.UP if absf(fwd.y) < 0.95 else Vector3.RIGHT).normalized()
		var up := side.cross(fwd).normalized()
		var r := radius * (1.0 + 0.6 * float(i) / pts.size())
		var ring: Array = []
		for k in segs + 1:
			var a := TAU * k / segs
			var n := side * cos(a) + up * sin(a)
			ring.append([pts[i] + n * r * Vector3(1, 1, 1), n, Vector2(float(k) / segs, float(i) / (pts.size() - 1))])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in segs:
			var q := [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i][k], rings[i + 1][k + 1], rings[i + 1][k]]
			for v3 in q:
				st.set_normal(v3[1])
				st.set_uv(v3[2])
				st.add_vertex(v3[0])
	return st.commit()


## Water sheet fanning out of a joint: a sector in the plane across the pipe axis (local Y),
## centred on `up` (local), drooping under gravity. UV.y runs from the pipe outwards.
static func fan_mesh(up: Vector3, angle: float, r0: float, r1: float, droop: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 12
	var rows := 5
	var grid: Array = []
	for i in rows + 1:
		var row: Array = []
		var f := float(i) / rows
		var r := lerpf(r0, r1, f)
		for k in cols + 1:
			var a := -angle / 2 + angle * k / cols
			var d := up.rotated(Vector3.UP, a)
			row.append([d * r - up * droop * f * f, Vector2(float(k) / cols, f)])
		grid.append(row)
	for i in rows:
		for k in cols:
			for c in [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i][k], grid[i + 1][k + 1], grid[i + 1][k]]:
				st.set_uv(c[1])
				st.add_vertex(c[0])
	st.generate_normals()
	return st.commit()


static func confetti() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 160
	p.lifetime = 3.0
	p.direction = Vector3.UP
	p.spread = 45.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -3, 0)
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([Color.RED, Color.YELLOW, Color(0.2, 0.8, 1), Color(0.3, 0.9, 0.3), Color.MAGENTA])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_initial_ramp = g
	var m := QuadMesh.new()
	m.size = Vector2(0.05, 0.03)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material = mat
	p.mesh = m
	return p
