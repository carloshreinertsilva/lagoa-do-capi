"""Confere os limites da Google Play e da App Store em docs/loja/."""
import re
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
LOJAS = {
    'play': ((1080, 1920), {'Nome': 30, 'Descrição curta': 80, 'Descrição completa': 4000}),
    'app-store': ((1320, 2868), {'Nome': 30, 'Subtítulo': 30, 'Texto promocional': 170,
                                 'Palavras-chave': 100, 'Descrição': 4000}),
}
ruim = 0
for loja, (medida, limites) in LOJAS.items():
    s = (RAIZ / f'docs/loja/{loja}.md').read_text(encoding='utf-8')
    for idioma, corpo in re.findall(r'\n## (\w\w-\w+)\n(.*?)(?=\n## |\Z)', s, re.S):
        campos = re.findall(r'\*\*(.+?)\*\*\n```text\n(.*?)\n```', corpo, re.S)
        ruim += {c for c, _ in campos} != set(limites)
        for campo, texto in campos:
            ruim += len(texto) > limites[campo]
            print(f'{loja} {idioma} {campo}: {len(texto)}/{limites[campo]}')
        fotos = sorted((RAIZ / 'docs/loja' / loja / idioma).glob('*.jpg'))
        ruim += len(fotos) != 6
        for f in fotos:
            ruim += Image.open(f).size != medida or f.stat().st_size > 8e6
for f, t in (('docs/loja/play/banner-1024x500.png', (1024, 500)), ('art/icone/icone-512.png', (512, 512))):
    ruim += Image.open(RAIZ / f).size != t
raise SystemExit(f'{ruim} problema(s)' if ruim else 0)
