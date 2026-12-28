# 효과음 직접 합성 (저작권 걱정 없음) → godot/assets/sfx/*.wav
import numpy as np, wave, os
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot/assets/sfx')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, r=None, curve=3.0):
    x = np.linspace(0, 1, n); e = np.minimum(1, x / max(a, 1e-4) * (n / SR) ** -1 * 0 + x * (SR * len(x) / SR) / max(1, a * SR)) if False else None
    att = max(1, int(a * SR)); e = np.ones(n); e[:att] = np.linspace(0, 1, att)
    e *= (1 - np.linspace(0, 1, n)) ** curve
    return e
def lp(x, k):   # 간단 저역 통과
    y = np.copy(x)
    for i in range(1, len(y)): y[i] = y[i - 1] + k * (y[i] - y[i - 1])
    return y
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def sine(f, d, ph=0):
    tt = t(d); f = np.broadcast_to(f, tt.shape) if np.ndim(f) else f
    return np.sin(2 * np.pi * np.cumsum(np.broadcast_to(f, tt.shape)) / SR + ph)
def sweep(f0, f1, d): return sine(np.geomspace(f0, f1, int(SR * d)), d)
def save(name, x, vol=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * vol
    with wave.open(f'{OUT}/{name}.wav', 'w') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
def mix(*xs):
    n = max(len(x) for x in xs); o = np.zeros(n)
    for x in xs: o[:len(x)] += x
    return o
# 칼 휘두르기: 띠 잡음이 올라갔다 내려감
d = 0.2; n = noise(d); bp = lp(n, 0.35) - lp(n, 0.05)
save('swing', bp * np.sin(np.linspace(0, np.pi, len(bp))) ** 2, 0.55)
save('miss', (lp(noise(0.16), 0.2) - lp(noise(0.16), 0.04)) * np.sin(np.linspace(0, np.pi, int(SR * .16))) ** 2, 0.35)
# 맞기: 둔탁한 쿵 + 딱
thump = sweep(140, 55, 0.14) * env(int(SR * .14), 0.002, curve=2.5)
click = lp(noise(0.03), 0.6) * env(int(SR * .03), 0.001, curve=4)
save('hit', mix(thump, click * 0.7), 0.85)
ring = sum(sine(f, 0.4) * a for f, a in ((1320, .5), (1795, .35), (2630, .25))) * env(int(SR * .4), 0.002, curve=3)
save('crit', mix(thump * 1.2, click, ring * 0.6), 0.9)
# 몹 쓰러짐: 낮게 깔리는 소리
growl = lp(noise(0.5), 0.08) * env(int(SR * .5), 0.01, curve=1.6) + sweep(160, 50, 0.5) * 0.4 * env(int(SR * .5), 0.01, curve=2)
save('mob_die', growl, 0.7)
# 내가 맞음
save('hurt', mix(thump, (np.sign(sweep(210, 120, 0.15)) * 0.3) * env(int(SR * .15), 0.003, curve=2)), 0.7)
# 엽전 딸깍
c1 = mix(sine(2200, .12) * env(int(SR * .12), .001, curve=5), np.pad(sine(2900, .15) * env(int(SR * .15), .001, curve=5), (int(SR * .05), 0)))
save('coin', c1, 0.6)
save('pickup', sine(880, .1) * env(int(SR * .1), .002, curve=4) + sine(1320, .1) * .5 * env(int(SR * .1), .002, curve=4), 0.5)
# 엽전 자동 줍기: 짜르릉 — 놋쇠 엽전 여럿이 차례로 부딪히며 위로 올라가는 소리
def brass(f, d): return sum(sine(f * m, d) * w * env(int(SR * d), .001, curve=c) for m, w, c in ((1, 1, 5), (1.48, .55, 6), (2.31, .5, 7), (3.17, .3, 9)))
cu = np.zeros(int(SR * .62))
for k, (at, f) in enumerate(((0, 2350), (.035, 2790), (.066, 2500), (.1, 3130), (.14, 3520), (.19, 4180))):
    b = brass(f, .4) * (.55 + .1 * k); i0 = int(at * SR); cu[i0:i0 + len(b)] += b[:len(cu) - i0]
save('coin_up', cu, 0.55)
# 물약 꿀꺽
gl = sine(260 + 90 * np.sin(np.linspace(0, 30, int(SR * .35))), .35) * env(int(SR * .35), .01, curve=1.5)
save('potion', gl, 0.6)
# 레벨업: 종소리 아르페지오
def bell(f, d=0.9): return sum(sine(f * m, d) * a for m, a in ((1, 1), (2.01, .4), (3.02, .2))) * env(int(SR * d), .002, curve=2.5)
lv = np.zeros(int(SR * 1.3))
for i, f in enumerate((523, 659, 784, 1047)):
    b = bell(f); s = int(SR * .12 * i); lv[s:s + len(b)] += b[:len(lv) - s]
save('levelup', lv, 0.75)
# 강화 성공: 반짝이며 올라감
sh = np.zeros(int(SR * .9))
for i in range(9):
    f = 900 * 1.12 ** i; b = sine(f, .35) * env(int(SR * .35), .002, curve=3); s = int(SR * .06 * i); sh[s:s + len(b)] += b
save('ench_ok', sh + sweep(300, 1200, .9) * 0.15 * np.sin(np.linspace(0, np.pi, int(SR * .9))), 0.7)
# 강화 실패(증발): 지지직 + 떨어짐
cr = noise(0.6) * (rng.uniform(0, 1, int(SR * .6)) > 0.85) * env(int(SR * .6), .002, curve=1.2)
save('ench_fail', mix(cr, sweep(700, 90, .6) * .5 * env(int(SR * .6), .002, curve=1.5)), 0.8)
# 희귀 드롭: 화음 + 반짝
rr = sum(bell(f, 1.4) for f in (784, 988, 1175, 1568))
sp = np.zeros(int(SR * 1.4))
for i in range(14):
    s = int(rng.uniform(0, 1.1) * SR); b = sine(rng.uniform(2500, 4500), .08) * env(int(SR * .08), .001, curve=4); sp[s:s + len(b)] += b * .5
save('rare', rr + sp, 0.8)
# 보스 출현: 북 + 낮은 나팔
dr = np.zeros(int(SR * 1.6))
for i, s in enumerate((0, .35, .7)):
    b = sweep(90, 40, .35) * env(int(SR * .35), .002, curve=2); k = int(SR * s); dr[k:k + len(b)] += b
horn = (np.sign(sine(110, 1.6)) * .25 + sine(165, 1.6) * .3) * np.minimum(1, np.linspace(0, 4, int(SR * 1.6))) * env(int(SR * 1.6), .3, curve=1.5)
save('boss', dr + lp(horn, 0.15), 0.85)
save('teleport', sweep(200, 2400, .45) * np.sin(np.linspace(0, np.pi, int(SR * .45))) + lp(noise(.45), .3) * .2, 0.6)
save('click', sine(1500, .03) * env(int(SR * .03), .001, curve=5), 0.35)
save('step', lp(noise(.05), .15) * env(int(SR * .05), .002, curve=3), 0.25)
print(sorted(os.listdir(OUT)))
