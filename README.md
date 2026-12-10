# svpnpu-models

Object detectors and licence-plate networks compiled for the NPU of
HiSilicon's Hi3516CV610, CV613 and CV608 (the SVP NPU the SDK drives through
`svp_acl`), for majestic's object detection on OpenIPC firmware. A model runs
on one chip's NPU only: the CV610's are the `cv610-vN` releases, which the
CV613 runs too, and the CV608's are `cv608-vN`, with the same files.

| model | input | classes | NPU time on a CV608 |
|---|---|---|---|
| `yolov8n.om` | 640x384 NV12 | person, bicycle, car, motorcycle, bus, truck, cat, dog | 86.3 ms |
| `pvdn.om` | 640x352 NV12 | person, vehicle | 74.7 ms |

They are compiled from the checkpoints of
[OpenIPC/xmnpu-models](https://github.com/OpenIPC/xmnpu-models), which trains
them, and scored the same way; `export.py`, `operating_points.py`,
`images.txt` and `fetch.sh` are that repository's, at `902b00b`. The layout
of this repository is OpenIPC/sgsnpu-models', which compiles the same models
for SigmaStar's IPUs.

Each model is exported without its decode/NMS head: one NV12 picture in, and
six outputs, a 64-channel DFL box map and a class map per stride (8, 16, 32).
The NPU computes in int8 and hands the maps back as float32, NCHW, each row
padded to the stride `svp_acl` reports. Decoding is the consumer's job.
`<model>.json` beside a model names its class channels and the presets'
thresholds, as xmnpu-models' README describes.

## The NV12 input

The conversion from NV12 is the model's own AIPP stage, compiled in by ATC
(`scripts/aipp.sh`), so the camera hands the NPU its VPSS frame as it is.
The VPSS writes BT.709 full range. Two things about this ATC are not what its
documentation suggests, and both were measured with an identity convolution
in the simulator:

- the colour matrix is in Q10 (1024 is 1.0), and its rows land in the
  network's channels in reverse: the first row makes blue;
- with `csc_switch` off it still converts, as BT.601 limited range.

With an RGB-order matrix the detector saw people as animals (class map
correlation against FP32 0.83); with the rows reversed, 0.99.

## Licence plates

| file | input | what |
|---|---|---|
| `lpr-world-v2.json` | | the model's manifest: its name, its files, the alphabet, each country's plate formats and the countries' codes |
| `lpr-spotter-v13b.om` | 416x256 NV12 | finds plates as oriented boxes (stride 8 and 16) |
| `lpr-world-v2-stn.om` | 130x70, packed | the 20 control points that straighten a plate |
| `lpr-world-v2-rec.om` | 128x64, packed | the recognizer's features and their attention projection |
| `lpr-world-v2-dec.bin` | | the attention decoder, float32, run on the CPU |
| `lpr-world-v2-region.bin` | | the country head: which country a plate is from, float32, on the CPU |

For majestic's licence-plate reading (its `lpr` settings). The networks are
sgsnpu-models' (`lpr-world-v2-onnx.tar.gz` in `sources.txt`), which describes them
(from v2, one model for several countries' plates, which also says a plate's
country; a model is a set of files named after it, and majestic reads its
manifest, `lpr-world-v2.json`, and the files that names; v1 shipped one
Russian model under fixed names, `lpr_rec.om` and the rest):
a recognizer that does not run on an NPU whole comes as three parts, with the
spline, the sampling and the decoder run by majestic on the CPU
(`scripts/lpr.py` is the same arithmetic in numpy). The packed inputs are the
three bytes a pixel majestic makes, passed through as they are
(`aipp.sh packed`). ATC refuses the recognizer as exported (its convolutions
take their weights through `Identity` nodes), so `scripts/lpr.sh` runs
onnxsim on all three first; the graph computes the same.

On the CV608, v1's three took 42.7 ms of NPU a plate (spotter, STN and
recognizer: 19.8, 0.6 and 20.2 ms). `lpr_eval.md` in a release is int8
against FP32 on synthetic plates; on the CV608's build, the spotter finds
188 of the 194 plates FP32 finds, and the recognizer reads the same text on
97 of the 103 FP32 reads right.

## The simulator, and the chip

ATC compiles each model twice: `<model>.om` for the chip and, with
`--save_original_model`, `<model>_original.om` for the SDK's functional
simulator (`libfuncsim.so`), which `scripts/svp.py` drives through ctypes.
The simulator gives the chip's outputs byte for byte: 17 of 17 tensors over
the five networks, on a CV608. Only the chip's file is published.

## What each model is: the `"model"` block

Every model's `.json` (`lpr-spotter-v13b.json`, and for the plate
recognizer its manifest, `lpr-world-v2.json`) has a `"model"` block, as in sgsnpu-models, so a program can
handle the model's results knowing only that block:

```json
"model": {
 "name": "yolov8n", "rev": 1, "output": "boxes",
 "labels": ["person", "bicycle", "car", "motorcycle", "bus", "truck", "cat", "dog"],
 "input": {"w": 640, "h": 384, "format": "nv12"},
 "uncertain": {"person": [0.05, 0.25], "car": [0.06, 0.24], "...": []},
 "files": {"yolov8n.om": "<sha256>"}
}
```

- `output`: what a result is: `boxes`, `quads` (oriented boxes), `text`
  (with `charset`), `classes` or `mask`.
- `labels`: the model's own output channels, in order.
- `uncertain`: the score range a result is doubtful in; for a detector, from
  the `catchEverything` threshold to the `fewerFalseAlarms` one, per label.
- `files` with their sha256 identify exactly which model gave a result.
- `rev` goes up whenever one of its files changes.

`manifests.json` holds what is written by hand; `scripts/manifest.py` adds
the hashes at release time.

## Releases

Only the `release` workflow publishes, never a workstation. A release carries
the models, their `.json`, `SHA256SUMS`, `eval.md` (int8 against FP32 on
held-out images; a model that loses a detection at 0.5 fails the release),
`lpr_eval.md` and `points.md` (what each preset achieves on COCO val2017).
The int8 side of all three is the vendor's simulator.

## Building

    pip install -r requirements-export.txt                # Python 3.11
    TARGET=cv610 bash scripts/build.sh <SVP_PC.rar> out   # needs Docker
    TARGET=cv610 bash scripts/points.sh out <val2017> <instances_val2017.json>

with `TARGET=cv608` for the CV608, into its own out directory. The compiler
and simulator are HiSilicon's SVP_NNN_PC V5.0.2.3 (CANN 6.10.T06.020.B023),
from `SVP_PC.rar` in the Hi3516CV610 SDK. It is confidential, is not in this
repository and cannot be had from it; `scripts/sdk.sh` pins its hash and
`docker/` builds the image it runs in. Everything else is pinned here.

## License

AGPL-3.0, as the Ultralytics YOLOv8 weights the detectors are compiled
from; the licence-plate models are under the same licence.
