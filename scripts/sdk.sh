#!/bin/bash
# sdk.sh <SVP_PC.rar> <docker-dir>: puts the CANN toolkit installer from the
# Hi3516CV610 SDK's SVP_PC.rar (SVP_NNN_PC V5.0.2.3, CANN 6.10.T06.020.B023)
# where docker/Dockerfile installs it from, hash-checked.
#
# The toolkit is Huawei's, handed out with the SDK, and is not in this
# repository or its releases; the release runner has it.
set -euo pipefail
sha=2b9ebdb6ef80acfc293480a65de3543299afb5109b2c154b28b57e2237bfb10a
run=Ascend-cann-toolkit_6.10.t06spc020b023_linux.x86_64.run
echo "$sha  $1" | sha256sum -c --quiet
[ -f "$2/$run" ] && exit 0
tmp=$(mktemp -d)
trap 'rm -rf "${tmp:?}"' EXIT
unrar p -inul "$1" SVP_PC/SVP_NNN_PC_V5.0.2.3.tgz |
	tar xz -C "$tmp" "SVP_NNN_PC_V5.0.2.3/CANN/$run"
mv "$tmp/SVP_NNN_PC_V5.0.2.3/CANN/$run" "$2/$run"
