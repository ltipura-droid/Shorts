import numpy as np,soundfile as sf,json
exec(open('e5/lines.py').read());sr=24000;E0='e5';pos=.03;V=[];ML=[]
for n,cp,sp,p,wh in L:
    p*=.9
    if n=='a0':p=json.load(open(E0+'/hook.json'))['p'] #HOOK
    a,_=sf.read(f'e5/lines/{n}.wav');H=240;e_=np.array([np.sqrt((a[k:k+H]**2).mean()) for k in range(0,len(a)-H,H)]);on=e_>max(.008,e_.max()*.045);ix=np.where(on)[0];i0=max(0,ix[0]-5);i1=min(len(e_),ix[-1]+12);a=a[i0*H:i1*H].copy();on=on[i0:i1];a[:120]*=np.linspace(0,1,120);a[-1200:]*=np.linspace(1,0,1200);a*=(.066 if wh else .09 if n=='a0' else .09)/np.sqrt((a**2)[np.repeat(on,H)[:len(a)]].mean())
    w=cp.split();q=np.array([len(x)+1.5+(3 if x[-1] in'.,:!?' else 0) for x in w],float);c=np.r_[0,np.cumsum(q)/q.sum()];v=np.cumsum(on)/on.sum();t=[pos+np.searchsorted(v,min(z,1)-1e-9)*H/sr for z in c]
    d=len(a)/sr;ML.append(dict(id=n,s=pos,e=pos+d,words=[[x,round(t[k],3),round(t[k+1],3)] for k,x in enumerate(w)]));V.append((pos,a,wh));pos+=d+p
B={l['id']:l for l in ML};s=lambda i:B[i]['s'];e=lambda i:B[i]['e'];W=lambda i,w:next(x[1] for x in B[i]['words'] if x[0].startswith(w));dur=pos
json.dump(dict(dur=dur,lines=ML),open('e5/meta.json','w'),ensure_ascii=False)
src=open('../ref2/m.py').read();src=src[src.index("hz=lambda"):src.index("C=[(49")]
N=int(dur*sr);T=lambda d:np.arange(int(d*sr))/sr;v=np.zeros(N);exec(src)
for p,a,_ in V:add(v,p,a,1)
import sys;sys.path.insert(0,'.');from musik2 import raetsel;mu=raetsel(N,sr)
on=np.convolve(abs(v),np.ones(4800)/4800,'same');du=1-.25*np.clip(on/.04,0,1)
fx=np.zeros(N);r=np.random.default_rng(4)
def ping(t,ms):
    for j,q in enumerate(ms):add(fx,t+j*.08,glock(q,1.2),.05)
def bum(t,g=.36):
    x=T(.7);add(fx,t,np.sin(2*np.pi*(60*x+20*(1-np.exp(-x*12))/12))*np.exp(-x*7)*np.minimum(1,x*300),g)
def kreisch(t,g=.024):
    x=T(1.5);add(fx,t,sum(np.sin(2*np.pi*f*x+2*np.sin(2*np.pi*7*x)) for f in(622,659,698,932))*np.exp(-x*2.5)*np.minimum(1,x*60),g)
def herz(a,b,st=.85):
    for t in np.arange(a,b,st):
        for d,g in((0,.2),(.22,.13)):x=T(.25);add(fx,t+d,np.sin(2*np.pi*52*x)*np.exp(-x*16),g)
def schritt(a,b,st):
    for t in np.arange(a,b,st):x=T(.14);add(fx,t,np.sin(2*np.pi*80*x)*np.exp(-x*32)+.2*r.standard_normal(len(x))*np.exp(-x*70),.17)
def zisch(t,d=.9,g=.1):
    x=T(d);add(fx,t,np.convolve(r.standard_normal(len(x)),np.ones(6)/6,'same')*np.sin(np.pi*x/d)**2,g)
def klirr(t,g=.03):
    for k in range(4):x=T(.25);add(fx,t+k*.06,sum(np.sin(2*np.pi*f*x) for f in(2100+k*130,3170,4430))*np.exp(-x*26),g)
bum(s('a1')-.05,.25);ping(W('a1','dropped'),(80,73));bum(W('a1','dropped'),.3);schritt(s('a2'),e('b0'),.42);klirr(s('b1')+.3);ping(s('b1')+.3,(80,85));herz(s('a2'),s('b2'),.85);bum(W('b2','back'),.4);zisch(W('b2','back'),1.2,.12)
bum(s('c0'),.36);kreisch(s('c0'),.015);bum(s('c2')-.1,.3);ping(s('d0'),(76,73));herz(W('d0','My'),e('d0'),.55);[klirr(s('d1')+q*.3,.016) for q in range(5)];ping(W('d1','give'),(73,76,80,85));[ping(s('d2')+q*.6,(76+q*2,)) for q in range(4)]
bum(s('e0'),.28);bum(W('e0','he'),.4);kreisch(W('e0','he'),.02);klirr(s('e1')+.3,.02);ping(W('e1','But'),(73,80));ping(W('e2','because'),(76,80,85));bum(s('f0'),.24);herz(s('f0'),s('f1'),.6);bum(W('f0','together')+.1,.36)
zisch(s('f1')-.1,.9,.12);bum(W('f1','exploded')+.1,.55);zisch(W('f1','exploded')+.1,1.8,.24);bum(W('f1','exploded')+.4,.3);ping(W('f1','disappeared')+.1,(85,80,76,73));ping(s('f2'),(73,76,80,85));ping(W('f2','Everyone'),(80,85,88));ping(s('g1'),(76,));ping(W('g1','Yes'),(80,85));bum(s('h0')-.35,.42);kreisch(s('h0')+.2,.022)
m=(v+mu*.027*du+fx)*2.25;m[-int(.6*sr):]*=np.linspace(1,0,int(.6*sr));y=np.where(abs(m)>.6,np.sign(m)*(.6+.28*np.tanh((abs(m)-.6)/.28)),m);sf.write('e5/mix.wav',y,sr);print('dur',round(dur,1))
