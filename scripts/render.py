# render.py <image-dir> <H> <W> [<shard> <shards>]
#
# The pictures of <image-dir> (*.jpg, sorted; every <shards>th from <shard>)
# as the camera gives them to the network (frame.rgb), written to standard
# output for sim.py: each a 32-byte name, space-padded, then H x W x 3 RGB
# bytes. Runs in the toolchain container, which has OpenCV, so the decoding
# and resizing are the same for every target.
import glob
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from frame import rgb  # noqa: E402

src, h, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
shard, shards = (int(sys.argv[4]), int(sys.argv[5])) if len(sys.argv) > 5 else (0, 1)
out = sys.stdout.buffer
for p in sorted(glob.glob(src + "/*.jpg"))[shard::shards]:
    name = os.path.basename(p)[:-4].encode()
    assert len(name) <= 32, p
    out.write(name.ljust(32))
    out.write(rgb(p, w, h).tobytes())
