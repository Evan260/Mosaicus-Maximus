class_name PlayStats
extends Node
## Anonymous play stats for slowsundaygames.com, from every desktop copy whose player leaves Share anonymous play stats
## on: how long the game ran and had the focus, and the milestones reached (achievements, the stages in STAGES, the end
## of the free part, buying). Each report is a JSON POST to <base>play.php, the first as soon as the game starts, then
## every EVERY seconds and once more as the game quits, which waits for its answer at most LAST_WAIT_USEC. The only
## id is a code made from a random key kept in play.cfg. Phones, the editor and the tests never report, unless
## --play-stats-url=<address> is given.

const EVERY := 300.0
const MAX_SECONDS := 3600
const MAX_GAP_USEC := 10_000_000
const MAX_MILESTONES := 50
const REQUEST_SECONDS := 20.0
## How long quitting waits for the last report's answer.
const LAST_WAIT_USEC := 2_000_000
## The points every player passes, in the order they pass them, sent as stage:<point>.
const STAGES := ["01-new-workshop", "02-first-job", "03-laying-first-floor", "04-first-floor-done", "05-chapter-2",
	"06-chapter-3", "07-chapter-4"]

## This game's id on the server, such as mosaicus.
var game: String = ProjectSettings.get_setting("slowsunday/store_game", "")
## The server's address, ending in a slash.
var base_url := url()
var cache_path := "user://play.cfg"
## Sends one report and answers done(status), with status 0 when the server cannot be reached; the tests swap in a fake.
var send: Callable = _post
## Whether the player shares play stats; the tests replace it.
var allowed := func() -> bool: return Settings.play_stats
## Microseconds from some fixed moment; the tests move it on by hand.
var ticks := func() -> int: return Time.get_ticks_usec()
## The export features the channel is read from; the tests give their own.
var features := func() -> Array: return ["web_store", "demo"].filter(func(f: String) -> bool: return OS.has_feature(f))
## Whether the itch.io download's itch.txt lies beside the game; the tests replace it.
var itch_marked := func() -> bool: return itch_marker_here()

var _seconds := 0.0
var _focused := 0.0
var _last_tick := 0
var _has_focus := true
var _start_pending := true
var _sending := false
var _pending: Array[String] = []
## The milestones the server has accepted, read from play.cfg when first needed.
var _sent_list: Array = []
var _sent_read := false
var _channel := ""
var _timer := Timer.new()


func _init() -> void:
	# A paused game or a changed time scale still counts as the game running.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.wait_time = EVERY
	_timer.ignore_time_scale = true
	_timer.timeout.connect(report)
	add_child(_timer)


func _ready() -> void:
	_last_tick = ticks.call()
	_timer.start()
	report()


func _process(_delta: float) -> void:
	tick()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_has_focus = true
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_has_focus = false
		NOTIFICATION_WM_CLOSE_REQUEST:
			report()


## Whether this copy reports: a desktop export, or an editor or debug run given --play-stats-url, and only with TLS.
static func active_here() -> bool:
	var features := ["android", "ios", "web", "editor", "debug"].filter(func(f: String) -> bool: return OS.has_feature(f))
	# An engine built without TLS could neither make the key nor reach the server.
	return reports_on(features, override_url()) and ClassDB.instantiate("StreamPeerTLS") != null


## The rule behind active_here(): never on a phone or the web, and in the editor or a debug build only when pointed at a server.
static func reports_on(features: Array, override: String) -> bool:
	if "android" in features or "ios" in features or "web" in features:
		return false
	if "editor" in features or "debug" in features:
		return override != ""
	return true


static func override_url() -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--play-stats-url="):
			return arg.trim_prefix("--play-stats-url=")
	return ""


## The server's address: --play-stats-url=<address>, else the store's, which --store-url=<address> also changes.
static func url() -> String:
	var address := override_url()
	if address == "":
		address = WebStore.store_url()
	return address if address.ends_with("/") else address + "/"


## Where this copy came from, worked out once a run: itch, website, steam_demo or steam.
func channel() -> String:
	if _channel == "":
		_channel = channel_of(features.call(), itch_marked.call(), cache_path)
	return _channel


## The channel rule. Only a website build can be itch.io's, which its download marks with itch.txt; once seen, the mark
## is kept in play.cfg, since an update that replaces the game's files may take the marker with them.
static func channel_of(found: Array, marked: bool, cache: String) -> String:
	if "web_store" in found:
		var cfg := ConfigFile.new()
		cfg.load(cache)
		if str(cfg.get_value("play", "channel", "")) == "itch":
			return "itch"
		if marked:
			cfg.set_value("play", "channel", "itch")
			cfg.save(cache)
			return "itch"
		return "website"
	if "demo" in found:
		return "steam_demo"
	return "steam"


## Whether itch.txt lies beside the executable, or on a Mac beside the .app, as the itch.io download puts it.
static func itch_marker_here() -> bool:
	var folder := OS.get_executable_path().get_base_dir()
	if FileAccess.file_exists(folder.path_join("itch.txt")):
		return true
	# A Mac app's executable is in Name.app/Contents/MacOS, three folders inside the one holding the app.
	return OS.has_feature("macos") and FileAccess.file_exists(folder.get_base_dir().get_base_dir().get_base_dir().path_join("itch.txt"))


## Every milestone a workshop has reached: its achievements, the stages it has passed, and the end of the free part.
static func milestones_of(state: Dictionary, from: String) -> Array[String]:
	var out: Array[String] = []
	for id in state.get("achievements", []):
		out.append(achievement(str(id)))
	for i in stages_passed(state):
		out.append("stage:" + STAGES[i])
	if bool(state.get("demo_over", false)):
		if from == "steam_demo":
			out.append("demo_end")
		elif from in ["website", "itch"]:
			out.append("trial_end")
	return out


## How many of STAGES a workshop has passed: made, a first job taken, its floor begun, then finished, then each chapter.
static func stages_passed(state: Dictionary) -> int:
	if str(state.get("name", "")) == "":
		return 0
	var job: Dictionary = state.get("active_job", {})
	var passed := 1
	if not job.is_empty():
		passed = 2
	# A restoration goes from the client straight to the floor; any other job once its stone is paid for at the design table.
	if bool(job.get("stone_paid", false)) or str(job.get("kind", "")) == "restoration":
		passed = 3
	var chapter := int(state.get("chapter", 1))
	if not (state.get("floors", []) as Array).is_empty() or chapter > 1:
		passed = 3 + chapter
	return mini(passed, STAGES.size())


## An achievement's milestone: its id in lower case, with anything but letters, digits, _ and - made into _.
static func achievement(id: String) -> String:
	var out := ""
	for c in id.to_lower():
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == "-" else "_"
	return "ach:" + out


## Whether the server takes a milestone: 1 to 60 of a-z, 0-9, :, _ and -, starting with a letter or digit.
static func valid(milestone: String) -> bool:
	if milestone.is_empty() or milestone.length() > 60:
		return false
	for i in milestone.length():
		var c := milestone[i]
		if not ((c >= "a" and c <= "z") or (c >= "0" and c <= "9") or (i > 0 and c in [":", "_", "-"])):
			return false
	return true


## The player's code, the SHA-256 of "play|" and a random key made once and kept in play.cfg; never the key itself.
func player() -> String:
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	var key := str(cfg.get_value("play", "key", ""))
	if key.length() != 64 or not key.is_valid_hex_number():
		key = Crypto.new().generate_random_bytes(32).hex_encode()
		cfg.set_value("play", "key", key)
		cfg.save(cache_path)
	return ("play|" + key).sha256_text()


## Queues a milestone for the next report, unless the server has it already or the player shares nothing.
func reach(milestone: String) -> void:
	if not allowed.call() or not valid(milestone) or milestone in _pending or milestone in _sent():
		return
	_pending.append(milestone)


## Sends the time and milestones gathered since the last accepted report; they wait for the next one if it fails.
func report() -> void:
	if _sending or not allowed.call():
		return
	var seconds := mini(int(_seconds), MAX_SECONDS)
	var focused := mini(int(_focused), seconds)
	var milestones: Array = _pending.slice(0, MAX_MILESTONES)
	var body := {
		"game": game, "channel": channel(), "player": player(),
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"start": _start_pending, "seconds": seconds, "focused": focused, "milestones": milestones,
	}
	_sending = true
	send.call(body, func(code: int) -> void:
		_sending = false
		if code != 200:
			return
		_start_pending = false
		_seconds = maxf(_seconds - seconds, 0.0)
		_focused = maxf(_focused - focused, 0.0)
		_mark_sent(milestones))


## Sends one more report, or keeps the one already out, and returns once it is answered or LAST_WAIT_USEC has passed,
## so quitting keeps the session's last minutes and never hangs on a server that cannot be reached.
func last_report() -> void:
	if not allowed.call() or not is_inside_tree():
		return
	report()
	var until: int = ticks.call() + LAST_WAIT_USEC
	while _sending and ticks.call() < until:
		await get_tree().process_frame


## Adds the real time since the last frame, leaving out a gap long enough to mean the computer slept.
func tick() -> void:
	var now: int = ticks.call()
	var gap := now - _last_tick
	_last_tick = now
	if not allowed.call():
		_pending.clear()
		_seconds = 0.0
		_focused = 0.0
		return
	if gap <= 0 or gap > MAX_GAP_USEC:
		return
	var seconds := gap / 1_000_000.0
	_seconds = minf(_seconds + seconds, MAX_SECONDS)
	if _has_focus:
		_focused = minf(_focused + seconds, MAX_SECONDS)


func _sent() -> Array:
	if not _sent_read:
		var cfg := ConfigFile.new()
		cfg.load(cache_path)
		_sent_list = cfg.get_value("play", "sent", [])
		_sent_read = true
	return _sent_list


func _mark_sent(milestones: Array) -> void:
	if milestones.is_empty():
		return
	var sent := _sent()
	for m in milestones:
		_pending.erase(m)
		if not m in sent:
			sent.append(m)
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	cfg.set_value("play", "sent", sent)
	cfg.save(cache_path)


func _post(body: Dictionary, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_SECONDS
	add_child(http)
	var finish := func(result: int, code: int, _headers: PackedStringArray, _data: PackedByteArray) -> void:
		print_verbose("Play stats: result %d, HTTP %d" % [result, code])
		http.queue_free()
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0)
	http.request_completed.connect(finish)
	# A request that cannot start may still announce its end a frame later, so only this answer is given.
	if http.request(base_url + "play.php", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		http.request_completed.disconnect(finish)
		http.queue_free()
		done.call(0)
