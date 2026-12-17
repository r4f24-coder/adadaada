extends Node2D
## Petarung 2D side-view. Dipakai untuk pemain (input) maupun musuh (AI).
## Tampilan bawaan digambar lewat kode. Untuk sprite atlas (.plist + .png) file ini
## TIDAK perlu diubah: isi "skin" di scripts/game.gd dan lihat skins/README.md.

signal died(fighter)

const Projectile = preload("res://scripts/projectile.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")

enum S { IDLE, WALK, ATTACK, SKILL, HURT, DOWN, DEAD, ULT, GRABBED }

const GRAVITY := 1600.0
const GROUND_Y := 600.0

# Data kombo 3 pukulan
const ATK_DMG := [8.0, 8.0, 16.0]
const ATK_DUR := [0.50, 0.50, 0.60]
const ATK_HIT := [0.20, 0.20, 0.28]
const ATK_MULT := [1.0, 1.0, 2.0]  # pengali damage pukulan 1-3 bila memakai stats skin
const ATK_REACH := [85.0, 85.0, 105.0]

const SKILL1_COST := 30.0  # tembakan energi
const SKILL2_COST := 40.0  # dash strike

@export var team := 0
@export var is_player := false
@export var body_color := Color("3b6ea5")
@export var accent := Color("f2c14e")
@export var max_hp := 100.0
@export var max_energy := 100.0
@export var speed := 220.0
@export var jump_vel := -540.0
@export var dmg_mult := 1.0

var hp := 0.0
var energy := 0.0
var facing := 1
var velocity := Vector2.ZERO
var state := S.IDLE
var state_t := 0.0
var anim_t := 0.0

var combo := 0
var combo_window := 0.0
var atk_idx := 0
var queued := false
var hit_done := false
var skill_kind := 0
var skill_cd := 0.0
var dash_cd := 0.0
var invuln := 0.0

var intent := {}
var target = null
var ai_t := 0.0
var ai_dir := 0.0
var ai_atk_cd := 0.0
var ai_mult := 1.0  # skala agresivitas CPU (0.5 mudah, 1.8 sulit)
var skin = null     # node skin_sprite.gd bila memakai sprite atlas
var skin_msg := ""  # pesan galat/peringatan dari pemuatan skin
var atk_base := -1.0   # damage serangan dasar dari skin (< 0 = pakai bawaan)
var skill1_dmg := -1.0
var skill2_dmg := -1.0

# Ultimate: cengkeram, kunci musuh, kuras HP perlahan sampai mati.
var ult_cost := 100.0       # energi yang dipakai (100 = bar energi penuh)
var ult_reach := 600.0      # jarak maksimum cengkeraman (piksel)
var ult_hold_dist := 520.0  # jarak korban ditahan di depan penyerang
var ult_lift := 60.0        # tinggi korban terangkat dari tanah
var ult_drain := 80.0       # HP korban berkurang per detik
var ult_hold := 8.0         # lama maksimum cengkeraman (detik)
var ult_wind := 1.0         # durasi animasi lengan memanjang (detik)
var ult_target = null       # korban yang sedang dicengkeram
var grabber = null          # penyerang yang mencengkeram petarung ini


func _ready() -> void:
	hp = max_hp
	energy = max_energy
	add_to_group("fighters")
	_reset_intent()


func is_dead() -> bool:
	return state == S.DEAD


func set_skin(path: String) -> bool:
	var s = SkinScript.new()
	var ok: bool = s.setup(path)
	skin_msg = s.error
	if not ok:
		s.free()
		return false
	add_child(s)
	skin = s
	_apply_stats(s.stats)
	return true


func _apply_stats(st: Dictionary) -> void:
	if st.has("hp"):
		max_hp = float(st["hp"])
		hp = max_hp
	if st.has("speed"):
		speed = float(st["speed"])
	if st.has("nattack_damage"):
		atk_base = float(st["nattack_damage"])
	if st.has("skill1_damage"):
		skill1_dmg = float(st["skill1_damage"])
	if st.has("skill2_damage"):
		skill2_dmg = float(st["skill2_damage"])
	if st.has("ultimate_cost"):
		ult_cost = float(st["ultimate_cost"])
	if st.has("ultimate_reach"):
		ult_reach = float(st["ultimate_reach"])
	if st.has("ultimate_hold_distance"):
		ult_hold_dist = float(st["ultimate_hold_distance"])
	if st.has("ultimate_lift"):
		ult_lift = float(st["ultimate_lift"])
	if st.has("ultimate_drain"):
		ult_drain = float(st["ultimate_drain"])
	if st.has("ultimate_hold"):
		ult_hold = float(st["ultimate_hold"])
	if st.has("ultimate_windup"):
		ult_wind = maxf(float(st["ultimate_windup"]), 0.1)


## Pilih animasi skin sesuai state: [nama, waktu, durasi].
func _skin_anim() -> Array:
	match state:
		S.WALK:
			return ["walk", anim_t, -1.0]
		S.ATTACK:
			return ["attack%d" % (atk_idx + 1), state_t, ATK_DUR[atk_idx]]
		S.SKILL:
			return ["skill%d" % skill_kind, state_t, 0.4 if skill_kind == 1 else 0.3]
		S.HURT:
			return ["hurt", state_t, 0.3]
		S.ULT:
			return ["ultimate", state_t, ult_wind]
		S.GRABBED:
			return ["grabbed", state_t, -1.0]
		S.DOWN:
			return ["down", state_t, 1.0]
		S.DEAD:
			return ["dead", state_t, 0.6]
	if not on_ground():
		return ["jump", anim_t, -1.0]
	return ["idle", anim_t, -1.0]


func on_ground() -> bool:
	return position.y >= GROUND_Y - 1.0


func _reset_intent() -> void:
	intent = {"move": 0.0, "face": 0, "jump": false, "attack": false, "skill1": false, "skill2": false, "ult": false}


func _set_state(s: int) -> void:
	state = s
	state_t = 0.0


func _physics_process(delta: float) -> void:
	anim_t += delta
	state_t += delta
	skill_cd = maxf(0.0, skill_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	invuln = maxf(0.0, invuln - delta)
	combo_window = maxf(0.0, combo_window - delta)
	if combo_window <= 0.0 and state != S.ATTACK:
		combo = 0

	_reset_intent()
	if state != S.DEAD:
		energy = minf(max_energy, energy + 8.0 * delta)
		if is_player:
			_gather_player_input()
		else:
			_gather_ai(delta)

	_update_state(delta)

	# Fisika sederhana
	if not on_ground() or velocity.y < 0.0:
		velocity.y += GRAVITY * delta
	position += velocity * delta
	if position.y >= GROUND_Y:
		position.y = GROUND_Y
		if velocity.y > 0.0:
			velocity.y = 0.0
	position.x = clampf(position.x, 40.0, 1240.0)
	if skin != null:
		var a := _skin_anim()
		skin.pose(a[0], a[1], a[2], facing, invuln > 0.0 and int(anim_t * 20.0) % 2 == 0)
	queue_redraw()


# ---------------------------------------------------------------- input / AI

func _gather_player_input() -> void:
	intent.move = Input.get_axis("left", "right")
	intent.jump = Input.is_action_just_pressed("jump")
	intent.attack = Input.is_action_just_pressed("attack")
	intent.skill1 = Input.is_action_just_pressed("skill1")
	intent.skill2 = Input.is_action_just_pressed("skill2")
	intent.ult = Input.is_action_just_pressed("ult")


func _gather_ai(delta: float) -> void:
	if target == null or not is_instance_valid(target) or target.is_dead():
		target = null
		for f in get_tree().get_nodes_in_group("fighters"):
			if f.team != team and not f.is_dead():
				target = f
				break
		if target == null:
			return

	ai_atk_cd = maxf(0.0, ai_atk_cd - delta)
	ai_t -= delta
	var dx: float = target.position.x - position.x
	var dist := absf(dx)
	var dir := 1.0 if dx > 0.0 else -1.0

	if ai_t <= 0.0:
		ai_t = randf_range(0.25, 0.6)
		if dist > 80.0:
			ai_dir = dir
		elif dist < 35.0:
			ai_dir = -dir if randf() < 0.5 else 0.0
		else:
			ai_dir = 0.0

	intent.move = ai_dir
	if ai_dir == 0.0:
		intent.face = int(dir)

	if dist <= 90.0 and ai_atk_cd <= 0.0 and randf() < 0.08 * ai_mult:
		intent.attack = true
		ai_atk_cd = randf_range(0.5, 1.2)
	elif dist > 220.0 and dist < 520.0 and energy >= SKILL1_COST and skill_cd <= 0.0 and randf() < 0.012 * ai_mult:
		intent.face = int(dir)
		intent.skill1 = true
	elif dist > 150.0 and dist < 350.0 and energy >= SKILL2_COST and dash_cd <= 0.0 and randf() < 0.006 * ai_mult:
		intent.face = int(dir)
		intent.skill2 = true
	if energy >= ult_cost and dist > 150.0 and dist < ult_reach and on_ground() and randf() < 0.004 * ai_mult:
		intent.face = int(dir)
		intent.ult = true
	if on_ground() and randf() < 0.004:
		intent.jump = true


# ---------------------------------------------------------------- state machine

func _update_state(delta: float) -> void:
	match state:
		S.IDLE, S.WALK:
			var m: float = intent.move
			velocity.x = m * speed
			if m != 0.0:
				facing = 1 if m > 0.0 else -1
			elif intent.face != 0:
				facing = intent.face
			var ns := S.WALK if (m != 0.0 and on_ground()) else S.IDLE
			if ns != state:
				state = ns
			if intent.jump and on_ground():
				velocity.y = jump_vel
			if intent.attack:
				_start_attack()
			elif intent.skill1 and energy >= SKILL1_COST and skill_cd <= 0.0:
				_start_skill(1)
			elif intent.skill2 and energy >= SKILL2_COST and dash_cd <= 0.0:
				_start_skill(2)
			elif intent.ult and energy >= ult_cost and on_ground():
				_start_ult()

		S.ATTACK:
			if on_ground():
				velocity.x = facing * 70.0
			if intent.attack:
				queued = true
			if not hit_done and state_t >= ATK_HIT[atk_idx]:
				hit_done = true
				_do_hit(_atk_damage(), ATK_REACH[atk_idx], atk_idx == 2)
			if state_t >= ATK_DUR[atk_idx]:
				combo_window = 0.45
				if queued:
					_start_attack()
				else:
					_set_state(S.IDLE)

		S.SKILL:
			if skill_kind == 1:
				velocity.x = 0.0
				if not hit_done and state_t >= 0.15:
					hit_done = true
					_spawn_projectile()
				if state_t >= 0.4:
					_set_state(S.IDLE)
			else:
				velocity.x = facing * 750.0
				if not hit_done and state_t >= 0.12:
					hit_done = true
					_do_hit(20.0 if skill2_dmg < 0.0 else skill2_dmg, 120.0, true)
				if state_t >= 0.3:
					velocity.x = 0.0
					_set_state(S.IDLE)

		S.ULT:
			velocity.x = 0.0
			if not hit_done and state_t >= ult_wind * 0.95:
				hit_done = true
				_try_grab()
			var held: bool = ult_target != null and is_instance_valid(ult_target) and ult_target.state == S.GRABBED
			if ult_target != null and not held:
				_end_ult()  # korban mati atau lepas
			elif state_t >= ult_wind + (ult_hold if held else 0.4):
				_end_ult()

		S.GRABBED:
			velocity = Vector2.ZERO
			if grabber == null or not is_instance_valid(grabber) or grabber.state != S.ULT:
				release_grab()
			else:
				var tp: Vector2 = grabber.position + Vector2(grabber.facing * grabber.ult_hold_dist, -grabber.ult_lift)
				position = position.move_toward(tp, 1400.0 * delta)
				facing = -grabber.facing
				_drain(grabber.ult_drain * delta)

		S.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if state_t >= 0.3:
				_set_state(S.IDLE)

		S.DOWN:
			if on_ground():
				velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if state_t >= 1.0 and on_ground():
				invuln = 0.8
				_set_state(S.IDLE)

		S.DEAD:
			if on_ground():
				velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if not is_player:
				modulate.a = clampf(1.0 - (state_t - 1.0) / 0.5, 0.0, 1.0)
				if state_t >= 1.5:
					queue_free()


func _start_attack() -> void:
	atk_idx = combo
	combo = (combo + 1) % 3
	queued = false
	hit_done = false
	_set_state(S.ATTACK)


func _start_skill(kind: int) -> void:
	skill_kind = kind
	hit_done = false
	if kind == 1:
		energy -= SKILL1_COST
		skill_cd = 1.2
	else:
		energy -= SKILL2_COST
		dash_cd = 3.0
	_set_state(S.SKILL)


func _do_hit(dmg: float, reach: float, knockdown: bool) -> void:
	for f in get_tree().get_nodes_in_group("fighters"):
		if f.team == team or f.is_dead():
			continue
		var dx: float = (f.position.x - position.x) * facing
		if dx > -15.0 and dx < reach and absf(f.position.y - position.y) < 60.0:
			f.take_hit(dmg * dmg_mult, facing, knockdown)
			energy = minf(max_energy, energy + 4.0)


func _start_ult() -> void:
	energy -= ult_cost
	ult_target = null
	hit_done = false
	_set_state(S.ULT)


## Cari musuh terdekat di depan dalam jangkauan, lalu cengkeram.
func _try_grab() -> void:
	var best = null
	var best_d := 1.0e9
	for f in get_tree().get_nodes_in_group("fighters"):
		if f.team == team or f.is_dead() or f.state == S.GRABBED:
			continue
		var dx: float = (f.position.x - position.x) * facing
		if dx > -20.0 and dx < ult_reach and absf(f.position.y - position.y) < 120.0 and dx < best_d:
			best = f
			best_d = dx
	if best != null:
		ult_target = best
		best.grab(self)


func _end_ult() -> void:
	if ult_target != null and is_instance_valid(ult_target) and ult_target.grabber == self:
		ult_target.release_grab()
	ult_target = null
	if state == S.ULT:
		_set_state(S.IDLE)


## Dipanggil penyerang: petarung ini terkunci (stun) dan ditahan.
func grab(by) -> void:
	if ult_target != null and is_instance_valid(ult_target) and ult_target.grabber == self:
		ult_target.release_grab()
	ult_target = null
	grabber = by
	queued = false
	combo = 0
	velocity = Vector2.ZERO
	_set_state(S.GRABBED)


func release_grab() -> void:
	grabber = null
	if state == S.GRABBED:
		velocity = Vector2(0.0, -120.0)
		_set_state(S.DOWN)


## Kuras HP perlahan tanpa efek hit; mati bila HP habis.
func _drain(amount: float) -> void:
	hp -= amount
	if hp <= 0.0:
		hp = 0.0
		velocity = Vector2(0.0, -150.0)
		_set_state(S.DEAD)
		died.emit(self)


func _atk_damage() -> float:
	if atk_base < 0.0:
		return ATK_DMG[atk_idx]
	return atk_base * ATK_MULT[atk_idx]


func _spawn_projectile() -> void:
	var p := Projectile.new()
	p.dir = facing
	p.team = team
	p.damage = (15.0 if skill1_dmg < 0.0 else skill1_dmg) * dmg_mult
	p.position = position + Vector2(facing * 40.0, -55.0)
	get_parent().add_child(p)


func take_hit(dmg: float, dir: int, knockdown: bool) -> void:
	if state == S.DEAD or state == S.DOWN or state == S.GRABBED or invuln > 0.0:
		return
	if state == S.ULT:
		_end_ult()  # terkena serangan: cengkeraman terputus
	hp -= dmg
	queued = false
	if hp <= 0.0:
		hp = 0.0
		velocity = Vector2(dir * 300.0, -350.0)
		_set_state(S.DEAD)
		died.emit(self)
	elif knockdown or not on_ground():
		velocity = Vector2(dir * 280.0, -320.0)
		_set_state(S.DOWN)
	else:
		velocity.x = dir * 160.0
		_set_state(S.HURT)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if skin != null:
		_draw_overlay()
		return
	var col := body_color
	if invuln > 0.0 and int(anim_t * 20.0) % 2 == 0:
		col.a = 0.5
	var dark := col.darkened(0.35)
	var skin := Color("f1c27d")
	var flip := Transform2D(Vector2(facing, 0), Vector2(0, 1), Vector2.ZERO)

	# bayangan
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(0, 0.25), Vector2.ZERO))
	draw_circle(Vector2.ZERO, 32.0, Color(0, 0, 0, 0.3))

	var lying := state == S.DOWN or state == S.DEAD
	if lying:
		draw_set_transform_matrix(
			Transform2D(0.0, Vector2(0, -14)) * flip * Transform2D(-PI / 2.0, Vector2.ZERO) * Transform2D(0.0, Vector2(0, 45))
		)
	else:
		draw_set_transform_matrix(flip)

	var bob := sin(anim_t * 8.0) * 2.0 if state == S.IDLE else 0.0
	var phase := anim_t * 14.0

	# kaki
	var hip := Vector2(0, -40 + bob)
	var f1 := Vector2(-6, -2)
	var f2 := Vector2(6, -2)
	if state == S.WALK:
		f1 = Vector2(sin(phase) * 14.0, -2.0 - maxf(0.0, cos(phase)) * 6.0)
		f2 = Vector2(-sin(phase) * 14.0, -2.0 - maxf(0.0, -cos(phase)) * 6.0)
	elif not on_ground():
		f1 = Vector2(8, -24)
		f2 = Vector2(-8, -16)
	draw_line(hip, f2, dark, 9.0)
	draw_line(hip, f1, dark, 9.0)

	# badan, ikat pinggang, kepala
	draw_rect(Rect2(-12, -78 + bob, 24, 40), col)
	draw_rect(Rect2(-12, -46 + bob, 24, 6), accent)
	draw_circle(Vector2(0, -90 + bob), 13.0, skin)
	draw_rect(Rect2(-13, -97 + bob, 26, 6), accent)
	draw_circle(Vector2(6, -90 + bob), 2.0, Color.BLACK)

	# lengan
	var shoulder := Vector2(0, -68 + bob)
	var back_hand := Vector2(-10, -48 + bob)
	var front_hand := Vector2(14, -48 + bob)
	match state:
		S.ATTACK:
			var p := clampf(state_t / ATK_DUR[atk_idx], 0.0, 1.0)
			var ext := sin(p * PI)
			front_hand = Vector2(14.0 + 32.0 * ext, -62.0 + bob)
			if atk_idx == 2:
				front_hand.y = -50.0 + bob
		S.SKILL, S.ULT:
			front_hand = Vector2(40, -64 + bob)
			back_hand = Vector2(30, -60 + bob)
		S.HURT, S.GRABBED:
			front_hand = Vector2(-14, -80 + bob)
			back_hand = Vector2(-20, -62 + bob)
		S.WALK:
			back_hand = Vector2(-sin(phase) * 12.0, -50.0)
			front_hand = Vector2(sin(phase) * 12.0 + 6.0, -50.0)
	draw_line(shoulder, back_hand, col.darkened(0.2), 7.0)
	draw_line(shoulder, front_hand, col, 7.0)
	draw_circle(front_hand, 5.0, skin)

	# efek tebasan
	if state == S.ATTACK and state_t > ATK_HIT[atk_idx] - 0.05 and state_t < ATK_HIT[atk_idx] + 0.12:
		var r := 46.0 if atk_idx < 2 else 62.0
		draw_arc(Vector2(10, -58), r, -1.0, 1.0, 14, Color(1, 1, 1, 0.85), 5.0)
	if state == S.SKILL and skill_kind == 2:
		for i in 3:
			draw_line(Vector2(-20 - i * 22, -30 - i * 12), Vector2(-60 - i * 22, -30 - i * 12), Color(accent, 0.6), 4.0)

	if state == S.ULT:  # lengan memanjang (tampilan bawaan tanpa skin)
		var reach := minf(state_t / ult_wind, 1.0) * ult_reach
		if ult_target != null and is_instance_valid(ult_target):
			reach = absf(ult_target.position.x - position.x)
		draw_line(Vector2(10, -58), Vector2(reach, -58), Color("b39ddb"), 12.0)
		draw_circle(Vector2(reach, -58), 14.0, Color("b39ddb"))

	# bar HP musuh
	if not is_player:
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_rect(Rect2(-25, -120, 50, 6), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-25, -120, 50.0 * hp / max_hp, 6), Color("e63946"))


# ---------------------------------------------------------------- overlay (mode skin)

func _draw_overlay() -> void:
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(0, 0.25), Vector2.ZERO))
	draw_circle(Vector2.ZERO, 32.0, Color(0, 0, 0, 0.3))
	if not is_player:
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var top: float = -skin.display_height - 14.0
		draw_rect(Rect2(-25, top, 50, 6), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-25, top, 50.0 * hp / max_hp, 6), Color("e63946"))
