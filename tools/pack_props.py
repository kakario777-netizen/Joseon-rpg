# 픽셀랩 소품(pixellab/out/obj_<이름>/*.png) → 투명 여백 자르기 → pixellab/props_out/<이름>.png (검수 후 assets/props로 옮김)
import glob, os
from PIL import Image
os.makedirs('pixellab/props_out', exist_ok=True)
for d in sorted(glob.glob('pixellab/out/obj_*')):
    fs = [f for f in glob.glob(d + '/*.png')]
    if not fs: print(d, '그림 없음'); continue
    f = max(fs, key=os.path.getsize); im = Image.open(f).convert('RGBA'); bb = im.getbbox()
    if not bb: print(d, '빈 그림'); continue
    im.crop(bb).save('pixellab/props_out/' + os.path.basename(d)[4:] + '.png'); print(d, im.size, bb)
