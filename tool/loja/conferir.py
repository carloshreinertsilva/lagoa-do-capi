"""Confere os limites da Google Play em docs/loja/play.md e nos arquivos."""
import re
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
LIMITES = {'Nome': 30, 'Descrição curta': 80, 'Descrição completa': 4000}
s = (RAIZ / 'docs/loja/play.md').read_text(encoding='utf-8')
ruim = 0
for idioma, corpo in re.findall(r'\n## (\S+)\n(.*?)(?=\n## |\Z)', s, re.S):
    for campo, texto in re.findall(r'\*\*(.+?)\*\*\n```text\n(.*?)\n```', corpo, re.S):
        ruim += len(texto) > LIMITES[campo]
        print(f'{idioma} {campo}: {len(texto)}/{LIMITES[campo]}')
    fotos = sorted((RAIZ / 'docs/loja/play' / idioma).glob('*.jpg'))
    ruim += len(fotos) != 6
    for f in fotos:
        ruim += Image.open(f).size != (1080, 1920) or f.stat().st_size > 8e6
for f, t in (('docs/loja/play/banner-1024x500.png', (1024, 500)), ('art/icone/icone-512.png', (512, 512))):
    ruim += Image.open(RAIZ / f).size != t
raise SystemExit(f'{ruim} problema(s)' if ruim else 0)
