#!/bin/bash
# aipp.sh nv12 <W> <H> <scale>  |  aipp.sh packed <W> <H>
#
# The AIPP stage atc puts in front of a network, as this atc reads it
# (measured in the simulator with an identity network, README):
#   nv12    the camera's NV12, BT.709 full range, to RGB times <scale>. The
#           matrix is Q10 and its rows land in reverse channel order, so the
#           B row comes first.
#   packed  a packed 3-channel picture passed through as it is, each channel
#           (x - 128) / 128: the plate crops majestic makes, BT.601 YUV.
set -euo pipefail
case $1 in
nv12)
	cat <<EOF
aipp_op {
related_input_rank : 0
aipp_mode : static
input_format : YUV420SP
src_image_size_w : $2
src_image_size_h : $3
csc_switch : true
matrix_r0c0 : 1024
matrix_r0c1 : 1900
matrix_r0c2 : 0
matrix_r1c0 : 1024
matrix_r1c1 : -192
matrix_r1c2 : -479
matrix_r2c0 : 1024
matrix_r2c1 : 0
matrix_r2c2 : 1613
input_bias_0 : 0
input_bias_1 : 128
input_bias_2 : 128
model_format : RGB
var_reci_chn_0 : $4
var_reci_chn_1 : $4
var_reci_chn_2 : $4
}
EOF
	;;
packed)
	cat <<EOF
aipp_op {
related_input_rank : 0
aipp_mode : static
input_format : RGB_PACKAGE
src_image_size_w : $2
src_image_size_h : $3
model_format : RGB
mean_chn_0 : 128
mean_chn_1 : 128
mean_chn_2 : 128
var_reci_chn_0 : 0.0078125
var_reci_chn_1 : 0.0078125
var_reci_chn_2 : 0.0078125
}
EOF
	;;
*) echo "aipp.sh: nv12 or packed" >&2; exit 2 ;;
esac
