extends Node2D

enum Phase { TRAINING, SURVIVE, UPGRADE, WON, LOST }
enum Tool { SHOVEL, SNOWBALL, LASER, GIFT, BELL }

const Upgrades = preload("res://scripts/holiday_upgrades.gd")
const GIFT_ICON := preload("res://art/ui/gift-weapon.png")
const Frames = preload("res://scripts/character_frames.gd")
const Navigation = preload("res://scripts/arena_navigation.gd")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const BARRICADE_SCENE := preload("res://scenes/barricade.tscn")
const MEDKIT := preload("res://art/medkit.png")
const SANTA_GIFT_TEXTURE := preload("res://art/animations/santa_gift_projectile.png")
const ICE_SHARD_TEXTURE := preload("res://art/animations/ice_shard.svg")
const ICE_CRACK_SOUND := preload("res://art/audio/ice_gift_crack.wav")
const ARENA := Rect2(-245, -170, 1820, 1096)
const CENTRAL_ARENA := Rect2(45, 128, 1180, 548)
const TERRAIN_MASK := 1
const ROUNDS := [
	"eeeed",
	"eeedeed",
	"eedeneedd",
	"edeneeddnd",
	"ednedeendend",
	"ednedeedndened",
	"denednedndeneded",
	"ednednendednendedn",
	"ednenndedneddnended",
	"dendnednendnedendednd",
	"nendedneddneneddnenden",
	"dendnendednendneddnendeds",
]
const TYPES := {"e": "elf", "d": "deer", "n": "nut", "s": "santa"}
const ELAPSE := [2.35, 2.20, 2.05, 1.90, 1.78, 1.67, 1.56, 1.49, 1.40, 1.31, 1.23, 1.14]
const ENEMY_STATS := {
	"elf": [6, 73.0, 8.0, 0.56, 244.0],
	"deer": [9, 126.0, 13.0, 0.64, 56.0],
	"nut": [12, 59.0, 16.0, 0.60, 39.0],
	"santa": [39, 61.0, 24.0, 0.83, 290.0],
}
const TOOL_CLIPS := ["shovel", "red_fire", "laser", "gift_throw", "bell_ring"]
const TOOL_SUFFIX := ["", "_red", "_laser", "_gift", "_bell"]
const ASSIST_OFFSETS := [0.0, -0.11, 0.08, 0.24, 0.0, -0.21, 0.13, -0.27]
const SWITCH_CLIPS := ["switch1_laser", "switch0_red", "switch2_red"]
const NEXT_TOOL := [Tool.LASER, Tool.SHOVEL, Tool.SNOWBALL]
const SHOVEL_MAX_TARGETS := 5
const SHOVEL_REACH := 87.0
const WALL_REMNANT_TIME := 1.65
const WALL_FADE_TIME := 0.95
const GIFT_FLIGHT := 0.47
const BELL_RECOVERY := 4.5
const STUMBLE_TIME := 0.82
const LASER_MAX_TARGETS := 3
const LASER_RANGE := 450.0
const LASER_RECOVERY := 1.25
const LASER_FLASH := 0.22
const BASE_HEALTH := 100.0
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
	var ice_next := false
	var santa_attack_cycle := 0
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


class SantaGiftBomb:
	var start := Vector2.ZERO
	var target := Vector2.ZERO
	var at := Vector2.ZERO
	var elapsed := 0.0
	var flight_time := 0.65
	var rotation := 0.0
	var damage := 0.0


class IceShard:
	var at := Vector2.ZERO
	var velocity := Vector2.ZERO
	var angle := 0.0
	var spin := 0.0
	var size := 10.0
	var damage := 7.0
	var elapsed := 0.0
	var lifetime := 0.82


class SantaGiftBurst:
	var at := Vector2.ZERO
	var elapsed := 0.0
	var duration := 0.32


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

var phase := Phase.TRAINING
var is_paused := false
var training_step := 0
var training_distance := 0.0
var starting_point := Vector2.ZERO
var camera_base_offset := Vector2.ZERO
var camera_shake_time := 0.0
var camera_shake_strength := 0.0
var ice_patches: Array[Node2D] = []
var spawn_points := PackedVector2Array()
var plaza_spawn_points := PackedVector2Array()
var velocity := Vector2.ZERO
var facing := 1.0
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
var slip_cooldown := 0.0
var supplies := MAX_BARRICADES
var medkit := Vector2.ZERO
var enemies: Array[Enemy] = []
var shots: Array[Shot] = []
var gifts: Array[Gift] = []
var bursts: Array[Burst] = []
var santa_gift_bombs: Array[SantaGiftBomb] = []
var ice_shards: Array[IceShard] = []
var santa_gift_bursts: Array[SantaGiftBurst] = []
var barricades: Array[Barricade] = []
var frames: RefCounted
var navigation: RefCounted


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	starting_point = hero.position
	camera_base_offset = camera.offset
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
	camera.offset = camera_base_offset
	camera_shake_time = 0.0
	camera_shake_strength = 0.0
	if not start_in_training:
		begin_rounds()
	update_views()


func _unhandled_input(event: InputEvent) -> void:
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


func can_play() -> bool:
	return not is_paused and (phase == Phase.TRAINING or phase == Phase.SURVIVE)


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
	santa_gift_bombs.clear()
	ice_shards.clear()
	santa_gift_bursts.clear()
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
	max_health = BASE_HEALTH
	player_health = max_health
	player_flash = 0.0
	cooldown = 0.0
	reload_left = 0.0
	pending_attack = false
	attack_flash = 0.0
	active_tool = Tool.SNOWBALL
	queued_tool = -1
	slip_cooldown = 0.0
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
	medkit = Vector2.ZERO
	player_clip = ""
	wave = 0
	prepare_wave()


func prepare_wave() -> void:
	wave += 1
	spawned = 0
	wave_break = true
	spawn_wait = 3.5
	laser_charges = laser_capacity()
	gift_charges = gift_capacity()
	if wave > 1:
		supplies = mini(supplies + 2, MAX_BARRICADES)
		if medkit == Vector2.ZERO:
			medkit = Vector2(718, 489) if wave % 2 == 0 else Vector2(581, 510)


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
					wall.health = 38.0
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
	phase = Phase.SURVIVE
	prepare_wave()


func _physics_process(delta: float) -> void:
	if navigation == null:
		navigation = Navigation.new()
		navigation.build(ARENA, get_world_2d().direct_space_state)
	if can_play():
		clock += delta
		update_player(delta)
		update_enemies(delta)
		update_shots(delta)
		update_holiday_effects(delta)
		update_camera_shake(delta)
		update_barricades(delta)
		if player_health <= 0.0:
			phase = Phase.LOST
		elif phase == Phase.SURVIVE:
			update_wave(delta)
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
		phase = Phase.WON if wave == ROUNDS.size() else Phase.UPGRADE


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
	var health_bonus := maxi(0, floori((wave - 1) * 1.25))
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
	if pending_attack or player_clip in ["stumble", "wall"]:
		queued_tool = tool
		return
	if active_tool == tool:
		return
	if tool < NEXT_TOOL.size() and active_tool < NEXT_TOOL.size():
		var backwards: bool = NEXT_TOOL[active_tool] != tool
		play_pose(SWITCH_CLIPS[tool if backwards else active_tool], 0.30, backwards)
	else:
		play_pose("idle" + TOOL_SUFFIX[tool], 0.18)
	active_tool = tool


func start_reload() -> void:
	if ammo == magazine or reload_left > 0.0 or pending_attack or player_clip in ["stumble", "wall"]:
		return
	active_tool = Tool.SNOWBALL
	reload_left = reload_duration()
	play_pose("red_reload", reload_left)


func update_player(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	bell_recovery_left = maxf(0.0, bell_recovery_left - delta)
	player_flash = maxf(0, player_flash - delta)
	attack_flash = maxf(0, attack_flash - delta)
	slip_cooldown = maxf(0, slip_cooldown - delta)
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
	if player_clip in ["wall", "heal"]:
		velocity = Vector2.ZERO
		return
	var move := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	move.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	move.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var acceleration := 1700.0
	for patch in ice_patches:
		var radii: Vector2 = patch.get_meta("ice_radii", Vector2(58, 23))
		if ((hero.position - patch.position) / radii).length_squared() < 1.0:
			acceleration = 410.0 + footing_bonus
			if player_clip != "stumble" and slip_cooldown <= 0.0 and not pending_attack and reload_left <= 0.0 and velocity.length() > 163.0 + footing_bonus * 0.14 and move.dot(velocity.normalized()) < 0.12:
				velocity = velocity.limit_length(112.0)
				play_pose("stumble", STUMBLE_TIME)
				slip_cooldown = 1.8
			break
	if player_clip == "stumble":
		move = Vector2.ZERO
		acceleration = 420.0
	velocity = velocity.move_toward(move.limit_length() * (240.0 + speed_bonus), acceleration * delta)
	var before := hero.position
	move_body(hero, velocity * delta)
	if phase == Phase.TRAINING and training_step == 0:
		training_distance += hero.position.distance_to(before)
		if training_distance >= 90.0:
			training_step = 1
			spawn_enemy("elf", level.get_node("TrainingMarker").position, true)
	if absf(move.x) > 0.1 and not pending_attack:
		facing = signf(move.x)
	if medkit != Vector2.ZERO and hero.position.distance_to(medkit) < 32.0 and player_health < max_health and not pending_attack and player_clip != "stumble":
		player_health = minf(max_health, player_health + 36)
		medkit = Vector2.ZERO
		play_pose("heal", 0.56)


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
	if not can_play() or pending_attack or cooldown > 0.0 or player_clip in ["stumble", "wall"]:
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
	play_pose(TOOL_CLIPS[active_tool], [0.48, 0.27, 0.40, 0.42, 0.48][active_tool])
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
		if not enemy.dummy and toward >= 0 and toward <= reach and hits_segment(enemy.at, origin, endpoint, 26.0 if enemy.kind == "santa" else 15.0):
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
	update_santa_gift_bombs(delta)
	update_ice_shards(delta)
	update_santa_gift_bursts(delta)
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


func update_santa_gift_bombs(delta: float) -> void:
	for index in range(santa_gift_bombs.size() - 1, -1, -1):
		var bomb := santa_gift_bombs[index]
		var previous := bomb.at
		bomb.elapsed += delta
		var progress := clampf(bomb.elapsed / bomb.flight_time, 0.0, 1.0)
		bomb.at = bomb.start.lerp(bomb.target, progress) - Vector2(0.0, sin(progress * PI) * 82.0)
		var blocked := false
		for wall in barricades:
			if wall.health > 0.0 and hits_segment(wall.at, previous, bomb.at, 29.0):
				damage_wall(wall, bomb.damage)
				blocked = true
				break
		if blocked or progress >= 1.0 or not terrain_between(previous, bomb.at).is_empty():
			var impact := bomb.at
			if not terrain_between(previous, bomb.at).is_empty():
				impact = terrain_between(previous, bomb.at).position
			burst_santa_gift(impact, bomb.damage)
			santa_gift_bombs.remove_at(index)


func burst_santa_gift(at: Vector2, damage: float) -> void:
	var burst := SantaGiftBurst.new()
	burst.at = at
	santa_gift_bursts.append(burst)
	spawn_ice_burst_particles(at)
	trigger_camera_shake(0.36, 7.5)
	play_ice_crack()
	var shard_count := 12
	for shard_index in shard_count:
		var shard := IceShard.new()
		shard.at = at
		shard.angle = TAU * float(shard_index) / float(shard_count) + 0.09
		shard.velocity = Vector2.RIGHT.rotated(shard.angle) * (116.0 + float(shard_index % 4) * 27.0)
		shard.spin = -8.0 if shard_index % 2 == 0 else 8.0
		shard.damage = damage
		shard.size = 13.0 if shard_index % 3 == 0 else 10.0
		ice_shards.append(shard)
	if at.distance_to(hero.position) < 52.0 and terrain_between(at, hero.position).is_empty():
		damage_player(damage)


func update_ice_shards(delta: float) -> void:
	for index in range(ice_shards.size() - 1, -1, -1):
		var shard := ice_shards[index]
		var previous := shard.at
		shard.elapsed += delta
		shard.velocity = shard.velocity.move_toward(Vector2.ZERO, 42.0 * delta)
		shard.at += shard.velocity * delta
		shard.angle += shard.spin * delta
		var wall_hit := false
		for wall in barricades:
			if wall.health > 0.0 and hits_segment(wall.at, previous, shard.at, shard.size + 20.0):
				damage_wall(wall, shard.damage * 0.45)
				wall_hit = true
				break
		var terrain_hit := not terrain_between(previous, shard.at).is_empty()
		if not wall_hit and not terrain_hit and hits_segment(hero.position, previous, shard.at, shard.size + 10.0):
			damage_player(shard.damage)
			wall_hit = true
		if wall_hit or terrain_hit or shard.elapsed >= shard.lifetime or not ARENA.grow(45.0).has_point(shard.at):
			ice_shards.remove_at(index)


func update_santa_gift_bursts(delta: float) -> void:
	for index in range(santa_gift_bursts.size() - 1, -1, -1):
		santa_gift_bursts[index].elapsed += delta
		if santa_gift_bursts[index].elapsed >= santa_gift_bursts[index].duration:
			santa_gift_bursts.remove_at(index)


func spawn_ice_burst_particles(at: Vector2) -> void:
	var particles := GPUParticles2D.new()
	particles.name = "SantaGiftIceBurst"
	particles.texture = ICE_SHARD_TEXTURE
	particles.amount = 28
	particles.lifetime = 0.58
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.z_index = 8
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, -0.12, 0.0)
	process.spread = 180.0
	process.initial_velocity_min = 74.0
	process.initial_velocity_max = 185.0
	process.gravity = Vector3(0.0, 165.0, 0.0)
	process.scale_min = 0.45
	process.scale_max = 1.0
	process.color = Color("#c9f4ff")
	particles.process_material = process
	level.add_child(particles)
	particles.global_position = at
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


func play_ice_crack() -> void:
	var player := AudioStreamPlayer2D.new()
	player.stream = ICE_CRACK_SOUND
	player.volume_db = -8.0
	player.finished.connect(player.queue_free)
	level.add_child(player)
	player.global_position = hero.global_position
	player.play()


func trigger_camera_shake(duration: float, strength: float) -> void:
	camera_shake_time = maxf(camera_shake_time, duration)
	camera_shake_strength = maxf(camera_shake_strength, strength)


func update_camera_shake(delta: float) -> void:
	if camera_shake_time <= 0.0:
		camera.offset = camera_base_offset
		return
	camera_shake_time = maxf(0.0, camera_shake_time - delta)
	var fade := camera_shake_time / 0.36
	var phase_angle := clock * 51.0
	camera.offset = camera_base_offset + Vector2(sin(phase_angle) * camera_shake_strength * fade,
		cos(phase_angle * 1.37) * camera_shake_strength * 0.62 * fade)


func place_barricade() -> void:
	if not can_play():
		return
	if phase == Phase.TRAINING and training_step != 3:
		return
	var at := hero.position + Vector2(facing * 68, 0)
	if pending_attack or player_clip in ["stumble", "wall"] or supplies == 0 or not ARENA.has_point(at):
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
	wall.body.position = at
	if facing < 0.0:
		wall.body.get_node("Intact").flip_h = true
		wall.body.get_node("Broken").flip_h = true
	map_barricades.add_child(wall.body)
	barricades.append(wall)
	supplies -= 1
	velocity = Vector2.ZERO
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
		var speed: float = stats[1] * (1.0 + maxi(0, wave - 1) * 0.023) * stride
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
		"santa":
			if obstruction == null and enemy.santa_attack_cycle % 3 == 2:
				enemy.clip = "gift"
			elif obstruction == null and enemy.ice_next:
				enemy.clip = "ice"
			else:
				enemy.clip = "snowball"
			enemy.duration = 4.0 if enemy.clip == "gift" else 1.47
			enemy.santa_attack_cycle += 1
			enemy.ice_next = not enemy.ice_next


func advance_enemy_attack(enemy: Enemy, stats: Array, delta: float) -> void:
	enemy.elapsed += delta
	var hit_time := enemy.duration * (0.56 if enemy.clip == "gift" else (0.69 if enemy.clip == "snowball" else 0.60))
	if not enemy.struck and enemy.elapsed >= hit_time:
		enemy.struck = true
		if enemy.obstruction != null:
			damage_wall(enemy.obstruction, stats[2])
		else:
			match enemy.clip:
				"throw":
					fire_shot(enemy.at, enemy.goal, 325.0, stats[2], true, 8.0)
				"snowball":
					fire_shot(enemy.at, enemy.goal, 305.0, stats[2], true, 15.0)
				"ice":
					if hero.position.distance_to(enemy.goal) < 69.0:
						damage_player(stats[2])
				"gift":
					launch_santa_gift(enemy, stats[2])
				_:
					if hero.position.distance_to(enemy.at) <= stats[4] + 14.0 and terrain_between(enemy.at, hero.position).is_empty():
						damage_player(stats[2])
	if enemy.elapsed >= enemy.duration:
		enemy.clip = ""
		enemy.cooldown = 0.55 if enemy.kind == "santa" else 0.35
		enemy.obstruction = null


func launch_santa_gift(enemy: Enemy, damage: float) -> void:
	var bomb := SantaGiftBomb.new()
	bomb.start = enemy.at + Vector2(enemy.facing * 30.0, -44.0)
	var predicted := hero.position + velocity * 0.28
	var bounds := ARENA.grow(-32.0)
	bomb.target = Vector2(clampf(predicted.x, bounds.position.x, bounds.end.x),
		clampf(predicted.y, bounds.position.y, bounds.end.y))
	bomb.at = bomb.start
	bomb.flight_time = clampf(enemy.at.distance_to(bomb.target) / 430.0, 0.48, 0.86)
	bomb.damage = damage
	santa_gift_bombs.append(bomb)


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
		var radius := 38.0 if enemy.kind == "santa" else 21.0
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
		player_health = maxf(0.0, player_health - amount)
		player_flash = 0.36


func hit_enemy(enemy: Enemy, damage: int, ranged: bool = false) -> void:
	if enemy.dummy and not ranged:
		return
	if not enemy.dummy and enemy.health == enemy.max_health:
		damage = mini(damage, enemy.health - 1)
	enemy.health -= damage
	enemy.flash = 0.15
	enemy.damage_feedback = 1.15


func remove_fallen_enemies() -> void:
	for index in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[index]
		if enemy.health <= 0:
			if enemy.dummy and training_step == 1:
				training_step = 3 if ammo == magazine else 2
			enemy.body.queue_free()
			enemies.remove_at(index)


func update_views() -> void:
	var clip := player_clip
	var animation_duration := pose_duration
	if clip.is_empty():
		var moving := velocity.length_squared() > 625.0 and not is_paused
		clip = "%s%s" % ["walk" if moving else "idle", TOOL_SUFFIX[active_tool]]
		animation_duration = 1.0 / (0.82 if moving else 0.37)
	var tint := Color("#ff9c8c") if player_flash > 0 and int(clock * 18) % 2 == 0 else Color.WHITE
	hero_view.present(clip, animation_duration, facing, tint, pose_backwards)
	for enemy in enemies:
		clip = enemy.clip
		if clip.is_empty():
			clip = "walk" if enemy.walking else "idle"
			animation_duration = 1.0 / (0.68 if enemy.walking else 0.32)
		else:
			animation_duration = enemy.duration
		tint = Color("#ffe3a1") if enemy.flash > 0.0 else (Color("#aaddff") if enemy.chilled > 0.0 else Color.WHITE)
		enemy.view.present(clip, animation_duration, enemy.facing, tint)


func _draw() -> void:
	if frames == null:
		return
	for enemy in enemies:
		if enemy.dummy:
			draw_arc(enemy.at + Vector2(0, 3), 26, 0, TAU, 24, Color("#ffc474"), 2, true)
		if enemy.clip == "ice":
			draw_enemy_ice(enemy)
		if enemy.damage_feedback > 0.0 or enemy.kind == "santa":
			draw_enemy_health(enemy)
	if medkit != Vector2.ZERO:
		draw_circle(medkit, 18, Color(0.44, 1, 0.82, 0.32), true, -1, true)
		draw_texture(MEDKIT, medkit - Vector2(18, 19 + sin(clock * 4) * 3))
	for shot in shots:
		var at := shot.at - Vector2(0, 24 if shot.hostile else 17)
		var trail := Color(0.72, 0.86, 0.98, 0.46) if shot.hostile else Color(0.72, 0.98, 1, 0.62)
		draw_line(at - shot.velocity.normalized() * 19, at, trail, 4, true)
		draw_circle(at, shot.radius, Color("#9ebbdb"), true, -1, true)
		draw_circle(at - Vector2(1.5, 1.5), shot.radius * 0.76, PALE, true, -1, true)
	for bomb in santa_gift_bombs:
		var shadow_position := bomb.start.lerp(bomb.target, clampf(bomb.elapsed / bomb.flight_time, 0.0, 1.0))
		draw_circle(shadow_position, 10, Color(0.03, 0.08, 0.14, 0.42), true, -1, true)
		draw_texture_rect(SANTA_GIFT_TEXTURE, Rect2(bomb.at - Vector2(19, 22), Vector2(38, 38)), false)
	for shard in ice_shards:
		var points := PackedVector2Array([
			shard.at + Vector2(0, -shard.size).rotated(shard.angle),
			shard.at + Vector2(shard.size * 0.42, shard.size * 0.36).rotated(shard.angle),
			shard.at + Vector2(-shard.size * 0.42, shard.size * 0.36).rotated(shard.angle),
		])
		draw_colored_polygon(points, Color("#d8f7ff"))
		draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[0]]), Color("#6bc8ef"), 1.5, true)
	for blast in santa_gift_bursts:
		var life := 1.0 - blast.elapsed / blast.duration
		var radius := lerpf(16.0, 74.0, 1.0 - life)
		draw_circle(blast.at, radius, Color(0.65, 0.91, 1.0, life * 0.24), true, -1, true)
		draw_arc(blast.at, radius, 0, TAU, 40, Color(0.79, 0.96, 1.0, life), 3.0, true)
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


func draw_enemy_health(enemy: Enemy) -> void:
	var width := 64.0 if enemy.kind == "santa" else 35.0
	var top := 150.0 if enemy.kind == "santa" else (105.0 if enemy.kind == "deer" else 91.0)
	var track := Rect2(enemy.at - Vector2(width * 0.5, top), Vector2(width, 5))
	var opacity := minf(1, enemy.damage_feedback * 2) if enemy.kind != "santa" else 1.0
	draw_rect(track.grow(1), Color(0.036, 0.085, 0.13, opacity))
	draw_rect(Rect2(track.position, Vector2(width * enemy.health / enemy.max_health, track.size.y)), Color(0.95, 0.39, 0.34, opacity))


func draw_enemy_ice(enemy: Enemy) -> void:
	var progress := enemy.elapsed / enemy.duration
	draw_circle(enemy.goal, 69, Color(0.29, 0.71, 1.0, 0.20 + progress * 0.15), true, -1, true)
	draw_arc(enemy.goal, 69, 0, TAU, 46, Color(0.64, 0.91, 1.0, 0.70), 3, true)
	if progress >= 0.60:
		for offset in [Vector2(-38, 6), Vector2(17, 20), Vector2(38, -17), Vector2(-13, -27)]:
			var tip: Vector2 = enemy.goal + offset
			var lift := maxf(0, 22 - (progress - 0.6) * 130)
			tip.y -= lift
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -42), tip + Vector2(6, -36)]), Color("#d3f5ff"))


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
