#!/bin/bash
# convert.sh <name> <H> <W>: runs inside the toolchain image, <out> at /out.
# <out>/onnx/<name>.onnx -> <out>/<name>.om (what the camera loads) and
# <out>/<name>_original.om (the same model with what the PC simulator needs),
# for $SOC.
#
# The network is trained on RGB 0..1 and takes the camera's NV12 as it is: the
# AIPP stage in front of it converts. Measured with an identity network in the
# simulator (README, "The AIPP stage"): this atc's matrix is Q10 (1024 = 1.0),
# its rows land in reverse channel order, and with csc_switch off it still
# converts, as BT.601 limited range. So the matrix below is BT.709 full range
# (what the VPSS emits), B row first. Quantized A8W8, calibrated on the cal
# pictures, outputs FP32.
set -euo pipefail
name=$1 h=$2 w=$3
work=/out/work/$name && rm -rf "$work" && mkdir -p "$work" && cd "$work"
bash /src/scripts/aipp.sh nv12 "$w" "$h" 0.00392157 > aipp.cfg
ls /out/images/cal/*.jpg > cal.txt
for kind in device original; do
	extra=; [ $kind = original ] && extra=--save_original_model=true
	atc --framework=5 --model="/out/onnx/$name.onnx" --soc_version="$SOC" \
		--input_format=NCHW --input_shape="images:1,3,$h,$w" \
		--image_list="images:$work/cal.txt" --insert_op_conf=aipp.cfg \
		--compile_mode=0 --batch_num=1 --output="$name" $extra \
		> "log-$kind.txt" 2>&1 || { tail -30 "log-$kind.txt"; exit 1; }
done
cp "$name.om" "/out/$name.om"
cp "${name}_original.om" "/out/${name}_original.om"
