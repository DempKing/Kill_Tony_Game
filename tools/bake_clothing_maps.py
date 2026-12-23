"""Bake each base body's rest-pose position into its UV space, so the clothing
shader can draw hems, plackets, plaid and pockets in body coordinates.
Usage: python3 tools/bake_clothing_maps.py   (from the repository root)

R = (x + 0.9) / 1.8, G = y / 1.8, B = (z + 0.25) / 0.5   (meters, T-pose)
"""
import json, os, struct
import numpy as np
from PIL import Image, ImageFilter

DIR = "assets/models/quaternius/characters"
SIZE = 512


def accessor(d, buf, i):
    a = d["accessors"][i]
    bv = d["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    dt = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]
    size = np.dtype(dt).itemsize * n
    stride = bv.get("byteStride", size)
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    rows = np.lib.stride_tricks.as_strided(
        np.frombuffer(buf, np.uint8, offset=off), (a["count"], size), (stride, 1))
    return np.ascontiguousarray(rows).view(dt).reshape(a["count"], n)


for g in ["Male", "Female"]:
    d = json.load(open(f"{DIR}/Superhero_{g}_FullBody.gltf"))
    buf = open(os.path.join(DIR, d["buffers"][0]["uri"]), "rb").read()
    prim = max((m["primitives"][0] for m in d["meshes"]),
               key=lambda p: d["accessors"][p["attributes"]["POSITION"]]["count"])
    pos = accessor(d, buf, prim["attributes"]["POSITION"]).astype(np.float64)
    uv = accessor(d, buf, prim["attributes"]["TEXCOORD_0"]).astype(np.float64) * SIZE
    idx = accessor(d, buf, prim["indices"]).reshape(-1, 3)
    enc = np.stack([(pos[:, 0] + 0.9) / 1.8, pos[:, 1] / 1.8, (pos[:, 2] + 0.25) / 0.5], 1).clip(0, 1)
    img = np.zeros((SIZE, SIZE, 3))
    hit = np.zeros((SIZE, SIZE), bool)
    for t in idx:
        a, b, c = uv[t]
        lo = np.floor(np.minimum(np.minimum(a, b), c)).astype(int).clip(0, SIZE - 1)
        hi = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int).clip(0, SIZE - 1)
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9:
            continue
        ys, xs = np.mgrid[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1]
        px, py = xs + 0.5 - a[0], ys + 0.5 - a[1]
        v = (px * (c[1] - a[1]) - (c[0] - a[0]) * py) / det
        w = ((b[0] - a[0]) * py - px * (b[1] - a[1])) / det
        m = (v >= -0.02) & (w >= -0.02) & (v + w <= 1.02)
        if m.any():
            v, w = v[m][:, None], w[m][:, None]
            img[ys[m], xs[m]] = enc[t[0]] * (1 - v - w) + enc[t[1]] * v + enc[t[2]] * w
            hit[ys[m], xs[m]] = True
    for _ in range(6):                      # grow past UV seams
        for dy, dx in [(0, 1), (0, -1), (1, 0), (-1, 0)]:
            sh, si = np.roll(hit, (dy, dx), (0, 1)), np.roll(img, (dy, dx), (0, 1))
            new = sh & ~hit
            img[new] = si[new]
            hit |= sh
    # The median drops stray texels from tiny overlapping islands.
    Image.fromarray((img * 255 + 0.5).astype(np.uint8)).filter(ImageFilter.MedianFilter(5)).save(f"{DIR}/T_{g}_BodyPos.png")
    print(g, "ok", hit.mean())
