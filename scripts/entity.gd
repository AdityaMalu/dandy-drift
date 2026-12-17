extends Node2D
## Coins, critters, spike balls and power-ups that float in the meadow sky.

enum Kind { COIN, CRITTER, SPIKE, POWER }

var kind: int = Kind.COIN
var power: String = ""
var radius: float = 18.0
var dead: bool = false
var base_y: float = 0.0
var drift: float = 0.0
var bob: float = 0.0
var sprite: Node2D

var _t: float = 0.0
var _knocked: bool = false
var _kv := Vector2.ZERO


func _ready() -> void:
	_t = randf() * TAU


func tick(delta: float) -> void:
	_t += delta
	if _knocked:
		_kv.y += 1500.0 * delta
		position += _kv * delta
		rotation += 9.0 * delta
		return
	match kind:
		Kind.CRITTER:
			position.x -= drift * delta
			position.y = base_y + sin(_t * 2.2) * bob
		Kind.SPIKE:
			rotation += 1.4 * delta
			position.y = base_y + sin(_t * 1.3) * bob
		Kind.POWER:
			position.y = base_y + sin(_t * 3.0) * 8.0
			sprite.scale = Vector2.ONE * (0.75 + sin(_t * 6.0) * 0.04)


func knock(from: Vector2) -> void:
	_knocked = true
	dead = true
	var away := (position - from).normalized()
	_kv = Vector2(260.0 + away.x * 200.0, -520.0)
	z_index = 4


func collect() -> void:
	dead = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE * 1.8, 0.18)
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(queue_free)
