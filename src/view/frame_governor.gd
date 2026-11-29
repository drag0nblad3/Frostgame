class_name FrameGovernor
extends Node
## Caps the frame rate to save phone battery and heat. A turn-based table does
## not need 120 Hz: draw at the active cap while the player touches the screen
## or something animates, then drop to the idle cap. Purely visual; game rules
## and seeded dice are unaffected.

const ACTIVE_FPS := [30, 60, 60]
const IDLE_FPS := 30
const LINGER := 1.5

## Returns true while something on screen is moving (events, camera tweens).
var busy: Callable
var _since_input := 0.0
var _cap := -1


static func active_fps() -> int:
	return ACTIVE_FPS[GraphicsQuality.mode()]


## Idle throttling on phones and the lighter profiles; High on desktop stays smooth.
static func idle_fps() -> int:
	if OS.has_feature("mobile") or GraphicsQuality.mode() < 2:
		return mini(IDLE_FPS, active_fps())
	return active_fps()


## Off for headless runs and for tool/test scripts (a scripted SceneTree),
## which count frames and must not be slowed down.
static func enabled() -> bool:
	var tree := Engine.get_main_loop()
	return DisplayServer.get_name() != "headless" and tree != null and tree.get_script() == null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(enabled())
	set_process_input(enabled())


func _input(_event: InputEvent) -> void:
	_since_input = 0.0


func _process(delta: float) -> void:
	_since_input += delta
	var moving := _since_input < LINGER or (busy.is_valid() and bool(busy.call()))
	_set_cap(active_fps() if moving else idle_fps())


func _set_cap(fps: int) -> void:
	if fps != _cap:
		_cap = fps
		Engine.max_fps = fps


func _exit_tree() -> void:
	if enabled():
		Engine.max_fps = active_fps()
