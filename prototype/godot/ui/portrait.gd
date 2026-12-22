extends "res://ui/club_canvas.gd"

@export var atlas: Texture2D = preload("res://players.png")
@export_range(0, 5) var index := 0
@export var radius := 44
@export var highlighted := false
var avatar: Texture2D


func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw():
	draw_circle(Vector2.ZERO, radius + 5, BLUE if highlighted else INK, true, -1, true)
	draw_circle(Vector2.ZERO, radius + 3, IVORY, true, -1, true)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var tile := Vector2(index % 3, floori(index / 3.0))
	for step in 80:
		var direction := Vector2.from_angle(TAU * step / 80)
		points.append(direction * radius)
		var sample := Vector2.ONE * 0.5 + direction * 0.49
		uv.append(sample if avatar else (tile + sample) / Vector2(3, 2))
	draw_colored_polygon(points, Color.WHITE, uv, avatar if avatar else atlas)
