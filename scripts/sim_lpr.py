# sim_lpr.py <model> <in-dir> <out-dir>: /out/<model>_original.om in the SDK's
# PC functional simulator (svp.py, byte for byte the Hi3516CV6xx NPU) on every
# uint8 .npy in <in-dir>. Runs inside the toolchain image.
#   lpr_spotter -> <id>.npz obb_s8 [8,32,52], obb_s16 [8,16,26]
#   lpr_stn     -> <id>.npy the 40 raw control-point outputs
#   lpr_rec     -> <id>.npz feat [256,256], proj [256,128]
# The spotter is given its window as the camera's NV12 (BT.709 full range);
# the other two their packed crops as majestic makes them.
import glob
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lpr import rgb_to_nv12  # noqa: E402
from svp import Model  # noqa: E402

name, src, out = sys.argv[1:4]
m = Model("/out/%s_original.om" % name)
os.makedirs(out, exist_ok=True)
for p in sorted(glob.glob(src + "/*.npy")):
    a = np.load(p).astype(np.uint8)
    if name == "lpr_spotter":
        y, uv = rgb_to_nv12(a)
        a = np.concatenate([y, uv.reshape(uv.shape[0], -1)])
    res = [o.astype(np.float32) for o in m(a.tobytes())]
    base = os.path.join(out, os.path.basename(p)[:-4])
    if name == "lpr_stn":
        np.save(base + ".npy", res[0].reshape(-1))
    elif name == "lpr_rec":
        # NCHW [1,C,1,W]: as the ONNX gives it, read across W
        np.savez(base + ".npz", feat=res[0][0, :, 0, :].T, proj=res[1][0, :, 0, :].T)
    else:
        # by size, not position: the SVP gives the stride-16 map first
        big, small = sorted((r[0] for r in res[:2]), key=lambda m: -m.shape[1])
        np.savez(base + ".npz", obb_s8=big, obb_s16=small)
