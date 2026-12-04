#!/usr/bin/env bash
# Paints the workshop's furniture into the room one piece at a time, so each shares the room's light.
# Each step reads the one before. Delete a step and run again to paint that piece afresh.
cd "$(dirname "$0")/../.."
D=tools/art/sources/workshop
STYLE="seen straight on from the front, warm cozy pixel art, same style, palette and light as the room"
step() {
	src="$1"; name="$2"; out="$3"; shift 3; desc="$*"
	[ -f "$out" ] && { echo "have $out"; return; }
	for attempt in 1 2 3; do
		if timeout 280 "${PYTHON:-python}" tools/art/pixellab.py inpaint "$src" "$D/mask_$name.png" "$desc, $STYLE" --out "$out" 2>&1 | grep -q "cost:"; then
			echo "made $out"; return
		fi
		sleep 8
	done
	echo "FAILED $out"
}
step $D/step0.png board    $D/step1.png "a large wooden noticeboard hanging on the wall, filling the whole area, pinned with pale parchment job notes and small mosaic sketches"
step $D/step1.png scrolls  $D/step2.png "a wooden wall rack of square pigeonholes hanging on the wall, filling the whole area, each hole holding rolled parchment scrolls"
step $D/step2.png shelves  $D/step3.png "tall wooden shelves standing on the tiled floor against the wall, filling the whole area, packed with sacks and baskets of coloured mosaic stone tiles in red, white, black, ochre and green"
step $D/step3.png bench    $D/step4.png "a sturdy wooden stonemason's workbench standing on the tiled floor against the wall, filling the whole area, a hammer, chisels and little heaps of coloured tiles on top"
step $D/step4.png table    $D/step5.png "a big wooden drawing table in the front of the room filling the whole area, its top tilted toward the viewer, an open pattern book of mosaic designs, compasses and wax tablets on it"
step $D/step5.png bed      $D/step6.png "a round woven wicker dog basket with a soft folded red woollen blanket inside, on the tiled floor"
step $D/step6.png amphorae $D/up_amphorae.png "three tall clay amphorae standing together on the tiled floor against the wall"
step $D/step6.png plants   $D/up_plants.png "two potted green plants in terracotta pots standing on the tiled floor"
step $D/step6.png lamps    $D/up_lamps.png "two bronze oil lamps hanging from the ceiling beams on chains, each lit with a small warm flame"
echo done
