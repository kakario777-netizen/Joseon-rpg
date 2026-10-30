# 텍스처·스프라이트 이미지를 게임용 assets.js 로 묶음 (data URI)
#   python3 tools/build_assets.py
import os, json, base64, io, glob
from PIL import Image
import numpy as np

def clean(im):
    """그림자 받는 바닥이 만든 옅은 네모 얼룩 제거 (아주 옅은 알파는 0으로)"""
    a = np.asarray(im).copy(); al = a[..., 3].astype(float)
    al = np.clip((al - 18) * 255 / (255 - 18), 0, 255); a[..., 3] = al.astype(np.uint8)
    return Image.fromarray(a, 'RGBA')

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, 'art/textures'); SPR = os.path.join(ROOT, 'art/sprites')
OUT = os.path.join(ROOT, 'web/assets.js')

def uri(im, fmt, **kw):
    b = io.BytesIO(); im.save(b, fmt, **kw)
    mime = {'JPEG': 'image/jpeg', 'WEBP': 'image/webp', 'PNG': 'image/png'}[fmt]
    return f'data:{mime};base64,' + base64.b64encode(b.getvalue()).decode()

assets = {'tex': {}, 'spr': {}}
for f in sorted(glob.glob(TEX + '/*.png')):
    assets['tex'][os.path.basename(f)[:-4]] = uri(Image.open(f).convert('RGB'), 'JPEG', quality=90)

mf = os.path.join(SPR, 'manifest.json')
if os.path.exists(mf):
    man = json.load(open(mf))
    for name, info in man.items():
        if 'anims' not in info:   # 한 장짜리
            p = f'{SPR}/{name}.png'
            if not os.path.exists(p): continue
            im = clean(Image.open(p).convert('RGBA')); bb = im.getbbox() or (0, 0, 1, 1)
            im = im.crop(bb)
            assets['spr'][name] = {'img': uri(im, 'WEBP', quality=94, method=6), 'w': im.width, 'h': im.height,
                                   'ax': info['ax'] - bb[0], 'ay': info['ay'] - bb[1]}
            continue
        # 여러 프레임 → 한 장의 아틀라스 (공통 여백 잘라냄)
        frames = []
        for an, nf in info['anims'].items():
            for d in range(8):
                for f in range(nf):
                    p = f'{SPR}/{name}_{an}_{d}_{f}.png'
                    if os.path.exists(p): frames.append((an, d, f, clean(Image.open(p).convert('RGBA'))))
        if not frames: continue
        box = None
        for *_, im in frames:
            bb = im.getbbox()
            if bb: box = bb if box is None else (min(box[0], bb[0]), min(box[1], bb[1]), max(box[2], bb[2]), max(box[3], bb[3]))
        fw, fh = box[2] - box[0], box[3] - box[1]
        cols = max(info['anims'].values()); rows = sum(8 for _ in info['anims'])
        atlas = Image.new('RGBA', (fw * cols, fh * rows), (0, 0, 0, 0)); rects = {}
        row_of = {}; r = 0
        for an in info['anims']:
            row_of[an] = r; r += 8
        for an, d, f, im in frames:
            x, y = f * fw, (row_of[an] + d) * fh
            atlas.paste(im.crop(box), (x, y)); rects[f'{an}_{d}_{f}'] = [x, y]
        assets['spr'][name] = {'img': uri(atlas, 'WEBP', quality=94, method=6), 'fw': fw, 'fh': fh,
                               'ax': info['ax'] - box[0], 'ay': info['ay'] - box[1], 'anims': info['anims'], 'rects': rects}

with open(OUT, 'w') as fp:
    fp.write('// 자동 생성 — tools/build_assets.py\nconst ASSETS = ' + json.dumps(assets, ensure_ascii=False) + ';\n')
print('assets.js', round(os.path.getsize(OUT) / 1e6, 2), 'MB', 'tex', len(assets['tex']), 'spr', list(assets['spr']))
