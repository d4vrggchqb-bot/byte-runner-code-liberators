extends Node2D

var phase := 1
var warning := false
var invulnerable := false
var defeated := false
var hurt_flash_left := 0.0
var attack_pattern := ""
var _pulse_time := 0.0


func set_phase(value: int) -> void:
	phase = value
	queue_redraw()


func set_warning(value: bool, is_transition_invulnerable: bool) -> void:
	warning = value
	invulnerable = is_transition_invulnerable
	queue_redraw()


func set_attack_pattern(value: String) -> void:
	attack_pattern = value


func flash_hurt() -> void:
	hurt_flash_left = 0.1
	queue_redraw()


func play_defeat() -> void:
	defeated = true
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta
	hurt_flash_left = maxf(0.0, hurt_flash_left - delta)
	queue_redraw()


func _draw() -> void:
	var glow_color := Color(0.98, 0.19, 0.68) if phase == 1 else (Color(1.0, 0.43, 0.16) if phase == 2 else Color(1.0, 0.08, 0.25))
	if warning and int(_pulse_time * 14.0) % 2 == 0:
		glow_color = Color(1.0, 0.9, 0.35)
	if invulnerable:
		glow_color = Color(0.3, 0.95, 1.0)
	if hurt_flash_left > 0.0:
		glow_color = Color.WHITE
	if defeated:
		glow_color = Color(0.4, 0.42, 0.52, 0.55)
	var bob := sin(_pulse_time * (7.0 if phase == 3 else 3.0)) * (2.0 if not defeated else 0.0)
	# Pixel-cut silhouette, layered armor, horns, and a luminous virus core.
	draw_rect(Rect2(-30, -22 + bob, 60, 44), Color(0.035, 0.035, 0.09, 1.0))
	draw_rect(Rect2(-24, -30 + bob, 48, 60), Color(0.10, 0.055, 0.18, 1.0))
	draw_rect(Rect2(-18, -36 + bob, 12, 10), glow_color)
	draw_rect(Rect2(6, -36 + bob, 12, 10), glow_color)
	draw_rect(Rect2(-34, -13 + bob, 8, 26), Color(0.26, 0.08, 0.31, 1.0))
	draw_rect(Rect2(26, -13 + bob, 8, 26), Color(0.26, 0.08, 0.31, 1.0))
	draw_rect(Rect2(-18, -17 + bob, 36, 34), glow_color.darkened(0.42))
	draw_rect(Rect2(-11, -11 + bob, 22, 22), glow_color)
	draw_rect(Rect2(-5, -5 + bob, 10, 10), Color(1.0, 0.94, 0.84, 1.0))
	draw_rect(Rect2(-23, -5 + bob, 7, 5), Color(0.04, 0.02, 0.07, 1.0))
	draw_rect(Rect2(16, -5 + bob, 7, 5), Color(0.04, 0.02, 0.07, 1.0))
	draw_rect(Rect2(-27, 20 + bob, 11, 12), glow_color.darkened(0.35))
	draw_rect(Rect2(-7, 24 + bob, 9, 13), glow_color)
	draw_rect(Rect2(9, 24 + bob, 9, 13), glow_color)
	draw_rect(Rect2(16, 20 + bob, 11, 12), glow_color.darkened(0.35))
	for index in range(phase + 1):
		var flicker_y := -40.0 - float(index) * 7.0
		draw_rect(Rect2(-2.0 + float(index % 2) * 3.0, flicker_y, 4, 4), glow_color)
