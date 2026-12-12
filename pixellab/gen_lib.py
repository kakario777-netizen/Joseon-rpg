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

