extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Petarung 2D side-view. Dipakai untuk pemain (input) maupun musuh (AI).
## File ini hanya mesin umum (gerak, kombo dasar, status, cengkeraman).
## Jurus khusus tiap karakter ada di characters/<id>/<id>.gd (lihat characters/README.md).
## Tampilan bawaan digambar lewat kode; sprite atlas diatur di characters/<id>/<id>.json.

signal died(fighter)
signal impact(victim, by, dmg, heavy, crit)   # setiap pukulan yang masuk (dipakai efek 1 vs 1)

const SkinScript = preload("res://scripts/skin_sprite.gd")
const MovesetScript = preload("res://scripts/moveset.gd")
const CutinScript = preload("res://scripts/cutin.gd")
const Game = preload("res://scripts/game.gd")
const FxScript = preload("res://scripts/fx.gd")

enum S { IDLE, WALK, ATTACK, SKILL, HURT, DOWN, DEAD, ULT, GRABBED }

const GRAVITY := 1600.0
const GROUND_Y := 600.0

# Data kombo 3 pukulan
const ATK_DMG := [8.0, 8.0, 16.0]
const ATK_DUR := [0.50, 0.50, 0.60]
const ATK_HIT := [0.20, 0.20, 0.28]
const ATK_MULT := [1.0, 1.0, 2.0]  # pengali damage pukulan 1-3 bila memakai stats karakter
const ATK_REACH := [85.0, 85.0, 105.0]

@export var team := 0
@export var is_player := false
@export var body_color := Color("3b6ea5")
@export var accent := Color("f2c14e")
@export var max_hp := 100.0
@export var max_energy := 100.0
@export var speed := 220.0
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
var skill_cds := [0.0, 0.0, 0.0, 0.0]  # cooldown jurus, indeks = nomor jurus (1-3)
var invuln := 0.0

var intent := {}
var target = null
var ai_t := 0.0
var ai_dir := 0.0
var ai_atk_cd := 0.0
var ai_retarget := 0.0
var hide_bar := false     # sembunyikan bar HP (ultimate di animasi gacha)
var level_tag := 0       # >0: tampilkan "Lv N" di atas bar HP (monster survival)
var up_hp := 1.0         # pengali upgrade karakter (mode survival)
var up_atk := 1.0
var crit_chance := 0.0   # peluang critical (0..1), hanya pahlawan/penjaga
var crit_mult := 1.5     # pengali damage saat critical
var chain_on := false      # set kartu lengkap: serangan kadang memicu petir ke musuh sekitar
var set_kind := ""         # set yang aktif (Game.card_set_of), menentukan efek tampilan
var aura_on := false     # bintang maksimal: aura menyala di sekeliling karakter
var no_regen := false   # tanpa pemulihan chakra pasif (mode survival: pulih lewat potion)
var is_dummy := false   # mode latihan: berdiri diam, tidak menyerang, HP dipulihkan
var prev_anim := ""     # pratinjau animasi (mode latihan)
var prev_left := 0.0
var prev_dur := 1.0
var ai_mult := 1.0  # skala agresivitas CPU (0.5 mudah, 1.8 sulit)

var arena := 0        # medan (peta) tempat petarung berada; mode tower punya 2 medan terpisah
var skin = null       # node skin_sprite.gd bila memakai sprite atlas
var skin_msg := ""    # pesan galat/peringatan dari pemuatan skin
var moveset = null    # jurus karakter (characters/<id>/<id>.gd)
var stats := {}       # blok "stats" dari JSON karakter
var atk_base := -1.0  # damage serangan dasar dari stats (< 0 = pakai bawaan)
var char_idx := 0     # indeks karakter aktif (urutan Game.chars())
var label_name := ""   # nama tampilan khusus (mis. bos di Latihan); kosong = nama karakter
var team_idx: Array = []   # anggota tim (indeks karakter); kosong = petarung tunggal
var team_hp := {}          # HP tersimpan tiap anggota tim (indeks -> HP)
var holding := false      # sedang menahan korban lewat jurus (selain ultimate)
var mount = null          # tunggangan terbang (node dengan `alt`, control() dan attack())
var pinned := false      # dicengkeram dalam keadaan terbaring (mis. tertusuk pedang)
var root_t := 0.0         # sisa waktu tidak bisa bergerak (terikat)
var launched := false     # sedang terlempar: masih bisa dipukul (juggle)
var pro := false          # aturan 1 vs 1: buffer tombol, sambung jurus, launcher, kombo udara
var buf := {}             # tombol yang baru ditekan -> sisa waktu berlaku (detik permainan)
var juggle := 0           # pukulan yang sudah masuk selama di udara (dibatasi supaya tidak tanpa akhir)
var landed := false       # serangan dasar yang sedang berjalan mengenai musuh
var flash_t := 0.0        # kilatan terang sesaat setelah kena pukul
const BUFFER_KEYS := ["attack", "skill1", "skill2", "skill3", "ult", "swap"]
const BUFFER_TIME := 0.22
const JUGGLE_MAX := 5
var pending_swap := false  # karakter aktif gugur, anggota tim berikutnya akan masuk
var swap_cd := 0.0
var ground_y := 600.0     # tinggi lantai lane saat ini (mode tower: bisa naik/turun)
var lane_min := 600.0     # batas lane atas (sama dengan lane_max = tidak ada gerak vertikal)
var lane_max := 600.0
const TOWER_GUARD_RANGE := 480.0   # AUTO: musuh sedekat ini dari tower dianggap ancaman
var forced_target = null            # AUTO: sasaran yang dipaksakan
var auto_recover := false  # AUTO: sedang mundur ke tower untuk memulihkan HP
var auto_attack := false  # mode AUTO (survival): semua aksi pemain diatur otomatis
var guard_tower = null    # penjaga: tower yang dijaga (tim pemain, dikendalikan CPU)
var guard_slot := 0
var objective = null      # target utama CPU (mis. tower); null = kejar petarung lawan
var grabber = null    # penyerang yang sedang mencengkeram petarung ini


## Pindah ke medan lain (hanya mengatur kelompok pencarian; pemindahan node dilakukan pemanggil).
func set_arena(a: int) -> void:
	if is_in_group("fighters_%d" % arena):
		remove_from_group("fighters_%d" % arena)
	arena = a
	add_to_group("fighters_%d" % arena)


func _ready() -> void:
	hp = max_hp
	energy = max_energy
	add_to_group("fighters")
	add_to_group("fighters_%d" % arena)
	if moveset == null:
		set_moveset(MovesetScript.new())
	_reset_intent()


## Putar animasi `name` apa adanya (pratinjau, mode latihan) selama `dur` detik.
func play_preview(name: String, dur: float) -> void:
	prev_anim = name
	prev_dur = maxf(dur, 0.2)
	prev_left = prev_dur
	velocity.x = 0.0


func is_dead() -> bool:
	return state == S.DEAD


func is_grabbed() -> bool:
	return state == S.GRABBED


func on_ground() -> bool:
	return position.y >= ground_y - 1.0


## Baca angka dari blok "stats" JSON karakter (dipakai oleh skrip jurus).
func stat(key: String, default = null):
	return stats.get(key, default)


func apply_stats(st: Dictionary) -> void:
	stats = st
	max_hp = float(st.get("hp", max_hp))
	hp = max_hp
	speed = float(st.get("speed", speed))
	atk_base = float(st.get("nattack_damage", -1.0))


func set_moveset(ms) -> void:
	moveset = ms
	ms.f = self
	ms.attached()


func set_skin(path: String) -> bool:
	var s = SkinScript.new()
	var ok: bool = s.setup(path)
	skin_msg = s.error
	if not ok:
		s.free()
		return false
	add_child(s)
	skin = s
	return true


## Naik tunggangan terbang. Turun lewat dismount() (waktunya habis, gugur, ganti karakter).
func mounted_on(m) -> void:
	dismount()
	mount = m
	add_child(m)


func dismount() -> void:
	if mount != null and is_instance_valid(mount):
		mount.queue_free()
	mount = null


## Pilih animasi skin sesuai state: [nama, waktu, durasi].
func _skin_anim() -> Array:
	if prev_left > 0.0:
		return [prev_anim, prev_dur - prev_left, prev_dur]
	if mount != null and (state == S.IDLE or state == S.WALK or state == S.HURT):
		return ["ride", anim_t, -1.0]
	match state:
		S.WALK:
			return ["walk", anim_t, -1.0]
		S.ATTACK:
			return ["attack%d" % (atk_idx + 1), state_t, _atk("atk_dur", ATK_DUR)]
		S.SKILL:
			return ["skill%d" % skill_kind, state_t, moveset.skill_duration(skill_kind)]
		S.HURT:
			return ["hurt", state_t, 0.3]
		S.ULT:
			return ["ultimate", state_t, moveset.ult_duration()]
		S.GRABBED:
			return ["down", 0.4, 1.0] if pinned else ["grabbed", state_t, -1.0]
		S.DOWN:
			return ["down", state_t, 1.0]
		S.DEAD:
			return ["dead", state_t, 0.6]
	if not on_ground():
		return ["jump", anim_t, -1.0]
	return ["idle", anim_t, -1.0]


func _reset_intent() -> void:
	intent = {"move": 0.0, "move_y": 0.0, "face": 0, "attack": false, "skill1": false, "skill2": false, "skill3": false, "ult": false, "swap": false}


func _set_state(s: int) -> void:
	if s != S.DOWN:
		launched = false
	state = s
	state_t = 0.0


## Tombol ditangkap tiap frame gambar, supaya tekanan saat hitstop / sedikit terlalu awal tidak hilang.
func _process(_delta: float) -> void:
	if not pro or not is_player or auto_attack:
		return
	for a in BUFFER_KEYS:
		if Input.is_action_just_pressed(a):
			buf[a] = BUFFER_TIME


func _physics_process(delta: float) -> void:
	anim_t += delta
	flash_t = maxf(0.0, flash_t - delta)
	for a in buf.keys():
		buf[a] -= delta
		if buf[a] <= 0.0:
			buf.erase(a)
	state_t += delta
	for i in skill_cds.size():
		skill_cds[i] = maxf(0.0, skill_cds[i] - delta)
	invuln = maxf(0.0, invuln - delta)
	swap_cd = maxf(0.0, swap_cd - delta)
	root_t = maxf(0.0, root_t - delta)
	combo_window = maxf(0.0, combo_window - delta)
	if combo_window <= 0.0 and state != S.ATTACK:
		combo = 0

	_reset_intent()
	if prev_left > 0.0:
		prev_left -= delta
		velocity.x = 0.0
	elif state != S.DEAD:
		if not no_regen:
			energy = minf(max_energy, energy + 8.0 * delta)
		if is_player:
			_gather_player_input()
		elif not is_dummy:
			_gather_ai(delta)
		elif hp < max_hp * 0.5 and hp > 0.0:
			hp = max_hp

	_update_state(delta)
	if pro:
		if state == S.DOWN and launched and on_ground() and velocity.y >= 0.0 and state_t > 0.15:
			launched = false   # sudah jatuh: tidak bisa dipukul di lantai
		if on_ground() and velocity.y >= 0.0 and state != S.DOWN:
			juggle = 0

	# Fisika sederhana
	if mount != null:
		velocity.y = 0.0
		position.y = ground_y - float(mount.alt)
	elif not on_ground() or velocity.y < 0.0:
		velocity.y += GRAVITY * delta
	position += velocity * delta
	if position.y >= ground_y:
		position.y = ground_y
		if velocity.y > 0.0:
			velocity.y = 0.0
	position.x = clampf(position.x, 40.0, 1240.0)
	if lane_max > lane_min:
		z_index = clampi(int((ground_y - 400.0) / 12.0), 1, 19)  # makin ke bawah makin depan
	if skin != null:
		var a := _skin_anim()
		skin.pose(a[0], a[1], a[2], facing, invuln > 0.0 and int(anim_t * 20.0) % 2 == 0)
		var tint := Color(0.65, 1.0, 0.65) if root_t > 0.0 else Color.WHITE  # terikat = kehijauan
		if flash_t > 0.0:
			tint = Color(2.6, 2.6, 2.6)
		skin.modulate = Color(tint.r, tint.g, tint.b, skin.modulate.a)
	_update_aura()
	_update_set_fx()
	queue_redraw()


# ---------------------------------------------------------------- input / AI

func _gather_player_input() -> void:
	if auto_attack:
		_gather_auto(get_physics_process_delta_time())
		return
	intent.move = Input.get_axis("left", "right")
	intent.move_y = Input.get_axis("up", "down")
	intent.attack = Input.is_action_just_pressed("attack")
	intent.skill1 = Input.is_action_just_pressed("skill1")
	intent.skill2 = Input.is_action_just_pressed("skill2")
	intent.skill3 = Input.is_action_just_pressed("skill3")
	intent.swap = Input.is_action_just_pressed("swap")
	intent.ult = Input.is_action_just_pressed("ult")
	if pro:
		for a in BUFFER_KEYS:
			intent[a] = buf.has(a)


## Otak mode AUTO pemain. Prioritas utama: MELINDUNGI TOWER.
## 1) HP rendah -> pulih di area tower, 2) musuh yang paling dekat ke tower dihadapi lebih dulu,
## 3) koin hanya diambil di sekitar tower saat aman, 4) selebihnya berjaga di sisi tower.
func _gather_auto(delta: float) -> void:
	forced_target = null
	var tw = null
	for t in ArenaUtil.towers(self):
		if not t.is_dead():
			tw = t
	var foes: Array = []
	for f in ArenaUtil.fighters(self):
		if f.team != team and not f.is_dead():
			foes.append(f)
	var frac := hp / maxf(max_hp, 1.0)
	auto_recover = false   # tower tidak lagi memulihkan pemain; HP dipulihkan lewat potion

	# tanpa tower (mis. mode lain): lawan musuh terdekat
	if tw == null:
		if not foes.is_empty():
			_gather_auto_fight(delta)
		return

	# musuh terdekat denganku dan musuh paling mengancam tower
	var near = null
	var near_d := 1.0e9
	var threat = null
	var threat_d := 1.0e9
	for e in foes:
		var dm: float = absf(e.position.x - position.x) + absf(e.ground_y - ground_y) * 1.5
		if dm < near_d:
			near_d = dm
			near = e
		var dt: float = absf(e.position.x - tw.position.x) + absf(e.ground_y - tw.ground_y) * 0.5
		if dt < threat_d:
			threat_d = dt
			threat = e

	# 1) HP rendah: mundur ke area pemulihan tower (tetap memukul yang menempel)
	if auto_recover:
		if not tw.in_heal_zone(self):
			_auto_goto(tw.heal_spot(position.x), 20.0)
			if near != null and near_d <= 100.0:
				intent.attack = true
		elif near != null and near_d < 240.0:
			forced_target = near
			_gather_auto_fight(delta)
		return

	# 2) musuh menempel padaku: hadapi dulu (tidak membiarkan dipukul dari belakang)
	if near != null and near_d <= 110.0:
		forced_target = near
		_gather_auto_fight(delta)
		return
	# 3) ada musuh di sekitar tower: hadapi yang paling dekat ke tower
	if threat != null and threat_d <= TOWER_GUARD_RANGE:
		forced_target = threat
		_gather_auto_fight(delta)
		return
	# 4) aman: ambil koin yang ada di sekitar tower
	var coin = null
	var cd := 1.0e9
	for c in ArenaUtil.coins(self):
		if absf(c.position.x - tw.position.x) > TOWER_GUARD_RANGE:
			continue
		var d2: float = absf(c.position.x - position.x) + absf(c.ground_y - ground_y)
		if d2 < cd:
			cd = d2
			coin = c
	if coin != null:
		_auto_goto(Vector2(coin.position.x, coin.ground_y), 14.0)
		return
	# 5) musuh masih jauh: berjaga di sisi tower tempat musuh datang (area pemulihan)
	var from_x: float = threat.position.x if threat != null else position.x
	var spot: Vector2 = tw.heal_spot(from_x)
	if absf(spot.x - position.x) > 30.0 or absf(spot.y - ground_y) > 14.0:
		_auto_goto(spot, 20.0)
	elif near != null and near_d < 240.0:
		forced_target = near
		_gather_auto_fight(delta)
	elif threat != null:
		intent.face = 1 if threat.position.x > position.x else -1


func _gather_auto_fight(delta: float) -> void:
	_gather_ai(delta)


## Jalan menuju titik p (x dan lane y), berhenti bila sudah dalam jarak `stop`.
func _auto_goto(p: Vector2, stop: float) -> void:
	var dx := p.x - position.x
	intent.move = 0.0 if absf(dx) < stop else (1.0 if dx > 0.0 else -1.0)
	var dy := p.y - ground_y
	intent.move_y = 0.0 if absf(dy) < 10.0 else (1.0 if dy > 0.0 else -1.0)
	if intent.move == 0.0 and absf(dx) >= 1.0:
		intent.face = 1 if dx > 0.0 else -1


func _in_range(d: float, r: Vector2) -> bool:
	return r.y > 0.0 and d >= r.x and d <= r.y


func _can_skill(kind: int) -> bool:
	return energy >= moveset.skill_cost(kind) and skill_cds[kind] <= 0.0


func _can_ult() -> bool:
	return mount == null and energy >= moveset.ult_cost() and on_ground()


func _gather_ai(delta: float) -> void:
	# Penjaga tower: hadapi musuh terdekat dari tower; bila aman, berdiri di posnya
	if guard_tower != null and is_instance_valid(guard_tower):
		var near_e = null
		var near_d := 520.0
		for e in ArenaUtil.fighters(self):
			if e.team != team and not e.is_dead():
				var de: float = absf(e.position.x - guard_tower.position.x)
				if de < near_d:
					near_d = de
					near_e = e
		if near_e == null:
			forced_target = null
			target = null
			var side: float = [-190.0, 190.0, -300.0][guard_slot]
			var post: Vector2 = Vector2(guard_tower.position.x + side, [640.0, 620.0, 665.0][guard_slot])
			_auto_goto(post, 25.0)
			return
		forced_target = near_e
	# Pilih sasaran: petarung lawan terdekat yang cukup dekat, kalau tidak ada dan ada objective -> objective
	if forced_target != null and is_instance_valid(forced_target) and not forced_target.is_dead():
		target = forced_target
	elif target == null or not is_instance_valid(target) or target.is_dead() or ((objective != null or is_player) and ai_retarget <= 0.0):
		target = null
		ai_retarget = 0.5
		var best := 1.0e9
		for f in ArenaUtil.fighters(self):
			if f.team != team and not f.is_dead():
				var d: float = absf(f.position.x - position.x) + absf(f.ground_y - ground_y)
				if objective == null and not is_player:
					target = f
					break
				if d < best and (objective == null or d < 320.0):
					best = d
					target = f
		if target == null and objective != null and is_instance_valid(objective) and not objective.is_dead():
			target = objective
		if target == null:
			return
	ai_retarget = maxf(0.0, ai_retarget - delta)

	var on_tower: bool = target.is_in_group("towers")
	var tx: float = target.edge_x(position.x) if on_tower else target.position.x
	var ty: float = target.ground_y
	ai_atk_cd = maxf(0.0, ai_atk_cd - delta)
	ai_t -= delta
	var dx: float = tx - position.x
	var dist := absf(dx)
	var dir := 1.0 if dx > 0.0 else -1.0

	if ai_t <= 0.0:
		ai_t = randf_range(0.08, 0.2) if is_player else randf_range(0.25, 0.6)
		if dist > 80.0:
			ai_dir = dir
		elif dist < 35.0 and not on_tower and not is_player:
			ai_dir = -dir if randf() < 0.5 else 0.0
		else:
			ai_dir = 0.0

	intent.move = ai_dir
	if lane_max > lane_min:
		var dy: float = ty - ground_y
		intent.move_y = 0.0 if absf(dy) < 18.0 else (1.0 if dy > 0.0 else -1.0)
	if ai_dir == 0.0:
		intent.face = int(dir)

	if on_tower:
		if dist <= 90.0 and ai_atk_cd <= 0.0 and absf(ty - ground_y) < 60.0 and randf() < 0.12 * ai_mult:
			intent.attack = true
			ai_atk_cd = randf_range(0.5, 1.0)
		return

	if is_player:
		# AUTO pemain: agresif. Skill dipakai begitu siap, selain itu memukul TERUS tanpa jeda
		# (tombol serang ditekan tiap frame, jadi kombo 3 pukulan nyambung).
		if _can_skill(1) and _in_range(dist, moveset.skill_ai_range(1)) and randf() < 0.06:
			intent.face = int(dir)
			intent.skill1 = true
		elif _can_skill(2) and _in_range(dist, moveset.skill_ai_range(2)) and randf() < 0.05:
			intent.face = int(dir)
			intent.skill2 = true
		elif _can_skill(3) and _in_range(dist, moveset.skill_ai_range(3)) and randf() < 0.05:
			intent.face = int(dir)
			intent.skill3 = true
		elif _can_ult() and _in_range(dist, moveset.ult_ai_range()) and randf() < 0.04:
			intent.face = int(dir)
			intent.ult = true
		elif dist <= 110.0 and absf(ty - ground_y) < 55.0:
			intent.attack = true
			intent.face = int(dir)
		return

	if dist <= 90.0 and ai_atk_cd <= 0.0 and randf() < 0.08 * ai_mult:
		intent.attack = true
		ai_atk_cd = randf_range(0.5, 1.2)
	elif _can_skill(1) and _in_range(dist, moveset.skill_ai_range(1)) and randf() < 0.012 * ai_mult:
		intent.face = int(dir)
		intent.skill1 = true
	elif _can_skill(2) and _in_range(dist, moveset.skill_ai_range(2)) and randf() < 0.006 * ai_mult:
		intent.face = int(dir)
		intent.skill2 = true
	elif _can_skill(3) and _in_range(dist, moveset.skill_ai_range(3)) and randf() < 0.005 * ai_mult:
		intent.face = int(dir)
		intent.skill3 = true
	elif _can_ult() and _in_range(dist, moveset.ult_ai_range()) and randf() < 0.004 * ai_mult:
		intent.face = int(dir)
		intent.ult = true
	if hp / max_hp < 0.35 and swap_cd <= 0.0 and _next_alive() >= 0 and randf() < 0.01:
		intent.swap = true  # CPU menukar karakter yang HP-nya hampir habis


# ---------------------------------------------------------------- state machine

func _update_state(delta: float) -> void:
	match state:
		S.IDLE, S.WALK:
			if mount != null:   # di atas tunggangan: terbang; skill 1-3, ATK milik tunggangan
				mount.control(delta)
				for k in [1, 2, 3]:
					if intent["skill%d" % k] and _can_skill(k):
						_start_skill(k)
						return
				if intent.attack:
					mount.attack()
				return
			var m: float = 0.0 if root_t > 0.0 else float(intent.move)
			velocity.x = m * speed
			if m != 0.0:
				facing = 1 if m > 0.0 else -1
			elif intent.face != 0:
				facing = intent.face
			var my: float = 0.0 if root_t > 0.0 else float(intent.move_y)
			if my != 0.0 and lane_max > lane_min:
				var was_ground := on_ground()
				ground_y = clampf(ground_y + my * speed * 0.6 * delta, lane_min, lane_max)
				if was_ground:
					position.y = ground_y
			var ns := S.WALK if ((m != 0.0 or (my != 0.0 and lane_max > lane_min)) and on_ground()) else S.IDLE
			if ns != state:
				state = ns
			if intent.swap and swap_cd <= 0.0 and _next_alive() >= 0:
				switch_character(_next_alive())
			elif intent.attack:
				_start_attack()
			elif intent.skill1 and _can_skill(1):
				_start_skill(1)
			elif intent.skill2 and _can_skill(2):
				_start_skill(2)
			elif intent.skill3 and _can_skill(3):
				_start_skill(3)
			elif intent.ult and _can_ult():
				_start_ult()

		S.ATTACK:
			if on_ground():
				velocity.x = facing * float(stats.get("attack_step", 70.0))
				if pro and not hit_done:
					_lunge()
			if intent.attack:
				queued = true
				buf.erase("attack")
			if not hit_done and state_t >= _atk("atk_hit", ATK_HIT):
				hit_done = true
				var last := atk_idx == _combo_len() - 1
				var victims := do_hit(_atk_damage(), _atk("atk_reach", ATK_REACH), last,
						float(stats.get("atk_back", 15.0)))
				landed = not victims.is_empty()
				moveset.on_attack_hit(atk_idx)
				if pro and landed:
					if not is_player:   # CPU ikut menyambung kombo, makin sering di tingkat sulit
						queued = randf() < minf(0.85, 0.4 * ai_mult)
					if not on_ground():
						velocity.y = -230.0   # ikut melayang selama kombo udara
					for v in victims:
						if last and on_ground() and v.state == S.DOWN and not v.is_dead() and v.juggle <= 1:
							v.launch(Vector2(facing * 130.0, -560.0))   # pukulan penutup melempar ke atas
			if pro and hit_done and landed and not holding and state_t >= _atk("atk_hit", ATK_HIT) + 0.07:
				if _cancel_into_move():
					return
				if atk_idx == _combo_len() - 1 and queued and on_ground():
					_chase()
					return
				if queued and atk_idx != _combo_len() - 1:
					_start_attack()
					return
			if state_t >= _atk("atk_dur", ATK_DUR):
				combo_window = 0.45
				if queued:
					_start_attack()
				else:
					_set_state(S.IDLE)

		S.SKILL:
			if moveset.skill_update(skill_kind, state_t, delta):
				velocity.x = 0.0
				_set_state(S.IDLE)

		S.ULT:
			velocity.x = 0.0
			if moveset.ult_update(state_t, delta):
				_end_ult()

		S.GRABBED:
			velocity = Vector2.ZERO
			if grabber == null or not is_instance_valid(grabber) or not grabber.grab_active():
				release_grab()
			else:
				position = position.move_toward(grabber.grab_hold_position(), 1400.0 * delta)
				facing = -grabber.grab_facing()
				_drain(grabber.grab_drain_rate() * delta)

		S.HURT:
			velocity.x = move_toward(velocity.x, 0.0, (900.0 if pro else 600.0) * delta)
			if state_t >= (0.42 if pro else 0.3):
				_set_state(S.IDLE)

		S.DOWN:
			if on_ground():
				velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if state_t >= 1.0 and on_ground():
				launched = false
				juggle = 0
				invuln = 0.8
				_set_state(S.IDLE)

		S.DEAD:
			if on_ground():
				velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if pending_swap:
				if state_t >= 1.1:
					_revive_next()
			elif not is_player and guard_tower == null:   # penjaga tetap terlihat tergeletak sampai bangkit lagi
				modulate.a = clampf(1.0 - (state_t - 1.0) / 0.5, 0.0, 1.0)
				if state_t >= 1.5:
					queue_free()


## Jurus boleh memotong serangan dasar yang mengenai musuh.
func _cancel_into_move() -> bool:
	for k in [1, 2, 3]:
		if intent["skill%d" % k] and _can_skill(k):
			buf.erase("skill%d" % k)
			_start_skill(k)
			return true
	if intent.ult and _can_ult():
		buf.erase("ult")
		_start_ult()
		return true
	return false


func _nearest_front(maxd: float):
	var best = null
	for f in ArenaUtil.fighters(self):
		if f.team == team or f.is_dead():
			continue
		var dx: float = (f.position.x - position.x) * facing
		if dx > 0.0 and dx < maxd:
			maxd = dx
			best = f
	return best


## Maju cepat ke musuh yang sedikit di luar jangkauan.
func _lunge() -> void:
	var f = _nearest_front(210.0)
	if f != null and absf(f.position.x - position.x) > 70.0:
		velocity.x = facing * 460.0


## Setelah launcher: tombol serang ditekan lagi = melompat mengejar untuk kombo udara.
func _chase() -> void:
	combo = 0
	var f = _nearest_front(340.0)
	_start_attack()
	velocity.y = -560.0
	if f != null:
		velocity.x = facing * clampf((absf(f.position.x - position.x) - 55.0) * 4.0, 0.0, 520.0)


func _start_attack() -> void:
	buf.erase("attack")
	landed = false
	var hits := _combo_len()
	atk_idx = combo % hits
	combo = (atk_idx + 1) % hits
	queued = false
	hit_done = false
	_set_state(S.ATTACK)


## Jumlah pukulan kombo dasar (stats.combo_hits, bawaan 3).
func _combo_len() -> int:
	return maxi(1, int(stats.get("combo_hits", 3)))


## Data pukulan ke-atk_idx: stats.atk_dur / atk_hit / atk_mult / atk_reach bila ada, kalau tidak bawaan.
func _atk(key: String, base: Array) -> float:
	var list: Array = stats.get(key, base)
	return float(list[mini(atk_idx, list.size() - 1)])


## Kerusakan langsung pada korban yang sedang dicengkeram (take_hit mengabaikan korban cengkeraman).
func grab_damage(dmg: float) -> void:
	if state != S.GRABBED:
		return
	FxScript.play(get_parent(), position + Vector2(0.0, -40.0), "red_damge_", {"fps": 24.0, "scale": 2.4})
	_drain(dmg)


func _start_skill(kind: int) -> void:
	buf.erase("skill%d" % kind)
	energy -= moveset.skill_cost(kind)
	skill_cds[kind] = moveset.skill_cooldown(kind)
	skill_kind = kind
	moveset.skill_start(kind)
	_set_state(S.SKILL)


func _start_ult() -> void:
	buf.erase("ult")
	energy -= moveset.ult_cost()
	moveset.ult_start()
	_set_state(S.ULT)


func _end_ult() -> void:
	moveset.ult_end()
	if state == S.ULT:
		_set_state(S.IDLE)


func _atk_damage() -> float:
	if atk_base < 0.0:
		return ATK_DMG[mini(atk_idx, ATK_DMG.size() - 1)]
	return atk_base * _atk("atk_mult", ATK_MULT)


## Serang semua musuh di depan dalam jarak `reach`. Dipakai kombo dasar dan skrip jurus.
## Mengembalikan daftar musuh yang terkena.
func do_hit(dmg: float, reach: float, knockdown: bool, back: float = 15.0) -> Array:
	var victims: Array = []
	for f in ArenaUtil.fighters(self):
		if f.team == team or f.is_dead():
			continue
		var dx: float = (f.position.x - position.x) * facing
		if dx > -back and dx < reach and absf(f.position.y - position.y) < (115.0 if pro else 60.0):
			f.take_hit(dmg * dmg_mult, facing, knockdown, self)
			energy = minf(max_energy, energy + 4.0)
			victims.append(f)
	if team != 0:
		for t in ArenaUtil.towers(self):
			if t.is_dead():
				continue
			var tdx: float = (t.edge_x(position.x) - position.x) * facing
			if tdx > -15.0 and tdx < reach and absf(t.ground_y - ground_y) < 90.0:
				t.take_damage(dmg * dmg_mult)
				energy = minf(max_energy, energy + 2.0)
	return victims


## Semua musuh hidup dalam radius horizontal `radius` dari x `cx` pada lane yang sama (+-140).
func enemies_around(cx: float, lane_y: float, radius: float) -> Array:
	var out: Array = []
	for e in ArenaUtil.fighters(self):
		if e.team == team or e.is_dead():
			continue
		if absf(e.position.x - cx) <= radius and absf(e.ground_y - lane_y) <= 140.0:
			out.append(e)
	return out


## Serangan AOE: kena SEMUA musuh dalam `radius` dari titik tengah (bukan hanya di depan).
## vx/vy bukan nol = korban yang selamat terlempar menjauhi titik tengah.
func do_hit_radius(dmg: float, radius: float, knockdown: bool, vx: float = 0.0, vy: float = 0.0, cx: float = 1.0e9) -> Array:
	var center: float = position.x if cx > 1.0e8 else cx
	var victims := enemies_around(center, ground_y, radius)
	for v in victims:
		var d: int = 1 if v.position.x >= center else -1
		v.take_hit(dmg * dmg_mult, d, knockdown, self)
		energy = minf(max_energy, energy + 4.0)
		if (vx != 0.0 or vy != 0.0) and not v.is_dead() and v.state == S.DOWN:
			v.launch(Vector2(d * vx, vy))
	return victims


## Seperti do_hit, tetapi korban yang selamat terlempar ke depan dan masih bisa dipukul lagi.
func do_hit_launch(dmg: float, reach: float, vx: float, vy: float) -> Array:
	var victims := do_hit(dmg, reach, true)
	for v in victims:
		if not v.is_dead() and v.state == S.DOWN:
			v.launch(Vector2(facing * vx, vy))
	return victims


## Ikat petarung ini: tidak bisa berjalan selama `sec` detik (masih bisa menyerang dan dipukul).
func root(sec: float) -> void:
	root_t = maxf(root_t, sec)


func launch(vel: Vector2) -> void:
	velocity = vel
	_set_state(S.DOWN)
	launched = true


## Pindah seketika ke `pos` (teleportasi). face_dir 1/-1 mengubah arah hadap, 0 = tetap.
func teleport_to(pos: Vector2, face_dir: int = 0) -> void:
	position = Vector2(clampf(pos.x, 40.0, 1240.0), minf(pos.y, ground_y))
	velocity = Vector2.ZERO
	if face_dir != 0:
		facing = face_dir


## Dipanggil penyerang: petarung ini terkunci (stun) dan ditahan.
## Boleh dicengkeram? Tidak bila sedang memakai jurus/ultimate (kebal), mati, atau sudah dicengkeram.
func can_be_grabbed() -> bool:
	return mount == null and state != S.DEAD and state != S.GRABBED and state != S.SKILL and state != S.ULT


# Antarmuka penahan: petarung yang sedang ULT bertindak sebagai penahan korbannya.
func grab_active() -> bool:
	return state == S.ULT or holding


func grab_hold_position() -> Vector2:
	return moveset.grab_hold_position()


func grab_drain_rate() -> float:
	return moveset.grab_drain()


func grab_facing() -> int:
	return facing


## `by` = penahan (petarung atau node lain) yang punya grab_active(), grab_hold_position(),
## grab_drain_rate(), grab_facing().
func grab(by) -> void:
	grabber = by
	pinned = false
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
		_die(Vector2(0.0, -150.0), grabber)


## Pasang tim (daftar indeks karakter). Anggota pertama langsung dimainkan.
func set_team(members: Array) -> void:
	team_idx = members.duplicate()
	team_hp = {}
	if team_idx.is_empty():
		return
	Game.apply(self, team_idx[0])
	for i in team_idx:
		if i != team_idx[0]:
			team_hp[i] = float(Game.chars()[i].stats.get("hp", 100.0))


## Anggota tim berikutnya yang masih hidup (urut melingkar setelah karakter aktif); -1 bila tidak ada.
func _next_alive() -> int:
	var n := team_idx.size()
	if n < 2:
		return -1
	var start := team_idx.find(char_idx)
	for k in range(1, n):
		var cand: int = team_idx[(start + k) % n]
		if float(team_hp.get(cand, 0.0)) > 0.0:
			return cand
	return -1


## Sisa kesehatan seluruh tim 0..1 (dipakai penentu pemenang saat waktu habis).
func team_frac() -> float:
	if team_idx.is_empty():
		return hp / max_hp
	var total := 0.0
	for i in team_idx:
		var cur: float = hp if i == char_idx else float(team_hp.get(i, 0.0))
		var mx: float = max_hp if i == char_idx else float(Game.chars()[i].stats.get("hp", 100.0))
		total += clampf(cur / maxf(mx, 1.0), 0.0, 1.0)
	return total / float(team_idx.size())


## Ganti karakter aktif ke anggota tim `idx` (HP masing-masing tersimpan, energi dipakai bersama).
func switch_character(idx: int) -> void:
	if idx == char_idx or not team_idx.has(idx):
		return
	dismount()
	team_hp[char_idx] = hp
	var restore := float(team_hp.get(idx, 0.0))
	if skin != null:
		skin.queue_free()
		skin = null
	var keep_energy := energy
	Game.apply(self, idx)  # memasang stats, jurus, dan skin karakter baru
	hp = minf(restore, max_hp)
	energy = keep_energy
	skill_cds = [0.0, 0.0, 0.0, 0.0]
	combo = 0
	queued = false
	grabber = null
	holding = false
	root_t = 0.0
	pending_swap = false
	modulate.a = 1.0
	swap_cd = 1.5
	invuln = 0.8
	_set_state(S.IDLE)


## HP karakter aktif habis: anggota tim berikutnya masuk, atau gugur bila tim habis.
func _die(vel: Vector2, by) -> void:
	dismount()
	velocity = vel
	_set_state(S.DEAD)
	_credit_kill(by)
	team_hp[char_idx] = 0.0
	if _next_alive() >= 0:
		pending_swap = true
	else:
		died.emit(self)


## Bangkit kembali dengan HP dan chakra penuh (dipakai mode survival setelah pahlawan gugur).
func revive() -> void:
	dismount()
	hp = max_hp
	energy = max_energy
	velocity = Vector2.ZERO
	skill_cds = [0.0, 0.0, 0.0, 0.0]
	combo = 0
	queued = false
	grabber = null
	holding = false
	root_t = 0.0
	pending_swap = false
	modulate.a = 1.0
	invuln = 2.0
	_set_state(S.IDLE)


func _revive_next() -> void:
	var nxt := _next_alive()
	if nxt < 0:
		pending_swap = false
		died.emit(self)
		return
	velocity = Vector2.ZERO
	switch_character(nxt)


## Beri tahu penyerang (bila petarung) bahwa ia berhasil membunuh petarung ini.
func _credit_kill(by) -> void:
	if by != null and is_instance_valid(by) and "moveset" in by and by.moveset != null:
		by.moveset.on_kill(self)


## Tampilkan cut-in (urutan gambar hasil konversi GIF) sesuai blok "cutins" di stats.
func play_cutin(cutin_name: String) -> void:
	if not Game.cutins_enabled:
		return
	var cfg = stats.get("cutins", {})
	if typeof(cfg) == TYPE_DICTIONARY and cfg.has(cutin_name):
		CutinScript.play(get_parent(), cfg[cutin_name])


func take_hit(dmg: float, dir: int, knockdown: bool, by = null) -> void:
	if state == S.DEAD or (state == S.DOWN and not launched) or state == S.GRABBED or invuln > 0.0:
		return
	if state == S.SKILL or state == S.ULT:
		return  # kebal selama memakai jurus atau ultimate (tidak bisa dibatalkan)
	var crit := false
	if by != null and dmg > 0.0 and "crit_chance" in by and float(by.crit_chance) > 0.0 and randf() < float(by.crit_chance):
		crit = true
		dmg *= float(by.crit_mult)
	hp -= dmg
	if crit:
		_crit_label()
	if by != null and dmg > 0.0 and "chain_on" in by and by.chain_on and randf() < Game.SET_CHAIN_CHANCE:
		_chain_lightning(dmg * Game.SET_CHAIN_DMG)
	queued = false
	if mount != null:   # di atas tunggangan: HP berkurang tetapi tidak terjatuh
		if hp <= 0.0:
			hp = 0.0
			_die(Vector2(dir * 300.0, -350.0), by)
		else:
			flash_t = 0.07
		return
	if dmg > 0.0:
		var airborne := not on_ground()
		if airborne:
			juggle += 1
		if pro:
			flash_t = 0.07
			if skin != null:
				skin.modulate = Color(2.6, 2.6, 2.6, skin.modulate.a)
		impact.emit(self, by, dmg, knockdown or dmg >= max_hp * 0.12 or hp <= 0.0, crit)
		if by == null or not ("stats" in by) or bool(by.stats.get("hit_spark", true)):   # stats.hit_spark false = tanpa ledakan pukulan
			FxScript.play(get_parent(), position + Vector2(dir * -10.0, -70.0), "red_damge_", {"fps": 24.0, "scale": 2.0 if not knockdown else 2.8})
	if hp <= 0.0:
		hp = 0.0
		_die(Vector2(dir * 300.0, -350.0), by)
	elif knockdown or not on_ground():
		var air := pro and not on_ground()
		velocity = Vector2(dir * 80.0, -300.0) if air else Vector2(dir * 280.0, -320.0)
		_set_state(S.DOWN)
		if pro:
			launched = air and juggle < JUGGLE_MAX
	else:
		velocity.x = dir * 160.0
		_set_state(S.HURT)


## Petir susulan (efek set kartu): menyambar sampai 2 petarung sekutu korban di sekitar.
func _chain_lightning(d: float) -> void:
	var p := get_parent()
	if p == null:
		return
	var hit := 0
	for e in ArenaUtil.fighters(self):
		if hit >= 2:
			break
		if e == self or e.team != team or e.is_dead() or absf(e.position.x - position.x) > 260.0:
			continue
		hit += 1
		e.take_hit(d, 1 if e.position.x >= position.x else -1, false, null)
		var ln := Line2D.new()
		ln.width = 4.0
		ln.default_color = Color(0.8, 0.7, 1.0)
		var a: Vector2 = position + Vector2(0, -70)
		var b: Vector2 = e.position + Vector2(0, -70)
		ln.add_point(a)
		for k in range(1, 4):
			ln.add_point(a.lerp(b, float(k) / 4.0) + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)))
		ln.add_point(b)
		ln.z_index = 40
		p.add_child(ln)
		var tw := ln.create_tween()
		tw.tween_property(ln, "modulate:a", 0.0, 0.3)
		tw.tween_callback(ln.queue_free)


func _crit_label() -> void:
	var p := get_parent()
	if p == null:
		return
	var l := Label.new()
	l.text = "CRIT!"
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.1))
	l.add_theme_color_override("font_outline_color", Color(0.4, 0.1, 0.0))
	l.add_theme_constant_override("outline_size", 6)
	l.position = position + Vector2(-36, -150)
	l.z_index = 50
	p.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 40.0, 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(l.queue_free)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if skin != null:
		_draw_overlay()
		return
	var col := body_color
	if invuln > 0.0 and int(anim_t * 20.0) % 2 == 0:
		col.a = 0.5
	var dark := col.darkened(0.35)
	var skin_col := Color("f1c27d")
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
	draw_circle(Vector2(0, -90 + bob), 13.0, skin_col)
	draw_rect(Rect2(-13, -97 + bob, 26, 6), accent)
	draw_circle(Vector2(6, -90 + bob), 2.0, Color.BLACK)

	# lengan
	var shoulder := Vector2(0, -68 + bob)
	var back_hand := Vector2(-10, -48 + bob)
	var front_hand := Vector2(14, -48 + bob)
	match state:
		S.ATTACK:
			var p := clampf(state_t / _atk("atk_dur", ATK_DUR), 0.0, 1.0)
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
	draw_circle(front_hand, 5.0, skin_col)

	# efek tebasan
	if state == S.ATTACK and state_t > _atk("atk_hit", ATK_HIT) - 0.05 and state_t < _atk("atk_hit", ATK_HIT) + 0.12:
		var r := 46.0 if atk_idx < 2 else 62.0
		draw_arc(Vector2(10, -58), r, -1.0, 1.0, 14, Color(1, 1, 1, 0.85), 5.0)

	# ultimate: lengan memanjang (tampilan bawaan tanpa skin)
	if state == S.ULT:
		var reach: float = clampf(state_t / moveset.ult_duration(), 0.0, 1.0) * moveset.ult_ai_range().y
		draw_line(Vector2(10, -58), Vector2(reach, -58), Color("b39ddb"), 12.0)
		draw_circle(Vector2(reach, -58), 14.0, Color("b39ddb"))

	# bar HP musuh
	if not is_player:
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_rect(Rect2(-25, -120, 50, 6), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-25, -120, 50.0 * hp / max_hp, 6), Color("e63946") if team == 1 else Color("4cc9f0"))
		if level_tag > 0:
			draw_string(ThemeDB.fallback_font, Vector2(-25, -126), "Lv %d" % level_tag, HORIZONTAL_ALIGNMENT_CENTER, 50.0, 14, Color("ffe27a"))


# ---------------------------------------------------------------- overlay (mode skin)

const AuraFx = preload("res://scripts/aura_fx.gd")
var aura_node = null
const SetOrbs = preload("res://scripts/set_orbs.gd")
const SetSeal = preload("res://scripts/set_seal.gd")
var set_node = null
var set_node_kind := ""


## Efek tampilan set kartu: bola mengorbit (Naruto & Sasuke) atau lingkaran segel (Hashirama & Madara).
func _update_set_fx() -> void:
	if set_node != null and set_node_kind != set_kind:
		set_node.queue_free()
		set_node = null
	var want: bool = set_kind != "" and skin != null and state != S.DEAD
	if want and set_node == null:
		set_node = SetSeal.new() if set_kind == "hashirama_madara" else SetOrbs.new()
		set_node.f = self
		set_node_kind = set_kind
		add_child(set_node)
	if set_node != null:
		set_node.visible = want


## Aura bintang maksimal: node anak di belakang sprite (aura_fx.gd), tampil selama aura_on dan karakter hidup.
func _update_aura() -> void:
	var want: bool = aura_on and skin != null and state != S.DEAD
	if want and aura_node == null:
		aura_node = AuraFx.new()
		aura_node.skin = skin
		add_child(aura_node)
	if aura_node != null:
		if aura_node.skin != skin:
			aura_node.skin = skin
		aura_node.visible = want


func _draw_overlay() -> void:
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(0, 0.25), Vector2.ZERO))
	draw_circle(Vector2.ZERO, 32.0, Color(0, 0, 0, 0.3))
	if not is_player and not hide_bar:
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var top: float = -skin.display_height - 14.0
		draw_rect(Rect2(-25, top, 50, 6), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-25, top, 50.0 * hp / max_hp, 6), Color("e63946") if team == 1 else Color("4cc9f0"))
		if level_tag > 0:
			draw_string(ThemeDB.fallback_font, Vector2(-25, top - 6.0), "Lv %d" % level_tag, HORIZONTAL_ALIGNMENT_CENTER, 50.0, 14, Color("ffe27a"))
