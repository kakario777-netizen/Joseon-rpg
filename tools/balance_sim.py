import json, math, copy, sys
G0=json.load(open(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','godot','data','game_data.json')))
TRAVEL=7.0
BUY=['jipsin','wood_shield','jeonrip','hwando','leather','dopo','leather_glove','tugu','cheoltoe','leather_boots','swaeja','E','iron_armor','E','E','A','A','E']
def run(mods=None, quests=None, verbose=True):
    G=copy.deepcopy(G0); M=G['monsters']; I=G['items']; T=G['expTable']
    if mods: mods(G)
    S=dict(lv=1,exp=0,mhp=32,str=16,dex=12,con=16,gold=0,clock=0.0,pots=0,rest=0.0,wen=0,aen=0)
    gear={'wpn':'wood_sword'}; bi=[0]
    def ac():
        a=10-S['aen']
        for s,i in gear.items():
            if s!='wpn': a-=I[i].get('ac',0)
        return a
    def pstr(): return S['str']+sum(I[i].get('str',0) for i in gear.values())
    def fight(mid):
        m=M[mid]; w=I[gear['wpn']]
        ch=min(.95,max(.15,.4+S['lv']*.02+(S['dex']-10)*.02+m['ac']*.035-m['lv']*.025+S['wen']*.02))
        avg=(w['dmg'][0]+w['dmg'][1])/2+S['wen']+int((pstr()-12)/2)
        if m.get('undead'): avg+=w.get('undead',0)
        avg*=1+(.08+S['wen']*.01)*.6
        t=m['hp']/(ch*max(1,avg))
        mch=min(.95,max(.08,.3+m['lv']*.04+ac()*.035-S['lv']*.01))
        taken=(t/1.6)*mch*(m['dmg'][0]+m['dmg'][1])/2
        return t,taken
    def shop():
        while bi[0]<len(BUY):
            k=BUY[bi[0]]
            if k=='E':
                if S['gold']<300+150: return
                S['gold']-=300; S['wen']+=1
            elif k=='A':
                if S['gold']<200+150: return
                S['gold']-=200; S['aen']+=1
            else:
                p=I[k]['price']
                if S['gold']<p+150: return
                S['gold']-=p; slot=I[k]['slot']
                if slot!='wpn' or I[k]['dmg'][1]>I[gear['wpn']]['dmg'][1]: gear[slot]=k
            bi[0]+=1
    def lvup():
        while S['exp']>=T[S['lv']]:
            S['exp']-=T[S['lv']]; S['lv']+=1; S['mhp']+=12+(S['con']-12)//2
            if S['lv']%5==0: S['str']+=1
    def kill(mid):
        m=M[mid]; t,taken=fight(mid)
        reg=(1+S['lv']//4)/6*(t+TRAVEL)
        net=max(0,taken-reg)
        npot=net/18; cost=npot*25
        if S['gold']>=cost: S['gold']-=cost; S['pots']+=npot
        else:
            S['rest']+=net/((1+S['lv']//4)/2); S['clock']+=net/((1+S['lv']//4)/2)
        S['clock']+=t+TRAVEL; S['exp']+=m['exp']*G.get('xm',1); lvup()
        for d in m['drops']:
            if d[0]=='yeopjeon': S['gold']+=sum(d[2])/2*G.get('gm',1)
        shop()
    def safe(mid,f=.45): return fight(mid)[1]<S['mhp']*f
    GR=['rat','boar','dog','wolf','bandit','dokkaebi','skeleton','spider','wonggwi','skel_knight']
    def best():
        c=[x for x in GR if safe(x)]
        return max(c,key=lambda x:M[x]['exp']/(fight(x)[0]+TRAVEL)) if c else 'rat'
    def ready(mid,f=.45):
        while not safe(mid,f):
            b=best()
            for _ in range(10): kill(b)
    out=[]
    def rep(q): out.append(f"{q:<16} Lv{S['lv']:>2} 누적 {S['clock']/60:5.0f}분 엽전{S['gold']:6.0f} 무기 {I[gear['wpn']]['name']}+{S['wen']} AC{ac():>3} 휴식{S['rest']/60:4.0f}분")
    for q in G['quests']:
        g=q['goal']
        if 'level' in g:
            while S['lv']<g['level']: kill(best())
        else:
            mid=g['kind']; boss=M[mid].get('boss')
            if boss:
                while fight(mid)[1] > S['mhp']+ (S['gold']/80)*45*0.5 or fight(mid)[1]>S['mhp']*4:
                    for _ in range(20): kill(best())
                t,tk=fight(mid); S['pots']+=tk/45; S['gold']-=max(0,tk-S['mhp']*.6)/45*80; S['clock']+=t+180
                S['exp']+=M[mid]['exp']; lvup()
                for d in M[mid]['drops']:
                    if d[0]=='yeopjeon': S['gold']+=sum(d[2])/2
            else:
                ready(mid)
                for _ in range(g['n']): kill(mid)
        r=q.get('reward',{}); S['gold']+=r.get('gold',0)
        rep(q['id']+' '+q['hud'][:9]); S.setdefault('qt',[]).append(S['clock']/60); S.setdefault('ql',[]).append(S['lv'])
    if verbose: print('\n'.join(out))
    S['out']=out
    return S
if __name__=='__main__': run()
