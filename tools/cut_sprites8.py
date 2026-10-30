import cv2, numpy as np, json, os
from PIL import Image
img=Image.open('/mnt/user-data/attachments/dc40d92c-302b-591e-9392-9fdbb55c2c73/ac518836-image.png')
a=np.asarray(img).copy(); al=a[...,3]
B=json.load(open('blobs.json'))
NL=["hero","npc_guide","npc_shop","npc_smith","m_bandit","m_bandit_ar","m_bandit_boss","m_dokkaebi","m_skeleton","m_skel_knight"]
NR=["m_wonggwi","m_imugi","m_rat","m_dog","m_wolf","m_boar","m_tiger","m_spider","m_spider_k","scarecrow"]
DIRS=["s","sw","w","nw","n","ne","e","se"]
os.makedirs('D',exist_ok=True)
meta={}
for side,names in (('L',NL),('R',NR)):
    rows=B[side]
    cols=np.median(np.array([[b[0]+b[2]/2 for b in r] for r in rows if len(r)==8]),0)
    edges=[cols[0]-(cols[1]-cols[0])/2]+[(cols[i]+cols[i+1])/2 for i in range(7)]+[cols[7]+(cols[7]-cols[6])/2]
    for r,name in zip(rows,names):
        y0=min(b[1] for b in r)-2; y1=max(b[1]+b[3] for b in r)+2
        frames=[]
        for d in range(8):
            x0=int(edges[d]); x1=int(edges[d+1])
            c=a[y0:y1,x0:x1].copy()
            m=(c[...,3]>90).astype(np.uint8)
            k,L,st,_=cv2.connectedComponentsWithStats(cv2.dilate(m,np.ones((3,3),np.uint8)))
            if name=="npc_guide":   # 갓 꼭대기에 겹친 글씨: 맨 위 줄들에서 가운데 좁은 기둥만 남김
                ys,xs=np.where(m[16:40]>0); cx=int(np.median(xs))
                for yy in range(0,18):
                    row=m[yy]; nz=np.where(row>0)[0]
                    if len(nz)==0: continue
                    m[yy,:]=0
                ys2=np.where(m.any(1))[0]
                k,L,st,_=cv2.connectedComponentsWithStats(cv2.dilate(m,np.ones((3,3),np.uint8)))
            keep=np.zeros(m.shape,bool)
            big=1+np.argmax(st[1:,4])
            for j in range(1,k):
                if j!=big and st[j,3]<20 and st[j,1]+st[j,3]<st[big,1]+10: continue   # 방향 글씨
                if st[j,4]>=40 or j==big: keep|=(L==j)
            # 흐린 그림자는 반투명 유지, 외곽 번짐(글로우)은 제거
            keep=cv2.dilate(keep.astype(np.uint8),np.ones((3,3),np.uint8)).astype(bool)
            # 위쪽에 떨어진 글씨 덩어리(빈 줄로 분리) 제거
            rows_any=(keep&(c[...,3]>90)).any(1); ys=np.where(rows_any)[0]
            if len(ys):
                top=ys[0]; yy=top
                while yy<len(rows_any) and rows_any[yy]: yy+=1
                if yy-top<20 and yy<top+22:
                    gap=yy
                    while gap<len(rows_any) and not rows_any[gap]: gap+=1
                    if gap>yy: keep[:yy+1]=False
            alpha=np.where(keep,c[...,3],0)
            alpha=np.where(alpha<40,0,alpha)
            c[...,3]=alpha
            frames.append(c)
        H=max(f.shape[0] for f in frames); W=max(f.shape[1] for f in frames)
        # 같은 크기 칸에 모아 한 장(8방향 가로)으로
        sheet=np.zeros((H,W*8,4),np.uint8); cxs=[]
        for d,f in enumerate(frames):
            h,w=f.shape[:2]; ox=d*W+(W-w)//2; sheet[H-h:,ox:ox+w]=f
            sol=f[...,3]>200; xs=np.where(sol[:int(h*0.75)].any(0))[0]
            body=np.where(sol.sum(0)>2)[0]
            # 발 위치: 단단한 픽셀의 아래쪽 30% 가로 중심
            low=sol[int(h*0.7):]; lx=np.where(low.any(0))[0]
            cxs.append(float((W-w)//2+(lx.min()+lx.max())/2) if len(lx) else W/2)
        # 실제 발 바닥 높이
        solid=sheet[...,3]>200; ys=np.where(solid.any(1))[0]
        Image.fromarray(sheet).save(f'D/{name}.png')
        meta[name]={'w':W,'h':H,'cx':cxs,'foot':int(ys.max())}
json.dump(meta,open('D/meta.json','w'))
print({k:(v['w'],v['h']) for k,v in meta.items()})
