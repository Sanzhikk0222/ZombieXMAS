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
@onready var upgrade: ColorRect = $Upgrade
@onready var dialog: ColorRect = $Dialog
var damage_hold := 0.0
var shown_upgrade_wave := 0
var shown_dialog := false
var checked_ending := false

@onready var shop: ColorRect = $Shop
@onready var round_clear: ColorRect = $RoundClear
@onready var defeat_skin: StyleBox = $Dialog/Panel.get_theme_stylebox("panel")


func _ready() -> void:
	Localization.register_ui(self)


func _process(delta: float) -> void:
	update_health(delta)
	update_magazine()
	$Build/Text.text = "%d / %d" % [game.supplies, game.MAX_BARRICADES]
	for i in 5:
		$Rounds.get_child(i).set_pressed_no_signal(i == game.active_tool)
	update_inventory()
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
			ammo_title.text = tr("Эльфийский лазер").to_upper()
			ammo_text.text = "%d / %d" % [game.laser_charges, game.laser_capacity()]
			if game.laser_charges == 0:
				ammo_detail.text = tr("Заряды в следующем раунде")
			else:
				ammo_detail.text = tr("Остывает %.1f с") % game.cooldown if game.cooldown > 0 else tr("До трёх целей на линии")
		game.Tool.GIFT:
			ammo_icon.texture = GIFT_ICON
			ammo_title.text = tr("Снежный подарок").to_upper()
			ammo_text.text = "%d / %d" % [game.gift_charges, game.gift_capacity()]
			ammo_detail.text = tr("Большая область попадания") if game.gift_charges > 0 else tr("Запас в следующем раунде")
		game.Tool.BELL:
			ammo_icon.texture = BELL_ICON
			ammo_title.text = tr("Морозный колокольчик").to_upper()
			ammo_text.text = tr("Готов") if game.bell_recovery_left <= 0 else tr("%.1f с") % game.bell_recovery_left
			ammo_detail.text = tr("Замедляет зомби рядом")
		game.Tool.SHOVEL:
			ammo_icon.texture = preload("res://art/ui/shovel.png")
			ammo_title.text = tr("Лопата").to_upper()
			ammo_text.text = tr("Готова") if game.cooldown <= 0 else tr("%.1f с") % game.cooldown
			ammo_detail.text = tr("До пяти целей перед героем")
		_:
			ammo_icon.texture = SNOWBALL_ICON
			ammo_title.text = tr("СНЕЖКОМЁТ")
			ammo_text.text = "%d / %d" % [game.ammo, game.magazine]
			if game.reload_left > 0:
				ammo_detail.text = tr("Перезарядка   %d%%") % clampi(int(100.0 * (1.0 - game.reload_left / game.reload_duration())), 0, 100)
			elif game.ammo == 0:
				ammo_detail.text = tr("Магазин пуст   ·   нажми R")
			else:
				ammo_detail.text = tr("R   Перезарядка")


func update_inventory() -> void:
	$Balance.visible = game.phase != game.Phase.TRAINING
	$Balance/Count.text = str(game.flakes)
	$Rounds/Bandage/Count.text = str(game.bandages)
	$Rounds/Bandage.disabled = game.bandages == 0 or game.player_health >= game.max_health or game.treatment_left > 0.0
	$Rounds/Energy.disabled = game.energy_drinks == 0 or game.energy_left > 0.0
	$Rounds/Bandage/Icon.modulate.a = 0.48 if game.bandages == 0 else 1.0
	$Rounds/Energy/Icon.modulate.a = 0.48 if game.energy_drinks == 0 else 1.0
	$Rounds/Energy/Count.text = "%d с" % ceili(game.energy_left) if game.energy_left > 0.0 else str(game.energy_drinks)
	$ShopHint.visible = game.near_shop() and game.can_play()
	$ShopHint.disabled = not game.shop_available()
	$ShopHint.text = tr("F   ·   Снежный автомат") if game.shop_available() else tr("Автомат откроется после раунда")
	$Guard.visible = game.cookie_guard
	$BandageNotice.visible = game.bandage_notice > 0.0
	$BandageNotice.modulate.a = minf(1.0, game.bandage_notice * 2.5)
	shop.visible = game.shop_open
	if shop.visible:
		$Shop/Panel/Balance.text = str(game.flakes)
		$Shop/Panel/Message.text = game.shop_message
		$Shop/Panel/Timer.text = (tr("До боя %d с.") % ceili(game.spawn_wait)) + "\n" + tr("Таймер на паузе.")
		for index in game.MARKET_ITEMS.size():
			var product: Array = game.MARKET_ITEMS[index]
			var card: Panel = $Shop/Panel.get_node("Item%d" % (index + 1))
			card.get_node("Title").text = tr(str(product[0]))
			card.get_node("Details").text = tr(str(product[1]))
			var buy: Button = card.get_node("Buy")
			buy.disabled = not game.market_stock(index) or game.flakes < product[2]
			buy.text = tr("Купить · %d") % product[2] if game.market_stock(index) else tr("Запас полон")


func update_round_label() -> void:
	if game.phase == game.Phase.TRAINING:
		round_text.text = tr("Обучение")
		round_detail.text = tr("ЗАДАНИЯ  %d / 4") % game.training_step
	elif game.phase == game.Phase.ROUND_CLEAR:
		round_text.text = tr("Раунд %02d / %02d") % [game.wave, game.ROUNDS.size()]
		round_detail.text = tr("РАУНД ПРОЙДЕН")
	elif game.wave_break and game.phase == game.Phase.SURVIVE:
		round_text.text = tr("Раунд %02d / %02d") % [game.wave, game.ROUNDS.size()]
		round_detail.text = tr("ПОДГОТОВКА  %d с") % ceili(game.spawn_wait) if game.wave > 1 else tr("НАЧАЛО ЧЕРЕЗ %d") % ceili(game.spawn_wait)
	else:
		var remaining: int = game.ROUNDS[game.wave - 1].length() - game.spawned + game.enemies.size()
		round_text.text = tr("Раунд %02d / %02d") % [game.wave, game.ROUNDS.size()]
		round_detail.text = tr("ВРАГОВ ОСТАЛОСЬ  %d") % maxi(0, remaining)
	var training_round: bool = game.phase == game.Phase.TRAINING
	var active: int = game.training_step if training_round else game.wave - 1
	var cleared: bool = game.phase in [game.Phase.ROUND_CLEAR, game.Phase.UPGRADE, game.Phase.WON]
	var markers := $Round/Marks.get_children()
	for index in markers.size():
		var mark: ColorRect = markers[index]
		mark.visible = not training_round or index < 4
		mark.color = DONE_MARK if index < active or (cleared and index == active) else (READY_MARK if index == active else EMPTY_MARK)


func update_overlays() -> void:
	training.visible = game.phase == game.Phase.TRAINING and not game.is_paused
	if training.visible:
		$Training/Content/Title.text = tr("Обучение  ·  %d / 4") % (game.training_step + 1) if game.training_step < 4 else tr("Обучение пройдено")
		$Training/Content/Instruction.text = tr(TRAINING_TEXT[game.training_step])
		$Training/Content/Buttons/Skip.visible = game.training_step < 4
		$Training/Content/Buttons/Ready.visible = game.training_step == 4
	round_clear.visible = game.phase == game.Phase.ROUND_CLEAR
	if round_clear.visible:
		var progress: float = 1.0 - game.interlude_left / game.CLEAR_DURATION
		round_clear.modulate.a = minf(smoothstep(0.0, 0.16, progress), 1.0 - smoothstep(0.80, 1.0, progress))
		$RoundClear/Banner/Title.text = tr("Последний раунд пройден") if game.wave == game.ROUNDS.size() else tr("Раунд %d пройден") % game.wave
		$RoundClear/Banner/Reward.text = tr("Награда  +%d") % game.round_reward
		$RoundClear/Banner/Progress.value = progress
	upgrade.visible = game.phase == game.Phase.UPGRADE and not game.is_paused
	if not upgrade.visible:
		shown_upgrade_wave = 0
	if upgrade.visible and shown_upgrade_wave != game.wave:
		shown_upgrade_wave = game.wave
		for index in 3:
			var choice: Array = game.upgrade_item(index)
			var card: Button = $Upgrade/Panel/Cards.get_child(index)
			card.get_node("Title").text = tr(str(choice[0]))
			card.get_node("Amount").text = tr(str(choice[1]))
			card.get_node("Description").text = tr(str(choice[2]))
			card.get_node("Illustration").texture = UPGRADE_ICONS[choice[3]]
			card.accessibility_name = "%s. %s. %s" % [tr(str(choice[0])), tr(str(choice[1])), tr(str(choice[2]))]
		$Upgrade/Panel/Subtitle.text = tr("Раунд %02d пройден. Один выбор перед следующим раундом.") % game.wave
	if game.phase != game.Phase.WON:
		checked_ending = false
	elif not checked_ending:
		checked_ending = true
		var ending_path := "res://art/cinematics/ending_story.ogv"
		if ResourceLoader.exists(ending_path):
			$Ending.play(load(ending_path))
	dialog.visible = not $Ending.visible and (game.is_paused or game.phase == game.Phase.WON or game.phase == game.Phase.LOST)
	if dialog.visible:
		var content := $Dialog/Panel/Content
		var lost: bool = game.phase == game.Phase.LOST
		$Dialog/Panel.set("theme_override_styles/panel", $Dialog.get_meta("defeat_style") if lost else defeat_skin)
		content.get_node("Title").text = tr("Пауза") if game.is_paused else (tr("Оборона прорвана") if lost else tr("Деревня спасена"))
		content.get_node("Subtitle").text = tr("Передышка посреди боя") if game.is_paused else (tr("Зомби одолели героя") if lost else tr("Ты пережил все двенадцать раундов"))
		content.get_node("Stats").visible = not game.is_paused
		content.get_node("Stats").text = tr("Раунд %02d / %02d    ·    Побеждено врагов: %d") % [game.wave, game.ROUNDS.size(), game.defeated]
		content.get_node("Continue").text = tr("Продолжить") if game.is_paused else tr("Сыграть снова")
		if not shown_dialog:
			$Dialog.modulate.a = 0.0
			create_tween().tween_property($Dialog, "modulate:a", 1.0, 0.22)
			content.get_node("Continue").grab_focus()
	shown_dialog = dialog.visible


func _on_supply(index: int) -> void:
	if index == 0:
		game.use_bandage()
	else:
		game.use_energy()


func _on_shop() -> void:
	game.open_shop()


func _on_shop_close() -> void:
	game.close_shop()


func _on_buy(index: int) -> void:
	game.buy_market(index)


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


func _on_continue() -> void:
	if game.is_paused:
		game.is_paused = false
	else:
		if game.phase == game.Phase.WON:
			MusicManager.play_arena(1.15)
		game.begin_rounds()


func _on_menu() -> void:
	MusicManager.play_menu(1.25)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
