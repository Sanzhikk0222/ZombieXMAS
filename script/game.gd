extends Node2D

enum Phase { TRAINING, SURVIVE, ROUND_CLEAR, UPGRADE, DOWN, WON, LOST }
enum Tool { SHOVEL, SNOWBALL, LASER, GIFT, BELL }

const Upgrades = preload("res://scripts/holiday_upgrades.gd")
const GIFT_ICON := preload("res://art/ui/gift-weapon.png")
const Frames = preload("res://scripts/character_frames.gd")
const Navigation = preload("res://scripts/arena_navigation.gd")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const BARRICADE_SCENE := preload("res://scenes/barricade.tscn")
const BANDAGE_ICON := preload("res://art/ui/bandage-packet.png")
const Bosses := preload("res://scripts/winter_bosses.gd")
const MARKET_ITEMS := [
	["Бинт", "Лечит на 30 HP за 3 секунды. Нажми 6.", 5, "bandage"],
	["Морозный заряд", "Ускоряет бег на 8 секунд. Нажми 7.", 6, "energy"],
	["Барабан снежкомёта", "+2 снежка в магазине до конца игры.", 9, "ammo"],
	["Быстрый затвор", "На 0,10 с быстрее перезарядка до конца игры.", 8, "reload"],
	["Усиленные доски", "+12 прочности всем баррикадам до конца игры.", 8, "wall"],
	["Имбирник", "Первый удар нанесёт на 65% меньше урона.", 7, "cookie"],
]
const BANDAGE_LIMIT := 5
const ENERGY_LIMIT := 3
const SHOP_RANGE := 89.0
const PREPARE_TIME := 8.0
const ICE_SLIP_CHANCE := 0.40
const CLEAR_DURATION := 1.90
const DOWN_DURATION := 1.65
const BASE_SPEED := 238.0
const ARENA := Rect2(-245, -170, 1820, 1096)
const CENTRAL_ARENA := Rect2(45, 128, 1180, 548)
const TERRAIN_MASK := 1
const ROUNDS := [
	"eeed",
	"eeeded",
	"eedeneed",
	"edenededn",
	"ednedeended",
	"eednem",
	"denedndened",
	"ednednended",
	"ednenededdne",
	"dendnednendem",
	"nendednednedde",
	"esdnd",
]
const TYPES := {"e": "elf", "d": "deer", "n": "nut", "s": "santa", "m": "snowman"}
const ELAPSE := [2.40, 2.25, 2.12, 1.99, 1.87, 1.76, 1.64, 1.58, 1.51, 1.43, 1.35, 1.27]
const ENEMY_STATS := {
	"elf": [6, 71.0, 7.0, 0.56, 244.0],
	"deer": [9, 120.0, 11.0, 0.64, 56.0],
	"nut": [12, 56.0, 14.0, 0.60, 39.0],
	"santa": [64, 67.0, 21.0, 0.83, 310.0],
	"snowman": [30, 62.0, 14.0, 0.78, 228.0],
}
const TOOL_CLIPS := ["shovel", "red_fire", "laser", "gift_throw", "bell_ring"]
const TOOL_SUFFIX := ["", "_red", "_laser", "_gift", "_bell"]
const ASSIST_OFFSETS := [0.0, -0.11, 0.08, 0.24, 0.0, -0.21, 0.13, -0.27]
const SWAP_TIME := 0.39
const SHOVEL_MAX_TARGETS := 5
const SHOVEL_REACH := 99.0
const WALL_REMNANT_TIME := 1.65
const WALL_FADE_TIME := 0.95
const GIFT_FLIGHT := 0.47
const BELL_RECOVERY := 4.5
const STUMBLE_TIME := 0.62
const LASER_MAX_TARGETS := 3
const LASER_RANGE := 450.0
const LASER_RECOVERY := 1.25
const LASER_FLASH := 0.22
const BASE_HEALTH := 110.0
const BASE_MAGAZINE := 6
const MAX_BARRICADES := 4
const RELOAD_TIME := 0.78
const PALE := Color("#f1f8ff")


class Enemy:
	var body: CharacterBody2D
	var view
	var at: Vector2:
		get: return body.position
	var kind: String
	var health: int
	var max_health: int
	var dummy := false
	var cooldown := 0.0
	var flash := 0.0
	var damage_feedback := 0.0
	var chilled := 0.0
	var facing := 1.0
	var walking := false
	var clip := ""
	var elapsed := 0.0
	var duration := 0.0
	var goal := Vector2.ZERO
	var struck := false
	var attack_index := 0
	var summoned_pair := false
	var marks := PackedVector2Array()
	var obstruction: Barricade
	var path := PackedVector2Array()
	var path_wait := 0.0
	var force_detour := false


class Shot:
	var at: Vector2
	var velocity: Vector2
	var damage: float
	var hostile := false
	var radius := 6.0


class Gift:
	var origin := Vector2.ZERO
	var landing := Vector2.ZERO
	var age := 0.0


class Burst:
	var at := Vector2.ZERO
	var radius := 0.0
	var remaining := 0.45
	var color := Color.WHITE


class Barricade:
	var body: StaticBody2D
	var health := 38.0
	var fade_left := 0.0
	var preset := false
	var at: Vector2:
		get: return body.position


@export var start_in_training := true

@onready var level: Node2D = $"../Level"
@onready var hero: CharacterBody2D = $"../Level/Hero"
@onready var camera: Camera2D = $"../Level/Hero/Camera"
@onready var hero_view = $"../Level/Hero/View"
@onready var map_barricades: Node2D = $"../Level/Barricades"
@onready var tree_art: Sprite2D = $"../Level/ChristmasTree/Artwork"
@onready var stall: Node2D = $"../Level/SnowShop/Counter"
@onready var footprints = $"../Level/Footprints"

var phase := Phase.TRAINING
var is_paused := false
var training_step := 0
var training_distance := 0.0
var starting_point := Vector2.ZERO
var ice_patches: Array[Node2D] = []
var spawn_points := PackedVector2Array()
var plaza_spawn_points := PackedVector2Array()
var velocity := Vector2.ZERO
var facing := 1.0
var step_cycle := 0.0
var max_health := BASE_HEALTH
var player_health := BASE_HEALTH
var player_flash := 0.0
var wave := 0
var spawned := 0
var clock := 0.0
var spawn_wait := 0.0
var wave_break := true
var cooldown := 0.0
var magazine := BASE_MAGAZINE
var ammo := BASE_MAGAZINE
var power_bonus := 0
var reload_left := 0.0
var laser_charges := 2
var gift_charges := 1
var laser_bonus := 0
var gift_bonus := 0
var laser_power := 0
var reload_bonus := 0.0
var speed_bonus := 0.0
var footing_bonus := 0.0
var snow_rate_bonus := 0.0
var gift_radius_bonus := 0.0
var bell_radius_bonus := 0.0
var bell_time_bonus := 0.0
var bell_recovery_left := 0.0
var assist_attempts := 0
var active_tool := Tool.SNOWBALL
var queued_tool := -1
var attack_flash := 0.0
var attack_origin := Vector2.ZERO
var beam_end := Vector2.ZERO
var aim_target := Vector2.ZERO
var attack_direction := Vector2.RIGHT
var pending_attack := false
var last_attack := Tool.SNOWBALL
var player_clip := ""
var pose_elapsed := 0.0
var pose_duration := 1.0
var pose_backwards := false
var supplies := MAX_BARRICADES
var flakes := 0
var bandages := 0
var energy_drinks := 0
var energy_left := 0.0
var treatment_left := 0.0
var heal_flash := 0.0
var shop_open := false
var shop_message := ""
var shop_visited := false
var cookie_guard := false
var bandage_notice := 0.0
var round_reward := 0
var interlude_left := 0.0
var defeated := 0
var checked_ice: Node2D
var bandage_piles := PackedVector2Array()
var bosses: Bosses
var soundscape: Node
var zombie_voice_wait := 0.0
var switching_left := 0.0
var switch_from := Tool.SNOWBALL
var wall_strength := 38.0
var magazine_bought := 0
var loader_bought := 0
var brace_bought := 0
var enemies: Array[Enemy] = []
var shots: Array[Shot] = []
var gifts: Array[Gift] = []
var bursts: Array[Burst] = []
var barricades: Array[Barricade] = []
var frames: RefCounted
var navigation: RefCounted


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bosses = Bosses.new()
	bosses.game = self
	add_child(bosses)
	soundscape = preload("res://scripts/winter_sound.gd").new()
	add_child(soundscape)
	footprints.step_printed.connect(soundscape.footstep)
	starting_point = hero.position
	frames = Frames.new()
	hero_view.frames = frames
	for patch in level.get_node("IcePatches").get_children():
		ice_patches.append(patch)
	for marker in level.get_node("SpawnPoints").get_children():
		plaza_spawn_points.append(marker.position)
	spawn_points = plaza_spawn_points.duplicate()
	for marker in level.get_node("OuterSpawnPoints").get_children():
		spawn_points.append(marker.position)
	for body in map_barricades.get_children():
		var wall := Barricade.new()
		wall.body = body
		wall.preset = true
		barricades.append(wall)
	camera.reset_smoothing()
	if not start_in_training:
		begin_rounds()
	update_views()


func _unhandled_input(event: InputEvent) -> void:
	if shop_open:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F):
			close_shop()
		return
	if phase in [Phase.ROUND_CLEAR, Phase.DOWN]:
		return
	if event.is_action_pressed("ui_cancel") and phase not in [Phase.WON, Phase.LOST]:
		is_paused = not is_paused
		return
	if is_paused:
		return
	if phase == Phase.UPGRADE:
		if event is InputEventKey and event.pressed and not event.echo:
			var key: int = event.physical_keycode
			if key >= KEY_1 and key <= KEY_3:
				choose_upgrade(key - KEY_1)
		return
	if phase == Phase.TRAINING and training_step == 4 and event.is_action_pressed("ui_accept"):
		begin_rounds()
		return
	if phase in [Phase.WON, Phase.LOST] and event.is_action_pressed("ui_accept"):
		if not $"../Screen/ArenaUI/Ending".visible:
			begin_rounds()
		return
	if not can_play():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var height := 39 if active_tool == Tool.LASER else 17
		try_attack(get_global_mouse_position() + Vector2(0, height))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: try_attack(nearest_target(), true)
			KEY_1: select_tool(Tool.SHOVEL)
			KEY_2: select_tool(Tool.SNOWBALL)
			KEY_3: select_tool(Tool.LASER)
			KEY_4: select_tool(Tool.GIFT)
			KEY_5: select_tool(Tool.BELL)
			KEY_E: place_barricade()
			KEY_R: start_reload()
			KEY_6: use_bandage()
			KEY_7: use_energy()
			KEY_F: open_shop()


func can_play() -> bool:
	return not is_paused and not shop_open and (phase == Phase.TRAINING or phase == Phase.SURVIVE)


func begin_rounds() -> void:
	if phase not in [Phase.TRAINING, Phase.WON, Phase.LOST] or is_paused:
		return
	phase = Phase.SURVIVE
	for enemy in enemies:
		enemy.body.queue_free()
	enemies.clear()
	shots.clear()
	gifts.clear()
	bursts.clear()
	for index in range(barricades.size() - 1, -1, -1):
		var wall := barricades[index]
		if wall.preset:
			wall.health = 38.0
			wall.fade_left = 0.0
			refresh_barricade(wall)
		else:
			wall.body.get_node("Footprint").set_deferred("disabled", true)
			wall.body.queue_free()
			barricades.remove_at(index)
	hero.position = starting_point
	camera.reset_smoothing()
	velocity = Vector2.ZERO
	facing = 1.0
	step_cycle = 0.0
	max_health = BASE_HEALTH
	player_health = max_health
	player_flash = 0.0
	cooldown = 0.0
	reload_left = 0.0
	pending_attack = false
	attack_flash = 0.0
	active_tool = Tool.SNOWBALL
	queued_tool = -1
	power_bonus = 0
	laser_bonus = 0
	gift_bonus = 0
	laser_power = 0
	reload_bonus = 0.0
	speed_bonus = 0.0
	footing_bonus = 0.0
	snow_rate_bonus = 0.0
	gift_radius_bonus = 0.0
	bell_radius_bonus = 0.0
	bell_time_bonus = 0.0
	bell_recovery_left = 0.0
	assist_attempts = 0
	magazine = BASE_MAGAZINE
	ammo = magazine
	supplies = MAX_BARRICADES
	flakes = 0
	bandages = 0
	energy_drinks = 0
	energy_left = 0.0
	treatment_left = 0.0
	heal_flash = 0.0
	close_shop()
	defeated = 0
	round_reward = 0
	interlude_left = 0.0
	checked_ice = null
	cookie_guard = false
	bandage_notice = 0.0
	footprints.clear()
	bandage_piles.clear()
	for marker in level.get_node("Supplies/Bandages").get_children():
		bandage_piles.append(marker.global_position)
	bosses.clear()
	switching_left = 0.0
	magazine_bought = 0
	loader_bought = 0
	brace_bought = 0
	wall_strength = 38.0
	player_clip = ""
	wave = 0
	prepare_wave()


func prepare_wave() -> void:
	wave += 1
	spawned = 0
	wave_break = true
	shop_visited = false
	spawn_wait = PREPARE_TIME if wave > 1 else 3.5
	laser_charges = laser_capacity()
	gift_charges = gift_capacity()
	if wave > 1:
		supplies = mini(supplies + 2, MAX_BARRICADES)


func laser_capacity() -> int:
	return mini(15, mini(11, maxi(wave, 1) + 1) + laser_bonus)


func gift_capacity() -> int:
	return 1 + floori(maxi(wave - 1, 0) / 4.0) + gift_bonus


func reload_duration() -> float:
	return maxf(0.32, RELOAD_TIME - reload_bonus)


func upgrade_item(index: int) -> Array:
	return Upgrades.ITEMS[Upgrades.OFFERS[wave - 1][index]]


func choose_upgrade(index: int) -> void:
	if phase != Phase.UPGRADE or is_paused or index < 0 or index > 2:
		return
	match Upgrades.OFFERS[wave - 1][index]:
		"power": power_bonus += 1
		"magazine": magazine += 2
		"health":
			max_health += 25
			player_health = minf(max_health, player_health + 25)
		"reload": reload_bonus += 0.12
		"laser": laser_bonus += 1
		"gift": gift_bonus += 1
		"boots": footing_bonus += 220.0
		"bell": bell_time_bonus += 0.65
		"speed": speed_bonus += 15.0
		"repair":
			supplies = mini(MAX_BARRICADES, supplies + 2)
			for wall in barricades:
				if wall.health > 0:
					wall.health = wall_strength
		"heal": player_health = minf(max_health, player_health + 45)
		"gift_area": gift_radius_bonus += 22.0
		"snow_speed": snow_rate_bonus += 0.045
		"laser_power": laser_power += 3
		"bell_area": bell_radius_bonus += 28.0
	ammo = magazine
	reload_left = 0.0
	cooldown = 0.0
	pending_attack = false
	player_clip = ""
	queued_tool = -1
	switching_left = 0.0
	phase = Phase.SURVIVE
	prepare_wave()


func _physics_process(delta: float) -> void:
	if navigation == null:
		navigation = Navigation.new()
		navigation.build(ARENA, get_world_2d().direct_space_state)
	if phase == Phase.ROUND_CLEAR or phase == Phase.DOWN:
		update_interlude(delta)
	if can_play():
		clock += delta
		zombie_voice_wait = maxf(0.0, zombie_voice_wait - delta)
		update_player(delta)
		update_enemies(delta)
		bosses.tick(delta)
		update_shots(delta)
		update_holiday_effects(delta)
		update_barricades(delta)
		if player_health <= 0.0:
			start_defeat()
		elif phase == Phase.SURVIVE:
			update_wave(delta)
			update_vending()
	update_tree_visibility(delta)
	update_views()
	queue_redraw()


func update_wave(delta: float) -> void:
	var order: String = ROUNDS[wave - 1]
	if spawned < order.length():
		spawn_wait -= delta
		if spawn_wait <= 0.0:
			wave_break = false
			spawn_enemy(TYPES[order[spawned]], wave_entrance())
			spawned += 1
			spawn_wait = ELAPSE[wave - 1] + (0.75 if wave == 1 and spawned < 3 else 0.0)
	elif enemies.is_empty():
		shots.clear()
		gifts.clear()
		bursts.clear()
		bosses.clear()
		velocity = Vector2.ZERO
		player_clip = ""
		pending_attack = false
		queued_tool = -1
		round_reward = 4 + floori((wave - 1) / 3.0)
		flakes += round_reward
		interlude_left = CLEAR_DURATION
		phase = Phase.ROUND_CLEAR


func update_interlude(delta: float) -> void:
	clock += delta
	interlude_left = maxf(0.0, interlude_left - delta)
	if phase == Phase.DOWN:
		pose_elapsed = minf(pose_duration, pose_elapsed + delta)
		player_flash = 0.0
	if interlude_left > 0.0:
		return
	if phase == Phase.DOWN:
		phase = Phase.LOST
	else:
		phase = Phase.WON if wave == ROUNDS.size() else Phase.UPGRADE


func start_defeat() -> void:
	phase = Phase.DOWN
	interlude_left = DOWN_DURATION
	pending_attack = false
	queued_tool = -1
	velocity = Vector2.ZERO
	play_pose("collapse", 1.27)


func update_tree_visibility(delta: float) -> void:
	var tree_base := tree_art.global_position
	var hidden := behind_tree(hero.position, tree_base, 88.0)
	if not hidden:
		for enemy in enemies:
			var height := 145.0 if is_boss(enemy) else 90.0
			if behind_tree(enemy.at, tree_base, height):
				hidden = true
				break
	tree_art.self_modulate.a = move_toward(tree_art.self_modulate.a, 0.23 if hidden else 1.0, delta * 5.2)


func behind_tree(at: Vector2, tree_base: Vector2, actor_height: float) -> bool:
	var offset := at - tree_base
	if offset.y >= 0.0 or offset.y < -360.0:
		return false
	var body_y := clampf(offset.y - actor_height * 0.48, -340.0, 0.0)
	var canopy_width := lerpf(124.0, 28.0, -body_y / 340.0)
	return absf(offset.x) <= canopy_width + 14.0


func wave_entrance() -> Vector2:
	var rotation := spawned * 7 + (wave - 1) * 3
	if CENTRAL_ARENA.has_point(hero.position) and not plaza_spawn_points.is_empty():
		return plaza_spawn_points[rotation % plaza_spawn_points.size()]
	var best := spawn_points[rotation % spawn_points.size()]
	var lowest := INF
	for index in spawn_points.size():
		var candidate := spawn_points[(index + rotation) % spawn_points.size()]
		var distance := candidate.distance_to(hero.position)
		var cost := absf(distance - 370.0)
		if distance < 240.0:
			cost += (240.0 - distance) * 3.0
		if cost < lowest:
			best = candidate
			lowest = cost
	return best


func spawn_enemy(kind: String, at: Vector2, dummy: bool = false) -> Enemy:
	var enemy := Enemy.new()
	enemy.body = ENEMY_SCENE.instantiate()
	enemy.body.position = at
	level.add_child(enemy.body)
	enemy.view = enemy.body.get_node("View")
	enemy.view.frames = frames
	enemy.view.actor = kind
	enemy.view.sprite_size = ENEMY_STATS[kind][3]
	enemy.kind = kind
	var health_bonus := maxi(0, floori((wave - 1) * 1.10))
	enemy.max_health = 1 if dummy else int(ENEMY_STATS[kind][0]) + health_bonus
	enemy.health = enemy.max_health
	enemy.facing = -1.0 if at.x > hero.position.x else 1.0
	enemy.dummy = dummy
	enemies.append(enemy)
	return enemy


func play_pose(clip: String, duration: float, backwards: bool = false) -> void:
	player_clip = clip
	pose_duration = duration
	pose_elapsed = 0.0
	pose_backwards = backwards


func select_tool(tool: int) -> void:
	if not can_play() or tool < 0 or tool >= TOOL_CLIPS.size():
		return
	if active_tool == tool:
		return
	if pending_attack or switching_left > 0.0 or reload_left > 0.0 or player_clip in ["stumble", "wall", "bandage"]:
		queued_tool = tool
		return
	switch_from = active_tool
	active_tool = tool
	switching_left = SWAP_TIME
	play_pose("swap", SWAP_TIME)


func start_reload() -> void:
	if not can_play() or ammo == magazine or reload_left > 0.0 or switching_left > 0.0 or pending_attack or player_clip in ["stumble", "wall", "bandage"]:
		return
	active_tool = Tool.SNOWBALL
	reload_left = reload_duration()
	play_pose("reload_precise", reload_left)


func update_player(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	switching_left = maxf(0, switching_left - delta)
	bell_recovery_left = maxf(0.0, bell_recovery_left - delta)
	player_flash = maxf(0, player_flash - delta)
	attack_flash = maxf(0, attack_flash - delta)
	bandage_notice = maxf(0.0, bandage_notice - delta)
	energy_left = maxf(0.0, energy_left - delta)
	heal_flash = maxf(0.0, heal_flash - delta)
	if treatment_left > 0.0:
		var healing_time := minf(treatment_left, delta)
		treatment_left -= healing_time
		player_health = minf(max_health, player_health + healing_time * 10.0)
	if reload_left > 0.0:
		reload_left = maxf(0, reload_left - delta)
		if reload_left == 0.0:
			ammo = magazine
			if phase == Phase.TRAINING and training_step == 2:
				training_step = 3
	pose_elapsed += delta
	if pending_attack and pose_elapsed >= pose_duration * 0.41:
		commit_player_attack()
	if pose_elapsed >= pose_duration:
		player_clip = ""
		if queued_tool >= 0:
			var requested := queued_tool
			queued_tool = -1
			select_tool(requested)
	if player_clip == "wall":
		return
	var move: Vector2 = MobileSettings.movement if MobileSettings.mobile_mode else Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	move.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	move.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var ice := active_ice_patch()
	update_ice(ice)
	var acceleration := 1960.0 if ice == null else 420.0 + footing_bonus
	var speed := BASE_SPEED + speed_bonus + (66.0 if energy_left > 0.0 else 0.0)
	if ice != null:
		speed *= 0.84
	if player_clip == "stumble":
		speed *= smoothstep(0.26, STUMBLE_TIME, pose_elapsed) * 0.52
	elif treatment_left > 0.0:
		speed *= 0.18
	elif reload_left > 0.0:
		speed *= 0.77
	elif pending_attack and last_attack == Tool.SNOWBALL:
		speed *= 0.90
	velocity = velocity.move_toward(move.limit_length() * speed, acceleration * delta)
	var before := hero.position
	move_body(hero, velocity * delta)
	footprints.track_travel(before, hero.position, ice == null and player_clip != "stumble")
	step_cycle = fposmod(step_cycle + before.distance_to(hero.position) / 230.0, 1.0)
	if phase == Phase.TRAINING and training_step == 0:
		training_distance += hero.position.distance_to(before)
		if training_distance >= 90.0:
			training_step = 1
			spawn_enemy("elf", level.get_node("TrainingMarker").position, true)
	if absf(move.x) > 0.1 and not pending_attack:
		facing = signf(move.x)
	if phase == Phase.SURVIVE:
		collect_supplies()


func active_ice_patch() -> Node2D:
	for patch in ice_patches:
		var radii: Vector2 = patch.get_meta("ice_radii", Vector2(58, 23))
		var limit := 1.22 if patch == checked_ice else 1.0
		if ((hero.position - patch.position) / radii).length_squared() < limit:
			return patch
	return null


func update_ice(ice: Node2D) -> void:
	if ice == null:
		checked_ice = null
		return
	if ice == checked_ice or velocity.length_squared() < 110.0 * 110.0:
		return
	if pending_attack or reload_left > 0.0 or player_clip in ["stumble", "bandage"]:
		return
	checked_ice = ice
	if randf() < ICE_SLIP_CHANCE:
		velocity = Vector2.ZERO
		play_pose("stumble", STUMBLE_TIME)


func collect_supplies() -> void:
	if bandages < BANDAGE_LIMIT:
		for index in range(bandage_piles.size() - 1, -1, -1):
			if hero.position.distance_squared_to(bandage_piles[index]) < 29.0 * 29.0:
				bandages += 1
				bandage_piles.remove_at(index)
				bandage_notice = 1.4
				break


func use_bandage() -> void:
	if not can_play() or phase != Phase.SURVIVE or bandages == 0 or player_health >= max_health or treatment_left > 0.0:
		return
	if pending_attack or reload_left > 0.0 or player_clip in ["stumble", "wall", "bandage"]:
		return
	bandages -= 1
	treatment_left = 3.0
	heal_flash = 3.0
	soundscape.hero_effect("medkit", hero.position)
	play_pose("bandage", 0.95)


func use_energy() -> void:
	if can_play() and phase == Phase.SURVIVE and energy_drinks > 0 and energy_left <= 0.0:
		energy_drinks -= 1
		energy_left = 8.0


func near_shop() -> bool:
	return phase == Phase.SURVIVE and hero.position.distance_squared_to(stall.global_position) < SHOP_RANGE * SHOP_RANGE and hero.position.y >= stall.global_position.y - 11.0


func shop_available() -> bool:
	return phase == Phase.SURVIVE and wave > 1 and wave_break


func update_vending() -> void:
	if not near_shop():
		shop_visited = false
	elif not shop_visited and shop_available():
		open_shop()


func open_shop() -> void:
	if can_play() and shop_available() and near_shop() and not pending_attack and player_clip not in ["wall", "stumble", "bandage"]:
		velocity = Vector2.ZERO
		shop_open = true
		shop_visited = true
		shop_message = tr("Выбери товар")


func close_shop() -> void:
	shop_open = false
	shop_message = ""


func market_stock(index: int) -> bool:
	match index:
		0: return bandages < BANDAGE_LIMIT
		1: return energy_drinks < ENERGY_LIMIT
		2: return magazine_bought < 2
		3: return loader_bought < 2 and reload_duration() > 0.32
		4: return brace_bought < 2
		5: return not cookie_guard
	return false


func buy_market(index: int) -> void:
	if not shop_open or not market_stock(index):
		return
	var price: int = MARKET_ITEMS[index][2]
	if price > flakes:
		return
	flakes -= price
	match index:
		0: bandages += 1
		1: energy_drinks += 1
		2:
			magazine_bought += 1
			magazine += 2
			ammo += 2
		3:
			loader_bought += 1
			reload_bonus += 0.10
		4:
			brace_bought += 1
			wall_strength += 12.0
			for barrier in barricades:
				if barrier.health > 0.0:
					barrier.health += 12.0
		5: cookie_guard = true
	shop_message = tr("Куплено · %s") % tr(str(MARKET_ITEMS[index][0]))


func move_body(body: CharacterBody2D, travel: Vector2) -> void:
	var hit := body.move_and_collide(travel)
	if hit != null:
		body.move_and_collide(hit.get_remainder().slide(hit.get_normal()))


func nearest_target() -> Vector2:
	var target := hero.position + Vector2(facing, 0) * 90.0
	var distance := INF
	for enemy in enemies:
		var candidate := hero.position.distance_squared_to(enemy.at)
		if candidate < distance and terrain_between(hero.position, enemy.at).is_empty():
			distance = candidate
			target = enemy.at
	return target


func try_attack(target: Vector2, assisted: bool = false) -> void:
	if not can_play() or pending_attack or switching_left > 0.0 or cooldown > 0.0 or player_clip in ["stumble", "wall", "bandage"]:
		return
	if active_tool == Tool.SNOWBALL:
		if reload_left > 0.0:
			return
		if ammo == 0:
			start_reload()
			return
	if active_tool == Tool.LASER and laser_charges <= 0:
		return
	if active_tool == Tool.GIFT and gift_charges <= 0:
		return
	if active_tool == Tool.BELL and bell_recovery_left > 0.0:
		return
	aim_target = target
	if assisted and active_tool in [Tool.SNOWBALL, Tool.LASER]:
		var drift: float = ASSIST_OFFSETS[assist_attempts % ASSIST_OFFSETS.size()]
		assist_attempts += 1
		aim_target = hero.position + (target - hero.position).rotated(drift)
	update_attack_direction()
	last_attack = active_tool
	pending_attack = true
	play_pose(TOOL_CLIPS[active_tool], [0.44, 0.27, 0.40, 0.42, 0.48][active_tool])
	cooldown = [0.76, maxf(0.23, 0.35 - snow_rate_bonus), LASER_RECOVERY, 0.86, 0.64][active_tool]


func update_attack_direction() -> void:
	attack_direction = hero.position.direction_to(aim_target)
	if attack_direction.is_zero_approx():
		attack_direction = Vector2(facing, 0)
	if absf(attack_direction.x) > 0.05:
		facing = signf(attack_direction.x)


func commit_player_attack() -> void:
	pending_attack = false
	update_attack_direction()
	attack_origin = hero.position - Vector2(0, 17)
	attack_flash = 0.23
	if last_attack == Tool.SNOWBALL:
		soundscape.hero_effect("snowball", hero.position)
	elif last_attack == Tool.SHOVEL:
		soundscape.hero_effect("shovel", hero.position)
	match last_attack:
		Tool.SNOWBALL:
			ammo -= 1
			fire_shot(hero.position, hero.position + attack_direction * 100, 730.0, 4 + power_bonus, false, 7.0)
		Tool.SHOVEL:
			swing_shovel()
		Tool.LASER:
			laser_charges -= 1
			fire_laser()
		Tool.GIFT:
			gift_charges -= 1
			throw_gift()
		Tool.BELL:
			bell_recovery_left = BELL_RECOVERY
			ring_bell()
	remove_fallen_enemies()


func swing_shovel() -> void:
	var targets: Array[Enemy] = []
	for enemy in enemies:
		var offset := enemy.at - hero.position
		if enemy.dummy or offset.length_squared() > SHOVEL_REACH * SHOVEL_REACH:
			continue
		if offset.length_squared() > 64.0 and offset.normalized().dot(attack_direction) < 0.45:
			continue
		if terrain_between(hero.position, enemy.at).is_empty():
			targets.append(enemy)
	targets.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return hero.position.distance_squared_to(a.at) < hero.position.distance_squared_to(b.at)
	)
	for index in mini(targets.size(), SHOVEL_MAX_TARGETS):
		var enemy := targets[index]
		var damage_bonus := power_bonus if index == 0 else floori(power_bonus * 0.5)
		hit_enemy(enemy, (2 if index == 0 else 1) + damage_bonus)
		move_body(enemy.body, hero.position.direction_to(enemy.at) * 12.0)


func fire_laser() -> void:
	var origin := hero.position
	var endpoint := origin + attack_direction * LASER_RANGE
	var beam_ray := PhysicsRayQueryParameters2D.create(origin, endpoint, TERRAIN_MASK | 8)
	var wall := get_world_2d().direct_space_state.intersect_ray(beam_ray)
	if not wall.is_empty():
		endpoint = wall.position
	var targets: Array[Enemy] = []
	var reach := origin.distance_to(endpoint)
	for enemy in enemies:
		var toward := (enemy.at - origin).dot(attack_direction)
		if not enemy.dummy and toward >= 0 and toward <= reach and hits_segment(enemy.at, origin, endpoint, 26.0 if is_boss(enemy) else 15.0):
			targets.append(enemy)
	targets.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return (a.at - origin).dot(attack_direction) < (b.at - origin).dot(attack_direction)
	)
	for i in mini(targets.size(), LASER_MAX_TARGETS):
		hit_enemy(targets[i], 9 + power_bonus + laser_power)
		if i == LASER_MAX_TARGETS - 1:
			endpoint = Geometry2D.get_closest_point_to_segment(targets[i].at, origin, endpoint)
	var muzzle := origin.move_toward(endpoint, 27.0)
	attack_origin = muzzle - Vector2(0, 39)
	beam_end = endpoint - Vector2(0, 39)
	attack_flash = LASER_FLASH


func throw_gift() -> void:
	var gift := Gift.new()
	gift.origin = hero.position
	var distance := clampf(hero.position.distance_to(aim_target), 36.0, 252.0)
	gift.landing = hero.position + attack_direction * distance
	var obstacle := terrain_between(gift.origin, gift.landing)
	if not obstacle.is_empty():
		gift.landing = gift.origin.move_toward(obstacle.position, maxf(0.0, gift.origin.distance_to(obstacle.position) - 14.0))
	gifts.append(gift)


func apply_burst(at: Vector2, radius: float, damage: int, chill: float, color: Color) -> void:
	var burst := Burst.new()
	burst.at = at
	burst.radius = radius
	burst.color = color
	bursts.append(burst)
	for foe in enemies:
		if not foe.dummy and foe.at.distance_squared_to(at) <= radius * radius and terrain_between(at, foe.at).is_empty():
			hit_enemy(foe, damage)
			foe.chilled = maxf(foe.chilled, chill)


func ring_bell() -> void:
	apply_burst(hero.position, 128.0 + bell_radius_bonus, 2, 1.65 + bell_time_bonus, Color("#f6cc84"))


func update_holiday_effects(delta: float) -> void:
	for index in range(gifts.size() - 1, -1, -1):
		var gift := gifts[index]
		gift.age += delta
		if gift.age >= GIFT_FLIGHT:
			apply_burst(gift.landing, 87.0 + gift_radius_bonus, 8 + power_bonus, 0.0, Color("#8ae7f1"))
			gifts.remove_at(index)
	for index in range(bursts.size() - 1, -1, -1):
		bursts[index].remaining -= delta
		if bursts[index].remaining <= 0.0:
			bursts.remove_at(index)
	remove_fallen_enemies()


func place_barricade() -> void:
	if not can_play():
		return
	if phase == Phase.TRAINING and training_step != 3:
		return
	var at := hero.position + Vector2(facing * 68, 0)
	if pending_attack or player_clip in ["stumble", "wall", "bandage"] or supplies == 0 or not ARENA.has_point(at):
		return
	var probe := PhysicsShapeQueryParameters2D.new()
	var footprint := RectangleShape2D.new()
	footprint.size = Vector2(69, 28)
	probe.shape = footprint
	probe.collision_mask = 13
	probe.transform = Transform2D(0, at - Vector2(0, 5))
	if not get_world_2d().direct_space_state.intersect_shape(probe, 1).is_empty():
		return
	var wall := Barricade.new()
	wall.body = BARRICADE_SCENE.instantiate()
	wall.health = wall_strength
	wall.body.position = at
	if facing < 0.0:
		wall.body.get_node("Intact").flip_h = true
		wall.body.get_node("Broken").flip_h = true
	map_barricades.add_child(wall.body)
	barricades.append(wall)
	supplies -= 1
	velocity = Vector2.ZERO
	soundscape.hero_effect("barricade", hero.position)
	play_pose("wall", 0.45)
	if phase == Phase.TRAINING and training_step == 3:
		training_step = 4


func refresh_barricade(wall: Barricade) -> void:
	var broken := wall.health <= 0.0
	var remnant: Sprite2D = wall.body.get_node("Broken")
	wall.body.get_node("Intact").visible = not broken
	remnant.visible = broken
	remnant.modulate.a = 1.0
	wall.body.get_node("Footprint").set_deferred("disabled", broken)


func damage_wall(wall: Barricade, damage: float) -> void:
	if wall.health <= 0.0:
		return
	wall.health = maxf(0.0, wall.health - damage)
	if wall.health == 0.0:
		wall.fade_left = WALL_REMNANT_TIME
		refresh_barricade(wall)


func update_barricades(delta: float) -> void:
	for index in range(barricades.size() - 1, -1, -1):
		var wall := barricades[index]
		if wall.fade_left <= 0.0:
			continue
		wall.fade_left = maxf(0.0, wall.fade_left - delta)
		var remnant: Sprite2D = wall.body.get_node("Broken")
		var fraction := clampf(wall.fade_left / WALL_FADE_TIME, 0.0, 1.0)
		remnant.modulate.a = smoothstep(0.0, 1.0, fraction)
		if wall.fade_left == 0.0:
			if wall.preset:
				remnant.hide()
			else:
				wall.body.queue_free()
				barricades.remove_at(index)


func terrain_between(from: Vector2, to: Vector2) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var ray := PhysicsRayQueryParameters2D.create(from, to, TERRAIN_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray)


func is_boss(enemy: Enemy) -> bool:
	return enemy.kind == "santa" or enemy.kind == "snowman"


func update_enemies(delta: float) -> void:
	for enemy in enemies:
		var stats: Array = ENEMY_STATS[enemy.kind]
		enemy.chilled = maxf(0.0, enemy.chilled - delta)
		var stride := 0.46 if enemy.chilled > 0.0 else 1.0
		enemy.cooldown = maxf(0, enemy.cooldown - delta * stride)
		enemy.flash = maxf(0, enemy.flash - delta)
		enemy.damage_feedback = maxf(0, enemy.damage_feedback - delta)
		enemy.path_wait = maxf(0, enemy.path_wait - delta)
		enemy.walking = false
		if enemy.dummy:
			continue
		if not enemy.clip.is_empty():
			advance_enemy_attack(enemy, stats, delta * stride)
			continue
		var toward_player := hero.position - enemy.at
		if absf(toward_player.x) > 4:
			enemy.facing = signf(toward_player.x)
		var direct := terrain_between(enemy.at, hero.position).is_empty()
		var range_to_attack: float = stats[4]
		var direction := movement_direction(enemy, toward_player, direct)
		var wall := blocking_barricade(enemy.at, direction)
		if direct and toward_player.length() < range_to_attack and (range_to_attack > 100 or wall == null):
			if enemy.cooldown <= 0:
				wind_up(enemy, null)
			continue
		if wall != null:
			if enemy.cooldown <= 0:
				wind_up(enemy, wall)
			continue
		var speed: float = stats[1] * (1.0 + maxi(0, wave - 1) * 0.019) * stride
		advance_enemy_movement(enemy, direction, speed, delta)


func movement_direction(enemy: Enemy, toward_player: Vector2, direct: bool) -> Vector2:
	if direct and not enemy.force_detour:
		enemy.path = PackedVector2Array()
		return toward_player.normalized()
	if enemy.path_wait <= 0.0:
		enemy.path = navigation.route(enemy.at, hero.position)
		enemy.path_wait = 0.32
	while enemy.path.size() > 1 and enemy.at.distance_to(enemy.path[0]) < 23.0:
		enemy.path.remove_at(0)
	if enemy.path.is_empty():
		return toward_player.normalized()
	return enemy.at.direction_to(enemy.path[0])


func blocking_barricade(at: Vector2, direction: Vector2) -> Barricade:
	for barrier in barricades:
		var offset := barrier.at - at
		if barrier.health > 0.0 and offset.length_squared() < 2640.0 and offset.normalized().dot(direction) > 0.43:
			return barrier
	return null


func advance_enemy_movement(enemy: Enemy, direction: Vector2, speed: float, delta: float) -> void:
	var separation := Vector2.ZERO
	for other in enemies:
		var gap := enemy.at - other.at
		if not gap.is_zero_approx() and gap.length_squared() < 729.0:
			separation += gap.normalized() * 0.27
	var before := enemy.at
	move_body(enemy.body, (direction + separation).limit_length() * speed * delta)
	enemy.walking = before.distance_squared_to(enemy.at) > 0.14
	enemy.force_detour = not enemy.walking or (enemy.force_detour and not enemy.path.is_empty())
	if absf(direction.x) > 0.15:
		enemy.facing = signf(direction.x)


func wind_up(enemy: Enemy, obstruction: Barricade) -> void:
	enemy.obstruction = obstruction
	enemy.goal = hero.position if obstruction == null else obstruction.at
	enemy.elapsed = 0.0
	enemy.struck = false
	if not is_boss(enemy) and zombie_voice_wait <= 0.0 and enemy.at.distance_to(hero.position) < 280.0:
		soundscape.zombie(enemy.at)
		zombie_voice_wait = 2.95
	match enemy.kind:
		"elf":
			enemy.clip = "throw"
			enemy.duration = 0.83
		"deer":
			enemy.clip = "ram"
			enemy.duration = 0.69
		"nut":
			enemy.clip = "bite"
			enemy.duration = 0.66
		"santa", "snowman":
			bosses.wind_up(enemy)
	if enemy.kind in ["elf", "nut", "santa"]:
		soundscape.enemy_attack(enemy.kind, enemy.clip, enemy.at)


func advance_enemy_attack(enemy: Enemy, stats: Array, delta: float) -> void:
	if is_boss(enemy):
		bosses.advance(enemy, delta)
		return
	enemy.elapsed += delta
	var hit_time := enemy.duration * 0.60
	if not enemy.struck and enemy.elapsed >= hit_time:
		enemy.struck = true
		if enemy.obstruction != null:
			damage_wall(enemy.obstruction, stats[2])
		else:
			match enemy.clip:
				"throw":
					fire_shot(enemy.at, enemy.goal, 325.0, stats[2], true, 8.0)
				_:
					if hero.position.distance_to(enemy.at) <= stats[4] + 14.0 and terrain_between(enemy.at, hero.position).is_empty():
						damage_player(stats[2])
	if enemy.elapsed >= enemy.duration:
		enemy.clip = ""
		enemy.cooldown = 0.35
		enemy.obstruction = null


func fire_shot(origin: Vector2, target: Vector2, speed: float, damage: float,
		hostile: bool, radius: float = 6.0) -> void:
	var direction := origin.direction_to(target)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	var shot := Shot.new()
	shot.at = origin + direction * (17 if hostile else 22)
	if not terrain_between(origin, shot.at).is_empty():
		return
	shot.velocity = direction * speed
	shot.damage = damage
	shot.hostile = hostile
	shot.radius = radius
	shots.append(shot)


func update_shots(delta: float) -> void:
	for index in range(shots.size() - 1, -1, -1):
		var shot := shots[index]
		var previous := shot.at
		shot.at += shot.velocity * delta
		var terrain_hit := terrain_between(previous, shot.at)
		if not terrain_hit.is_empty():
			shot.at = terrain_hit.position
		var contact := false
		if shot.hostile:
			contact = resolve_enemy_shot(shot, previous)
		else:
			var enemy := shot_target(shot, previous)
			if enemy != null:
				hit_enemy(enemy, int(shot.damage), true)
				contact = true
		if contact or not terrain_hit.is_empty() or not ARENA.grow(55.0).has_point(shot.at):
			shots.remove_at(index)
	remove_fallen_enemies()


func resolve_enemy_shot(shot: Shot, previous: Vector2) -> bool:
	for barrier in barricades:
		if barrier.health > 0.0 and hits_segment(barrier.at, previous, shot.at, shot.radius + 24.0):
			damage_wall(barrier, shot.damage)
			return true
	if hits_segment(hero.position, previous, shot.at, shot.radius + 16.0):
		damage_player(shot.damage)
		return true
	return false


func shot_target(shot: Shot, previous: Vector2) -> Enemy:
	var closest := INF
	var contact: Enemy
	for enemy in enemies:
		var radius := 32.0 if is_boss(enemy) else 21.0
		var point := Geometry2D.get_closest_point_to_segment(enemy.at, previous, shot.at)
		var distance := previous.distance_squared_to(point)
		if enemy.health > 0 and point.distance_to(enemy.at) < radius and distance < closest and terrain_between(point, enemy.at).is_empty():
			contact = enemy
			closest = distance
	return contact


func hits_segment(at: Vector2, start: Vector2, finish: Vector2, radius: float) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(at, start, finish)
	return closest.distance_to(at) < radius and terrain_between(closest, at).is_empty()


func damage_player(amount: float) -> void:
	if player_flash <= 0.0 and phase == Phase.SURVIVE:
		soundscape.hero_effect("hurt", hero.position)
		if cookie_guard:
			amount *= 0.35
			cookie_guard = false
		player_health = maxf(0.0, player_health - amount)
		player_flash = 0.46


func hit_enemy(enemy: Enemy, damage: int, ranged: bool = false) -> void:
	if enemy.dummy and not ranged:
		return
	if not enemy.dummy and enemy.health == enemy.max_health:
		damage = mini(damage, enemy.health - 1)
	var play_hurt := enemy.damage_feedback <= 0.0
	enemy.health -= damage
	if enemy.health > 0 and play_hurt:
		soundscape.enemy_hurt(enemy.kind, enemy.at)
	enemy.flash = 0.15
	enemy.damage_feedback = 1.15


func remove_fallen_enemies() -> void:
	for index in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[index]
		if enemy.health <= 0:
			if not enemy.dummy:
				soundscape.enemy_death(enemy.kind, enemy.at)
				defeated += 1
				flakes += 5 if is_boss(enemy) else (1 if enemy.kind == "elf" else 2)
			if enemy.dummy and training_step == 1:
				training_step = 3 if ammo == magazine else 2
			enemy.body.queue_free()
			enemies.remove_at(index)


func update_views() -> void:
	var clip := player_clip
	var progress := clampf(pose_elapsed / pose_duration, 0, 0.999)
	if clip.is_empty():
		var moving := velocity.length_squared() > 625.0 and not is_paused
		clip = "%s%s" % ["walk" if moving else "idle", TOOL_SUFFIX[active_tool]]
		progress = step_cycle if moving else fposmod(clock * 0.37, 1.0)
	elif clip == "swap":
		var shown_tool := switch_from if progress < 0.50 else active_tool
		clip = "idle" + TOOL_SUFFIX[shown_tool]
		hero_view.swap_dip = sin(progress * PI)
	elif pose_backwards:
		progress = 0.999 - progress
	if player_clip != "swap":
		hero_view.swap_dip = 0.0
	var tint := Color("#ff9c8c") if player_flash > 0 and int(clock * 18) % 2 == 0 else Color.WHITE
	hero_view.present(clip, progress, facing, tint)
	for enemy in enemies:
		clip = enemy.clip
		if clip.is_empty():
			clip = "walk" if enemy.walking else "idle"
			progress = fposmod(clock * (0.68 if enemy.walking else 0.32) + enemy.at.x * 0.0021, 1.0)
		else:
			progress = enemy.elapsed / enemy.duration
		tint = Color("#ffe3a1") if enemy.flash > 0.0 else (Color("#aaddff") if enemy.chilled > 0.0 else Color.WHITE)
		enemy.view.present(clip, progress, enemy.facing, tint)


func _draw() -> void:
	if frames == null:
		return
	for enemy in enemies:
		if enemy.dummy:
			draw_arc(enemy.at + Vector2(0, 3), 26, 0, TAU, 24, Color("#ffc474"), 2, true)
		if is_boss(enemy) and not enemy.clip.is_empty():
			bosses.draw_warning(self, enemy)
		if enemy.damage_feedback > 0.0 or is_boss(enemy):
			draw_enemy_health(enemy)
	for at in bandage_piles:
		draw_bandage_pickup(at)
	draw_hero_effects()
	for shot in shots:
		var at := shot.at - Vector2(0, 24 if shot.hostile else 17)
		var trail := Color(0.72, 0.86, 0.98, 0.46) if shot.hostile else Color(0.72, 0.98, 1, 0.62)
		draw_line(at - shot.velocity.normalized() * 19, at, trail, 4, true)
		draw_circle(at, shot.radius, Color("#9ebbdb"), true, -1, true)
		draw_circle(at - Vector2(1.5, 1.5), shot.radius * 0.76, PALE, true, -1, true)
	for gift in gifts:
		var progress := clampf(gift.age / GIFT_FLIGHT, 0.0, 1.0)
		var at := gift.origin.lerp(gift.landing, progress)
		var rise := sin(progress * PI) * 64.0
		draw_circle(at, 8, Color(0.052, 0.114, 0.18, 0.35), true, -1, true)
		draw_texture_rect(GIFT_ICON, Rect2(at - Vector2(17, 28 + rise), Vector2(34, 34)), false)
	for burst in bursts:
		var life := clampf(burst.remaining / 0.45, 0.0, 1.0)
		var radius := burst.radius * lerpf(0.24, 1.0, 1.0 - life)
		draw_circle(burst.at, radius, Color(burst.color, life * 0.16), true, -1, true)
		draw_arc(burst.at, radius, 0.0, TAU, 42, Color(burst.color, life * 0.84), 3.0, true)
	draw_attack()
	var visible_area := get_viewport_rect().size / camera.zoom
	var corner := camera.get_screen_center_position() - visible_area * 0.5
	for index in range(98):
		var x := corner.x + fposmod(index * 197.73 - clock * (20 + index % 19) - corner.x, visible_area.x)
		var y := corner.y + fposmod(index * 61.71 + clock * (14 + index % 11) - corner.y, visible_area.y)
		draw_circle(Vector2(x, y), 1.0 + (index % 4) * 0.43, Color(0.89, 0.97, 1, 0.25 + (index % 3) * 0.14), true, -1, true)


func draw_bandage_pickup(at: Vector2) -> void:
	var bob := sin(clock * 3.5 + at.x) * 2.0
	draw_circle(at, 17.0, Color("#8f623e77"), true, -1, true)
	draw_arc(at, 17.0, 0, TAU, 24, Color("#ffd883"), 2.0, true)
	draw_texture_rect(BANDAGE_ICON, Rect2(at - Vector2(20, 33 + bob), Vector2(40, 40)), false)
	if hero.position.distance_squared_to(at) < 98.0 * 98.0:
		var font := ThemeDB.fallback_font
		var label := tr("Бинт · +1")
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var anchor := at - Vector2(width * 0.5, 35 + bob)
		draw_string_outline(font, anchor, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color("#2c2031"))
		draw_string(font, anchor, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#fff0c4"))


func draw_hero_effects() -> void:
	if heal_flash > 0.0:
		for index in range(4):
			var rise := fposmod(clock * 0.75 + index * 0.22, 1.0)
			var at := hero.position + Vector2(sin(index * 2.8 + clock * 2.0) * 26.0, -26.0 - rise * 66.0)
			var tint := Color(0.49, 1.0, 0.78, (1.0 - rise) * minf(heal_flash * 3.0, 0.9))
			draw_line(at - Vector2(3, 0), at + Vector2(3, 0), tint, 2.0)
			draw_line(at - Vector2(0, 3), at + Vector2(0, 3), tint, 2.0)
	if player_clip == "stumble":
		for index in range(6):
			var at := hero.position - velocity * (0.026 * index) + Vector2(0, (index % 3 - 1) * 4)
			draw_circle(at, 1.9, Color(0.80, 0.96, 1, 0.54 - 0.07 * index), true, -1, true)
	if energy_left > 0.0:
		var trail := hero.position - velocity * 0.074
		draw_arc(trail, 17.0, 0, PI, 18, Color("#f8cf876e"), 2.0, true)


func draw_enemy_health(enemy: Enemy) -> void:
	var width := 64.0 if is_boss(enemy) else 35.0
	var top := 142.0 if enemy.kind == "santa" else (112.0 if enemy.kind in ["deer", "snowman"] else 91.0)
	var track := Rect2(enemy.at - Vector2(width * 0.5, top), Vector2(width, 5))
	var opacity := 1.0 if is_boss(enemy) else minf(1, enemy.damage_feedback * 2)
	draw_rect(track.grow(1), Color(0.036, 0.085, 0.13, opacity))
	draw_rect(Rect2(track.position, Vector2(width * enemy.health / enemy.max_health, track.size.y)), Color(0.95, 0.39, 0.34, opacity))


func draw_attack() -> void:
	if attack_flash <= 0.0:
		return
	match last_attack:
		Tool.SNOWBALL:
			var muzzle := attack_origin + attack_direction * 20
			var sparks := Color(0.80, 0.95, 1.0, attack_flash * 2.5)
			draw_circle(muzzle, 9.0 * attack_flash / 0.23, sparks, true, -1, true)
			for spread in [-0.55, 0.0, 0.55]:
				var forward := attack_direction.rotated(spread)
				draw_line(muzzle + forward * 5, muzzle + forward * (8 + attack_flash * 53), sparks, 2, true)
		Tool.SHOVEL:
			var angle := attack_direction.angle()
			draw_arc(attack_origin, 74, angle - 0.95, angle + 0.95, 24, Color(0.95, 1, 1, attack_flash * 3.8), 8, true)
		Tool.LASER:
			var fade := clampf(attack_flash / LASER_FLASH, 0, 1)
			draw_line(attack_origin, beam_end, Color(0.05, 0.84, 0.49, fade * 0.28), 17, true)
			draw_line(attack_origin, beam_end, Color(0.17, 1.0, 0.55, fade * 0.78), 6, true)
			draw_line(attack_origin, beam_end, Color(0.84, 1.0, 0.79, fade), 2, true)
			draw_circle(attack_origin, 8.0 * fade, Color(0.48, 1.0, 0.66, fade), true, -1, true)
			for spark in 5:
				var drift := Vector2.from_angle(float(spark) * TAU / 5) * (1.0 - fade) * 19.0
				draw_line(beam_end + drift, beam_end + drift * 1.35 + Vector2(1, -2), Color(0.69, 1.0, 0.68, fade), 2, true)
