class_name ReconstructedOffscreenIndicator
extends Node2D

const SCREEN_CENTER := Vector2(450.0, 300.0)
const LEFT_MARGIN := 400.0
const RIGHT_MARGIN := 460.0
const VERTICAL_MARGIN := 250.0

var target: ReconstructedFighter
var arrow_color := Color.WHITE
var distance_anchor: Node2D
var distance_label: Label


func _ready() -> void:
	position = SCREEN_CENTER
	visible = false
	distance_anchor = Node2D.new()
	distance_anchor.position = Vector2(0.0, -214.9)
	add_child(distance_anchor)
	distance_label = Label.new()
	distance_label.offset_left = -42.0
	distance_label.offset_top = -13.0
	distance_label.offset_right = 42.0
	distance_label.offset_bottom = 13.0
	distance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	distance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	distance_label.add_theme_color_override("font_color", Color.WHITE)
	distance_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	distance_label.add_theme_constant_override("shadow_offset_x", 2)
	distance_label.add_theme_constant_override("shadow_offset_y", 2)
	distance_label.add_theme_font_size_override("font_size", 16)
	distance_anchor.add_child(distance_label)
	queue_redraw()


func configure(next_target: ReconstructedFighter, next_color: Color) -> void:
	target = next_target
	arrow_color = next_color
	queue_redraw()


func update_indicator(camera_center: Vector2) -> void:
	if not is_instance_valid(target) or target.lives <= 0:
		visible = false
		return
	var difference := target.global_position - camera_center
	rotation = difference.angle() + PI * 0.5
	distance_anchor.rotation = -rotation
	distance_label.text = str(roundi(difference.length()))
	visible = (
		target.global_position.y <= camera_center.y - VERTICAL_MARGIN
		or target.global_position.y >= camera_center.y + VERTICAL_MARGIN
		or target.global_position.x <= camera_center.x - LEFT_MARGIN
		or target.global_position.x >= camera_center.x + RIGHT_MARGIN
	)


func _draw() -> void:
	var outline := PackedVector2Array([
		Vector2(0.0, -272.0),
		Vector2(23.0, -238.0),
		Vector2(10.0, -238.0),
		Vector2(10.0, -204.0),
		Vector2(-10.0, -204.0),
		Vector2(-10.0, -238.0),
		Vector2(-23.0, -238.0)
	])
	draw_colored_polygon(outline, Color.BLACK)
	var fill := PackedVector2Array([
		Vector2(0.0, -266.0),
		Vector2(17.0, -241.0),
		Vector2(7.0, -241.0),
		Vector2(7.0, -208.0),
		Vector2(-7.0, -208.0),
		Vector2(-7.0, -241.0),
		Vector2(-17.0, -241.0)
	])
	draw_colored_polygon(fill, arrow_color)
