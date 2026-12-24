extends RefCounted
## A dev log episode's timeline: when each word is said, so the edit and the shots find the same moment for a cue.

## Seconds of quiet before the first take, on each side of a gap, and after the last word.
const LEAD_IN := 0.25
const GAP_LEAD := 0.25
const GAP_TAIL := 0.15
const END_HOLD := 2.2
## Seconds a floor screen takes to mark out its floor before a shot can act on it.
const LOAD := 2.0

## One episode's edit, timed by cues: "start", "gap:0" for the pause after take 0, or "0:floor#2" for its second "floor".
const DAY_1 := {
	"day": 1,
	"follow": "Follow for day 2",
	"gaps": [1.7, 0.6],
	"segments": [{"shot": "dev_unswept", "at": "start", "from": LOAD}],
	"pops": [
		{"kind": "portrait", "face": "trimalchio", "label": "TRIMALCHIO", "at": "0:client", "until": "0:Romans"},
		{"kind": "card", "title": "THE UNSWEPT FLOOR", "lines": ["A REAL ROMAN MOSAIC", "VATICAN MUSEUMS, ROME"], "at": "0:Romans", "until": "0:So#2"},
	],
	"sounds": [
		{"at": "0:floor", "sound": "tiles/stone_3", "pitch": 0.55, "db": 4.0},
		{"at": "0:food", "sound": "ui/rustle_1", "db": 2.0},
	],
	"end": "2:Follow",
	"cover": "gap:1",
	"cover_after": 0.6,
}
const DAY_2 := {
	"day": 2,
	"follow": "Follow for day 3",
	"gaps": [1.3],
	"spell": {"kah-vay": "CAVE", "kah-nem": "CANEM", "sal-vay": "SALVE", "loo-kroo": "LVCRV"},
	"segments": [
		{"shot": "dev_cave", "at": "start", "from": LOAD},
		{"shot": "dev_profit", "at": "0:Then", "from": LOAD},
		{"shot": "dev_baker", "at": "1:The", "from": LOAD},
	],
	"pops": [
		{"kind": "icon", "icon": "paw", "label": "BEWARE OF THE DOG", "at": "0:Beware", "until": "0:Then"},
		{"kind": "card", "title": "POMPEII", "lines": ["ROMAN TOWN BURIED", "BY A VOLCANO", "HOUSE OF SIRICUS"], "at": "0:Pompeii", "until": "0:Hello"},
		{"kind": "coins", "at": "0:Hello", "until": "1:The", "from_value": 0, "to_value": 250},
		{"kind": "portrait", "face": "felix", "label": "FELIX THE BAKER", "at": "1:baker", "until": "1:Follow"},
	],
	"sounds": [
		{"at": "0:Beware", "sound": "ui/dog_1", "db": 2.0},
	],
	"end": "1:Follow",
	"cover": "0:Hello",
	"cover_after": 0.6,
}
const DAY_3 := {
	"day": 3,
	"follow": "Follow for day 4",
	"gaps": [0.9],
	"segments": [{"shot": "dev_worms", "at": "start", "from": LOAD}],
	"pops": [
		{"kind": "card", "title": "OPUS VERMICULATUM", "lines": ["THE FINEST ROMAN MOSAICS"], "at": "0:Opus", "until": "0:worm"},
		{"kind": "worm", "at": "0:worm", "until": "1:So"},
		{"kind": "rename", "old": "FINE TILES", "new": "WORM WORK", "at": "1:So", "until": "1:Follow"},
	],
	"sounds": [
		{"at": "0:worm", "sound": "harp/gliss", "db": -4.0, "pitch": 0.8},
	],
	"end": "1:Follow",
	"cover": "0:work",
	"cover_after": 0.6,
}
const DAY_4 := {
	"day": 4,
	"follow": "Follow for day 5",
	"gaps": [0.9],
	"segments": [
		{"shot": "dev_good_boy", "at": "start", "from": LOAD},
		{"shot": "dev_dig", "at": "0:He", "from": LOAD},
		{"shot": "dev_good_boy", "at": "0:Good", "sync": true},
		{"shot": "dev_dig", "at": "0:In", "sync": true},
		{"shot": "dev_good_boy", "at": "1:So", "sync": true},
	],
	"dim": ["0:In", "1:So"],
	"pops": [
		{"kind": "icon", "icon": "paw", "label": "GOOD BOY", "at": "0:Good", "until": "0:In"},
		{"kind": "canal", "at": "0:canal", "until": "0:nobody"},
		{"kind": "tally", "from_value": 1600, "to_value": 1748, "label": "STILL NOBODY KNEW", "at": "0:nobody", "until": "1:So"},
	],
	"end": "1:Follow",
	"cover": "0:Good",
	"cover_after": 0.6,
}
const DAY_5 := {
	"day": 5,
	"follow": "Follow for day 6",
	"gaps": [2.2],
	"segments": [{"shot": "dev_forum", "at": "start", "from": LOAD + 1.0}],
	"pops": [
		{"kind": "count", "shot": "dev_forum", "label": "STONES", "total": true, "at": "0:Almost", "until": "0:Then"},
		{"kind": "card", "title": "ALEXANDER MOSAIC", "lines": ["POMPEII, A ROMAN TOWN", "BURIED BY A VOLCANO", "OVER 1,000,000 STONES"], "at": "0:Pompeii", "until": "0:In#3"},
		{"kind": "icon", "icon": "house", "label": "HOUSE OF THE FAUN", "sub": "A PRIVATE HOME", "at": "0:In#3", "until": "1:So"},
		{"kind": "count", "shot": "dev_forum", "label": "STONES LAID", "at": "1:So", "until": "1:Follow"},
	],
	"end": "1:Follow",
	"cover": "1:bigger",
	"cover_after": 0.3,
}
## Cut by devlog_cuts.gd like a solo developer's "Day 1" short; it ends mid-sentence with no hold, so it loops into its start.
## Each shot's segment is where its recording is first used, and every later cut to it carries on from there.
const AAA := {
	"lead_in": 0.1,
	"end_hold": 0.1,
	"gaps": [-0.15, -0.15, 0.05, 1.0, -0.15, -0.15, -0.15],
	"segments": [
		{"shot": "dev_aaa_room", "at": "1:the#2", "from": LOAD},
		{"shot": "dev_aaa_forum", "at": "1:and", "from": LOAD},
		{"shot": "dev_aaa_medusa", "at": "2:may", "from": LOAD},
		{"shot": "dev_aaa_workshop", "at": "gap:3", "from": LOAD},
		{"shot": "dev_aaa_lay", "at": "4:and", "from": LOAD},
		{"shot": "dev_aaa_visit", "at": "5:and", "from": LOAD},
		{"shot": "dev_aaa_reveal", "at": "5:just", "from": LOAD},
		{"shot": "dev_aaa_polish", "at": "6:Huh", "from": LOAD},
		{"shot": "dev_aaa_tease", "at": "7:Nevertheless", "from": LOAD},
	],
	"cuts": [
		{"at": "start", "kind": "grain"},
		{"at": "1:To", "kind": "editor"},
		{"at": "1:the#2", "kind": "shot", "shot": "dev_aaa_room"},
		{"at": "1:and", "kind": "shot", "shot": "dev_aaa_forum", "punches": ["1:moment", "1:fifteen"]},
		{"at": "2:Either", "kind": "grain"},
		{"at": "2:may", "kind": "shot", "shot": "dev_aaa_medusa", "punches": ["2:potato"]},
		{"at": "3:Next", "kind": "room"},
		{"at": "3:And", "kind": "steps", "draw": ["3:painting", "3:PixelLab"], "pops": ["3:PixelLab", "3:time"]},
		{"at": "gap:3", "kind": "shot", "shot": "dev_aaa_workshop"},
		{"at": "4:Just", "kind": "grain"},
		{"at": "4:Since", "kind": "code", "code": "code_brush"},
		{"at": "4:you", "kind": "code", "code": "code_lay"},
		{"at": "4:and", "kind": "shot", "shot": "dev_aaa_lay"},
		{"at": "4:But", "kind": "shot", "shot": "dev_aaa_lay"},
		{"at": "5:So", "kind": "map", "zoom": ["5:So", "5:and"]},
		{"at": "5:and", "kind": "shot", "shot": "dev_aaa_visit"},
		{"at": "5:just", "kind": "shot", "shot": "dev_aaa_reveal"},
		{"at": "5:So#2", "kind": "shot", "shot": "dev_aaa_reveal"},
		{"at": "6:Huh", "kind": "shot", "shot": "dev_aaa_polish"},
		{"at": "7:Nevertheless", "kind": "shot", "shot": "dev_aaa_tease", "blur": 1.0, "punches": ["7:interesting"]},
		{"at": "7:Follow", "kind": "grain"},
	],
	"cards": [
		{"layer": "this", "at": "0:This", "until": "0:Roman"},
		{"layer": "day1", "at": "0:day", "until": "0:Roman"},
		{"layer": "roman", "at": "0:Roman", "until": "1:To"},
		{"layer": "mosaic", "at": "0:mosaic", "until": "1:To"},
		{"layer": "game", "at": "0:game", "until": "1:To"},
		{"layer": "either", "at": "2:Either", "until": "2:may"},
		{"layer": "way", "at": "2:way", "until": "2:may"},
		{"layer": "just", "at": "4:Just", "until": "4:Since"},
		{"layer": "like", "at": "4:like", "until": "4:Since"},
		{"layer": "a", "at": "4:a", "until": "4:Since"},
		{"layer": "pro", "at": "4:pro", "until": "4:Since"},
		{"layer": "to", "at": "6:to", "until": "7:Nevertheless"},
		{"layer": "make", "at": "6:make", "until": "7:Nevertheless"},
		{"layer": "interesting", "at": "7:interesting", "until": "7:Follow"},
		{"layer": "ideas", "at": "7:ideas", "until": "7:Follow"},
		{"layer": "ideas_arrow_1", "at": "7:ideas", "until": "7:Follow", "after": 0.15},
		{"layer": "ideas_arrow_2", "at": "7:ideas", "until": "7:Follow", "after": 0.35},
		{"layer": "ideas_arrow_3", "at": "7:ideas", "until": "7:Follow", "after": 0.55},
		{"layer": "handle", "at": "7:Follow", "until": "end"},
		{"layer": "handle_red", "at": "7:Follow", "until": "end"},
		{"layer": "follow", "at": "7:see", "until": "end"},
		{"layer": "more", "at": "7:what", "until": "end"},
		{"layer": "follow_arrow", "at": "7:build", "until": "end"},
	],
	"counter": {"at": "1:time", "from": "1:ticking", "to": "1:stones", "red": "1:fifteen", "until": "2:Either"},
	"sounds": [{"at": "2:potato", "name": "tiles/stone_3", "db": 4.0, "pitch": 0.5}, {"at": "2:potato", "name": "harp/chord", "db": 0.0}],
	"flash": "2:potato",
	"cover": "0:day",
	"cover_after": 0.4,
}
## An ad in the dev log's voice for families: Roman floors as the first pixel art, and the guard dog at a door in Pompeii.
const PIXEL_ART := {
	"title": "DID YOU KNOW?",
	"plates": true,
	"web": ["slowsundaygames.com"],
	"lufs": -16.0,
	"gaps": [0.2, 0.3, 0.3],
	"end_hold": 2.4,
	"spell": {"kah-vay": "CAVE", "kah-nem": "CANEM"},
	"segments": [
		{"shot": "pix_zoom", "at": "start", "from": LOAD},
		{"shot": "pix_rain", "at": "1:Their", "from": LOAD},
		{"shot": "pix_one", "at": "1:Each", "from": LOAD},
		{"shot": "pix_hand", "at": "1:And", "from": LOAD},
		{"shot": "pix_dog", "at": "2:My", "from": LOAD},
		{"shot": "pix_room", "at": "3:It's", "from": LOAD},
	],
	"pops": [
		{"kind": "arrow", "label": "1 STONE = 1 PIXEL", "y": 368, "reach": 52, "at": "1:one", "until": "1:And"},
		{"kind": "card", "title": "POMPEII", "lines": ["A ROMAN TOWN IN ITALY"], "at": "2:Pompeii", "until": "2:dog"},
		{"kind": "icon", "icon": "paw", "label": "BEWARE OF THE DOG", "at": "2:Beware", "until": "3:It's"},
		{"kind": "card", "title": "CAVE CANEM", "lines": ["POMPEII, ITALY", "ABOUT 2,000 YEARS OLD"], "at": "3:still", "until": "3:So"},
	],
	"sounds": [
		{"at": "2:Beware", "sound": "ui/dog_1", "db": 4.0},
		{"at": "3:still", "sound": "harp/gliss", "db": -2.0},
	],
	"end": "after",
	"cover": "2:dog#2",
	"cover_after": 0.3,
}
const EPISODES := {"day_1": DAY_1, "day_2": DAY_2, "day_3": DAY_3, "day_4": DAY_4, "day_5": DAY_5, "aaa": AAA, "pixel_art": PIXEL_ART}

var ep: Dictionary
## The episode's segments, each with when it starts and how far into its shot.
var segments: Array = []
## An episode cut by devlog_cuts.gd: each cut with when it starts and ends, in seconds into the video.
var cuts: Array = []
## Each take's words, with their times in the take.
var words: Array = []
var take_start: Array[float] = []
var gap_start: Array[float] = []
var total := 0.0
var _cues := {}


func _init(name: String, voice_dir: String) -> void:
	ep = EPISODES[name]
	while FileAccess.file_exists(voice_dir.path_join("take_%d.json" % words.size())):
		words.append(JSON.parse_string(FileAccess.get_file_as_string(voice_dir.path_join("take_%d.json" % words.size()))))
	var at := float(ep.get("lead_in", LEAD_IN))
	for i in words.size():
		take_start.append(at)
		var end := at + float(words[i][-1]["end"])
		if i < words.size() - 1:
			gap_start.append(end + GAP_LEAD)
			at = gap_start[-1] + float(ep["gaps"][i]) + GAP_TAIL
		else:
			total = end + float(ep.get("end_hold", END_HOLD))
	var first := {}
	for seg in ep["segments"]:
		var s: Dictionary = seg.duplicate()
		s["time"] = cue(String(seg["at"]))
		if seg.get("sync", false):
			s["from"] = float(first[seg["shot"]]["from"]) + s["time"] - float(first[seg["shot"]]["time"])
		elif not first.has(seg["shot"]):
			first[seg["shot"]] = s
		segments.append(s)
	for c in ep.get("cuts", []):
		cuts.append({"cut": c, "at": cue(String(c["at"]))})
	for i in cuts.size():
		cuts[i]["end"] = cuts[i + 1]["at"] if i + 1 < cuts.size() else total


## When a cue falls, in seconds into the video.
func cue(c: String) -> float:
	if not _cues.has(c):
		_cues[c] = _find(c)
	return _cues[c]


func _find(c: String) -> float:
	if c == "start":
		return 0.0
	if c == "end":
		return total
	if c == "after":
		return take_start[-1] + float(words[-1][-1]["end"]) + 0.25
	if c.begins_with("gap:"):
		return gap_start[int(c.trim_prefix("gap:"))]
	var take := int(c.get_slice(":", 0))
	var word := c.get_slice(":", 1)
	var nth := int(word.get_slice("#", 1)) if word.contains("#") else 1
	word = word.get_slice("#", 0).to_lower()
	for w in words[take]:
		if bare(String(w["text"])).to_lower() == word:
			nth -= 1
			if nth == 0:
				return take_start[take] + float(w["start"])
	push_error("devlog: no cue %s" % c)
	return 0.0


static func bare(text: String) -> String:
	return text.rstrip(".,!?")


## When each segment of the edit ends, in seconds into the video.
func segment_end(k: int) -> float:
	return float(segments[k + 1]["time"]) if k + 1 < segments.size() else total


## How many seconds of a shot the edit uses, counted from the start of its recording.
func shot_length(shot: String) -> float:
	var longest := 0.0
	if not cuts.is_empty():
		for c in cuts:
			if String(c["cut"].get("shot", "")) == shot:
				longest = maxf(longest, shot_time(shot, float(c["end"])))
		return longest
	for k in segments.size():
		if segments[k]["shot"] == shot:
			longest = maxf(longest, float(segments[k]["from"]) + segment_end(k) - float(segments[k]["time"]))
	return longest


## How far into a shot's recording a moment of the video falls, when each cut to a shot carries on from its first.
func shot_time(shot: String, video: float) -> float:
	for seg in segments:
		if seg["shot"] == shot:
			return video - float(seg["time"]) + float(seg["from"])
	return video


## Where a moment of a shot's recording falls in the video, so the shot can act on the narrator's words.
func video_time(shot: String, recorded: float) -> float:
	for seg in segments:
		if seg["shot"] == shot:
			return recorded - float(seg["from"]) + float(seg["time"])
	return recorded
