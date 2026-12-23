extends Node
## Gameplay feel values. Editable live from the F1 tuning panel; saved to user://tuning.cfg.

signal changed

const PATH := "user://tuning.cfg"

## key, label, min, max, step, default
const PARAMS := [
	["gravity", "Gravity", 300.0, 2000.0, 10.0, 950.0],
	["max_fall", "Max fall speed", 200.0, 1500.0, 10.0, 680.0],
	["bounce_min", "Bounce strength", 300.0, 1500.0, 10.0, 780.0],
	["restitution", "Bounciness", 0.3, 1.5, 0.05, 1.0],
	["max_speed", "Speed cap", 600.0, 3000.0, 50.0, 1500.0],
	["start_speed", "Scroll speed (start)", 100.0, 700.0, 10.0, 280.0],
	["top_speed", "Scroll speed (max)", 200.0, 1200.0, 10.0, 560.0],
	["speed_ramp", "Speed-up per metre", 0.0, 2.0, 0.05, 0.3],
	["wind", "Forward wind pull", 0.0, 3.0, 0.05, 0.3],
	["wall_bounce", "Left wall bounciness", 0.3, 1.5, 0.05, 1.0],
	["vine_max_len", "Max vine length", 80.0, 700.0, 10.0, 320.0],
	["follow_x", "Camera follow point", 0.25, 0.7, 0.01, 0.42],
	["ceiling_y", "Height limit (sky ceiling)", -1000.0, 300.0, 10.0, 40.0],
	["ceiling_bounce", "Ceiling bounce-back", 0.0, 1.5, 0.05, 0.6],
]

var values: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset_defaults(false)
	var c := ConfigFile.new()
	# Test runs always use the shipped feel, never this PC's F1 tweaks.
	if not Save.is_test_run() and c.load(PATH) == OK:
		for p in PARAMS:
			values[p[0]] = float(c.get_value("tune", p[0], p[5]))


func v(key: String) -> float:
	return values[key]


## True when nothing was changed in the F1 panel, so scores are comparable online.
func is_default() -> bool:
	for p in PARAMS:
		if not is_equal_approx(float(values[p[0]]), float(p[5])):
			return false
	return true


func set_value(key: String, value: float) -> void:
	values[key] = value
	save()
	changed.emit()


func reset_defaults(persist: bool = true) -> void:
	for p in PARAMS:
		values[p[0]] = p[5]
	if persist:
		save()
		changed.emit()


func save() -> void:
	var c := ConfigFile.new()
	for k in values:
		c.set_value("tune", k, values[k])
	c.save(PATH)


func as_text() -> String:
	var lines: PackedStringArray = ["Dandy Drift tuning:"]
	for p in PARAMS:
		lines.append("%s = %s" % [p[0], str(snappedf(values[p[0]], 0.001))])
	return "\n".join(lines)
