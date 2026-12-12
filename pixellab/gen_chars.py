# 픽셀랩 캐릭터 새로 뽑기 (줄 세워 한꺼번에): chars.json의 캐릭터를 만들고 → 동작을 모두 맡긴 뒤 → 끝나면 그림을 out/<이름>/ 에 저장
# 끊겨도 다시 돌리면 이어서 함: out/<이름>/id.txt(캐릭터), submitted.json(맡긴 동작)
import json, os, sys, time
sys.path.insert(0, os.path.dirname(__file__))
import importlib.util
spec = importlib.util.spec_from_file_location("g", os.path.join(os.path.dirname(__file__), "gen_lib.py")); g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)
req, save = g.req, g.save
job = json.load(open(sys.argv[1])); root = sys.argv[2]; os.makedirs(root, exist_ok=True)
MIN_GEN = 150

def gens():
    b = req("GET", "/balance") or {}
    return float((b.get("subscription") or {}).get("generations", 0)), b
gl, b = gens(); print("잔액:", json.dumps(b))
pend = []   # 기다릴 작업들
ids = {}
# 1) 캐릭터 만들기
for c in job["chars"]:
    od = f"{root}/{c['name']}"; os.makedirs(od, exist_ok=True)
    if os.path.exists(f"{od}/id.txt"): ids[c["name"]] = open(f"{od}/id.txt").read().strip(); continue
    r = req("POST", "/create-character-v3", c["create"])
    if not r or not r.get("character_id"): print("만들기 실패", c["name"], r); continue
    ids[c["name"]] = r["character_id"]; open(f"{od}/id.txt", "w").write(r["character_id"])
    print("만듦", c["name"], r["character_id"], r.get("usage"))
    pend += r.get("background_job_ids") or ([r["background_job_id"]] if r.get("background_job_id") else [])
def wait_all(js):
    left = list(js); t0 = time.time()
    while left and time.time() - t0 < 4 * 3600:
        nl = []
        for j in left:
            st = ((req("GET", f"/background-jobs/{j}") or {}).get("status"))
            if st in ("processing", "pending", "queued", None): nl.append(j)
            elif st != "completed": print("작업", j, st)
        left = nl
        if left: print("남은 작업", len(left)); time.sleep(20)
wait_all(pend); pend = []
# 2) 동작 맡기기 (캐릭터 하나에 동작 여럿, 동시 칸이 차면 req가 기다렸다 다시 넣음)
for c in job["chars"]:
    cid = ids.get(c["name"])
    if not cid: continue
    od = f"{root}/{c['name']}"; sf = f"{od}/submitted.json"
    done = json.load(open(sf)) if os.path.exists(sf) else {}
    info = req("GET", f"/characters/{cid}") or {}
    if info.get("status") not in (None, "completed"): print("캐릭터 아직", c["name"], info.get("status"))
    have = {(a.get("display_name") or a.get("animation_type") or "") for a in info.get("animations", [])}
    for a in c["anims"]:
        if a["name"] in done or a["name"] in have: continue
        gl, _ = gens()
        if gl < MIN_GEN: print("생성 잔량 부족 — 멈춤", gl); break
        body = dict(a["body"]); body["character_id"] = cid; body["animation_name"] = a["name"]
        r = req("POST", "/animate-character", body)
        if not r: print("동작 실패", c["name"], a["name"]); continue
        js = r.get("background_job_ids") or ([r["background_job_id"]] if r.get("background_job_id") else [])
        done[a["name"]] = js; json.dump(done, open(sf, "w")); pend += js
        print("맡김", c["name"], a["name"], len(js), r.get("usage"))
wait_all(pend)
# 3) 다 된 캐릭터 그림 받기
for c in job["chars"]:
    cid = ids.get(c["name"])
    if not cid: continue
    od = f"{root}/{c['name']}"
    info = req("GET", f"/characters/{cid}")
    if not info: continue
    for f in os.listdir(od):
        if f.startswith("c_"): os.remove(f"{od}/{f}")
    json.dump(info, open(f"{od}/info.json", "w"), ensure_ascii=False, indent=1)
    print("받음", c["name"], [(a.get("display_name") or a.get("animation_type"), len(a.get("directions", []))) for a in info.get("animations", [])], save(info, od, "c"))
print("잔액:", json.dumps(gens()[1]))
