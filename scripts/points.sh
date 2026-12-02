#!/bin/bash
# points.sh <out-dir> <val2017 images> <instances_val2017.json> [jobs]
#
# The presets' operating points: each model's int8 detections on all of COCO
# val2017 from the offline simulator, scored by operating_points.py. Writes
# <out>/<name>.json, which majestic reads beside the model, and points.md.
#
# A model reuse_points.sh found unchanged since the last release (listed in
# <out>/points.reused) keeps that release's points and is not simulated; with
# every model reused, COCO is not read at all.
set -euo pipefail
src=$(cd "$(dirname "$0")/.." && pwd)
out=$(readlink -f "$1") jobs=${4:-$(nproc)}
reused() { [ -f "$out/points.reused" ] && grep -qx "$1" "$out/points.reused"; }
mkdir -p "$out/dets"; : > "$out/points.md"
grep -v '^#' "$src/models.txt" | while read -r name _ h w _ groups; do
	[ -n "$name" ] || continue
	if reused "$name"; then
		{ echo "### $name"; echo; cat "$out/$name.points.md"; echo; } >> "$out/points.md"
		continue
	fi
	inst=$(readlink -f "$3")
	IMAGES=$(readlink -f "$2"); export IMAGES
	rm -f "$out/dets/$name".*
	export name h w jobs out src
	# One thread a shard. The simulator starts a thread pool per process
	# (89 threads), so 24 shards on 32 cores ran ~2,100 threads and took
	# ~100 s a picture each; with one, a shard runs at its solo speed
	# (~6 s), 8 shards x 10 pictures in 58 s against 373 s.
	export OMP_NUM_THREADS=1
	seq 0 $((jobs - 1)) | xargs -P "$jobs" -I{} bash -c 'set -o pipefail
		bash "$src/scripts/in-sdk.sh" "$out" python3 /src/scripts/render.py /images "$h" "$w" {} "$jobs" < /dev/null |
		bash "$src/scripts/in-sim.sh" "$out" python3 -W ignore /src/scripts/sim.py dets "$name" "$h" "$w" "/out/dets/$name.{}"' \
		> "$out/dets/$name.log" 2>&1
	cat "$out/dets/$name".[0-9]* > "$out/dets/$name.txt"
	# Every shard says how many frames it ran; a short total is a shard that
	# did not, which would skew every threshold.
	n=$(awk '$1 == "#" && $2 == "frames" { t += $3 } END { print t + 0 }' "$out/dets/$name.txt")
	[ "$n" -eq 5000 ] || { echo "$name: $n of 5000 frames simulated"; exit 1; }
	python3 "$src/scripts/operating_points.py" "$inst" "$out/dets/$name.txt" \
		"$out/$name.json" "$out/$name.points.md" "$w" "$h" "$groups"
	{ echo "### $name"; echo; cat "$out/$name.points.md"; echo; } >> "$out/points.md"
done
# What each model is (manifests.json), into its .json: after the points,
# which write that file, and before the sums, which cover it.
python3 "$src/scripts/manifest.py" "$out" "$src/manifests.json"
cd "$out" && shopt -s nullglob && sha256sum $(ls ./*.om | grep -v _original) ./*.bin ./*.json | sed 's# \./# #' > SHA256SUMS && cat SHA256SUMS
