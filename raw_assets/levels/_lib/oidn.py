"""Open Image Denoise for baked lightmaps, called straight through ctypes.

Blender ships the library, but its compositor node wants a GPU context that a
background session doesn't have. The denoiser only needs the pixels. It sees
one atlas with many islands, so call `clean` on an image whose empty texels
were already grown over (bake.dilate): the network then has no black borders
to smear in.
"""
import ctypes as ct
import glob
import os

import numpy as np

_FLOAT3 = 3
_lib = None


def _load():
    global _lib
    if _lib is None:
        import bpy
        # beside the Blender binary, or in the bpy package a few folders over the module
        at, found = os.path.dirname(bpy.app.binary_path or bpy.__file__), []
        while not found and os.path.dirname(at) != at:
            found = sorted(glob.glob(os.path.join(at, "lib", "libOpenImageDenoise.so*")))
            at = os.path.dirname(at)
        if not found:
            raise RuntimeError("OpenImageDenoise isn't in this Blender")
        for dep in ("libtbb.so*", "libtbb.so.12*"):
            for p in glob.glob(os.path.join(os.path.dirname(found[0]), dep)):
                ct.CDLL(p, mode=ct.RTLD_GLOBAL)
        lib = ct.CDLL(found[0], mode=ct.RTLD_GLOBAL)
        for name in ("oidnNewDevice", "oidnNewFilter", "oidnNewBuffer", "oidnGetBufferData"):
            getattr(lib, name).restype = ct.c_void_p
        lib.oidnNewDevice.argtypes = [ct.c_int]
        lib.oidnCommitDevice.argtypes = [ct.c_void_p]
        lib.oidnNewFilter.argtypes = [ct.c_void_p, ct.c_char_p]
        lib.oidnNewBuffer.argtypes = [ct.c_void_p, ct.c_size_t]
        lib.oidnGetBufferData.argtypes = [ct.c_void_p]
        lib.oidnSetFilterImage.argtypes = [ct.c_void_p, ct.c_char_p, ct.c_void_p, ct.c_int, ct.c_size_t, ct.c_size_t,
                                           ct.c_size_t, ct.c_size_t, ct.c_size_t]
        lib.oidnSetFilterBool.argtypes = [ct.c_void_p, ct.c_char_p, ct.c_bool]
        lib.oidnSetFilterInt.argtypes = [ct.c_void_p, ct.c_char_p, ct.c_int]
        for name in ("oidnCommitFilter", "oidnExecuteFilter"):
            getattr(lib, name).argtypes = [ct.c_void_p]
        for name in ("oidnReleaseFilter", "oidnReleaseBuffer", "oidnReleaseDevice"):
            getattr(lib, name).argtypes = [ct.c_void_p]
            getattr(lib, name).restype = None
        lib.oidnGetDeviceError.argtypes = [ct.c_void_p, ct.POINTER(ct.c_char_p)]
        lib.oidnGetDeviceError.restype = ct.c_int
        _lib = lib
    return _lib


def _check(lib, dev):
    msg = ct.c_char_p()
    if lib.oidnGetDeviceError(dev, ct.byref(msg)):
        raise RuntimeError("OIDN: %s" % (msg.value or b"").decode())


def clean(rgb, max_memory_mb=1200):
    """Denoises linear HDR light (H x W x 3 float32). Returns a new array."""
    lib = _load()
    h, w = rgb.shape[:2]
    dev = lib.oidnNewDevice(1)  # CPU
    lib.oidnCommitDevice(dev)
    _check(lib, dev)
    size = h * w * 12
    src = lib.oidnNewBuffer(dev, size)
    dst = lib.oidnNewBuffer(dev, size)
    ct.memmove(lib.oidnGetBufferData(src), np.ascontiguousarray(rgb, np.float32).ctypes.data, size)
    f = lib.oidnNewFilter(dev, b"RT")
    lib.oidnSetFilterImage(f, b"color", src, _FLOAT3, w, h, 0, 0, 0)
    lib.oidnSetFilterImage(f, b"output", dst, _FLOAT3, w, h, 0, 0, 0)
    lib.oidnSetFilterBool(f, b"hdr", True)
    lib.oidnSetFilterInt(f, b"maxMemoryMB", max_memory_mb)
    lib.oidnCommitFilter(f)
    _check(lib, dev)
    lib.oidnExecuteFilter(f)
    _check(lib, dev)
    out = np.empty((h, w, 3), np.float32)
    ct.memmove(out.ctypes.data, lib.oidnGetBufferData(dst), size)
    # gigabytes a call if they're left
    lib.oidnReleaseFilter(f)
    lib.oidnReleaseBuffer(src)
    lib.oidnReleaseBuffer(dst)
    lib.oidnReleaseDevice(dev)
    return out
