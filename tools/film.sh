#!/bin/bash
# tools/film.sh NAME...   films how-to videos (see scripts/film.gd) into videos/
cd "$(dirname "$0")/.."
T=$(mktemp -d); mkdir -p videos
for v in "$@"; do
	XDG_DATA_HOME=$T/ud timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" ${GODOT:-godot} --audio-driver Dummy --path . --rendering-driver vulkan \
		--resolution 1280x720 --fixed-fps 30 -- --film=$v --out=$T > $T/$v.log 2>&1
	grep -E "FILM|SCRIPT|Parse" -A2 $T/$v.log
	ffmpeg -y -loglevel error -framerate 15 -i $T/${v}_%04d.jpg -c:v libtheora -q:v ${Q:-7} -g 30 -pix_fmt yuv420p -an videos/$v.ogv
	mid=$(ls $T/${v}_*.jpg | sed -n "$(( $(ls $T/${v}_*.jpg | wc -l) * ${AT:-55} / 100 ))p")
	ffmpeg -y -loglevel error -i $mid -vf scale=320:180:flags=lanczos -q:v 3 videos/$v.jpg
	[ -n "$KEEP" ] && mkdir -p $KEEP && ffmpeg -y -loglevel error -i "$T/${v}_%04d.jpg" -vf "select='not(mod(n,7))',scale=320:-1,tile=5x5" -frames:v 1 $KEEP/$v.jpg
	rm -f $T/${v}_*.jpg
	ls -la videos/$v.ogv | awk '{print $5,$9}'
done
