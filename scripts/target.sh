# Sourced: what $TARGET (the chip the models are compiled for) takes. Both run
# the same NPU engine ("v200") and the same toolchain, but atc's soc_version is
# mandatory and a model is for one of them:
#   cv610  Hi3516CV610 and Hi3516CV613, the default
#   cv608  Hi3516CV608
# SOC is atc's --soc_version, IMAGE the container that converts and simulates.
TARGET=${TARGET:-cv610}
case $TARGET in
cv610) SOC=Hi3516CV610 ;;
cv608) SOC=Hi3516CV608 ;;
*) echo "TARGET=$TARGET: cv610 or cv608" >&2; exit 2 ;;
esac
IMAGE=svpnpu-cann
export TARGET SOC
