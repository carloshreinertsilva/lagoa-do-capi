"""Prints de 6,3" (1206x2622), o tamanho obrigatório no App Store Connect.

Reduz os de 6,9" de docs/loja/app-store/<idioma>/ para <saida>/<idioma>/.
Uso: python tool/loja/reduzir_apple.py <saida>
"""

import sys
from pathlib import Path

from PIL import Image

origem = Path(__file__).resolve().parents[2] / 'docs' / 'loja' / 'app-store'
for f in sorted(origem.glob('*/*.jpg')):
    para = Path(sys.argv[1]) / f.parent.name / f.name
    para.parent.mkdir(parents=True, exist_ok=True)
    im = Image.open(f).convert('RGB').resize((1206, 2622), Image.LANCZOS)
    im.save(para, quality=92, subsampling=0)
