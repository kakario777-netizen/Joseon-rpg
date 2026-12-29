# 일레븐랩스 효과음 다듬기: 상태 답(JSON) → 내려받기 → 앞뒤 자르기·크기 맞추기 → godot/assets/sfx/*.ogg
#   python3 tools/eleven_sfx.py 상태.json 원본폴더 [이름만 다시 ...]
#   흐름: QkXEisAU0AIZImoet23a ("탐라도 효과음"). 문구 앞부분으로 이름을 찾는다
import json, os, sys, subprocess, urllib.request
import numpy as np
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'godot/assets/sfx')
MOB = {'Giant rat': 'rat', 'Wild boar': 'boar', 'Stray dog': 'dog', 'Wolf': 'wolf', 'Tiger': 'tiger', 'Rough bandit': 'bandit', 'Bandit man': 'bandit', 'Korean goblin': 'dokkaebi', 'Goblin brute': 'dokkaebi',
       'Tiny goblin': 'kkoma', 'Goblin shaman': 'mudang', 'Giant spider': 'spider', 'Skeleton': 'skel', 'Female ghost': 'ghost', 'Undead armored': 'knight', 'Giant sea': 'imugi', 'Ghost fire': 'wisp',
       'Stone statue': 'golem', 'Stiff': 'gangsi', 'Minotaur': 'udugwi', 'Straw': 'straw'}
ETC = {'Four separate evenly spaced footsteps of leather shoes walking on grass': 'step_grass', 'Four separate evenly spaced footsteps walking on beach': 'step_sand',
       'Four separate evenly spaced footsteps of leather shoes walking on stone': 'step_stone', 'Four separate evenly spaced footsteps wading': 'step_water', 'One wooden bow': 'bow', 'One arrow': 'arrow_hit',
       'Equipping': 'equip', 'Eating': 'eat', 'Man getting hit': 'hurt', 'Drinking': 'potion', 'Picking up': 'pickup', 'Reading a paper': 'paper', 'Quest accepted': 'quest_new', 'Quest completed': 'quest_done',
       'Entering a dungeon': 'gate', 'Resting': 'inn', 'Hero defeated': 'hero_die', 'Level up': 'levelup', 'Rare treasure': 'rare', 'Teleport': 'teleport', 'Weapon enchant success': 'ench_ok',
       'Weapon enchant failure': 'ench_fail', 'Boss monster': 'boss', 'Opening an old': 'chest', 'Gentle sea': 'amb_sea', 'Open countryside': 'amb_field', 'Night field': 'amb_night', 'Deep old forest': 'amb_forest',
       'Dark cave': 'amb_cave', 'Flooded': 'amb_cave2', 'Small old village': 'amb_village'}
SR = 44100
CUT = {'pickup': (.06, .35), 'hurt': (.05, .45), 'equip': (.35, .5), 'paper': (.2, .7), 'arrow_hit': (.05, .4), 'eat': (.8, .5), 'potion': (.15, 1.1), 'inn': (1.0, 1.4), 'ench_ok': (.25, 1.6)}
def name(p):
    for k, v in ETC.items():
        if p.startswith(k): return v
    for k, v in MOB.items():
        if p.startswith(k): return ('a_' if ' attack' in p.split(':')[0] else 'd_') + v
def read(f, ch=1, af=''):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', f, *(['-af', af] if af else []), '-f', 'f32le', '-ac', str(ch), '-ar', str(SR), '-'], capture_output=True).stdout
    x = np.frombuffer(b, np.float32).copy(); return x if ch == 1 else x.reshape(-1, ch)
def write(n, x, q='4'):
    ch = 1 if x.ndim == 1 else x.shape[1]
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ac', str(ch), '-ar', str(SR), '-i', '-', '-c:a', 'libvorbis', '-q:a', q, f'{OUT}/{n}.ogg'], input=x.astype(np.float32).tobytes(), check=True)
def env(x, w=441):
    n = len(x) // w; return np.sqrt((x[:n * w].reshape(n, w) ** 2).mean(1) + 1e-12)
def db(v): return 20 * np.log10(v + 1e-9)
def trim(x, on=-34, off=-42):
    e = db(env(x)); p = e.max(); a = np.where(e > p + on)[0][0]; b = np.where(e > p + off)[0][-1]
    x = x[max(0, a - 1) * 441:(b + 2) * 441].copy(); f = min(len(x) // 4, int(.06 * SR)); x[-f:] *= np.linspace(1, 0, f); x[:88] *= np.linspace(0, 1, 88); return x
def level(x, tgt, peak=.84):   # 가장 큰 0.1초의 크기를 맞춤. 튀는 봉우리는 부드럽게 누름
    e = env(x, 4410) if len(x) > 8820 else env(x, max(441, len(x) // 2)); x = x * 10 ** ((tgt - db(e.max())) / 20)
    return np.where(np.abs(x) > .6, np.sign(x) * (.6 + (peak - .6) * np.tanh((np.abs(x) - .6) / (peak - .6))), x)
if __name__ == '__main__':
    d = json.load(open(sys.argv[1])); raw = sys.argv[2]; only = set(sys.argv[3:]); os.makedirs(raw, exist_ok=True); done = set()
    for g in d['generations']:
        if g['model_id'] == 'iterator' or g['status'] != 'completed': continue
        n = name(g['prompt'])
        if n is None: print('이름 모름', g['prompt'][:60]); continue
        if only and n not in only: continue
        f = f'{raw}/{n}.mp3'; open(f, 'wb').write(urllib.request.urlopen(g['content_url'], timeout=60).read()); done.add(n)
        if n.startswith('amb_'):
            x = read(f, 2); g2 = np.interp(np.arange(len(x)), np.arange(len(x) // 4410) * 4410 + 2205, np.convolve(np.pad(env(x.mean(1), 4410), 2, 'wrap'), np.ones(5) / 5, 'valid')); m = np.median(g2)
            x = x * (np.minimum(1, m * 1.6 / (g2 + 1e-9)) ** .7)[:, None]   # 갑자기 큰 소리(까마귀·파도)는 눌러 줌
            r = db(np.sqrt((x ** 2).mean())); x = x * 10 ** ((-25 - r) / 20); x = np.clip(x, -.8, .8)
            e = db(env(x.mean(1), 4410)); print(f'{n:14} {len(x)/SR:5.1f}초 0.1초 크기 폭 {np.percentile(e,99)-np.percentile(e,10):4.1f}dB 이음매 {abs(x[0]-x[-1]).max():.3f}'); write(n, x, '3'); continue
        x = read(f, 1, 'highpass=f=110,highpass=f=110' if n in ('eat', 'pickup', 'paper', 'equip', 'inn') or n.startswith('step_') else '')
        if n.startswith('step_'):   # 네 걸음을 따로
            e = env(x); on = []; th = e.max() * .3
            pk = np.argsort(-e)
            for i in pk:
                if all(abs(i - j) > 22 for j in on) and e[i] > e.max() * .12: on.append(int(i))
                if len(on) == 4: break
            on.sort(); print(f'{n:14} 걸음 {[round(i*.01,2) for i in on]}')
            for k in range(4):
                i = on[k % len(on)]; nx = min([j for j in on if j > i] + [i + 34]); s = x[max(0, i - 5) * 441:min(nx - 4, i + 26) * 441].copy(); fo = len(s) // 3; s[-fo:] *= np.linspace(1, 0, fo); s[:100] *= np.linspace(0, 1, 100)
                write(f'{n}_{k+1}', level(s, -17), '3')
            continue
        y = trim(x); e = env(y)
        pk = int(np.argmax(np.convolve(e, np.ones(5) / 5, 'same')))
        pre, post = CUT.get(n, (.36, 9) if n[:2] == 'a_' else (9, 9))   # 가장 큰 때를 기준으로 앞·뒤 몇 초만 남길지
        a = max(0, pk * 441 - int(pre * SR)); y = y[a:pk * 441 + int(post * SR)].copy()
        if a: y[:882] *= np.linspace(0, 1, 882)
        f = min(len(y) // 3, int(.12 * SR)); y[-f:] *= np.linspace(1, 0, f) ** 1.5; e = env(y)
        fl = db(np.percentile(env(x), 5)) - db(env(x).max()); print(f'{n:14} {len(x)/SR:4.1f}→{len(y)/SR:4.2f}초 최대봉우리 {np.abs(x).max():.2f} 가장 큰 때 {e.argmax()*.01:.2f}초 바닥 {fl:.0f}dB')
        write(n, level(y, -15 if n[:2] in ('a_', 'd_') else -16))
    print('받음', len(done))
