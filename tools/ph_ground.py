# Poly Haven(CC0) 실사 텍스처로 바닥 텍스처 만들기
#   python3 tools/ph_ground.py   → art/textures/*.png 덮어씀
# - 흙·모래·자갈·돌바닥: 실사 텍스처를 쓰고 색만 게임 팔레트에 맞춤
# - 풀밭: 기존 풀 텍스처 색 위에 실사 텍스처의 잔결(고주파)만 입힘
import os
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PH = f'{ROOT}/art/vendor/polyhaven/tex'; OUT = f'{ROOT}/art/textures'
N = 512

def load(name, size=N):
    return np.asarray(Image.open(f'{PH}/{name}/diff.jpg').convert('RGB').resize((size, size), Image.LANCZOS), float)

def tileable(a, size=N):
    """1k → 원하는 크기 (Poly Haven은 이미 이음매 없음)"""
    return a

def grade(a, target, strength=1.0, contrast=1.0):
    """평균 색을 target으로 옮기고 대비 조절"""
    m = a.reshape(-1, 3).mean(0)
    out = (a - m) * contrast + m
    out = out * (np.array(target) / m) ** strength
    return np.clip(out, 0, 255)

def detail(a, radius=6):
    g = Image.fromarray(a.mean(2).astype(np.uint8))
    hp = np.asarray(g, float) - np.asarray(g.filter(ImageFilter.GaussianBlur(radius)), float)
    return hp / 255.0

def save(name, a):
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(f'{OUT}/{name}.png', optimize=True)
    print('saved', name)

# 풀: 기존 그림 + 실사 잔결
for name, src, k in (('grass', 'aerial_grass_rock', 2.2), ('grass2', 'grass_ground', 2.0), ('dark', 'forest_ground_04', 2.4), ('web', 'grass_path_2', 2.0)):
    base = np.asarray(Image.open(f'{OUT}/{name}.png').convert('RGB'), float)
    d = detail(load(src), 5)
    save(name, base * (1 + d[..., None] * k))

save('path', grade(load('dirt_aerial_03'), (120, 98, 70), 1.0, 1.15))
save('sand', grade(load('coast_sand_01'), (196, 176, 132), 1.0, 1.1))
save('stone', grade(load('cobblestone_02'), (150, 140, 120), 0.9, 1.15))
save('rock', grade(load('rock_ground'), (120, 114, 100), 1.0, 1.1))
save('mount', grade(load('rock_ground_02'), (118, 94, 70), 1.0, 1.1))
save('cave', grade(load('rock_ground'), (64, 56, 48), 1.0, 1.2))
print('done')
