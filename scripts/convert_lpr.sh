#!/bin/bash
# convert_lpr.sh <model>: runs inside the toolchain image, <out> at /out.
# <out>/onnx/<model>.onnx -> <out>/<model>.om and <model>_original.om for
# $SOC, calibrated on <out>/lpr/cal (lpr_cal.py). Outputs FP32.
#   lpr_spotter  NV12 in, BT.709 full range as the VPSS emits it, made RGB
#                0..255 by the AIPP stage; the network's own first 1x1
#                convolution turns that into the BT.601 YUV it was trained on
#   lpr_stn      packed 3-channel BT.601 YUV crop, (x - 128) / 128
#   lpr_rec      packed 3-channel BT.601 YUV, rectified, (x - 128) / 128
# atc calibrates from picture files only, so the .npy sets are written out as
# PNG first, channels as they are (calpng.py).
set -euo pipefail
name=$1
case $name in
lpr_spotter) h=256 w=416 cal=spot aipp="nv12 416 256 1" ;;
lpr_stn)     h=70 w=130 cal=stn aipp="packed 130 70" ;;
lpr_rec)     h=64 w=128 cal=rec aipp="packed 128 64" ;;
*) echo "convert_lpr.sh: unknown model $name" >&2; exit 2 ;;
esac
work=/out/work/$name && rm -rf "$work" && mkdir -p "$work/cal" && cd "$work"
bash /src/scripts/aipp.sh $aipp > aipp.cfg
python3 /src/scripts/calpng.py "/out/lpr/cal/$cal" cal > cal.txt
for kind in device original; do
	extra=; [ $kind = original ] && extra=--save_original_model=true
	atc --framework=5 --model="/out/onnx/$name.onnx" --soc_version="$SOC" \
		--input_format=NCHW --input_shape="image:1,3,$h,$w" \
		--image_list="image:$work/cal.txt" --insert_op_conf=aipp.cfg \
		--compile_mode=0 --batch_num=1 --output="$name" $extra \
		> "log-$kind.txt" 2>&1 || { tail -30 "log-$kind.txt"; exit 1; }
done
cp "$name.om" "/out/$name.om"
cp "${name}_original.om" "/out/${name}_original.om"
