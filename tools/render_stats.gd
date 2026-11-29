extends SceneTree
## Prints render cost of the battle table for one graphics mode, for perf checks:
##   xvfb-run -a godot --rendering-method gl_compatibility --resolution 1280x720 \
##     -s tools/render_stats.gd -- [mode 0-2] [scenario]
## Draw calls and primitives are what matter on phones; wall time under xvfb does not.

var _scene: Node
var _frames := 0
var _samples := 0
var _draws := 0
var _prims := 0
var _objects := 0
var _process_ms := 0.0


func _initialize() -> void:
	call_deferred("_setup")


func _setup() -> void:
	var args := OS.get_cmdline_user_args()
	GraphicsQuality._mode = clampi(int(args[0]), 0, 2) if args.size() > 0 else 1
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	_scene.watch_mode = true
	_scene._scenario_id = args[1] if args.size() > 1 else "treasure_skirmish"
	_scene.new_game(17)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 60 or not _scene._board_view.scenery_ready():
		return false
	_samples += 1
	_draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_prims += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_objects += int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_process_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if _samples < 30:
		return false
	var meshes := root.find_children("*", "MeshInstance3D", true, false).size()
	var multis := root.find_children("*", "MultiMeshInstance3D", true, false).size()
	var lights := root.find_children("*", "Light3D", true, false).size()
	var particles := root.find_children("*", "GPUParticles3D", true, false).size() + root.find_children("*", "CPUParticles3D", true, false).size()
	var processing := 0
	for n: Node in root.find_children("*", "Node", true, false):
		if n.is_processing():
			processing += 1
	print("render_stats mode=%d draws=%d prims=%dk objects=%d process=%.2fms meshes=%d multimeshes=%d lights=%d particles=%d processing_nodes=%d" % [
		GraphicsQuality._mode, _draws / _samples, _prims / _samples / 1000, _objects / _samples,
		_process_ms / _samples, meshes, multis, lights, particles, processing])
	return true
