"""Separa os olhos do Capi em camadas, para o jogo mover as pupilas.

    python3 tool/arte/olhos_capi.py            # gera assets/capi/olhos_*.webp
    python3 tool/arte/olhos_capi.py --prova X  # e salva uma prova ampliada

Para cada imagem sai uma folha com quatro camadas (colunas) por olho (linhas),
em células de CELW x CELH pixels, na mesma escala da imagem original:

    0 fundo    o branco do olho inteiro, sem a íris
    1 íris     a íris e a pupila completas, com a parte escondida refeita
    2 moldura  a pelagem e o contorno em volta, com o olho vazado
    3 pálpebra a pelagem por cima do olho todo, para piscar

Desenhando 0, 1 (deslocada) e 2 nessa ordem por cima da imagem original, a
moldura recorta a íris e ela nunca sai do olho. Com deslocamento zero o jogo
nem desenha as camadas. Os contornos abaixo foram marcados à mão sobre as
imagens de 720 pixels de altura; mudou a arte, marque de novo. A posição das
células está em lib/screens/jogo/capi_reativo.dart (`_Olhos`).
"""
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

CELW, CELH = 112, 128
PASTA = "assets/capi/"

# origem = canto da célula na imagem. abertura = o que se vê do olho por
# dentro dos cílios. iris = contorno inteiro, inclusive o pedaço escondido.
OLHOS = {
    "feliz": [
        dict(
            origem=(117, 94),
            abertura=[(176.7, 129.1), (184.4, 129.8), (189.4, 131.3), (195.5, 136), (200.5, 144.4), (202.8, 153.3), (203, 160), (201.6, 168.9), (199.1, 178.9), (195, 186.7), (190, 191.7), (183.3, 194.7), (174.4, 195.8), (165.6, 195.3), (157.8, 193.3), (151.1, 188.9), (146.1, 181.7), (144.1, 173.3), (145, 164.4), (147.8, 155.6), (152.8, 145.6), (159.4, 137.2), (167.8, 131.7)],
            iris=[(188.9, 131.1), (180, 130.8), (174.4, 132.2), (166.7, 137.2), (159.4, 145.6), (154.4, 155.6), (152.2, 164.4), (152.2, 172.2), (153.9, 181.1), (157.8, 188.9), (163.3, 195.3), (174, 200.5), (186, 200), (197, 193), (205, 181), (208, 166), (206, 150), (199, 137)],
        ),
        dict(
            origem=(386, 94),
            abertura=[(425.6, 131.1), (431.7, 129.3), (438.3, 128.7), (445, 130), (452.8, 134.4), (459.4, 141.7), (465, 151.1), (468.9, 161.1), (470.6, 171.1), (470, 180), (467.2, 186.7), (461.7, 192.2), (452.8, 195.2), (442.8, 195.9), (432.8, 195.3), (425, 192.2), (419.4, 186.7), (415, 177.8), (412.2, 167.8), (411.9, 157.8), (413.3, 148.3), (416.7, 138.9), (420.6, 133.9)],
            iris=[(425, 131.7), (431.7, 131.1), (438.3, 132.2), (446.1, 136.7), (453.9, 144.4), (459.4, 154.4), (462.6, 165.6), (462.8, 173.3), (461.1, 182.2), (457.2, 190), (452.2, 195.6), (441, 200.5), (428, 200), (417, 193), (409.5, 181), (406.5, 166), (408.5, 150), (415.5, 137)],
        ),
    ],
    "comemora": [
        dict(
            origem=(176, 67),
            abertura=[(240, 102.5), (245.5, 103.5), (250, 105.2), (254.1, 109.5), (257.3, 116.4), (258.6, 124.1), (258.2, 132.3), (256.2, 140.5), (252.7, 147.7), (247.7, 153.6), (241.4, 156.8), (233.6, 158), (225.5, 158), (218.2, 156.8), (211.8, 153.6), (208.2, 148.6), (206.6, 141.4), (207.7, 133.2), (210.5, 124.1), (215, 115), (221.8, 107.7), (230, 103.6)],
            iris=[(249.1, 105.5), (240.9, 104.8), (235.5, 105.9), (228.2, 110), (221.4, 116.4), (216.4, 124.1), (214.1, 132.3), (213.9, 139.5), (215.5, 147.7), (219.5, 155.5), (229, 161.5), (240, 162), (251, 157), (259, 147), (262.5, 134), (262, 121), (257, 111)],
        ),
        dict(
            origem=(410, 67),
            abertura=[(450, 105.5), (454.5, 103.5), (460.9, 102.5), (467.3, 103.5), (474.5, 107.3), (481.8, 114.1), (487.3, 122.3), (490.5, 131.4), (491.6, 139.5), (490.9, 147.7), (488.2, 153.2), (483.6, 156.1), (477.3, 157.5), (468.2, 158), (460, 157.5), (453.6, 154.5), (447.3, 148.6), (443.2, 140.5), (440.9, 131.4), (440.6, 123.2), (442.3, 115), (445.5, 109.1)],
            iris=[(449.5, 106.1), (455.5, 104.8), (461.8, 105.5), (469.1, 108.6), (476.4, 115), (481.8, 123.2), (484.7, 132.3), (485.2, 140.5), (483.6, 148.6), (479.1, 155.9), (470, 162), (458, 162.5), (447, 157), (439, 147), (435.5, 134), (436.5, 121), (442.5, 111)],
        ),
    ],
}

# Fibras de pelo limpas (testa), para a pálpebra não ficar lisa.
PELO = {"feliz": (250, 30), "comemora": (300, 30)}


def curva(pontos, passos=12):
    """Catmull-Rom fechada pelos pontos."""
    p = np.array(pontos, float)
    n, fora = len(p), []
    for i in range(n):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % n], p[(i + 2) % n]
        for k in range(passos):
            t = k / passos
            fora.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    return np.array(fora)


def mascara(pontos, origem, s=8):
    """Máscara 0..1 da forma, com borda suave de um pixel."""
    im = Image.new("L", (CELW * s, CELH * s), 0)
    q = [tuple((xy - np.array(origem)) * s) for xy in curva(pontos)]
    ImageDraw.Draw(im).polygon(q, fill=255)
    m = np.asarray(im, float) / 255
    return m.reshape(CELH, s, CELW, s).mean((1, 3))


def suave(rgb, peso, sigma):
    """Borra só o que tem peso, espalhando a cor para o resto."""
    num = np.stack([ndimage.gaussian_filter(rgb[..., k] * peso, sigma) for k in range(3)], -1)
    return num / np.maximum(ndimage.gaussian_filter(peso, sigma), 1e-6)[..., None]


def preenche(rgb, conhecido):
    """Interpola (Laplace) o que não é conhecido a partir da borda."""
    out = suave(rgb, conhecido.astype(float), 12)
    out[conhecido] = rgb[conhecido]
    for _ in range(1500):
        v = (np.roll(out, 1, 0) + np.roll(out, -1, 0) + np.roll(out, 1, 1) + np.roll(out, -1, 1)) / 4
        v[conhecido] = rgb[conhecido]
        out = v
    return out


def camadas(img, nome, olho):
    x0, y0 = olho["origem"]
    c = img[y0 : y0 + CELH, x0 : x0 + CELW, :3].astype(float)
    ab, ir = mascara(olho["abertura"], (x0, y0)), mascara(olho["iris"], (x0, y0))

    # Branco: onde ele aparece fica como está; o resto é a cor dele espalhada,
    # com a sombra da pálpebra de cima.
    branco = (ndimage.binary_erosion(ab > 0.99, iterations=1)) & (ir < 0.01)
    branco &= ~ndimage.binary_dilation(ir > 0.01, iterations=1)
    branco &= c.min(-1) > 130
    fundo = suave(c, branco.astype(float), 24)
    dentro = ndimage.distance_transform_edt(np.pad(ab > 0.5, 1))[1:-1, 1:-1]
    acima = np.cumsum(ab, 0)
    sombra = 1 - 0.30 * np.exp(-acima / 5.0) - 0.12 * np.exp(-dentro / 2.0)
    refeito = fundo * sombra[..., None]
    # O original só vale colado ao branco que já se via.
    fica = ndimage.binary_dilation(branco, iterations=4)
    fica &= ~ndimage.binary_dilation(ir > 0.01, iterations=3) & (ir < 0.01)
    k = 1 - np.clip(ndimage.gaussian_filter(fica.astype(float), 0.8) * 1.6 - 0.3, 0, 1)[..., None]
    fundo = c * (1 - k) + refeito * k
    fa = ndimage.binary_dilation(ab > 0, iterations=1).astype(float)

    # Íris: a parte de dentro é a original; a escondida continua a cor da
    # borda visível e escurece até o aro.
    visto = ndimage.binary_erosion(ab > 0.99, iterations=2) & (ir > 0.99)
    _, (iy, ix) = ndimage.distance_transform_edt(~visto, return_indices=True)
    longe = ndimage.distance_transform_edt(~visto)
    esp = c[iy, ix]
    esp = np.where(longe[..., None] > 1, ndimage.gaussian_filter(esp, (1.4, 1.4, 0)), esp)
    aro = np.clip(ndimage.distance_transform_edt(ir > 0.5) / 3.0, 0, 1)
    # O aro escuro só é refeito fora do que já se via.
    kv = np.clip(longe / 3, 0, 1)
    escuro = np.array([24.0, 12, 10])
    alvo = escuro * (1 - aro[..., None]) + esp * aro[..., None]
    refeita = esp * (1 - kv[..., None]) + alvo * kv[..., None]
    kc = np.clip(1 - longe / 2, 0, 1)[..., None]
    dela = ((ab > 0.99) & (ir <= 0.99))[..., None]  # borda contra o branco
    iris = np.where(dela, c, c * kc + refeita * (1 - kc))

    # Moldura: a imagem original com o olho vazado, sumindo nas margens.
    yy, xx = np.mgrid[0:CELH, 0:CELW]
    borda = np.minimum.reduce([xx, yy, CELW - 1 - xx, CELH - 1 - yy])
    ma = (1 - ab) * np.clip((borda - 2) / 5, 0, 1)

    # Pálpebra: pelo no lugar do olho inteiro (com os cílios).
    lum = c.max(-1)
    escuro_ = (lum < 150) | (ab > 0.01)
    rot, _ = ndimage.label(escuro_)
    olho_todo = ndimage.binary_fill_holes(rot == rot[CELH // 2, CELW // 2])
    olho_todo = ndimage.binary_opening(olho_todo, iterations=2)
    cobre = ndimage.binary_dilation(olho_todo, iterations=5)
    base = preenche(suave(c, (~cobre).astype(float), 2.5), ~cobre)
    fx, fy = PELO[nome]
    t = img[fy : fy + CELH, fx : fx + CELW, :3].astype(float)
    fibra = t - ndimage.gaussian_filter(t, (6, 6, 0))
    palp = base + fibra * 0.9
    # Volume: a pálpebra é um pouco mais clara no meio.
    d = ndimage.gaussian_filter(olho_todo.astype(float), 9)
    palp *= (1 + 0.05 * (d - 0.5))[..., None]
    pa = np.clip(ndimage.gaussian_filter(ndimage.binary_dilation(olho_todo, iterations=4).astype(float), 1.6), 0, 1)

    ys, xs = np.where(olho_todo)
    print(nome, "olho todo", xs.min() + x0, ys.min() + y0, xs.max() + x0 + 1, ys.max() + y0 + 1)
    return [(fundo, fa), (iris, ir), (c, ma), (palp, pa)]


def rgba(cor, alfa):
    a = np.dstack([np.clip(cor, 0, 255), np.clip(alfa, 0, 1) * 255])
    return Image.fromarray(np.round(a).astype(np.uint8), "RGBA")


def monta(im, folha, nome, desvio=(0, 0)):
    """O que o jogo desenha: serve só para a prova."""
    im = im.copy()
    for i, o in enumerate(OLHOS[nome]):
        for k in range(3):
            cel = folha.crop((k * CELW, i * CELH, (k + 1) * CELW, (i + 1) * CELH))
            x, y = o["origem"]
            if k == 1:
                x, y = x + desvio[0], y + desvio[1]
            im.alpha_composite(cel, (x, y))
    return im


def main():
    provas = []
    for nome, olhos in OLHOS.items():
        im = Image.open(f"{PASTA}{nome}.webp").convert("RGBA")
        img = np.asarray(im)
        folha = Image.new("RGBA", (CELW * 4, CELH * len(olhos)))
        for i, o in enumerate(olhos):
            for k, (cor, a) in enumerate(camadas(img, nome, o)):
                folha.paste(rgba(cor, a), (k * CELW, i * CELH))
        folha.save(f"{PASTA}olhos_{nome}.webp", quality=96, method=6, exact=True)
        folha = Image.open(f"{PASTA}olhos_{nome}.webp").convert("RGBA")
        dif = np.abs(np.asarray(monta(im, folha, nome), int) - img.astype(int))[img[..., 3] == 255]
        print(nome, "repouso: diferença média", dif.mean().round(4), "máxima", dif.max())
        a, b = olhos
        caixa = (a["origem"][0], a["origem"][1], b["origem"][0] + CELW, b["origem"][1] + CELH)
        piscou = im.copy()
        for i, o in enumerate(olhos):
            piscou.alpha_composite(folha.crop((3 * CELW, i * CELH, 4 * CELW, (i + 1) * CELH)), o["origem"])
        for q in [im, *[monta(im, folha, nome, d) for d in [(0, 0), (-9, 0), (9, 0), (0, -7), (0, 7), (8, -6)]], piscou]:
            provas.append(q.crop(caixa))
    if "--prova" in sys.argv:
        w, h = max(p.width for p in provas), max(p.height for p in provas)
        s, col = 2, 4
        alvo = Image.new("RGBA", (w * s * col, h * s * (len(provas) // col)), "white")
        for i, p in enumerate(provas):
            alvo.paste(p.resize((p.width * s, p.height * s), Image.LANCZOS), ((i % col) * w * s, (i // col) * h * s))
        alvo.convert("RGB").save(sys.argv[sys.argv.index("--prova") + 1])


if __name__ == "__main__":
    main()
