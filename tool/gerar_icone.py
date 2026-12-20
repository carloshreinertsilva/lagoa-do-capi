"""Gera todos os ícones do app a partir de art/icone/icone.png (1024x1024).

A arte ocupa o quadrado inteiro: a Apple e o Google arredondam os cantos
sozinhos. Gera:
- art/icone/icone-512.png (ficha das lojas);
- ios/Runner/Assets.xcassets/AppIcon.appiconset (sem transparência);
- android mipmap-*/ic_launcher.png (Androids antigos), ic_launcher_frente.png
  e mipmap-anydpi-v26/ic_launcher.xml (ícone adaptativo: a arte cabe na área
  que todo formato de recorte mostra, sobre a cor do jogo);
- web/favicon.png e web/icons/ (o "maskable" com margem para o círculo).

Uso, na raiz do projeto (precisa do Pillow: pip install pillow):
    python tool/gerar_icone.py
"""

import json
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
FONTE = RAIZ / 'art' / 'icone' / 'icone.png'
# A cor do jogo (#1A1C52), a mesma da abertura e do fundo do ícone adaptativo.
FUNDO = (26, 28, 82)

ADAPTATIVO = """<?xml version="1.0" encoding="utf-8"?>
<!-- Ícone adaptativo, gerado por tool/gerar_icone.py. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/capi_fundo" />
    <foreground android:drawable="@mipmap/ic_launcher_frente" />
</adaptive-icon>
"""

if not FONTE.exists():
    sys.exit(f'Falta a arte do ícone: {FONTE}')
original = Image.open(FONTE).convert('RGBA')
if original.size != (1024, 1024):
    sys.exit(f'O ícone precisa ter 1024x1024; este tem {original.size}.')
# Sem transparência: a App Store recusa ícone com canal alfa.
arte = Image.new('RGBA', original.size, FUNDO + (255,))
arte.alpha_composite(original)
arte = arte.convert('RGB')


def lado(n):
    return arte.resize((n, n), Image.LANCZOS)


def com_margem(n, fracao, transparente=False):
    """A arte em [fracao] do quadrado de lado n, centrada."""
    modo = 'RGBA' if transparente else 'RGB'
    tela = Image.new(modo, (n, n), (0, 0, 0, 0) if transparente else FUNDO)
    m = round(n * fracao)
    p = (n - m) // 2
    tela.paste(lado(m).convert(modo), (p, p))
    return tela


def salvar(img, caminho):
    caminho = RAIZ / caminho
    caminho.parent.mkdir(parents=True, exist_ok=True)
    img.save(caminho, optimize=True)
    print('  ', caminho.relative_to(RAIZ), img.size[0])


# Lojas.
salvar(lado(512), 'art/icone/icone-512.png')

# iPhone: cada tamanho pedido no Contents.json.
pasta = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for img in json.loads((RAIZ / pasta / 'Contents.json').read_text(encoding='utf-8'))['images']:
    pts = float(img['size'].split('x')[0])
    escala = int(img['scale'][0])
    salvar(lado(round(pts * escala)), f"{pasta}/{img['filename']}")

# Android. O ícone adaptativo tem 108 dp e o celular mostra até os 72 dp do
# meio: a arte ocupa 76 dp, então todo formato mostra quase ela inteira.
res = 'android/app/src/main/res'
for nome, d in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)):
    salvar(lado(round(48 * d)), f'{res}/mipmap-{nome}/ic_launcher.png')
    salvar(
        com_margem(round(108 * d), 76 / 108, transparente=True),
        f'{res}/mipmap-{nome}/ic_launcher_frente.png',
    )
xml = RAIZ / res / 'mipmap-anydpi-v26' / 'ic_launcher.xml'
xml.parent.mkdir(parents=True, exist_ok=True)
xml.write_text(ADAPTATIVO, encoding='utf-8', newline='\n')
print('  ', xml.relative_to(RAIZ))

# Web.
salvar(lado(32), 'web/favicon.png')
for n in (192, 512):
    salvar(lado(n), f'web/icons/Icon-{n}.png')
    # "maskable": o navegador pode recortar num círculo de 80% do lado.
    salvar(com_margem(n, 0.86), f'web/icons/Icon-maskable-{n}.png')
