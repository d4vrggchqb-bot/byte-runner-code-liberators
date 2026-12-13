extends CanvasLayer

@onready var title_label: Label = $Panel/Content/Title
@onready var phase_label: Label = $Panel/Content/Phase
@onready var health_bar: ProgressBar = $Panel/Content/Health
@onready var health_text: Label = $Panel/Content/HealthText
@onready var warning_label: Label = $Panel/Content/Warning
@onready var warning_timer: Timer = $WarningTimer

var boss: Node


func _ready() -> void:
	warning_timer.timeout.connect(_clear_warning)


func bind_boss(target: Node) -> void:
	boss = target
	boss.health_changed.connect(_on_health_changed)
	boss.phase_changed.connect(_on_phase_changed)
	boss.attack_cue.connect(_on_attack_cue)
	_on_health_changed(boss.current_health, boss.max_health)
	_on_phase_changed(boss.phase)


func show_victory() -> void:
	warning_timer.stop()
	warning_label.text = "ROOT VIRUS DEFEATED"
	warning_label.add_theme_color_override("font_color", Color(0.28, 1.0, 0.68))
	phase_label.text = "CORE PURGED"
	health_bar.value = 0


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_text.text = "%d / %d" % [current, maximum]


func _on_phase_changed(new_phase: int) -> void:
	phase_label.text = "PHASE %d  //  %s" % [new_phase, ["BREACH", "ESCALATION", "CRITICAL"][new_phase - 1]]
	if new_phase == 3:
		phase_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.28))
	else:
		phase_label.add_theme_color_override("font_color", Color(0.2, 0.92, 0.95))


func _on_attack_cue(pattern_name: String, duration: float) -> void:
	warning_label.text = "WARNING // " + pattern_name.replace("_", " ").to_upper()
	warning_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.25))
	warning_timer.start(duration)


func _clear_warning() -> void:
	warning_label.text = ""
