extends Node
## Penghubung ke server akun (Cloudflare Worker, lihat server/README.md). Hanya dipakai bila Game.SERVER_URL tidak kosong.
## Server memegang data resmi: masuk dengan password, sinkron tiap 20 detik (server menolak lonjakan tidak wajar),
## gacha diundi di server. Game wajib online: bila koneksi putus, game ditahan sampai tersambung lagi.

const Game = preload("res://scripts/game.gd")

const SYNC_EVERY := 20.0
const RETRY_EVERY := 3.0

var token := ""
var nick := ""
var timer := 0.0
var busy := false
var fails := 0
var blocked := false
var layer: CanvasLayer = null
var msg: Label = null


func _process(delta: float) -> void:
	if token == "" or busy:
		return
	timer += delta
	if timer >= (RETRY_EVERY if blocked else SYNC_EVERY):
		timer = 0.0
		sync_now()


## Kirim satu permintaan JSON ke server. Hasil selalu Dictionary; "net": true bila gagal tersambung.
func post(path: String, body: Dictionary) -> Dictionary:
	while not is_inside_tree():
		await Engine.get_main_loop().process_frame
	var h := HTTPRequest.new()
	h.timeout = 15.0
	add_child(h)
	var err: int = h.request(Game.SERVER_URL.rstrip("/") + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		h.queue_free()
		return {"ok": false, "reason": "tidak bisa terhubung ke server", "net": true}
	var r: Array = await h.request_completed
	h.queue_free()
	if int(r[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "reason": "tidak bisa terhubung ke server", "net": true}
	var d = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "balasan server tidak terbaca", "net": true}
	if d.has("now"):   # jam server dipakai untuk jadwal banner limited
		Game.time_offset = int(d["now"]) - int(Time.get_unix_time_from_system())
	# hasil jual kartu di pasar (KageCoin) yang baru dimasukkan server ke akun kita
	var cr = d.get("credit", null)
	if typeof(cr) == TYPE_DICTIONARY and int(cr.get("kage", 0)) > 0:
		Game.coins["kage"] = int(Game.coins["kage"]) + int(cr["kage"])
		Game.save_profile()
	return d


func register(n: String, pass_text: String, migrate_key: String = "") -> Dictionary:
	var body := {"nick": n, "pass": pass_text}
	if migrate_key != "":
		body["migrate"] = migrate_key
		body["profile"] = Game.peek_profile(n)
	var d: Dictionary = await post("/register", body)
	if bool(d.get("ok", false)):
		_begin(n, str(d["token"]))
	return d


func login(n: String, pass_text: String) -> Dictionary:
	var d: Dictionary = await post("/login", {"nick": n, "pass": pass_text})
	if bool(d.get("ok", false)):
		_begin(n, str(d["token"]))
	return d


func _begin(n: String, t: String) -> void:
	nick = n
	token = t
	timer = 0.0
	fails = 0
	blocked = false


## Sinkron data ke server. Bila ditolak (tidak wajar), data lokal dikembalikan ke data server dan adegan dimuat ulang.
func sync_now() -> void:
	if token == "" or busy:
		return
	busy = true
	var d: Dictionary = await post("/sync", {"token": token, "profile": Game._profile_dict()})
	busy = false
	if bool(d.get("net", false)):
		fails += 1
		if fails >= 3:
			_block("KONEKSI TERPUTUS\nMenyambung ulang ke server...")
		return
	fails = 0
	_unblock()
	if bool(d.get("relogin", false)):
		_block("SESI BERAKHIR\nKembali ke menu dan masuk lagi.")
		token = ""
		return
	if bool(d.get("ok", false)):
		Game.owned = Array(d.get("owned", Game.owned))
		Game.pity = Game._int_map(d.get("pity", {}), 100000)
	elif d.has("profile"):
		_rollback(d)


func _rollback(d: Dictionary) -> void:
	token_hold(true)
	_block("DATA TIDAK WAJAR DIKEMBALIKAN\n(%s)" % str(d.get("reason", "")))
	Game.import_profile(d["profile"])
	Game.login(str(d["profile"].get("nickname", nick)))
	Game.char_id = str(Game.guards[0])
	await get_tree().create_timer(3.0, true, false, true).timeout
	_unblock()
	token_hold(false)
	get_tree().reload_current_scene()


var _hold := false


func token_hold(on: bool) -> void:
	_hold = on
	busy = on


## Tarik gacha di server. Mengembalikan {"ok", "results", "reason"}; saldo, fragmen, karakter, dan jaminan diperbarui dari server.
func gacha(banner: String, count: int) -> Dictionary:
	if token == "" or busy:
		return {"ok": false, "reason": "server sibuk, coba lagi"}
	busy = true
	var d: Dictionary = await post("/gacha", {"token": token, "profile": Game._profile_dict(), "banner": banner, "count": count})
	busy = _hold
	if bool(d.get("ok", false)):
		var p: Dictionary = d["profile"]
		Game.coins["shadow"] = int(p.get("shadow", 0))
		Game.coins["jounin"] = int(p.get("jounin", 0))
		Game.coins["kage"] = int(p.get("kage", 0))
		Game.owned = Array(p.get("owned", []))
		Game.pity = Game._int_map(p.get("pity", {}), 100000)
		Game.fragments = Game._int_map(p.get("frags", {}), 1000000)
		Game.save_profile()
		return {"ok": true, "results": d["results"]}
	if bool(d.get("relogin", false)):
		return {"ok": false, "reason": "sesi berakhir, masuk lagi"}
	if d.has("profile") and not bool(d.get("net", false)) and str(d.get("reason", "")) != "koin tidak cukup":
		_rollback(d)
	return {"ok": false, "reason": str(d.get("reason", "gagal"))}


## Harga koin, grafik 24 jam, dan riwayat trade semua pemain (tab TRADE). `hint` = harga dari internet klien, hanya cadangan.
func market(coin: String, hint: float = 0.0) -> Dictionary:
	if token == "":
		return {"ok": false, "reason": "belum masuk"}
	return await post("/market", {"token": token, "coin": coin, "hint": hint})


## Beli/jual 1 koin di server (coin: "kage"/"jounin", side: "buy"/"sell"); harga ditentukan server. Saldo diperbarui dari server.
func trade(coin: String, side: String, hint: float = 0.0) -> Dictionary:
	if token == "" or busy:
		return {"ok": false, "reason": "server sibuk, coba lagi"}
	busy = true
	var d: Dictionary = await post("/trade", {"token": token, "profile": Game._profile_dict(), "coin": coin, "side": side, "hint": hint})
	busy = _hold
	if bool(d.get("ok", false)):
		var p: Dictionary = d["profile"]
		Game.coins["shadow"] = int(p.get("shadow", 0))
		Game.coins["jounin"] = int(p.get("jounin", 0))
		Game.coins["kage"] = int(p.get("kage", 0))
		Game.save_profile()
		return {"ok": true, "price": int(d.get("price", 0))}
	if bool(d.get("relogin", false)):
		return {"ok": false, "reason": "sesi berakhir, masuk lagi"}
	if d.has("profile") and not bool(d.get("net", false)):
		_rollback(d)
	return {"ok": false, "reason": str(d.get("reason", "gagal"))}


## Peringkat KageCoin (hanya pemain yang punya KageCoin) dan posisi sendiri.
func rank() -> Dictionary:
	if token == "":
		return {"ok": false, "reason": "belum masuk"}
	return await post("/rank", {"token": token})


## Detail satu pemain di rank: nama, ninja penjaga 1, KageCoin, total dalam ShadowCoin, riwayat transaksi, kartu.
func rank_player(id: String) -> Dictionary:
	if token == "":
		return {"ok": false, "reason": "belum masuk"}
	return await post("/rank_player", {"token": token, "id": id})


## Daftar kartu Legenda yang dijual di pasar (semua pemain).
func market_list() -> Dictionary:
	if token == "":
		return {"ok": false, "reason": "belum masuk"}
	return await post("/market_list", {"token": token})


## Pasar kartu: path "/market_sell" (extra: card, price), "/market_buy" atau "/market_cancel" (extra: id).
## Berhasil: kartu dan saldo diperbarui dari server.
func market_action(path: String, extra: Dictionary) -> Dictionary:
	if token == "" or busy:
		return {"ok": false, "reason": "server sibuk, coba lagi"}
	busy = true
	var body := {"token": token, "profile": Game._profile_dict()}
	body.merge(extra)
	var d: Dictionary = await post(path, body)
	busy = _hold
	if bool(d.get("ok", false)):
		var p: Dictionary = d["profile"]
		Game.coins["shadow"] = int(p.get("shadow", 0))
		Game.coins["jounin"] = int(p.get("jounin", 0))
		Game.coins["kage"] = int(p.get("kage", 0))
		Game._load_cards(p)
		Game.save_profile()
		return {"ok": true}
	if bool(d.get("relogin", false)):
		return {"ok": false, "reason": "sesi berakhir, masuk lagi"}
	if d.has("profile") and not bool(d.get("net", false)):
		_rollback(d)
	return {"ok": false, "reason": str(d.get("reason", "gagal"))}


# ---------------------------------------------------------------- layar penahan saat offline

func _block(text: String) -> void:
	blocked = true
	if layer == null:
		layer = CanvasLayer.new()
		layer.layer = 100
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer)
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.88)
		dim.size = Vector2(1280, 720)
		layer.add_child(dim)
		msg = Label.new()
		msg.position = Vector2(0, 280)
		msg.size = Vector2(1280, 160)
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		msg.add_theme_font_size_override("font_size", 34)
		msg.add_theme_color_override("font_color", Color("ffd166"))
		layer.add_child(msg)
	msg.text = text
	get_tree().paused = true


func _unblock() -> void:
	blocked = false
	if layer != null:
		layer.queue_free()
		layer = null
		msg = null
		get_tree().paused = false
