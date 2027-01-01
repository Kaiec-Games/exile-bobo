"""Checks the texts in listing.md against Google Play's limits, and the sizes of the pictures."""
import os, re, struct, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))
s = open('listing.md').read(); bad = 0
def say(ok, text):
    global bad; bad += not ok; print('ok    ' if ok else 'WRONG ', text)
for lang, part in re.findall(r'^## (\w\w-\w\w)\n(.*?)(?=^## )', s, re.M | re.S):
    for name, most, text in re.findall(r'^### (.+?) \(max (\d+)\)\n(.*?)(?=^### |\Z)', part, re.M | re.S):
        n = len(text.strip()); say(0 < n <= int(most), f'{lang} {name}: {n}/{most}')
for lang, text in re.findall(r'<(\w\w-\w\w)>\n(.*?)\n</', s, re.S): say(len(text) <= 500, f'{lang} release notes: {len(text)}/500')
def png(f): b = open(f, 'rb').read(26); return struct.unpack('>II', b[16:24]) + (b[25],)
for f, size in {'icon-512.png': (512, 512), 'feature-1024x500.png': (1024, 500)}.items():
    say(os.path.exists(f) and png(f)[:2] == size, f'{f} {png(f) if os.path.exists(f) else "missing"}')
for d in ('en', 'de'):
    l = sorted(os.listdir(f'screens/{d}')) if os.path.isdir(f'screens/{d}') else []
    say(4 <= len(l) <= 8 and all(png(f'screens/{d}/{f}') == (1920, 1080, 2) for f in l), f'screens/{d}: {len(l)}')  # colour type 2: no transparency
    for f in l: say(f'screens/{d}/{f}' in s, f'{d}/{f} is in listing.md')
version = re.search(r'config/version="(.*)"', open('../project.godot').read()).group(1)
code = re.search(r'version/code=(\d+)', open('../export_presets.cfg').read()).group(1)
say(f'**{version}** (version code {code})' in s and f'Exile-Dodo-{version}.aab' in s, f'version {version}, code {code}')
sys.exit(bad > 0)
