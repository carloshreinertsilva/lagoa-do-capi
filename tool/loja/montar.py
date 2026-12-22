"""Monta os prints e o banner das lojas.

    python tool/loja/montar.py <pasta das telas de capturar.cjs>          # Play
    python tool/loja/montar.py <telas capturadas com ALTURA=846> apple    # App Store

Play: 1080x1920 e o banner 1024x500, em docs/loja/play/. App Store: 1320x2868
(iPhone 6,9"), em docs/loja/app-store/. Os quadros escolhidos ficam em PRINTS: depois de
capturar de novo, confira se cada um ainda mostra o momento certo.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

RAIZ = Path(__file__).resolve().parents[2]
SAIDA = RAIZ / 'docs/loja/play'
LILITA = str(RAIZ / 'assets/fonts/LilitaOne-Regular.ttf')
AZUL, BRANCO, OURO = (10, 38, 92), (255, 255, 255), (255, 214, 64)

# nome: (quadro, ou um por idioma, {idioma: (linha branca, linha dourada)})
PRINTS = {
    '1-combo': ({'pt-BR': 'combo-1-02', 'en-US': 'combo-1-09', 'es-419': 'combo-1-06'}, {
        'pt-BR': ('Junte frutas e faça', 'combos incríveis!'),
        'en-US': ('Match fruits and make', 'amazing combos!'),
        'es-419': ('¡Junta frutas y haz', 'combos increíbles!')}),
    '2-especiais': ({'pt-BR': 'desafios-0-00', 'en-US': 'desafios-0-05', 'es-419': 'desafios-0-03'}, {
        'pt-BR': ('Peças especiais que', 'varrem a lagoa!'),
        'en-US': ('Special pieces that', 'clear the lagoon!'),
        'es-419': ('¡Piezas especiales que', 'barren la laguna!')}),
    '3-desafios': ('desafios-inicio', {
        'pt-BR': ('300 fases com', 'novos desafios!'),
        'en-US': ('300 levels with', 'new challenges!'),
        'es-419': ('¡300 niveles con', 'nuevos desafíos!')}),
    '4-duelo': ('duelo', {
        'pt-BR': ('Desafie os amigos', 'por um link!'),
        'en-US': ('Challenge friends', 'with a link!'),
        'es-419': ('¡Desafía a tus amigos', 'con un enlace!')}),
    '5-mapa': ('mapa', {
        'pt-BR': ('Avance pelo mapa,', 'fase a fase!'),
        'en-US': ('Travel the map,', 'level by level!'),
        'es-419': ('¡Avanza por el mapa,', 'nivel a nivel!')}),
    '6-vitoria': ('vitoria', {
        'pt-BR': ('Vença a fase com', '3 estrelas!'),
        'en-US': ('Beat the level with', '3 stars!'),
        'es-419': ('¡Supera el nivel con', '3 estrellas!')}),
}
# App Store: abre com o que é só deste jogo (regra 4.3 da Apple).
PRINTS_APPLE = {
    '1-boiam': ('combo-1-02', {
        'pt-BR': ('Aqui as frutas', 'boiam!'),
        'en-US': ('Here, the fruits', 'float up!'),
        'es-MX': ('¡Aquí las frutas', 'flotan!')}),
    '2-capi': ('combo-0-07', {
        'pt-BR': ('O Capi vibra com', 'os seus combos!'),
        'en-US': ('Capi celebrates', 'your combos!'),
        'es-MX': ('¡Capi celebra', 'tus combos!')}),
    '3-desafios': ('desafios-inicio', {
        'pt-BR': ('Troncos e aguapé', 'em 300 fases!'),
        'en-US': ('Logs and hyacinths', 'in 300 levels!'),
        'es-MX': ('¡Troncos y jacintos', 'en 300 niveles!')}),
    '4-duelo': ('duelo', {
        'pt-BR': ('Desafie os amigos', 'por um link!'),
        'en-US': ('Challenge friends', 'with a link!'),
        'es-MX': ('¡Desafía a tus amigos', 'con un enlace!')}),
    '5-colheita': ('colheita', {
        'pt-BR': ('Toda semana,', 'uma nova colheita!'),
        'en-US': ('Every week,', 'a new harvest!'),
        'es-MX': ('¡Cada semana,', 'una nueva cosecha!')}),
    '6-mapa': ('mapa', {
        'pt-BR': ('Viaje pela lagoa', 'do Capi!'),
        'en-US': ("Travel across", "Capi's lagoon!"),
        'es-MX': ('¡Viaja por la laguna', 'de Capi!')}),
}
PASTA = {'es-419': 'es-ES', 'es-MX': 'es-ES'}


def cobre(im, w, h, cy=.5):
    k = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x, y = (im.width - w) // 2, round((im.height - h) * cy)
    return im.crop((x, y, x + w, y + h))


def print_loja(tela, frases, tam_final=(1080, 1920), quadro=(82, 256, 916, 1644), topo=(72, 172), letra=92):
    lg, al = tam_final
    x, y, w, h = quadro
    fundo = cobre(Image.open(RAIZ / 'assets/fundos/submersa.webp').convert('RGB'), lg, al)
    fundo = fundo.filter(ImageFilter.GaussianBlur(10))
    fundo = Image.blend(fundo, Image.new('RGB', fundo.size, (8, 60, 140)), .45)
    t = tela.convert('RGB').resize((w, h), Image.LANCZOS)
    borda = 10
    sombra = Image.new('RGBA', fundo.size)
    ImageDraw.Draw(sombra).rounded_rectangle(
        (x - borda, y + 8, x + w + borda, y + h + 20), 66, fill=(0, 20, 60, 170))
    sombra = sombra.filter(ImageFilter.GaussianBlur(18))
    fundo.paste(sombra, (0, 0), sombra)
    k = 3
    for margem, raio, cor in ((borda, 64, BRANCO), (0, 54, None)):
        lado = (w + 2 * margem, h + 2 * margem)
        masc = Image.new('L', (lado[0] * k, lado[1] * k))
        ImageDraw.Draw(masc).rounded_rectangle((0, 0, masc.width - 1, masc.height - 1), raio * k, fill=255)
        masc = masc.resize(lado, Image.LANCZOS)
        fundo.paste(cor or t, (x - margem, y - margem, x - margem + lado[0], y - margem + lado[1]), masc)
    d = ImageDraw.Draw(fundo)
    while max(d.textlength(f, ImageFont.truetype(LILITA, letra)) for f in frases) > lg * .89:
        letra -= 2
    fonte = ImageFont.truetype(LILITA, letra)
    for f, cy, cor in zip(frases, topo, (BRANCO, OURO)):
        d.text((lg / 2, cy + 6), f, AZUL, fonte, 'mm', stroke_width=9, stroke_fill=AZUL)
        d.text((lg / 2, cy), f, cor, fonte, 'mm', stroke_width=9, stroke_fill=AZUL)
    return fundo


def banner():
    f = cobre(Image.open(RAIZ / 'assets/fundos/lagoa.webp').convert('RGB'), 1024, 500, .42).convert('RGBA')
    logo = Image.open(RAIZ / 'assets/marca/logo.webp').convert('RGBA')
    logo = logo.resize((560, round(logo.height * 560 / logo.width)), Image.LANCZOS)
    capi = Image.open(RAIZ / 'assets/capi/boia.webp').convert('RGBA')
    capi = capi.resize((round(capi.width * 430 / capi.height), 430), Image.LANCZOS)
    f.alpha_composite(capi, (1000 - capi.width, 50))
    f.alpha_composite(logo, (36, 80))
    frutas = [p for p in sorted((RAIZ / 'assets/frutas').glob('*.webp'))
              if p.stem in ('acerola', 'caju', 'limao', 'jabuticaba', 'coco')]
    for i, p in enumerate(frutas):
        im = Image.open(p).convert('RGBA')
        im.thumbnail((92, 92), Image.LANCZOS)
        f.alpha_composite(im, (66 + i * 100, 346 + (10 if i % 2 else 0)))
    return f.convert('RGB')


def main():
    telas = Path(sys.argv[1])
    apple = sys.argv[2:] == ['apple']
    saida = RAIZ / 'docs/loja/app-store' if apple else SAIDA
    medidas = {'tam_final': (1320, 2868), 'quadro': (110, 416, 1100, 2386),
               'topo': (138, 280), 'letra': 128} if apple else {}
    for nome, (quadro, frases) in (PRINTS_APPLE if apple else PRINTS).items():
        for idioma, linhas in frases.items():
            q = quadro if isinstance(quadro, str) else quadro[idioma]
            tela = Image.open(telas / PASTA.get(idioma, idioma) / f'{q}.png')
            (saida / idioma).mkdir(parents=True, exist_ok=True)
            print_loja(tela, linhas, **medidas).save(
                saida / idioma / f'{nome}.jpg', quality=92, subsampling=0)
    if not apple:
        banner().save(SAIDA / 'banner-1024x500.png', optimize=True)


main()
