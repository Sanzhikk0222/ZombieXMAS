extends Control

const TRAINING_TEXT := [
	"Двигайся по площади клавишами WASD или стрелками.",
	"Выбери снежкомёт (2) и целься в мишень ЛКМ. Пробел помогает навести, но может промахнуться.",
	"Нажми R. Дождись, пока снежкомёт снова зарядится.",
	"Нажми E на свободном месте, чтобы поставить баррикаду.",
	"Обучение пройдено. Нажми «В бой» или Enter, чтобы начать первый раунд.",
]
const SNOWBALL_ICON := preload("res://art/ui/red-launcher.png")
const GIFT_ICON := preload("res://art/ui/gift-weapon.png")
const BELL_ICON := preload("res://art/ui/bell-weapon.png")
const UPGRADE_ICONS := {
	"snow": SNOWBALL_ICON, "gift": GIFT_ICON, "bell": BELL_ICON,
	"ammo": preload("res://art/ui/snow-stack.png"), "health": preload("res://art/ui/health.png"),
	"laser": preload("res://art/ui/laser.png"), "wall": preload("res://art/wall.png"),
}
const LASER_ICON := preload("res://art/ui/laser.png")
const READY_MARK := Color("#eac38c")
const DONE_MARK := Color("#81b5c9")
const EMPTY_MARK := Color("#394e63")

@onready var game = $"../../Game"
@onready var round_text: Label = $Round/Title
@onready var round_detail: Label = $Round/Detail
@onready var ammo_title: Label = $Ammo/Title
@onready var ammo_text: Label = $Ammo/Text
@onready var ammo_detail: Label = $Ammo/Detail
@onready var ammo_icon: TextureRect = $Ammo/Icon
@onready var health_text: Label = $Health/Text
@onready var health_bar: ProgressBar = $Health/Bar
@onready var damage_bar: ProgressBar = $Health/Damage
@onready var training: PanelContainer = $Training
@onready var tutorial_completed_box: CheckBox = $Training/Content/TutorialCompleted
@onready var upgrade: ColorRect = $Upgrade
@onready var dialog: ColorRect = $Dialog
var damage_hold := 0.0
var shown_upgrade_wave := 0
var tutorial_bounce_tween: Tween
var was_dialog_visible := false


func _ready() -> void:
	tutorial_completed_box.set_pressed_no_signal(GameSettings.tutorial_completed)


func _process(delta: float) -> void:
	update_health(delta)
	update_magazine()
	$Build/Text.text = "%d / %d" % [game.supplies, game.MAX_BARRICADES]
	for i in $Rounds.get_child_count():
		$Rounds.get_child(i).set_pressed_no_signal(i == game.active_tool)
	update_round_label()
	update_overlays()


func update_health(delta: float) -> void:
	var hp: float = game.player_health
	health_text.text = "%d / %d" % [ceili(hp), int(game.max_health)]
	if hp < health_bar.value:
		damage_hold = 0.22
	damage_hold = maxf(0, damage_hold - delta)
	health_bar.max_value = game.max_health
	damage_bar.max_value = game.max_health
	health_bar.value = hp
	if hp > damage_bar.value:
		damage_bar.value = hp
	elif damage_hold <= 0.0:
		damage_bar.value = move_toward(damage_bar.value, hp, delta * 44.0)


func update_magazine() -> void:
	match game.active_tool:
		game.Tool.LASER:
			ammo_icon.texture = LASER_ICON
			ammo_title.text = "ЭЛЬФИЙСКИЙ ЛАЗЕР"
			ammo_text.text = "%d / %d" % [game.laser_charges, game.laser_capacity()]
			if game.laser_charges == 0:
				ammo_detail.text = "Заряды в следующем раунде"
			else:
				ammo_detail.text = "Остывает %.1f с" % game.cooldown if game.cooldown > 0 else "До трёх целей на линии"
		game.Tool.GIFT:
			ammo_icon.texture = GIFT_ICON
			ammo_title.text = "СНЕЖНЫЙ ПОДАРОК"
			ammo_text.text = "%d / %d" % [game.gift_charges, game.gift_capacity()]
			ammo_detail.text = "Большая область попадания" if game.gift_charges > 0 else "Запас в следующем раунде"
		game.Tool.BELL:
			ammo_icon.texture = BELL_ICON
			ammo_title.text = "МОРОЗНЫЙ КОЛОКОЛ"
			ammo_text.text = "Готов" if game.bell_recovery_left <= 0 else "%.1f с" % game.bell_recovery_left
			ammo_detail.text = "Замедляет зомби рядом"
		game.Tool.SHOVEL:
			ammo_icon.texture = preload("res://art/ui/shovel.png")
			ammo_title.text = "СНЕЖНАЯ ЛОПАТА"
			ammo_text.text = "Готова" if game.cooldown <= 0 else "%.1f с" % game.cooldown
			ammo_detail.text = "До пяти целей перед героем"
		_:
			ammo_icon.texture = SNOWBALL_ICON
			ammo_title.text = "СНЕЖКОМЁТ"
			ammo_text.text = "%d / %d" % [game.ammo, game.magazine]
			if game.reload_left > 0:
				ammo_detail.text = "Перезарядка   %d%%" % clampi(int(100.0 * (1.0 - game.reload_left / game.reload_duration())), 0, 100)
			elif game.ammo == 0:
				ammo_detail.text = "Магазин пуст   ·   нажми R"
			else:
				ammo_detail.text = "R   Перезарядка"


func update_round_label() -> void:
	if game.phase == game.Phase.TRAINING:
		round_text.text = "Обучение"
		round_detail.text = "ЗАДАНИЯ  %d / 4" % game.training_step
	elif game.wave_break and game.phase == game.Phase.SURVIVE:
		round_text.text = "Раунд %02d / %02d" % [game.wave, game.ROUNDS.size()]
		round_detail.text = "НАЧАЛО ЧЕРЕЗ %d" % ceili(game.spawn_wait)
	else:
		var remaining: int = game.ROUNDS[game.wave - 1].length() - game.spawned + game.enemies.size()
		round_text.text = "Раунд %02d / %02d" % [game.wave, game.ROUNDS.size()]
		round_detail.text = "ВРАГОВ ОСТАЛОСЬ  %d" % maxi(0, remaining)
	var training_round: bool = game.phase == game.Phase.TRAINING
	var active: int = game.training_step if training_round else game.wave - 1
	var cleared: bool = game.phase in [game.Phase.UPGRADE, game.Phase.WON]
	var markers := $Round/Marks.get_children()
	for index in markers.size():
		var mark: ColorRect = markers[index]
		mark.visible = not training_round or index < 4
		mark.color = DONE_MARK if index < active or (cleared and index == active) else (READY_MARK if index == active else EMPTY_MARK)


func update_overlays() -> void:
	training.visible = game.phase == game.Phase.TRAINING and not game.is_paused
	if training.visible:
		$Training/Content/Title.text = "Обучение  ·  %d / 4" % (game.training_step + 1) if game.training_step < 4 else "Обучение пройдено"
		$Training/Content/Instruction.text = TRAINING_TEXT[game.training_step]
		$Training/Content/Buttons/Skip.visible = game.training_step < 4
		$Training/Content/Buttons/Ready.visible = game.training_step == 4
	upgrade.visible = game.phase == game.Phase.UPGRADE and not game.is_paused
	if not upgrade.visible:
		shown_upgrade_wave = 0
	if upgrade.visible and shown_upgrade_wave != game.wave:
		shown_upgrade_wave = game.wave
		for index in 3:
			var choice: Array = game.upgrade_item(index)
			var card: Button = $Upgrade/Panel/Cards.get_child(index)
			card.get_node("Title").text = choice[0]
			card.get_node("Amount").text = choice[1]
			card.get_node("Description").text = choice[2]
			card.get_node("Illustration").texture = UPGRADE_ICONS[choice[3]]
			card.accessibility_name = "%s. %s. %s" % [choice[0], choice[1], choice[2]]
		$Upgrade/Panel/Subtitle.text = "Раунд %02d пройден. Один выбор перед следующим раундом." % game.wave
	dialog.visible = game.is_paused or game.phase == game.Phase.WON or game.phase == game.Phase.LOST
	if dialog.visible and not was_dialog_visible:
		$Dialog/Panel/Content/Continue.grab_focus()
	was_dialog_visible = dialog.visible
	if dialog.visible:
		var content := $Dialog/Panel/Content
		var title: Label = content.get_node("Title")
		var is_victory: bool = not game.is_paused and game.phase == game.Phase.WON
		title.text = "Пауза" if game.is_paused else ("Победа!" if is_victory else "Раунд окончен")
		content.get_node("Subtitle").text = "Игра приостановлена." if game.is_paused else ("Все враги повержены. Отличная работа!" if is_victory else "У героя закончилось здоровье.")
		title.add_theme_color_override("font_color", Color("#ffe08a") if is_victory else (Color("#ffaaa0") if not game.is_paused else Color("#fff0d4")))
		content.get_node("Continue").text = "Продолжить" if game.is_paused else "Сыграть ещё"


func _on_tool(index: int) -> void:
	game.select_tool(index)


func _on_build() -> void:
	if game.can_play():
		game.place_barricade()


func _on_upgrade(index: int) -> void:
	game.choose_upgrade(index)
	shown_upgrade_wave = 0


func _on_begin() -> void:
	game.begin_rounds()
	if game.training_step == 4:
		GameSettings.set_tutorial_completed(true)
	tutorial_completed_box.set_pressed_no_signal(GameSettings.tutorial_completed)


func _on_tutorial_completed_toggled(enabled: bool) -> void:
	GameSettings.set_tutorial_completed(enabled)
	if tutorial_bounce_tween != null and tutorial_bounce_tween.is_running():
		tutorial_bounce_tween.kill()
	tutorial_completed_box.offset_transform_scale = Vector2.ONE
	tutorial_bounce_tween = create_tween()
	tutorial_bounce_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tutorial_bounce_tween.tween_property(tutorial_completed_box, "offset_transform_scale", Vector2(1.09, 1.09), 0.10)
	tutorial_bounce_tween.tween_property(tutorial_completed_box, "offset_transform_scale", Vector2.ONE, 0.16)


func _on_continue() -> void:
	if game.is_paused:
		game.is_paused = false
	else:
		game.begin_rounds()


func _on_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
