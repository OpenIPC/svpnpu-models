#!/bin/bash
# in-sdk.sh <out> <command...>: a command in the toolchain container (atc, the
# PC simulator and OpenCV), with this repository at /src and <out> at /out.
# $IMAGES, when set, is mounted at /images. Standard input is passed through.
src=$(cd "$(dirname "$0")/.." && pwd)
. "$src/scripts/target.sh"
out=$1; shift
exec docker run --rm -i -u "$(id -u):$(id -g)" -e HOME=/tmp -e TARGET -e SOC -w /tmp \
	${OMP_NUM_THREADS:+-e OMP_NUM_THREADS} \
	-v "$src:/src:ro" -v "$out:/out" ${IMAGES:+-v "$IMAGES:/images:ro"} "$IMAGE" "$@"
