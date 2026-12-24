import math
CUR=dict(p=dict(plate=12,silicon=4,circuit=45,module=130),c=dict(extractor=60,smelter=90,drill=70,assembler=140,workshop=160,relay=25,mast=90,generator=80,pylon=120,robot=60,belt=2),wage=0,demand=None,order=1.0,trust=400,
 obj={2:[('h',4),('r','plate',20),('r','circuit',15),('o',2),('h',8),('u',400),('n','circuit',50)],
      3:[('h',9),('r','module',10),('o',3),('h',14),('u',2000),('n','module',40)],
      4:[('h',15),('i',3),('o',2),('h',20),('u',2500),('n','module',120)],
      5:[('h',25),('o',2),('s',4),('h',30),('u',4000),('n','module',60)],
      6:[('n','module',20),('o',3),('py',3),('w',3)]})
NEW=dict(p=dict(plate=5,silicon=2,circuit=14,module=36),c=dict(extractor=120,smelter=200,drill=140,assembler=320,workshop=400,relay=40,mast=160,generator=160,pylon=250,robot=180,belt=2),wage=10,demand=dict(plate=60,silicon=30,circuit=15,module=10),order=0.5,trust=100,
 obj={2:[('h',4),('r','plate',60),('r','circuit',20),('o',4),('h',8),('u',1200),('r','circuit',40)],
      3:[('h',9),('r','module',10),('o',5),('h',14),('u',5000),('r','module',30)],
      4:[('h',15),('i',3),('o',5),('h',20),('u',8000),('r','module',60)],
      5:[('h',25),('o',5),('s',6),('h',30),('u',12000),('r','module',90)],
      6:[('r','module',120),('o',6),('py',6),('w',5)]})
MARK={2:1,3:2,4:3,5:4,6:4}
def run(S,credits,start_plate,pas):
    t=0;mach=dict(extractor=0,smelter=0,drill=0,assembler=0,workshop=0);robots=0;houses=0;out=[]
    cap=dict(plate=start_plate,circuit=0,module=0); kept=0
    mach['smelter']=math.ceil(start_plate/36);mach['extractor']=2*0+math.ceil(start_plate/36);robots=mach['smelter']*2
    p,c=S['p'],S['c']
    def income(ch):
        s=dict(module=cap['module'],circuit=cap['circuit']-cap['module'],plate=max(cap['plate']-cap['circuit']-cap['module'],0))
        s['circuit']=max(s['circuit'],0);tot=0
        for k,v in s.items():
            if S['demand']:
                full=min(v,S['demand'][k]);rest=v-full;tot+=full*p[k]
                m=min(rest,S['demand'][k]*MARK[ch]);tot+=m*p[k]*.5*.5+(rest-m)*p[k]*.2
            else: tot+=v*p[k]
        return max(tot-S['wage']*(sum(mach.values())-robots),5)
    waitm=0
    def spend(cost,acts,ch):
        nonlocal credits,t,waitm
        T=acts*pas/60;I=income(ch);w=max(0,(cost-credits)/I-T)
        t+=T+w;waitm+=w;credits+=I*(T+w)-cost
    def need(item,r,ch):
        want=dict(plate=cap['plate'],circuit=cap['circuit'],module=cap['module'])
        want[item]=max(want[item],r)
        want['circuit']=max(want['circuit'],want['module']);want['plate']=max(want['plate'],want['circuit']+want['module'])
        rates=dict(extractor=72,smelter=36,drill=54,assembler=27,workshop=12)
        n=dict(extractor=want['plate']*2/72,smelter=want['plate']/36,drill=want['circuit']/54,assembler=want['circuit']/27,workshop=want['module']/12)
        nonlocal robots
        # une machine a la fois, chaine par chaine : l'argent rentre pendant qu'on construit
        for k in n:
            for _ in range(max(0,math.ceil(n[k]-1e-6)-mach[k])):
                rob=0 if k=='workshop' else 1
                spend(c[k]+rob*c['robot']+15*c['belt']+c['generator']*.45+c['relay']*.4,5,ch);mach[k]+=1;robots+=rob
        cap.update(want)
    for ch in range(2,7):
        t0=t;w0=waitm
        for o in S['obj'][ch]:
            if o[0]=='h':
                k=o[1]-houses;houses=o[1];spend(k*(c['relay']*.8+c['generator']*.35),k*1.3,ch)
            elif o[0]=='r': need(o[1],o[2],ch);t+=1;credits+=income(ch)
            elif o[0]=='n':
                if cap[o[1]]<10: need(o[1],10,ch)
                d=o[2]/max(cap[o[1]],1)*(.5);t+=d;credits+=income(ch)*d
            elif o[0]=='o':
                it='module' if cap['module'] else 'circuit'
                for _ in range(o[1]):
                    a=8*min(3,1+.15*kept);d=.33+a/max(cap[it],5)+.5;kept+=1;t+=d;credits+=income(ch)*d+a*p[it]*1.25*S['order']
            elif o[0]=='u': spend(o[1],3,ch)
            elif o[0]=='i': spend(2*c['mast'],3,ch);d=.75+2.67*o[1];t+=d;credits+=income(ch)*d+S['trust']*6
            elif o[0]=='s': spend(3*c['pylon'],3,ch);d=1.67*o[1];t+=d;credits+=income(ch)*d
            elif o[0]=='py': spend(o[1]*(c['pylon']+c['generator']*.5),o[1]*1.5,ch)
            elif o[0]=='w': d=1.4*o[1];t+=d;credits+=income(ch)*d
        out.append((ch,round(t-t0),round(waitm-w0),round(credits),round(income(ch)),sum(mach.values())))
    return out,t
for n,S,cr,pl in(('ACTUEL',CUR,3000,130),('PROPOSE',NEW,300,130)):
    for pas in(8,16):
        o,t=run(S,cr,pl,pas);print(n,'pas',pas,'total ch2-6 %.0f min'%t);[print('  ch%d %d min dont attente argent %d, credits %d, revenu/min %d, machines %d'%x) for x in o]
