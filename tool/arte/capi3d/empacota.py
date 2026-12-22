"""Junta os quadros dos gestos em folhas WebP e escreve a tabela do jogo.

    python tool/arte/capi3d/empacota.py PASTA_DE_TRABALHO

Lê PASTA/quadros/<gesto>_NN.png (feitos por anima.py em meia escala da
pintura), apara cada quadro, encaixa em prateleiras e grava
assets/capi/gestos/<gesto>.webp e lib/game/capi_gestos_dados.dart.
"""
import glob
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gestos import FPS, G  # noqa: E402

# Folga à esquerda e em cima do quadro, em pixels da pintura (ver anima.py).
FOLGA, ESCALA, VAO, LARGURA = (190, 170), 2, 2, 2000
QUALIDADE = 84


def apara(im):
    """Zera o quase transparente e devolve a caixa do que sobrou."""
    a = im.getchannel("A").point(lambda v: 0 if v < 6 else v)
    im.putalpha(a)
    return a.getbbox()


def encaixa(tam, larg):
    """Prateleiras, do mais alto para o mais baixo: posições e tamanho."""
    ordem = sorted(range(len(tam)), key=lambda i: -tam[i][1])
    pos, x, y, alt, usado = [None] * len(tam), 0, 0, 0, 0
    for i in ordem:
        w, h = tam[i]
        if x + w > larg:
            x, y, alt = 0, y + alt + VAO, 0
        pos[i] = (x, y)
        alt = max(alt, h)
        x += w + VAO
        usado = max(usado, x - VAO)
    return pos, (usado, y + alt)


def main():
    pasta = sys.argv[1]
    os.makedirs("assets/capi/gestos", exist_ok=True)
    linhas, disco, memoria = [], 0, 0
    for nome, g in G.items():
        ims = [Image.open(f).convert("RGBA") for f in sorted(glob.glob(f"{pasta}/quadros/{nome}_??.png"))]
        caixas = [apara(im) for im in ims]
        tam = [(c[2] - c[0], c[3] - c[1]) for c in caixas]
        opcoes = [encaixa(tam, l) for l in range(700, LARGURA, 10)]
        pos, folha = min((o for o in opcoes if o[1][1] <= LARGURA), key=lambda o: o[1][0] * o[1][1])
        f = Image.new("RGBA", folha)
        nums = []
        for im, c, t, p in zip(ims, caixas, tam, pos):
            f.paste(im.crop(c), p)
            nums += [*p, *t, c[0] - FOLGA[0] // ESCALA, c[1] - FOLGA[1] // ESCALA]
        arq = f"assets/capi/gestos/{nome}.webp"
        f.save(arq, quality=QUALIDADE, alpha_quality=85, method=6)
        kb, mb = os.path.getsize(arq) / 1024, folha[0] * folha[1] * 4 / 2**20
        disco, memoria = disco + kb, memoria + mb
        print(f"{nome:11} {len(ims):3} quadros  {folha}  {kb:6.0f} KB  {mb:5.1f} MB")
        linhas.append(
            f"  GestoCapi.{nome}: FolhaGesto({folha[0]}, {folha[1]}, {g['seg']}, [{', '.join(map(str, nums))}]),"
        )
    print(f"total {disco / 1024:.2f} MB em disco, {memoria:.1f} MB se todas abertas")
    with open("lib/game/capi_gestos_dados.dart", "w", encoding="utf-8", newline="\n") as d:
        d.write(
            "// Gerado por tool/arte/capi3d/empacota.py. Não edite à mão.\n\n"
            "import 'capi_gestos.dart';\n\n"
            "const folhasDosGestos = <GestoCapi, FolhaGesto>{\n" + "\n".join(linhas) + "\n};\n"
        )


if __name__ == "__main__":
    main()
