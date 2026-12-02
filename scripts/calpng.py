# calpng.py <npy-dir> <png-dir>: each uint8 H x W x 3 .npy as a PNG with its
# channels as they are, and the list of them on standard output, for atc's
# --image_list (which takes picture files, not arrays).
import glob
import os
import sys

import numpy as np
from PIL import Image

src, dst = sys.argv[1:3]
os.makedirs(dst, exist_ok=True)
for p in sorted(glob.glob(src + "/*.npy")):
    out = os.path.abspath(os.path.join(dst, os.path.basename(p)[:-4] + ".png"))
    Image.fromarray(np.load(p).astype(np.uint8), "RGB").save(out)
    print(out)
