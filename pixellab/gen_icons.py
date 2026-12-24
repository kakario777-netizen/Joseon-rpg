# 아이템 아이콘 뽑기: icons.json에서 아직 없는 것(또는 지정한 것)만 픽셀랩으로 만든다 → pixellab/icons_out/<id>.png
# 사용: gen_icons.py [id,id,...]  (비우면 없는 것 전부)
import base64, io, json, os, sys, tempfile, urllib.request
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from gen_lib import req, wait, save
C = json.load(open("pixellab/icons.json")); OUT = "pixellab/icons_out"; os.makedirs(OUT, exist_ok=True)
pick = [x for x in (sys.argv[1] if len(sys.argv) > 1 else "").replace(" ", "").split(",") if x]
ids = pick or [k for k in C["items"] if not os.path.exists(f"{OUT}/{k}.png")]
S = C["size"]
def bal(): return ((req("GET", "/balance") or {}).get("subscription") or {}).get("generations")
b0 = bal(); print("남은 횟수(전):", b0)
# 그림체 기준: 이미 뽑아 둔 기준 아이콘이 있으면 같은 그림체로
ref = None; rp = f"{OUT}/{C['ref']}.png"
if os.path.exists(rp):
    b = base64.b64encode(open(rp, "rb").read()).decode()
    ref = [{"image": {"type": "base64", "base64": b}, "size": {"width": S, "height": S}}, {"image": {"type": "base64", "base64": b}, "width": S, "height": S}, {"image": {"type": "base64", "base64": b}}, {"type": "base64", "base64": b}, {"type": "base64", "base64": b, "width": S, "height": S}]
    try:
        d = json.load(urllib.request.urlopen(urllib.request.Request("https://api.pixellab.ai/v2/openapi.json", headers={"User-Agent": "Mozilla/5.0"})))["components"]["schemas"]
        print(json.dumps({k: d.get(k, {}).get("properties") for k in ("ProFlashReferenceImage", "ProFlashStyleOptions")}))
    except Exception as e: print("문서 못 읽음", e)
form = [0]
def one(k):
    body = {"description": C["style"] + C["items"][k] + ".", "image_size": {"width": S, "height": S}, "no_background": True, "seed": abs(hash(k)) % 9999 if pick else 7}
    r = None
    if ref and k != C["ref"]:
        while form[0] < len(ref):
            f = form[0]; r = req("POST", "/create-image-pro-flash", {**body, "style_image": ref[f]})
            if r: break
            if form[0] == f: form[0] += 1
    if not r: r = req("POST", "/create-image-pro-flash", body)
    if not r: print("실패", k); return
    j = wait(r["background_job_id"]) if r.get("background_job_id") else r
    with tempfile.TemporaryDirectory() as t:
        save((j or {}).get("last_response", j), t, "job")
        fs = [f for f in sorted(os.listdir(t)) if "original" not in f]
        if not fs: print("그림 없음", k, (j or {}).get("status")); return
        im = Image.open(f"{t}/{fs[0]}").convert("RGBA"); im.save(f"{OUT}/{k}.png"); im.resize((S * 3, S * 3), Image.NEAREST).save(f"godot/assets/icons/{k}.png"); print(k, im.size, im.getbbox(), "예상", r.get("estimated_generations"))
if ref and len(ids) > 1: one(ids[0]); ids = ids[1:]   # 첫 장으로 요청 형식을 확정
with ThreadPoolExecutor(5) as ex: list(ex.map(one, ids))
b1 = bal(); print("남은 횟수(후):", b1, "사용:", round((b0 or 0) - (b1 or 0), 1))
