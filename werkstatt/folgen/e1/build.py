import numpy as np,soundfile as sf,json
exec(open('e1/lines.py').read());sr=24000;E0='e1';pos=.2;V=[];ML=[]
for n,cp,sp,p,wh in L:
    p*=.9
    if n=='a0':p=json.load(open(E0+'/hook.json'))['p'] #HOOK
    a,_=sf.read(f'e1/lines/{n}.wav');H=240;e_=np.array([np.sqrt((a[k:k+H]**2).mean()) for k in range(0,len(a)-H,H)]);on=e_>max(.008,e_.max()*.045);ix=np.where(on)[0];i0=max(0,ix[0]-5);i1=min(len(e_),ix[-1]+12);a=a[i0*H:i1*H].copy();on=on[i0:i1];a[:120]*=np.linspace(0,1,120);a[-1200:]*=np.linspace(1,0,1200);a*=(.066 if wh else .108 if n=='a0' else .09)/np.sqrt((a**2)[np.repeat(on,H)[:len(a)]].mean())
    w=cp.split();q=np.array([len(x)+1.5+(3 if x[-1] in'.,:!?' else 0) for x in w],float);c=np.r_[0,np.cumsum(q)/q.sum()];v=np.cumsum(on)/on.sum();t=[pos+np.searchsorted(v,min(z,1)-1e-9)*H/sr for z in c]
    d=len(a)/sr;ML.append(dict(id=n,s=pos,e=pos+d,words=[[x,round(t[k],3),round(t[k+1],3)] for k,x in enumerate(w)]));V.append((pos,a,wh));pos+=d+p
B={l['id']:l for l in ML};s=lambda i:B[i]['s'];e=lambda i:B[i]['e'];W=lambda i,w:next(x[1] for x in B[i]['words'] if x[0].startswith(w));dur=pos
json.dump(dict(dur=dur,lines=ML),open('e1/meta.json','w'),ensure_ascii=False)
src=open('../ref2/m.py').read();src=src[src.index("hz=lambda"):src.index("C=[(49")]
N=int(dur*sr);T=lambda d:np.arange(int(d*sr))/sr;v=np.zeros(N);exec(src)
for p,a,_ in V:add(v,p,a,1)
import sys;sys.path.insert(0,'.');from musik2 import raetsel;mu=raetsel(N,sr)
on=np.convolve(abs(v),np.ones(4800)/4800,'same');du=1-.25*np.clip(on/.04,0,1)
fx=np.zeros(N);r=np.random.default_rng(4)
def ping(t,ms):
    for j,q in enumerate(ms):add(fx,t+j*.08,glock(q,1.2),.05)
ping(W('a0','glowing'),(85,88));ping(W('a2','drops'),(80,76));ping(s('b1'),(73,));ping(W('c1','Yes'),(80,76));ping(W('c1','No'),(78,74));ping(W('d2','three'),(61,));ping(W('h0','zero'),(76,72,68,61))
x=T(.7);bm=np.sin(2*np.pi*(60*x+20*(1-np.exp(-x*12))/12))*np.exp(-x*7)*np.minimum(1,x*300)
for t in(W('a2','disappear'),s('e2')+1.0,s('g0')-.15,W('h0','zero'),W('h1','He'),W('h2','locked')):add(fx,t,bm,.36)
x=T(.5);add(fx,W('a2','disappear'),r.standard_normal(len(x))*np.exp(-x*9)*np.sin(2*np.pi*1500*x),.05)
for t in np.arange(s('g1'),s('h0')+1.2,.8):
    for d,g in((0,.24),(.22,.16)):x=T(.25);add(fx,t+d,np.sin(2*np.pi*52*x)*np.exp(-x*16),g)
x=T(1.5);add(fx,s('g0')-.2,sum(np.sin(2*np.pi*f*x+2*np.sin(2*np.pi*7*x)) for f in(622,659,698,932))*np.exp(-x*2.5)*np.minimum(1,x*60),.028);x=T(.35);add(fx,W('h2','locked')+.25,(r.standard_normal(len(x))*np.exp(-x*40)+np.sin(2*np.pi*190*x)*np.exp(-x*18)),.09)
x=T(.7);add(fx,.2,np.sin(2*np.pi*(60*x+20*(1-np.exp(-x*12))/12))*np.exp(-x*7)*np.minimum(1,x*300),.42)
m=(v+mu*.027*du+fx)*2.25;m[-int(.6*sr):]*=np.linspace(1,0,int(.6*sr));y=np.where(abs(m)>.6,np.sign(m)*(.6+.28*np.tanh((abs(m)-.6)/.28)),m);sf.write('e1/mix.wav',y,sr);print('dur',round(dur,1))
