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
const EPISODES := {"day_1": DAY_1, "day_2": DAY_2, "day_3": DAY_3, "day_4": DAY_4, "day_5": DAY_5}

var ep: Dictionary
## The episode's segments, each with when it starts and how far into its shot.
var segments: Array = []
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
	var at := LEAD_IN
	for i in words.size():
		take_start.append(at)
		var end := at + float(words[i][-1]["end"])
		if i < words.size() - 1:
			gap_start.append(end + GAP_LEAD)
			at = gap_start[-1] + float(ep["gaps"][i]) + GAP_TAIL
		else:
			total = end + END_HOLD
	var first := {}
	for seg in ep["segments"]:
		var s: Dictionary = seg.duplicate()
		s["time"] = cue(String(seg["at"]))
		if seg.get("sync", false):
			s["from"] = float(first[seg["shot"]]["from"]) + s["time"] - float(first[seg["shot"]]["time"])
		elif not first.has(seg["shot"]):
			first[seg["shot"]] = s
		segments.append(s)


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
	for k in segments.size():
		if segments[k]["shot"] == shot:
			longest = maxf(longest, float(segments[k]["from"]) + segment_end(k) - float(segments[k]["time"]))
	return longest


## Where a moment of a shot's recording falls in the video, so the shot can act on the narrator's words.
func video_time(shot: String, recorded: float) -> float:
	for seg in segments:
		if seg["shot"] == shot:
			return recorded - float(seg["from"]) + float(seg["time"])
	return recorded
