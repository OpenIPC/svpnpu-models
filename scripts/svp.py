# svp.py: an .om in the SVP_NNN PC functional simulator (libfuncsim.so), whose
# outputs are byte for byte the Hi3516CV6xx NPU's (checked on a CV608). It
# speaks the same svp_acl API as the camera, through ctypes, so a model loads
# once and frames go through it in memory. Runs inside the toolchain image.
#
#   m = Model("/out/yolov8n_original.om")
#   outs = m(nv12_bytes)  # every output, float32, its padding cut off
import ctypes as C
import os

import numpy as np

_lib = C.CDLL(os.path.join(os.environ["CANN"], "toolkit/tools/sim/lib/libfuncsim.so"))
_MAX_DIMS = 128  # SVP_ACL_MAX_DIM_CNT
_NAME = 128      # SVP_ACL_MAX_TENSOR_NAME_LEN


class _Dims(C.Structure):
    _fields_ = [("name", C.c_char * _NAME), ("dim_count", C.c_size_t),
                ("dims", C.c_int64 * _MAX_DIMS)]


def _fn(name, res, *args):
    f = getattr(_lib, name)
    f.restype, f.argtypes = res, list(args)
    return f


_init = _fn("svp_acl_init", C.c_int, C.c_char_p)
_set_device = _fn("svp_acl_rt_set_device", C.c_int, C.c_int32)
_ctx = _fn("svp_acl_rt_create_context", C.c_int, C.POINTER(C.c_void_p), C.c_int32)
_malloc = _fn("svp_acl_rt_malloc", C.c_int, C.POINTER(C.c_void_p), C.c_size_t, C.c_int)
_load = _fn("svp_acl_mdl_load_from_mem", C.c_int, C.c_void_p, C.c_size_t, C.POINTER(C.c_uint32))
_desc_new = _fn("svp_acl_mdl_create_desc", C.c_void_p)
_desc = _fn("svp_acl_mdl_get_desc", C.c_int, C.c_void_p, C.c_uint32)
_n_in = _fn("svp_acl_mdl_get_num_inputs", C.c_size_t, C.c_void_p)
_n_out = _fn("svp_acl_mdl_get_num_outputs", C.c_size_t, C.c_void_p)
_in_size = _fn("svp_acl_mdl_get_input_size_by_index", C.c_size_t, C.c_void_p, C.c_size_t)
_out_size = _fn("svp_acl_mdl_get_output_size_by_index", C.c_size_t, C.c_void_p, C.c_size_t)
_in_stride = _fn("svp_acl_mdl_get_input_default_stride", C.c_size_t, C.c_void_p, C.c_size_t)
_out_stride = _fn("svp_acl_mdl_get_output_default_stride", C.c_size_t, C.c_void_p, C.c_size_t)
_in_dims = _fn("svp_acl_mdl_get_input_dims", C.c_int, C.c_void_p, C.c_size_t, C.POINTER(_Dims))
_out_dims = _fn("svp_acl_mdl_get_output_dims", C.c_int, C.c_void_p, C.c_size_t, C.POINTER(_Dims))
_out_type = _fn("svp_acl_mdl_get_output_data_type", C.c_int, C.c_void_p, C.c_size_t)
_ds_new = _fn("svp_acl_mdl_create_dataset", C.c_void_p)
_buf_new = _fn("svp_acl_create_data_buffer", C.c_void_p, C.c_void_p, C.c_size_t, C.c_size_t)
_ds_add = _fn("svp_acl_mdl_add_dataset_buffer", C.c_int, C.c_void_p, C.c_void_p)
_execute = _fn("svp_acl_mdl_execute", C.c_int, C.c_uint32, C.c_void_p, C.c_void_p)

_DTYPE = {0: np.float32, 1: np.float16, 2: np.int8, 3: np.int32, 4: np.uint8,
          6: np.int16, 7: np.uint16}
_up = False


def _check(r, what):
    if r:
        raise RuntimeError(f"{what}: svp_acl error {r}")


def _dims(fn, d, i):
    x = _Dims()
    _check(fn(d, i, C.byref(x)), "dims")
    return [x.dims[k] for k in range(x.dim_count)]


class Model:
    def __init__(self, path):
        global _up
        if not _up:
            _check(_init(None), "init")
            _check(_set_device(0), "set_device")
            ctx = C.c_void_p()
            _check(_ctx(C.byref(ctx), 0), "context")
            _up = True
        blob = open(path, "rb").read()
        p = C.c_void_p()
        _check(_malloc(C.byref(p), len(blob), 2), "malloc model")
        C.memmove(p, blob, len(blob))
        self.id = C.c_uint32()
        _check(_load(p, len(blob), C.byref(self.id)), "load " + path)
        self.d = _desc_new()
        _check(_desc(self.d, self.id), "desc")
        self.ins, self.outs = self._dataset(False), self._dataset(True)

    def _dataset(self, out):
        n = (_n_out if out else _n_in)(self.d)
        ds, bufs = _ds_new(), []
        for i in range(n):
            size = (_out_size if out else _in_size)(self.d, i)
            stride = (_out_stride if out else _in_stride)(self.d, i)
            p = C.c_void_p()
            _check(_malloc(C.byref(p), size, 2), "malloc")
            C.memset(p, 0, size)
            _check(_ds_add(ds, _buf_new(p, size, stride)), "dataset")
            dims = _dims(_out_dims if out else _in_dims, self.d, i)
            dtype = _DTYPE[_out_type(self.d, i)] if out else np.uint8
            bufs.append((p, size, stride, dims, dtype))
        return ds, bufs

    def __call__(self, data):
        """Input 0 from bytes laid out densely, row by row; every output as
        an array of its dims with each row's stride padding cut off."""
        p, size, stride, dims, _ = self.ins[1][0]
        data = bytes(data)
        # The buffer's rows, not the network's: NV12 has height x 1.5 of
        # them, a packed picture height, each 3 x width bytes.
        rows = size // stride
        w = len(data) // rows
        if stride == w:
            C.memmove(p, data, min(len(data), size))
        else:
            for y in range(rows):
                C.memmove(p.value + y * stride, data[y * w:(y + 1) * w], w)
        _check(_execute(self.id.value, self.ins[0], self.outs[0]), "execute")
        outs = []
        for p, size, stride, dims, dtype in self.outs[1]:
            raw = np.ctypeslib.as_array(C.cast(p, C.POINTER(C.c_uint8)), (size,)).copy()
            a = raw.view(dtype)
            w = dims[-1]
            per_row = stride // np.dtype(dtype).itemsize
            rows = a.size // per_row
            outs.append(a.reshape(rows, per_row)[:, :w].reshape(dims))
        return outs
