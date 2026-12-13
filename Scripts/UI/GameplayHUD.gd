extends CanvasLayer

@onready var health_bar: ProgressBar = $Panel/Margin/VBox/Health
@onready var health_text: Label = $Panel/Margin/VBox/HealthText
@onready var coins_text: Label = $Panel/Margin/VBox/Coins
@onready var powerup_text: Label = $Panel/Margin/VBox/Powerup

var player: Node


func bind_player(target: Node) -> void:
	player = target
	player.health_changed.connect(_on_health_changed)
	player.data_coins_changed.connect(_on_coins_changed)
	player.powerup_changed.connect(_on_powerup_changed)
	_on_health_changed(player.current_health, player.max_health)
	_on_coins_changed(player.data_coins)
	_on_powerup_changed(player.active_powerup_name, player.powerup_time_remaining)


func _process(_delta: float) -> void:
	if player != null and is_instance_valid(player) and player.powerup_time_remaining > 0.0:
		powerup_text.text = "%s  %.1fs" % [player.active_powerup_name, player.powerup_time_remaining]


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_text.text = "BYTE  %d / %d HP" % [current, maximum]


func _on_coins_changed(total: int) -> void:
	coins_text.text = "DATA COINS  %d" % total


func _on_powerup_changed(powerup_label: String, remaining_seconds: float) -> void:
	if powerup_label.is_empty():
		powerup_text.text = "POWER-UP  -"
	elif remaining_seconds <= 0.0:
		powerup_text.text = "POWER-UP  %s" % powerup_label
	else:
		powerup_text.text = "%s  %.1fs" % [powerup_label, remaining_seconds]
