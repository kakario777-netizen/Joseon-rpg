# PixelLab 생성기: job.json의 작업을 순서대로 요청 → 완료까지 대기 → 그림을 out/<이름>/ 에 저장
import json, os, sys, time, urllib.request, urllib.error, base64
API = "https://api.pixellab.ai/v2"
T = os.environ.get("PIXELLAB_TOKEN", "")
if not T: sys.exit("토큰 없음")

def req(method, path, body=None, auth=True):
    url = path if path.startswith("http") else API + path
    h = {"Content-Type": "application/json", "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36", "Accept": "*/*"}
    if auth and url.startswith(API): h["Authorization"] = "Bearer " + T
    r = urllib.request.Request(url, data=json.dumps(body).encode() if body is not None else None, headers=h, method=method)
    for tryn in range(60):   # 동시 작업 칸이 모자라면(429) 기다렸다 다시
        try:
            with urllib.request.urlopen(r, timeout=120) as f:
                d = f.read()
                return json.loads(d) if f.headers.get_content_type() == "application/json" else d
        except urllib.error.HTTPError as e:
            msg = e.read()[:800].decode(errors="replace")
            if e.code == 429 and tryn < 59:
                time.sleep(30); r = urllib.request.Request(url, data=json.dumps(body).encode() if body is not None else None, headers=h, method=method); continue
            print("HTTP", e.code, method, path, msg); return None
        except Exception as e:
            print("오류", method, path, e); time.sleep(10)
    return None

def wait(job):
    for _ in range(180):
        j = req("GET", f"/background-jobs/{job}")
        st = (j or {}).get("status")
        if st not in ("processing", "pending", "queued", None): return j
        time.sleep(5)
    return None

def save(obj, out, pre=""):
    # 응답 안의 이미지(URL·base64)를 모두 찾아 저장
    n = 0
    if isinstance(obj, dict):
        if obj.get("type") == "base64" and obj.get("base64"):
            open(f"{out}/{pre or 'img'}.png", "wb").write(base64.b64decode(obj["base64"])); return 1
        for k, v in obj.items(): n += save(v, out, f"{pre}_{k}" if pre else k)
    elif isinstance(obj, list):
        for i, v in enumerate(obj): n += save(v, out, f"{pre}_{i}")
    elif isinstance(obj, str) and obj.startswith("http") and any(x in obj.lower() for x in (".png", ".gif", "image", "storage", "blob")):
        d = req("GET", obj, auth=False)
        if isinstance(d, bytes) and d[:4] == b"\x89PNG":
            open(f"{out}/{pre}.png", "wb").write(d); return 1
    return n

job = json.load(open(sys.argv[1])); root = sys.argv[2]
made = {}   # 이번에 만든 캐릭터: 작업 이름 → character_id ("character_ref"로 다음 작업에서 씀)
for d in os.listdir(root) if os.path.isdir(root) else []:   # 예전에 만든 것도 이어 쓰기
    f = f"{root}/{d}/info.json"
    if os.path.exists(f): made[d] = json.load(open(f)).get("id")
print("잔액:", json.dumps(req("GET", "/balance")))
GROUP = int(sys.argv[3]) if len(sys.argv) > 3 else 0
for t in job["tasks"]:
    if GROUP and t.get("group", 1) != GROUP: continue
    od = f"{root}/{t['name']}"
    if not t.get("redo") and (os.path.exists(f"{od}/info.json") or (os.path.isdir(od) and any(f.endswith(".png") for f in os.listdir(od)))): print("이미 있음:", t["name"]); continue
    out = f"{root}/{t['name']}"; os.makedirs(out, exist_ok=True)
    print("==", t["name"], t.get("path", "fetch"))
    if t.get("character_ref"):
        t.setdefault("body", {})["character_id"] = made.get(t["character_ref"])
        if not t["body"]["character_id"]: print("캐릭터 없음:", t["character_ref"]); continue
    def init(t):   # 밑그림(지금 그림)을 크기에 맞춰 base64로
        if not t.get("init_file"): return
        from PIL import Image; import io
        W, H = t["body"]["image_size"]["width"], t["body"]["image_size"]["height"]
        im = Image.open(t["init_file"]).convert("RGBA"); im.thumbnail((W, H), Image.LANCZOS)
        c = Image.new("RGBA", (W, H)); c.paste(im, ((W - im.width) // 2, H - im.height), im)
        b = io.BytesIO(); c.save(b, "PNG"); t["body"]["init_image"] = {"type": "base64", "base64": base64.b64encode(b.getvalue()).decode()}
    init(t)
    r = {"character_id": t["fetch"]} if t.get("fetch") else req("POST", t["path"], t["body"])
    if not r and t.get("fallback"):   # 크기·템플릿 등이 안 맞으면 대체 값으로 한 번 더
        fb = dict(t["fallback"])
        for k in fb.pop("_remove", []): t["body"].pop(k, None)
        t["body"].update(fb); init(t); print("대체 값으로 다시:", t["name"]); r = req("POST", t["path"], t["body"])
    if not r: continue
    if isinstance(r, dict) and not r.get("background_job_id") and not r.get("background_job_ids") and not r.get("character_id"):
        print("바로 받은 그림", save(r, out, "img"))
    if not t.get("fetch"): print("응답:", {k: v for k, v in r.items() if k not in ("usage", "image")}, "사용:", r.get("usage"))
    jobs = r.get("background_job_ids") or ([r["background_job_id"]] if r.get("background_job_id") else [])
    for jb in jobs:
        j = wait(jb); print("작업", jb, (j or {}).get("status"))
        if j: save(j.get("last_response"), out, "job")
    cid = r.get("character_id") or t.get("body", {}).get("character_id")
    if cid: made[t["name"]] = cid
    if cid:
        c = req("GET", f"/characters/{cid}")
        if c:
            json.dump({k: v for k, v in c.items()}, open(f"{out}/info.json", "w"), ensure_ascii=False, indent=1)
            print("캐릭터:", c.get("id"), c.get("width"), c.get("height"), c.get("status"), "저장", save(c, out, "c"))
print("잔액:", json.dumps(req("GET", "/balance")))
