#!/bin/bash
# in-sim.sh <out> <command...>: the PC simulator runs in the toolchain
# container too (scripts/svp.py), so this is in-sdk.sh by another name.
exec bash "$(dirname "$0")/in-sdk.sh" "$@"
