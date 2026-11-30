extends Node
## JÁTÉKIDŐ a böngészős és a telefonos változatban (a fiók játékideje, az admin felület mutatja).
## Az asztali változatot a ParthLauncher rejtett figyelője méri: ott ez a csomópont nem küld semmit (nem számolunk kétszer).
## Csak belépett fióknál: a szerver (`jelenlet` függvény) a fiók tokenjével nyit munkamenetet, és ad hozzá egy véletlen
## kulcsot; utána kb. percenként „beat”, háttérbe tételkor / kilépéskor „stop”. A háttérbe tett lap vagy app nem jelez:
## ha SZUNET_MP-nél tovább csend volt, a szerver a munkamenetet a legutolsó jelzésnél lezárja, és újat nyit.
## Ugyanez a fájl van az Állati Balhé, az Ébenkarika, a Rumos Kocka és a Heptarchia tárolójában – csak a JATEK,
## a _token() és az _anon() más.

const JATEK: = "heptarchia"
const CIM: = "https://gxvepswtairfqvosdcpb.supabase.co/functions/v1/jelenlet"
const JELZES_MP: = 65.0     # a szerver 60 mp-en belüli ismétlést nem ír
const SZUNET_MP: = 180      # ennél hosszabb csend = a játék nem futott (háttérben volt)

var _sid: = 0
var _kulcs: = ""
var _t: = JELZES_MP - 5.0   # az első jelzés pár másodperccel indulás után
var _fut: = false


func _token() -> String:
	return str(Net.fiok.token) if Net.fiok != null and Net.fiok.belepve() else ""


func _anon() -> String:
	return preload("res://scripts/net_szoba.gd").ANON_KULCS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not (OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios")):
		set_process(false)


func _process(delta: float) -> void:
	_t += delta
	if _t < JELZES_MP or _fut:
		return
	_t = 0.0
	if _sid > 0:
		_kuld({ "action": "beat", "sid": _sid, "key": _kulcs, "max_gap": SZUNET_MP }, "")
	else:
		var tok: = _token()
		if tok != "":
			_kuld({ "action": "start", "game": JATEK, "machine": OS.get_name() }, tok)


func _notification(what: int) -> void:
	if not is_processing():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _sid > 0:
			_kuld({ "action": "stop", "sid": _sid, "key": _kulcs, "max_gap": SZUNET_MP }, "")
		_sid = 0
		_kulcs = ""
		_t = JELZES_MP - 5.0    # visszatéréskor hamar új munkamenet


func _kuld(test: Dictionary, tok: String) -> void:
	var akcio: = str(test["action"])
	var r: = HTTPRequest.new()
	r.timeout = 20.0
	add_child(r)
	var fejek: = PackedStringArray(["apikey: " + _anon(), "Content-Type: application/json"])
	if tok != "":
		fejek.append("Authorization: Bearer " + tok)
	if akcio != "stop":
		_fut = true
	r.request_completed.connect(func(_e: int, kod: int, _h: PackedStringArray, valasz: PackedByteArray) -> void:
		r.queue_free()
		if akcio == "stop":
			return
		_fut = false
		var j: Variant = JSON.parse_string(valasz.get_string_from_utf8()) if valasz.size() > 0 else null
		if not (j is Dictionary):
			return
		if akcio == "start":
			if kod == 200 and int(j.get("sid", 0)) > 0 and str(j.get("key", "")) != "":
				_sid = int(j["sid"])
				_kulcs = str(j["key"])
		elif kod == 404 or j.get("ok", true) == false:
			_sid = 0     # lezárt / ismeretlen munkamenet: a következő körben újat nyitunk
			_kulcs = ""
		elif int(j.get("sid", 0)) > 0:
			_sid = int(j["sid"]))    # alvás után a szerver új munkamenetet adhat
	if r.request(CIM, fejek, HTTPClient.METHOD_POST, JSON.stringify(test)) != OK:
		r.queue_free()
		if akcio != "stop":
			_fut = false
