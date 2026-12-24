"""Make a narrated dev log short for YouTube Shorts, Reels and TikTok: the narration is spoken by ElevenLabs, the
workshop's shots are recorded in movie mode like the trailer's, acting on the narrator's words, and
game/tools/trailer/devlog.gd cuts them together with captions that follow the words.

Usage:
  python tools/trailer/make_devlog.py day_1          voices and records whatever is missing, then renders
  python tools/trailer/make_devlog.py day_1 voice    speaks the narration again, then records the shots again
  python tools/trailer/make_devlog.py day_1 shots    records the shots again
  python tools/trailer/make_devlog.py day_1 render   renders from the voice and shots already made

The narration needs ELEVENLABS_API_KEY in the environment. Each episode renders into its own folder in
marketing/recordings/videos/dev_logs/, with the game's music.
"""
import base64
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import devlog_cards  # noqa: E402
import make_trailer as trailer  # noqa: E402

VOICE_ID = "iP95p4xoKVk53GoZ742B"
MODEL = "eleven_v4"
VOICE_LUFS = -22.0
SIZE = (1080, 1920)
SHOTS = trailer.WORK / "devlog_shots"
DEV_LOGS = trailer.VIDEOS / "dev_logs"
GAME_LINE = "Mosaicus Maximus is a cozy Roman mosaic game, out now and free to try at slowsundaygames.com."
LINK = "https://slowsundaygames.com/mosaicus-maximus/"
EPISODES = {
    "day_1": {
        "folder": "dev_day_1",
        # Each take is spoken in one go, so its sentences keep their natural rhythm; the edit cuts between takes.
        "takes": [
            "Day 1 of making a Roman mosaic game. Here's everything I have so far... Today I added a floor. Tiles. A "
            "brush. And a rich client. He wants food scraps all over his dining room floor. On purpose. Romans really "
            "paid for this. It's called the unswept floor. So now, when you sweep...",
            "it gets messier.",
            "Follow for day 2.",
        ],
        "shots": ["dev_unswept"],
        "title": "Day 1 of making a Roman mosaic game",
        "description": "Rich Romans really paid for floors covered in mosaic food scraps. The style is called the "
                       "unswept floor, and one is in the Vatican Museums. " + GAME_LINE + " Follow for day 2.",
    },
    "day_2": {
        "folder": "dev_day_2",
        # The Latin is spelled as it sounds, so the narrator says it right; the captions spell it the Roman way.
        "takes": [
            "Day 2 of making a Roman mosaic game. Today I added words. So your doorstep can say kah-vay kah-nem. "
            "Beware of the dog. Then I found a real doorstep from Pompeii. It says sal-vay loo-kroo. Hello, profit.",
            "The baker ordered three. Follow for day 3.",
        ],
        "shots": ["dev_cave", "dev_profit", "dev_baker"],
        "title": "Day 2 of making a Roman mosaic game",
        "description": "A real doorstep in Pompeii, at the House of Siricus, says SALVE LVCRV: hello, profit. "
                       + GAME_LINE + " Follow for day 3.",
    },
    "day_3": {
        "folder": "dev_day_3",
        "takes": [
            "Day 3 of making a Roman mosaic game. Today I made the tiles half the size, so you can do faces. Romans "
            "had a name for their finest mosaics. Opus vermiculatum. Sounds fancy. It means worm work.",
            "So that's what it's called in the game now. Follow for day 4.",
        ],
        "shots": ["dev_worms"],
        "title": "Day 3 of making a Roman mosaic game",
        "description": "The finest Roman mosaics, laid in rows of tiny stones, are called opus vermiculatum, from the "
                       "Latin for little worm. " + GAME_LINE + " Follow for day 4.",
    },
    "day_4": {
        "folder": "dev_day_4",
        "takes": [
            "Day 4 of making a Roman mosaic game. Today I added a dog who finds old floors. He digs next door, and "
            "finds a mosaic. Good boy. In real life, workers dug a canal right under Pompeii, and nobody realised "
            "what they'd hit for a hundred and fifty years.",
            "So the dog stays. Follow for day 5.",
        ],
        "shots": ["dev_good_boy", "dev_dig"],
        "title": "Day 4 of making a Roman mosaic game",
        "description": "In the 1590s, workers dug a canal right under buried Pompeii. Digging for the town only began "
                       "in 1748. " + GAME_LINE + " Follow for day 5.",
    },
    "day_5": {
        "folder": "dev_day_5",
        "takes": [
            "Day 5 of making a Roman mosaic game. Today I added the forum. The biggest floor in the game. Almost "
            "eighteen thousand stones. Then I read about a floor in Pompeii with over a million. In someone's house.",
            "So I made the brush bigger. Follow for day 6.",
        ],
        "shots": ["dev_forum"],
        "title": "Day 5 of making a Roman mosaic game",
        "description": "The Alexander Mosaic, from a house in Pompeii, has over a million stones. " + GAME_LINE
                       + " Follow for day 6.",
    },
    "aaa": {
        "folder": "dev_aaa",
        "takes": [
            "This is my day one of making a Roman mosaic game all alone.",
            "To start things out, I created the project in Godot, the free little engine that runs on anything, and a "
            "time bomb that starts ticking the moment you ask it to draw fifteen thousand tiny stones.",
            "Either way, may Medusa protect my potato.",
            "Next, I needed a workshop. And instead of painting it pixel by pixel, I had PixelLab paint it, one piece of "
            "furniture at a time.",
            "Just like a pro, I wrote the rules. Since a Roman never cuts corners, you lay every single stone yourself, "
            "and voila, now I can lay a floor. But I needed someone to lay it for.",
            "So I quickly painted a town on the Bay of Naples and moved in a few clients, just enough to test the floors "
            "and my systems. So far so good.",
            "Huh, seems like it's not that hard to make a Roman mosaic game.",
            "Nevertheless, I've got some interesting ideas to try next. Follow to see what I build. But for now,",
        ],
        "shots": ["dev_aaa_room", "dev_aaa_forum", "dev_aaa_medusa", "dev_aaa_workshop", "dev_aaa_lay", "dev_aaa_visit",
                  "dev_aaa_reveal", "dev_aaa_polish", "dev_aaa_tease"],
        "cards": devlog_cards.aaa,
        "editor": True,
        "title": "Day 1 of Making a Roman Mosaic Game Alone… How Hard Can It Be?",
        "description": "Decided to casually make a Roman mosaic game by myself.\n"
                       "Started with Godot, had PixelLab paint the workshop, laid a floor or two.\n"
                       "So far, nothing's cracked.\n\n"
                       "Mosaicus Maximus is out now and free to try at slowsundaygames.com.\n\n"
                       "#gamedev #solodev #godot #indiegame #pixelart",
    },
    # An ad in the dev log's voice, so it goes with the other ads, with their thumbnail and description, at -16 LUFS.
    "pixel_art": {
        "folder": "short_ancient_pixel_art",
        "ad": True,
        "lufs": -16.0,
        "takes": [
            "Romans made pixel art. Two thousand years ago.",
            "Their floors were made of thousands of tiny stone squares. Each stone is one pixel. And they set every "
            "single one by hand.",
            "My favourite is at the front door of a house in Pompeii, a Roman town. A dog, and two words. Kah-vay "
            "kah-nem. Beware of the dog!",
            "It's still there today. So I made a game where you lay them yourself.",
        ],
        "shots": ["pix_zoom", "pix_rain", "pix_one", "pix_hand", "pix_dog", "pix_room"],
        "title": "Romans Made Pixel Art 2,000 Years Ago",
        "description": "Free to try at slowsundaygames.com (link in bio)\n\n"
                       "Roman floors were made of thousands of tiny stone squares, set one by one by hand. At the "
                       "front door of a house in Pompeii, a black dog and the words CAVE CANEM, beware of the dog, "
                       "are still there today. Mosaicus Maximus is a cozy game about running a Roman mosaic workshop "
                       "on the Bay of Naples.\n\n"
                       "Music: \"Bard's Tales: Peaceful Harp Music Pack\" (LITE edition) by Amos Cháb (Mythago Music)\n\n"
                       "#cozygames #indiegame #pixelart #mosaic #history #shorts",
    },
}


def voice(episode, out):
    """Speaks each take and saves it as a .wav with a list of its words and when each is said."""
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        sys.exit("set ELEVENLABS_API_KEY to speak the narration")
    out.mkdir(parents=True, exist_ok=True)
    for i, text in enumerate(episode["takes"]):
        req = urllib.request.Request(
            f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE_ID}/with-timestamps",
            data=json.dumps({"text": text, "model_id": MODEL}).encode(),
            headers={"xi-api-key": key, "Content-Type": "application/json"})
        with urllib.request.urlopen(req) as r:
            result = json.load(r)
        mp3 = out / f"take_{i}.mp3"
        mp3.write_bytes(base64.b64decode(result["audio_base64"]))
        to_wav(mp3, out / f"take_{i}.wav")
        (out / f"take_{i}.json").write_text(json.dumps(words(result["alignment"]), indent=1))


def to_wav(mp3, wav):
    """Saves a take at the same loudness as the others, since each take comes back a little louder or quieter."""
    probe = subprocess.run([str(trailer.FFMPEG), "-hide_banner", "-nostats", "-i", str(mp3), "-af", "ebur128", "-f", "null",
                            "-"], capture_output=True, text=True, check=True).stderr
    loudness = float(probe[probe.rindex("I:"):].split()[1])
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", "-i", str(mp3), "-af", f"volume={VOICE_LUFS - loudness}dB",
                    "-ar", "44100", "-ac", "1", str(wav)], check=True)


def words(alignment):
    """Groups the characters ElevenLabs timed into words, each with its text, start and end in seconds."""
    found = []
    current = None
    for ch, start, end in zip(alignment["characters"], alignment["character_start_times_seconds"],
                              alignment["character_end_times_seconds"]):
        if ch.isspace():
            current = None
            continue
        if current is None:
            current = {"text": "", "start": start, "end": end}
            found.append(current)
        current["text"] += ch
        current["end"] = end
    return found


def record(shot, name, voice_dir):
    """Records a shot that acts on the narrator's words, again if the movie writer drops any of its frames."""
    folder = SHOTS / shot
    for attempt in range(3):
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir(parents=True)
        # The shot quits once the edit has all it needs; the frame limit only stops one that never does.
        trailer.godot(["--write-movie", str(folder / "f.png"), "--fixed-fps", str(trailer.FPS), "--quit-after",
                       str(60 * trailer.FPS), "--", f"--window={SIZE[0]}x{SIZE[1]}", "--no-save", f"--trailer-shot={shot}",
                       f"--episode={name}", f"--voice={voice_dir}"], SIZE)
        wanted = int((folder / "frames.txt").read_text()) if (folder / "frames.txt").exists() else -1
        got = len(list(folder.glob("f*.png")))
        if wanted > 0 and got >= wanted:
            print(f"{shot}: {got} frames")
            return
        print(f"{shot}: {got} of {wanted} frames, recording again")
    sys.exit(f"{shot} would not record in full")


def out_folder(episode):
    return (trailer.VIDEOS / "ads" if episode.get("ad") else DEV_LOGS) / episode["folder"]


def render(name, episode, voice_dir, music):
    folder = out_folder(episode)
    folder.mkdir(parents=True, exist_ok=True)
    stem = episode["folder"] + ("" if music else "_no_music")
    avi = trailer.WORK / f"{stem}.avi"
    trailer.godot(["--write-movie", str(avi), "--fixed-fps", str(trailer.FPS), "--quit-after", str(90 * trailer.FPS),
                   "res://tools/trailer/devlog.tscn", "--", f"--window={SIZE[0]}x{SIZE[1]}", "--no-save",
                   f"--shots={SHOTS}", f"--voice={voice_dir}", f"--episode={name}", *([] if music else ["--no-music"])], SIZE)
    mp4 = folder / f"{stem}.mp4"
    encode(avi, mp4, episode.get("lufs", -14.0))
    avi.unlink()
    print(f"ready: {mp4}")
    return mp4


def encode(avi, mp4, lufs=-14.0):
    """H.264 in standard HD colours, the sound set to -14 LUFS, or the level given, in two passes so the level holds for
    the whole video."""
    target = f"I={lufs:g}:TP=-1.5:LRA=11"
    # The first frame goes, picture and sound together, since the captions' layer is only drawn from the second.
    source = ["-ss", f"{1 / trailer.FPS:.6f}", "-i", str(avi)]
    probe = subprocess.run([str(trailer.FFMPEG), "-hide_banner", *source, "-af", f"loudnorm={target}:print_format=json",
                            "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
    m = json.loads(probe[probe.rindex("{"):probe.rindex("}") + 1])
    second = (f"loudnorm={target}:measured_I={m['input_i']}:measured_TP={m['input_tp']}:measured_LRA={m['input_lra']}:"
              f"measured_thresh={m['input_thresh']}:offset={m['target_offset']}:linear=true")
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", *source, "-af", second, "-ar", "48000",
                    "-vf", "zscale=rangein=full:range=limited:matrixin=470bg:matrix=709:primariesin=709:primaries=709:transferin=709:"
                    "transfer=709,setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=tv,format=yuv420p",
                    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
                    "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
                    "-movflags", "+faststart", str(mp4)], check=True)


def cover(mp4, folder, voice_dir, name="cover.png"):
    """The thumbnail: the frame of the video the edit marks as its cover, which devlog.gd writes the time of."""
    at = float((voice_dir / "cover.txt").read_text())
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", "-ss", f"{at:.3f}", "-i", str(mp4), "-frames:v", "1",
                    str(folder / name)], check=True)


def editor_still(out):
    """A still of the real Godot editor on an empty project, through Windows Graphics Capture, which sees GPU drawing."""
    editor = trailer.GODOT.with_name(trailer.GODOT.name.replace("_console", ""))
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "project.godot").write_text('config_version=5\n\n[application]\n\nconfig/name="Mosaicus Maximus"\n'
                                                 'config/features=PackedStringArray("4.7", "GL Compatibility")\n\n'
                                                 '[rendering]\n\nrenderer/rendering_method="gl_compatibility"\n')
        run = subprocess.Popen([str(editor), "-e", "--path", tmp])
        try:
            # The editor takes a few seconds to open and import the empty project.
            time.sleep(15)
            subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", "-filter_complex",
                            "gfxcapture=window_title='^Mosaicus Maximus - Godot Engine$':capture_cursor=0,hwdownload,"
                            "format=bgra", "-frames:v", "1", "-update", "1", str(out)], check=True, timeout=60)
        finally:
            run.terminate()
            run.wait()


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in EPISODES:
        sys.exit(f"name an episode: {', '.join(EPISODES)}")
    name = sys.argv[1]
    step = sys.argv[2] if len(sys.argv) > 2 else ""
    episode = EPISODES[name]
    voice_dir = trailer.WORK / "devlog" / name
    voiced = step == "voice" or (step == "" and not (voice_dir / "take_0.json").exists())
    if voiced:
        voice(episode, voice_dir)
    # Every shot acts on the narrator's words, so it is recorded again whenever the narration is.
    for shot in episode["shots"]:
        if step == "shots" or voiced or (step == "" and not (SHOTS / shot / "frames.txt").exists()):
            record(shot, name, voice_dir)
    if step in ("", "render", "voice"):
        if "cards" in episode:
            episode["cards"](voice_dir / "cards")
        if episode.get("editor") and not (voice_dir / "editor.png").exists():
            editor_still(voice_dir / "editor.png")
        folder = out_folder(episode)
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "title.txt").write_text(episode["title"] + "\n", encoding="utf-8")
        link = "" if episode.get("ad") else "\n\n" + LINK
        (folder / "description.txt").write_text(episode["description"] + link + "\n", encoding="utf-8")
        mp4 = render(name, episode, voice_dir, True)
        cover(mp4, folder, voice_dir, "thumbnail.png" if episode.get("ad") else "cover.png")


if __name__ == "__main__":
    main()
