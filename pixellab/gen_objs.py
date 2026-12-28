# 지도에 놓을 작은 물건 몇 개: objs.json → objs_out/<이름>.png (이미 있으면 건너뜀)
import json, os, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_lib import req, wait, save
H = os.path.dirname(os.path.abspath(__file__)); os.makedirs(f"{H}/objs_out", exist_ok=True)
for k, d in json.load(open(f"{H}/objs.json")).items():
    if os.path.exists(f"{H}/objs_out/{k}.png"): continue
    r = req("POST", "/create-image-pro-flash", {"description": d, "image_size": {"width": 128, "height": 128}, "no_background": True, "seed": 11})
    if not r: print("실패", k); continue
    j = wait(r["background_job_id"]) if r.get("background_job_id") else r
    with tempfile.TemporaryDirectory() as t:
        save((j or {}).get("last_response", j), t, "job"); fs = [f for f in sorted(os.listdir(t)) if "original" not in f]
        if fs: os.replace(f"{t}/{fs[0]}", f"{H}/objs_out/{k}.png") if False else open(f"{H}/objs_out/{k}.png", "wb").write(open(f"{t}/{fs[0]}", "rb").read()); print("받음", k)
