"""Transforma os renders de art/frutas/ em sprites do jogo (assets/frutas/).

    python tool/arte/montar.py

Recorta a sobra transparente e gera WebP de 256 px, centralizado.
"""
import glob
import os

from PIL import Image

ENTRADA = "art/frutas"
SAIDA = "assets/frutas"
TAMANHO = 256
# Quanto da casa o desenho ocupa.
MARGEM = 0.96

os.makedirs(SAIDA, exist_ok=True)
for arq in glob.glob(f"{ENTRADA}/*.png"):
    im = Image.open(arq).convert("RGBA")
    caixa = im.getbbox()
    im = im.crop(caixa)
    fator = TAMANHO * MARGEM / max(im.size)
    im = im.resize(
        (max(1, round(im.width * fator)), max(1, round(im.height * fator))),
        Image.LANCZOS,
    )
    fundo = Image.new("RGBA", (TAMANHO, TAMANHO), (0, 0, 0, 0))
    fundo.alpha_composite(im, ((TAMANHO - im.width) // 2, (TAMANHO - im.height) // 2))
    nome = os.path.splitext(os.path.basename(arq))[0]
    fundo.save(f"{SAIDA}/{nome}.webp", "WEBP", quality=92, method=6)
