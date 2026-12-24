# 이미 만든 캐릭터에 동작만 새로 뽑기: anim_jobs.json 의 작업 이름을 받아 anim_out/<작업>/ 에 저장 (게임에는 바로 안 넣음)
import json, os, sys, shutil, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_lib import req, save, wait
H = os.path.dirname(os.path.abspath(__file__))
jobs = json.load(open(f"{H}/anim_jobs.json"))
def left(): return ((req("GET", "/balance") or {}).get("subscription") or {}).get("generations")
print("남은 생성", left())
subs = []
for n in [x for x in sys.argv[1].split(",") if x]:
    j = jobs[n]; b = dict(j["body"]); b["character_id"] = open(f"{H}/out2/{j['char']}/id.txt").read().strip(); b["animation_name"] = n
    r = req("POST", "/animate-character", b)
    if not r: print("실패", n); continue
    print("맡김", n, r.get("usage"), r.get("note") or "")
    subs.append((n, j, r.get("background_job_ids") or [r.get("background_job_id")]))
for n, j, ids in subs:
    for i in ids:
        r = wait(i); print("작업", n, (r or {}).get("status"), str((r or {}).get("error") or "")[:300])
    info = req("GET", "/characters/" + open(f"{H}/out2/{j['char']}/id.txt").read().strip()) or {}
    an = [a for a in info.get("animations", []) if (a.get("display_name") or "") == n]
    if not an: print("없음", n); continue
    od = f"{H}/anim_out/{n}"; shutil.rmtree(od, ignore_errors=True); os.makedirs(od)
    for d in an[-1]["directions"]: save(d.get("frames"), od, d["direction"])
    print("받음", n, sorted(os.listdir(od))[:3], len(os.listdir(od)))
print("남은 생성", left())
