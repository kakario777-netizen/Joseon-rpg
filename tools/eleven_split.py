# 한 파일에 여러 번 담긴 소리(베기·타격·빗나감…)를 잘라 이름_1, 이름_2 …로. 흐름 "탐라도 효과음"의 combat_ui 목록
#   python3 tools/eleven_split.py 원본폴더 [이름 ...]
import sys
from eleven_sfx import *
# 이름: (쓸 가장 큰 때(초)들, 앞, 뒤 길이(초), 크기 dB)
S = {'swing': ([.95, 1.97, 2.97, 3.97], .05, .24, -15), 'miss': ([.36, 2.18, 5.42], .05, .26, -21),
     'hit': ([.8, 1.78, 2.75, 4.11, 5.04], .015, .3, -12), 'hit_bone': ([.2, 1.58, 3.03, 4.27], .03, .34, -13), 'hit_stone': ([.37, 2.44, 4.42], .015, .42, -15),
     'hit_armor': ([.1, 1.08, 2.1, 3.09, 5.05], .035, .38, -15), 'hit_straw': ([.56, 2.83, 4.75], .02, .36, -13), 'hit_ghost': ([.24], .1, .5, -13),
     'crit': ([.3, 4.05], .13, .6, -10), 'coin': ([.39], .03, .75, -16), 'click': ([1.14, 2.86], .01, .12, -22)}
if __name__ == '__main__':
    for n, (ts, pre, post, lv) in S.items():
        if sys.argv[2:] and n not in sys.argv[2:]: continue
        x = read(f'{sys.argv[1]}/{n}.mp3')
        pre0 = pre
        for k, t in enumerate(ts):
            pre = pre0; i = int(t * SR); w = np.abs(x[max(0, i - 3000):i + 3000]); i = max(0, i - 3000) + int(w.argmax())
            if n in ('crit', 'hit_armor', 'hit_bone', 'hit_ghost'):   # 칼이 닿는 순간과 맞게 소리가 커지는 때부터
                e = env(x[max(0, i - int(pre * SR)):i + 4000]); i = max(0, i - int(pre * SR)) + int(np.where(e > e.max() * .2)[0][0]) * 441; pre = .005
            y = x[max(0, i - int(pre * SR)):i + int(post * SR)].copy(); y[:60] *= np.linspace(0, 1, 60); f = len(y) // 2; y[-f:] *= np.linspace(1, 0, f) ** 1.3
            m = f'{n}_{k+1}' if len(ts) > 1 else n; y = level(y, lv); write(m, y, '4'); print(f'{m:12} {len(y)/SR:.2f}초 봉우리 {np.abs(y).max():.2f} 가장 큰 때 {env(y).argmax()*.01:.2f}')
    for k in range(3):   # 엽전 줍기는 따로 뽑은 세 벌
        if sys.argv[2:] and 'coin_up' not in sys.argv[2:]: break
        y = trim(read(f'{sys.argv[1]}/coin_up{k}.mp3')); f = len(y) // 3; y[-f:] *= np.linspace(1, 0, f); write(f'coin_up_{k+1}', level(y, -18), '4'); print(f'coin_up_{k+1} {len(y)/SR:.2f}초')
