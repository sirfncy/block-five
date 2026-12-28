# egengenererade ljud (glas, kross, spray, larm) -> ingen licensfraga
import wave,math,random,struct,sys
R=44100; random.seed(5); out=sys.argv[1]
def save(n,d):
    m=max(abs(x) for x in d) or 1
    w=wave.open(out+'/'+n,'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
    w.writeframes(b''.join(struct.pack('<h',int(x/m*30000)) for x in d)); w.close()
def glass():
    n=int(R*1.3); d=[0.0]*n
    for k in range(46):
        t0=int(random.expovariate(6)*R*0.6); f=random.uniform(2200,9500); a=random.uniform(.2,1)*math.exp(-t0/R*2.5); q=random.uniform(14,60)
        for i in range(t0,min(n,t0+int(R*.35))):
            t=(i-t0)/R; d[i]+=a*math.sin(6.283*f*t)*math.exp(-q*t)
    for i in range(int(R*.09)): d[i]+=random.uniform(-3,3)*math.exp(-i/R*45)
    return d
def crush():
    n=int(R*2.4); d=[0.0]*n; lp=0
    for i in range(n):
        t=i/R; lp+=0.05*(random.uniform(-1,1)-lp)
        d[i]=9*lp*math.exp(-t*2.2)+1.6*math.sin(6.283*(46-9*t)*t)*math.exp(-t*1.9)
    for k in range(16):
        t0=int(random.uniform(0,1.5)*R); f=random.uniform(90,520); a=random.uniform(.3,.9)
        for i in range(t0,min(n,t0+int(R*.25))):
            t=(i-t0)/R; d[i]+=a*math.sin(6.283*f*t+3*math.sin(6.283*f*1.41*t))*math.exp(-18*t)
    return d
def squish():
    n=int(R*.38); d=[]; lp=0
    for i in range(n):
        t=i/R; c=.02+.22*abs(math.sin(38*t))*math.exp(-6*t); lp+=c*(random.uniform(-1,1)-lp); d.append(lp*math.exp(-9*t)*4+math.sin(6.283*(95-90*t)*t)*math.exp(-16*t))
    return d
def spray():
    n=int(R*1.2); p=0; d=[]
    for i in range(n):
        x=random.uniform(-1,1); d.append((x-p)*min(1,i/2000)*min(1,(n-i)/9000)); p=x
    return d
def beep(f,l): return [math.copysign(1,math.sin(6.283*f*i/R))*.5*min(1,(R*l-i)/900) for i in range(int(R*l))]
save('glass_1.wav',glass()); save('glass_2.wav',glass()); save('crush.wav',crush()); save('squish_1.wav',squish()); save('squish_2.wav',squish()); save('spray.wav',spray()); save('beep.wav',beep(440,.14)); save('go.wav',beep(880,.5)); save('click.wav',beep(1250,.03))
