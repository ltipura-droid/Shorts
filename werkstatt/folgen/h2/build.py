import numpy as np,soundfile as sf,json
exec(open('h2/lines.py').read());sr=24000;pos=.25;V=[];ML=[];WT={'3:07':20,'3:07.':20}
for n,cp,sp,p,wh in L:
    p*=1.12
    a,_=sf.read(f'h2/lines/{n}.wav');H=240;e=np.array([np.sqrt((a[k:k+H]**2).mean()) for k in range(0,len(a)-H,H)]);on=e>max(.008,e.max()*.045);ix=np.where(on)[0];i0=max(0,ix[0]-5);i1=min(len(e),ix[-1]+12);a=a[i0*H:i1*H].copy();on=on[i0:i1];a[:120]*=np.linspace(0,1,120);a[-1200:]*=np.linspace(1,0,1200);a*=(.066 if wh else .09)/np.sqrt((a**2)[np.repeat(on,H)[:len(a)]].mean())
    w=cp.split();q=np.array([WT.get(x,len(x)+1.5+(3 if x[-1] in'.,:!?' else 0)) for x in w],float);c=np.r_[0,np.cumsum(q)/q.sum()];v=np.cumsum(on)/on.sum();t=[pos+np.searchsorted(v,min(z,1)-1e-9)*H/sr for z in c]
    d=len(a)/sr;ML.append(dict(id=n,s=pos,e=pos+d,words=[[x,round(t[k],3),round(t[k+1],3)] for k,x in enumerate(w)]));V.append((pos,a,wh));pos+=d+p
B={l['id']:l for l in ML};s=lambda i:B[i]['s'];e=lambda i:B[i]['e'];W=lambda i,w:next(x[1] for x in B[i]['words'] if x[0].startswith(w));dur=pos
kn=[e('r1')+.05,e('r1')+.3,e('b0')+.05,e('b0')+.3,e('b1')+.1,e('b1')+.38,e('b2')+.03,e('b2')+.25];ev1=e('r2')+.25;ev2=e('f0')+.85
json.dump(dict(dur=dur,lines=ML,kn=kn,ev1=ev1,ev2=ev2,ckw='3:07'),open('h2/meta.json','w'),ensure_ascii=False)
N=int(dur*sr);T=lambda d:np.arange(int(d*sr))/sr;r=np.random.default_rng(2);vo=np.zeros(N+9*sr);mu=vo.copy();fx=vo.copy()
def add(b,t,x,g):i=max(0,int(t*sr));z=min(len(x),len(b)-i);b[i:i+z]+=g*x[:z]
for p,a,_ in V:add(vo,p,a,1)
for b,t0 in enumerate(np.arange(-1,dur,4)):
    x=T(6);en=np.sin(np.pi*x/6)**2
    for f in((220,261.6,329.6),(207.7,246.9,311.1),(196,233.1,293.7),(207.7,261.6,311.1))[b%4]:add(mu,t0,en*(np.sin(2*np.pi*f*x)+np.sin(2*np.pi*f*1.004*x)),.0045)
def tone(f,d,k):x=T(d);return np.sin(2*np.pi*f*x)*np.exp(-k*x)*np.minimum(1,x*150)
for q in kn:x=T(.35);add(fx,q,np.sin(2*np.pi*(95*x+(1-np.exp(-x*30))))*np.exp(-x*22)+.5*np.convolve(r.normal(size=len(x)),np.ones(12)/12,'same')*np.exp(-x*70),.32)
x=T(1.6);bm=np.sin(2*np.pi*(46*x+14*(1-np.exp(-x*9))/9))*np.exp(-x*3)*np.minimum(1,x*300)
for t0,g in((0,.2),(ev1,.4),(s('d0')-.1,.3),(W('e2','Sie')-.1,.3),(ev2,.45)):add(fx,t0,bm,g)
x=T(1.5);st=sum(np.sin(2*np.pi*f*(1+.01*np.sin(40*x))*x) for f in(622,659,698,932))*np.exp(-x*2.2)*np.minimum(1,x*200);add(fx,ev1,st,.035);add(fx,ev2,st,.04)
x=T(1.3);ri=np.sin(2*np.pi*(180*x+160*x*x))*(x/1.3)**3;add(fx,ev1-1.3,ri,.05);add(fx,ev2-1.3,ri,.05)
x=T(.5);bz=np.sin(2*np.pi*165*x)*(.6+.4*np.sign(np.sin(2*np.pi*22*x)))*np.sin(np.pi*x/.5)**.3
for t0 in(W('e0','vibrierte')-.05,):add(fx,t0,bz,.045)
for t0 in np.arange(s('c1')-.1,e('d0')+.3,.3):
    far=t0>W('c1','Aber')-.05
    for j in range(2):add(fx,t0+j*.1,tone(1175 if j else 988,.25,12),.05 if (int((t0-s('c1'))/.3)%4<2) else 0)
x=T(.7);add(fx,W('e2','Sie')-.1,np.sin(2*np.pi*(240*x+60*np.sin(5*x)))*(.5+.5*np.sign(np.sin(2*np.pi*31*x)))*np.sin(np.pi*x/.7),.03)
t0=s('b0')
while t0<ev2-.7:
    if 1:h=tone(62,.25,18);add(fx,t0,h,.15);add(fx,t0+.24,h,.1)
    t0+=max(.62,1.05-(t0-s('b0'))*.011)
g=np.ones(N+9*sr);g[int((e('f0')+.1)*sr):int((ev2-.02)*sr)]=.2
m=(vo+mu*g+fx)[:N]*2.3;m[-int(.5*sr):]*=np.linspace(1,0,int(.5*sr));y=np.where(abs(m)>.6,np.sign(m)*(.6+.28*np.tanh((abs(m)-.6)/.28)),m);sf.write('h2/mix.wav',y,sr);print('dur',round(dur,1),[(l['id'],round(l['s'],1)) for l in ML])
