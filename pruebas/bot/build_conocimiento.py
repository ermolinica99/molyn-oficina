"""Genera pruebas/functions/soporte-bot/conocimiento.ts con la guía y los estándares (HTML -> texto)."""
import glob, html, json, os, re
base = os.path.dirname(os.path.abspath(__file__))
raiz = os.path.dirname(base)
partes = [open(os.path.join(base, 'guia.md'), encoding='utf-8').read()]
for f in sorted(glob.glob(os.path.join(raiz, 'estandares', '*.html'))):
    s = open(f, encoding='utf-8').read()
    s = re.sub(r'<(script|style)[\s\S]*?</\1>', '', s)
    s = re.sub(r'<(br|/p|/div|/li|/h\d|/tr)[^>]*>', '\n', s)
    s = html.unescape(re.sub(r'<[^>]+>', '', s))
    s = re.sub(r'[ \t]+', ' ', s)
    s = re.sub(r'\n\s*\n+', '\n', s).strip()
    partes.append('## Estándar: ' + os.path.basename(f)[:-5] + '\n' + s)
texto = '\n\n'.join(partes)
out = os.path.join(raiz, 'functions', 'soporte-bot', 'conocimiento.ts')
open(out, 'w', encoding='utf-8').write('// Generado por pruebas/bot/build_conocimiento.py. No editar a mano.\nexport const CONOCIMIENTO = ' + json.dumps(texto, ensure_ascii=False) + ';\n')
print('conocimiento.ts:', len(texto), 'caracteres')
