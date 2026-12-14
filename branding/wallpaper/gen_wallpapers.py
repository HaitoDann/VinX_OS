#!/usr/bin/env python3
"""Fonds d'écran VinX dessinés (maquette du 13/12/2026, planche 3) : six compositions vectorielles
3840 × 2160, sans filtre SVG (le moteur SVG de Qt n'en gère pas) : flous = dégradés radiaux.
Usage : gen_wallpapers.py <dossier de sortie>  →  <Paquet>/contents/images/3840x2160.svg + metadata.json"""
import json, os, random, sys
W, H = 3840, 2160
def lin(i, stops, x2=0, y2=1):
    return f'<linearGradient id="{i}" x1="0" y1="0" x2="{x2}" y2="{y2}">' + ''.join(
        f'<stop offset="{o}" stop-color="{c[:7]}" stop-opacity="{int(c[7:],16)/255 if len(c)>7 else 1:.3f}"/>' for o, c in stops) + '</linearGradient>'
def glow(i, c, a=1.0):
    return f'<radialGradient id="{i}" gradientUnits="objectBoundingBox" cx="0.5" cy="0.5" r="0.5" fx="0.5" fy="0.5"><stop offset="0" stop-color="{c}" stop-opacity="{a}"/><stop offset=".55" stop-color="{c}" stop-opacity="{a*.45:.3f}"/><stop offset="1" stop-color="{c}" stop-opacity="0"/></radialGradient>'
def doc(defs, body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><defs>{defs}</defs>{body}</svg>\n'
def waves(pal, bg):
    d = lin('bg', bg); s = f'<rect width="{W}" height="{H}" fill="url(#bg)"/>'
    for k, (a, b) in enumerate(pal):
        y = 820 + k * 260
        d += lin(f'w{k}', [(0, a), (1, b)], 1, 0)
        s += f'<path d="M0 {y} C {W*.25:.0f} {y-400-k*40}, {W*.5:.0f} {y+340}, {W} {y-260+k*60} V{H} H0z" fill="url(#w{k})" fill-opacity=".93"/>'
    d += lin('sh', [(0, '#FFFFFF00'), (1, '#06130D24')]); s += f'<rect width="{W}" height="{H}" fill="url(#sh)"/>'
    return doc(d, s)
def blobs(bg, cols):
    d = ''; s = f'<rect width="{W}" height="{H}" fill="{bg}"/>'
    for k, (x, y, r, c, a) in enumerate(cols):
        d += glow(f'b{k}', c, a); s += f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#b{k})"/>'
    return doc(d, s)
def mountains(sky, layers, sun):
    d = lin('sky', sky) + glow('sun', sun) + lin('mist', [(0, '#FFFFFF00'), (1, '#FFFFFF30')])
    s = f'<rect width="{W}" height="{H}" fill="url(#sky)"/><circle cx="2640" cy="820" r="420" fill="url(#sun)"/>'
    rnd = random.Random(4)
    for k, c in enumerate(layers):
        base = 1050 + k * 240
        pts = ' '.join(f'{x},{base - rnd.randint(0, 320 - k * 50)}' for x in range(0, W + 240, 240))
        s += f'<polygon points="0,{H} {pts} {W},{H}" fill="{c}"/>'
        if k < len(layers) - 1: s += f'<rect y="{base-200}" width="{W}" height="400" fill="url(#mist)"/>'
    return doc(d, s)
def ribbons(bg, cols):
    d = ''; s = f'<rect width="{W}" height="{H}" fill="{bg}"/>'
    for k, (a, b) in enumerate(cols):
        d += lin(f'r{k}', [(0, a), (1, b)], 1, 1)
        s += f'<path d="M-240 {1520-k*370} C 960 {430-k*130}, 2160 {2380-k*260}, 4080 {650-k*200}" stroke="url(#r{k})" stroke-width="{400-k*60}" fill="none" stroke-linecap="round" stroke-opacity=".9"/>'
    return doc(d, s)
X = W / 1600; Y = H / 1000
def B(l): return [(int(x*X), int(y*Y), int(r*X*1.9), c, a) for x, y, r, c, a in l]
SERIES = {
 'VinX-Vagues': ('Vagues', waves([('#BDE8D6', '#8FD9C0'), ('#9FD3E6', '#6FB7D9'), ('#7FB2F0', '#5C8FE0'), ('#10DD8C', '#0A9E64')], [(0, '#F4F1EA'), (1, '#E3EEF0')])),
 'VinX-Vagues-Nuit': ('Vagues de nuit', waves([('#1E4A55', '#14323C'), ('#1C5E5A', '#0F3F3C'), ('#0B7A55', '#08573E'), ('#10DD8C', '#0A9E64')], [(0, '#0B1412'), (1, '#132420')])),
 'VinX-Aurore': ('Aurore', blobs('#0E1A17', B([(350, 300, 300, '#10DD8C', .85), (1150, 250, 320, '#2F6FD0', .8), (800, 750, 340, '#7C9BED', .35), (1300, 800, 260, '#0B7285', .9), (200, 850, 220, '#F7B267', .55)]))),
 'VinX-Brume': ('Brume', blobs('#F3F5F2', B([(300, 250, 320, '#BDE8D6', 1), (1200, 300, 330, '#C9DDF7', 1), (800, 800, 360, '#FCE0D2', 1), (1400, 850, 250, '#FBEDC6', 1)]))),
 'VinX-Crepuscule': ('Crépuscule', mountains([(0, '#FFD8B0'), (.55, '#F2A7A0'), (1, '#7C6FA8')], ['#8C7BB0', '#5E5490', '#3C3A6A', '#22223F'], '#FFF2D6')),
 'VinX-Rubans': ('Rubans', ribbons('#EEF3F1', [('#10DD8C', '#7FB2F0'), ('#BDE8D6', '#2F6FD0'), ('#F7B267', '#F2A7A0')])),
}
if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), 'series')
    for pkg, (name, svg) in SERIES.items():
        os.makedirs(f'{out}/{pkg}/contents/images', exist_ok=True)
        open(f'{out}/{pkg}/contents/images/3840x2160.svg', 'w').write(svg)
        json.dump({'KPlugin': {'Id': pkg, 'Name': name, 'License': 'GPL-3.0-or-later', 'Authors': [{'Name': 'VinX OS'}]}},
                  open(f'{out}/{pkg}/metadata.json', 'w'), ensure_ascii=False, indent=1)
