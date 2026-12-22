"""Os rostos dos gestos: a pintura feliz.webp com outras pálpebras, bocas e
sobrancelhas. Rode da raiz do repositório; grava PASTA/rosto_<nome>.png.

    python tool/arte/capi3d/rostos.py PASTA

As pálpebras e a íris vêm das camadas de olhos_capi.py, do mesmo jeito que o
jogo as desenha. A boca aberta vem da comemora.webp, a preocupada e as
sobrancelhas da triste.webp, e o "o" e o sorriso fechado são desenhados aqui.
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

W, H, MARGEM = 616, 720, 120
CELW, CELH = 112, 128
ORIGENS = [(117, 94), (386, 94)]
CAIXAS = [(141, 120, 205, 197), (411, 120, 473, 196)]
PASSO = (9, 7)
yy, xx = np.mgrid[0:H, 0:W].astype(float)

ROSTOS = dict(
    feliz={},
    pisca=dict(palp=0.5, riso=1),
    grande=dict(boca="grande"),
    grande_meio=dict(boca="grande", palp=0.55, riso=1),
    grande_riso=dict(boca="grande", palp=1, riso=1),
    o=dict(boca="o", iris=0.9),
    O=dict(boca="O", iris=0.8),
    duvida_o=dict(boca="o", olhar=(0.75, -0.8), sob=1),
    torce=dict(olhar=(0.35, -1), sob=1),
    torce_riso=dict(boca="grande", olhar=(0.35, -1), sob=1),
    nervo0=dict(boca="triste", sob=1, iris=0.95),
    nervo=dict(boca="triste", sob=1, olhar=(-0.3, -1), iris=0.86),
    boc1=dict(boca="bocejo1", palp=0.5),
    boc2=dict(boca="bocejo", palp=1),
    boc3=dict(boca="bocejo1", palp=1),
    dorme=dict(boca="fechada", palp=1),
    dorme_meio=dict(boca="fechada", palp=0.5),
    triste0=dict(boca="triste", sob=1),
    triste_meio=dict(boca="triste", sob=1, palp=0.4),
    triste_fecha=dict(boca="triste", sob=1, palp=1),
)


def abre(nome):
    return Image.open(f"assets/capi/{nome}.webp").convert("RGBA")


def cor(im):
    return np.asarray(im, float)[..., :3]


def imagem(a):
    return Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert("RGBA")


def degrau(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def elipse(cx, cy, rx, ry, pena):
    return 1 - degrau(1 - pena, 1, np.hypot((xx - cx) / rx, (yy - cy) / ry))


def leva(im, k, dx, dy):
    """Põe outra pintura no lugar desta: ponto * k + d."""
    return cor(im.transform((W, H), Image.AFFINE, (1 / k, 0, -dx / k, 0, 1 / k, -dy / k), Image.BICUBIC))


def cola(fundo, outra, m):
    """Cola casando a cor na beira da máscara."""
    beira = (m > 0.05) & (m < 0.6)
    m3 = m[..., None]
    return fundo * (1 - m3) + (outra + (fundo - outra)[beira].mean(0)) * m3


def sem_boca(b):
    fura = elipse(308, 361, 64, 30, 0.02) > 0
    b = b.copy()
    b[fura] = b[~fura & (elipse(308, 361, 75, 40, 0.01) > 0)].mean(0)
    corte = (slice(310, 410), slice(220, 396))
    u, z = b[corte], fura[corte]
    for _ in range(2500):
        a = (np.roll(u, 1, 0) + np.roll(u, -1, 0) + np.roll(u, 1, 1) + np.roll(u, -1, 1)) / 4
        u[z] = a[z]
    return b


def boca_o(lisa, rx, ry, cy, cx=308):
    s, lado = 3, 600
    c = lado / 2

    def oval(d, y, a, b, tinta):
        d.ellipse((c - a * s, y - b * s, c + a * s, y + b * s), fill=tinta)

    o = Image.new("RGBA", (lado, lado))
    d = ImageDraw.Draw(o)
    oval(d, c, rx + 3.5, ry + 3.5, (92, 52, 44, 255))
    oval(d, c, rx, ry, (48, 18, 18, 255))
    dentro = Image.new("L", (lado, lado))
    oval(ImageDraw.Draw(dentro), c, rx, ry, 255)
    g = Image.new("RGBA", (lado, lado))
    d = ImageDraw.Draw(g)
    oval(d, c + ry * 0.835 * s, rx * 0.72, ry * 0.515, (196, 92, 88, 255))
    oval(d, c + ry * 0.685 * s, rx * 0.5, ry * 0.265, (214, 116, 108, 255))
    tw, th = min(17, rx * 0.62), min(17, ry * 0.62)
    for q in (-1, 1):
        x0, x1 = c + (q * tw / 2 - tw / 2 + 0.5) * s, c + (q * tw / 2 + tw / 2 - 0.5) * s
        d.rounded_rectangle((x0, c - (ry + 4) * s, x1, c - (ry - th) * s), 4 * s, fill=(236, 230, 226, 255))
    g.putalpha(Image.composite(g.getchannel("A"), Image.new("L", (lado, lado)), dentro))
    o.alpha_composite(g)
    a = np.asarray(o.resize((200, 200), Image.LANCZOS), float).copy()
    a[..., :3] = nd.gaussian_filter(a[..., :3], (1.6, 1.6, 0))
    sombra = elipse(cx, cy + 4, rx + 16, ry + 16, 0.55) * 0.22
    b = imagem(lisa * (1 - sombra[..., None]))
    b.alpha_composite(Image.fromarray(a.astype(np.uint8), "RGBA"), (cx - 100, cy - 100))
    return cor(b)


def boca_fechada(lisa):
    s, tinta = 4, (70, 34, 30, 255)
    o = Image.new("RGBA", (308 * s, 300 * s))
    d = ImageDraw.Draw(o)
    pts = [((154 + q * 56) * s, (97 + 20 * (1 - q * q) - 6 * abs(q) ** 6) * s) for q in np.linspace(-1, 1, 60)]
    d.line(pts, fill=tinta, width=5 * s, joint="curve")
    for x, y in (pts[0], pts[-1]):
        d.ellipse((x - 2.5 * s, y - 2.5 * s, x + 2.5 * s, y + 2.5 * s), fill=tinta)
    b = imagem(lisa)
    b.alpha_composite(o.resize((308, 300), Image.LANCZOS), (154, 240))
    return cor(b)


def palpebra(im, celula, x, y, q, k, riso):
    """O mesmo desenho de `_palpebra` em capi_reativo.dart."""
    s, w, h = 4, q[2] - q[0], q[3] - q[1]
    cx, cy = (q[0] + q[2]) / 2, (q[1] + q[3]) / 2

    def mis(a, b, t):
        return a + (b - a) * t

    fecha = q[1] + h * 0.66
    cima, baixo = mis(q[1], fecha, k), mis(q[3] + 8, fecha, k * k)
    arco = h * mis(-0.16, mis(0.17, -0.30, riso), k**3)
    v = max(-1, min(1, (cima - cy) / (h / 2)))
    meia = w / 2 * max(0.45, math.sqrt(1 - v * v))
    x0, x1, yp, yc = cx - meia, cx + meia, cima - arco * 0.5, cima + arco * 1.5
    curva = [
        (mis(mis(x0, cx, t), mis(cx, x1, t), t), mis(mis(yp, yc, t), mis(yc, yp, t), t)) for t in np.linspace(0, 1, 40)
    ]

    def pos(a, b):
        return (a - x) * s, (b - y) * s

    m = Image.new("L", (CELW * s, CELH * s))
    d = ImageDraw.Draw(m)
    d.polygon(
        [pos(x, y), pos(x + CELW, y), pos(x + CELW, yp), *[pos(*c) for c in curva[::-1]], pos(x, yp)], fill=255
    )
    if k > 0.05:
        e = baixo - cima
        meio = [pos(a, b + e) for a, b in curva]
        d.polygon([pos(x, y + CELH), pos(x, yp + e), *meio, pos(x + CELW, yp + e), pos(x + CELW, y + CELH)], fill=255)
    a = np.asarray(celula.getchannel("A"), float) * np.asarray(m.resize((CELW, CELH), Image.LANCZOS), float) / 255
    celula = celula.copy()
    celula.putalpha(Image.fromarray(a.astype(np.uint8)))
    im.alpha_composite(celula, (x, y))
    cilio = Image.new("RGBA", (CELW * s, CELH * s), (42, 20, 16, 0))
    d = ImageDraw.Draw(cilio)
    tinta, g = (42, 20, 16, int(255 * min(1, k * 5))), h * 0.1 * s
    pts = [pos(*c) for c in curva]
    d.line(pts, fill=tinta, width=round(g), joint="curve")
    for a, b in (pts[0], pts[-1]):
        d.ellipse((a - g / 2, b - g / 2, a + g / 2, b + g / 2), fill=tinta)
    im.alpha_composite(cilio.resize((CELW, CELH), Image.LANCZOS), (x, y))


class Pinturas:
    def __init__(self):
        self.feliz, self.olhos = abre("feliz"), abre("olhos_feliz")
        f, k = cor(self.feliz), 100 / 88
        self.triste = leva(abre("triste"), 1, 66, -1)
        aberta = leva(abre("comemora"), k, 307 - 350 * k, 236 - 177 * k)
        baixo = degrau(262, 285, yy)
        triste = cola(f, self.triste, elipse(308, 334, 116, 82, 0.13) * baixo)
        lisa = sem_boca(triste)
        self.bocas = dict(
            feliz=f,
            triste=triste,
            grande=cola(f, aberta, elipse(308, 336, 112, 88, 0.2) * baixo),
            fechada=boca_fechada(lisa),
            o=boca_o(lisa, 21, 24, 350),
            O=boca_o(lisa, 33, 40, 356),
            bocejo=boca_o(lisa, 38, 48, 352),
            bocejo1=boca_o(lisa, 22, 20, 350),
        )

    def celula(self, olho, camada):
        x, y = camada * CELW, olho * CELH
        return self.olhos.crop((x, y, x + CELW, y + CELH))

    def rosto(self, boca="feliz", palp=0, riso=0, olhar=(0, 0), iris=1, sob=0):
        im = imagem(self.bocas[boca])
        for i, ((x, y), q) in enumerate(zip(ORIGENS, CAIXAS)):
            if olhar != (0, 0) or iris != 1:
                cx, cy = (q[0] + q[2]) / 2, (q[1] + q[3]) / 2
                im.alpha_composite(self.celula(i, 0), (x, y))
                c = self.celula(i, 1).resize((round(CELW * iris), round(CELH * iris)), Image.LANCZOS)
                onde = cx + (x - cx) * iris + olhar[0] * PASSO[0], cy + (y - cy) * iris + olhar[1] * PASSO[1]
                im.alpha_composite(c, (round(onde[0]), round(onde[1])))
                im.alpha_composite(self.celula(i, 2), (x, y))
            if palp > 0.01:
                palpebra(im, self.celula(i, 3), x, y, q, palp, riso)
        if sob:
            b = cor(im)
            for m in (elipse(184, 86, 60, 31, 0.25), elipse(434, 85, 62, 31, 0.25)):
                b = cola(b, self.triste, m * sob)
            im = imagem(b)
        im.putalpha(self.feliz.getchannel("A"))
        return im


def estende(im):
    """Continua as cores para fora do contorno, para a beira não puxar vazio."""
    a = np.pad(np.asarray(im), ((MARGEM, MARGEM), (MARGEM, MARGEM), (0, 0)))
    ok = nd.binary_erosion(a[..., 3] > 250, iterations=4)
    iy, ix = nd.distance_transform_edt(~ok, return_distances=False, return_indices=True)
    c = a[iy, ix, :3].astype(float)
    c = np.where(ok[..., None], c, nd.gaussian_filter(c, (2, 2, 0)))
    return Image.fromarray(c.round().astype(np.uint8), "RGB")


if __name__ == "__main__":
    p = Pinturas()
    for nome, conf in ROSTOS.items():
        estende(p.rosto(**conf)).save(f"{sys.argv[1]}/rosto_{nome}.png")
