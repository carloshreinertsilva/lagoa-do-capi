"""Blender: tira o retrato do modelo em repouso (repouso.png). Se já houver
fluxo.npy, antes empurra os vértices no plano da câmera para cair em cima da
pintura e grava verts.npy.

    blender -b --factory-startup --python-use-system-env -P alinha_modelo.py -- PASTA MODELO.fbx
"""
import os

from comum import *  # noqa: F403

arm, malha = importa(ARGS[1])
ceu(0.9)
camera()
bpy.context.scene.cycles.samples = 32
if os.path.exists(PASTA + "fluxo.npy"):
    f = np.load(PASTA + "fluxo.npy")  # com margem de 100 px
    v = le_mundo(malha)
    p = projeta(v) + 100
    x, y = np.clip(p[:, 0], 0, f.shape[1] - 2), np.clip(p[:, 1], 0, f.shape[0] - 2)
    xi, yi = x.astype(int), y.astype(int)
    a, b = (x - xi)[:, None], (y - yi)[:, None]
    d = (f[yi, xi] * (1 - a) + f[yi, xi + 1] * a) * (1 - b)
    d += (f[yi + 1, xi] * (1 - a) + f[yi + 1, xi + 1] * a) * b
    z = (v[:, 1] - OLHO[1]) / FOCO
    v[:, 0] += d[:, 0] * z
    v[:, 2] -= d[:, 1] * z
    np.save(PASTA + "verts.npy", v)
    poe_mundo(malha, v)
tira("repouso.png")
