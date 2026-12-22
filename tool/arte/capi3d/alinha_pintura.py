"""Mede quanto cada ponto de repouso.png precisa andar para casar com a
pintura feliz.webp e grava fluxo.npy. Rode da raiz do repositório.

    python tool/arte/capi3d/alinha_pintura.py PASTA
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.interpolate import RBFInterpolator

PASTA, M = sys.argv[1] + "/", 100


def canais(arq):
    """Brilho com contraste local igualado, e a silhueta."""
    im = np.asarray(Image.open(arq).convert("RGBA"), float) / 255
    im = np.pad(im, ((M, M), (M, M), (0, 0)))
    a = nd.gaussian_filter(im[..., 3], 1.2)
    b = im[..., :3] @ [0.3, 0.6, 0.1] * im[..., 3] + (1 - im[..., 3]) * 0.5
    m = nd.gaussian_filter(b, 14)
    s = np.sqrt(nd.gaussian_filter((b - m) ** 2, 14) + 2e-3)
    return np.stack([nd.gaussian_filter((b - m) / s, 1.0), a * 3], -1)


pint, ret = canais("assets/capi/feliz.webp"), canais(PASTA + "repouso.png")
H, W = pint.shape[:2]
yy, xx = np.mgrid[0:H, 0:W].astype(float)
f = np.zeros((H, W, 2))
# Casamento de blocos, do grosso ao fino.
for bloco, busca, passo, suave in ((60, 24, 24, 30), (44, 14, 18, 12), (32, 8, 14, 4), (26, 5, 12, 2)):
    pw = np.stack([nd.map_coordinates(pint[..., k], [yy + f[..., 1], xx + f[..., 0]], order=1) for k in (0, 1)], -1)
    h, s, pts, ds = bloco // 2, busca, [], []
    longe = np.arange(-s, s + 1) ** 2
    pena = 0.0008 * np.add.outer(longe, longe) * (8 / s) ** 2
    for y in range(M, H - M, passo):
        for x in range(M - 10, W - M + 10, passo):
            t = ret[y - h : y + h, x - h : x + h]
            if t[..., 1].max() < 0.5 or t.std((0, 1)).max() < 0.15:
                continue
            c = pena.copy()
            for dy in range(-s, s + 1):
                for dx in range(-s, s + 1):
                    c[dy + s, dx + s] += ((pw[y - h + dy : y + h + dy, x - h + dx : x + h + dx] - t) ** 2).mean()
            j, i = np.unravel_index(c.argmin(), c.shape)
            if 0 < j < 2 * s and 0 < i < 2 * s:
                sj = (c[j - 1, i] - c[j + 1, i]) / (2 * (c[j - 1, i] + c[j + 1, i] - 2 * c[j, i]) + 1e-9)
                si = (c[j, i - 1] - c[j, i + 1]) / (2 * (c[j, i - 1] + c[j, i + 1] - 2 * c[j, i]) + 1e-9)
                pts.append((x, y))
                ds.append((i - s + si, j - s + sj))
    pts, ds = np.array(pts, float), np.array(ds)
    # Fora quem discorda da mediana dos vizinhos.
    perto = np.argsort(np.linalg.norm(pts[:, None] - pts[None], axis=-1), 1)[:, :9]
    ok = np.linalg.norm(ds - np.median(ds[perto], 1), axis=1) < max(2, s / 5)
    print(f"blocos de {bloco}: {ok.sum()} de {len(pts)}, mediana {np.median(abs(ds), 0).round(2)}")
    g = RBFInterpolator(pts[ok] / 100, ds[ok], kernel="thin_plate_spline", smoothing=suave / 10, neighbors=80)
    gy, gx = np.mgrid[0 : H + 15 : 16, 0 : W + 15 : 16]
    v = g(np.stack([gx.ravel(), gy.ravel()], -1) / 100.0).reshape(*gx.shape, 2)
    df = np.stack([nd.map_coordinates(v[..., k], [yy / 16, xx / 16], order=1) for k in (0, 1)], -1)
    onde = [yy + df[..., 1], xx + df[..., 0]]
    f = df + np.stack([nd.map_coordinates(f[..., k], onde, order=1, mode="nearest") for k in (0, 1)], -1)
np.save(PASTA + "fluxo.npy", f)
