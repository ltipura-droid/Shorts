import numpy as np,soundfile as sf,json
exec(open('e7/lines.py').read());sr=24000;E0='e7';pos=.03;V=[];ML=[]
for n,cp,sp,p,wh in L:
    p*=1.3
    if n=='a0':p=json.load(open(E0+'/hook.json'))['p'] #HOOK
    a,_=sf.read(f'e7/lines/{n}.wav');H=240;e_=np.array([np.sqrt((a[k:k+H]**2).mean()) for k in range(0,len(a)-H,H)]);on=e_>max(.008,e_.max()*.045);ix=np.where(on)[0];i0=max(0,ix[0]-5);i1=min(len(e_),ix[-1]+12);a=a[i0*H:i1*H].copy();on=on[i0:i1];a[:120]*=np.linspace(0,1,120);a[-1200:]*=np.linspace(1,0,1200);a*=(.066 if wh else .09 if n=='a0' else .09)/np.sqrt((a**2)[np.repeat(on,H)[:len(a)]].mean())
    w=cp.split();q=np.array([len(x)+1.5+(3 if x[-1] in'.,:!?' else 0) for x in w],float);c=np.r_[0,np.cumsum(q)/q.sum()];v=np.cumsum(on)/on.sum();t=[pos+np.searchsorted(v,min(z,1)-1e-9)*H/sr for z in c]
    d=len(a)/sr;ML.append(dict(id=n,s=pos,e=pos+d,words=[[x,round(t[k],3),round(t[k+1],3)] for k,x in enumerate(w)]));V.append((pos,a,wh));pos+=d+p
B={l['id']:l for l in ML};s=lambda i:B[i]['s'];e=lambda i:B[i]['e'];W=lambda i,w:next(x[1] for x in B[i]['words'] if x[0].startswith(w));dur=pos
json.dump(dict(dur=dur,lines=ML),open('e7/meta.json','w'),ensure_ascii=False)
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
bum(W('a0','take'),.26);bum(W('a1','reflection'),.36);klirr(W('a1','reflection'),.02);klirr(W('b0','cold'),.025);herz(s('b2'),s('c0'),.8);bum(e('b3'),.3)
herz(s('c0'),e('c0'),.95);[ping(s('c1')+k*.5,(85 if k%2 else 80,)) for k in range(6)];ping(s('c2'),(73,76,80));bum(s('d0'),.24);zisch(W('d0','I'),1,.14);ping(W('d0','I'),(73,80,85))
[ping(s('e1')+k*.12,(76+k*3,)) for k in range(5)];ping(W('e1','grandma') if any(x[0].startswith('grandma') for x in B['e1']['words']) else s('e1')+2,(80,76));klirr(s('f0')+.6,.012);klirr(s('f1')+.4,.012);herz(s('f1'),s('f2'),.6)
bum(W('f2','grabbed')-.05,.5);kreisch(W('f2','grabbed')-.05,.024);zisch(W('g0','pulled'),.9,.2);bum(W('g0','pulled'),.4);zisch(W('g0','jumped'),.8,.18);klirr(W('g0','jumped'),.03);[bum(s('g1')+k*.48,.2) for k in range(7)]
ping(s('g2'),(76,80,85));bum(s('h0')-.3,.42);kreisch(W('h0','turn')-.05,.018);zisch(W('h0','turn')+.25,.9,.16);bum(W('h0','turn')+1.0,.5)
m=(v+mu*.027*du+fx)*2.25;m[-int(.6*sr):]*=np.linspace(1,0,int(.6*sr));y=np.where(abs(m)>.6,np.sign(m)*(.6+.28*np.tanh((abs(m)-.6)/.28)),m);sf.write('e7/mix.wav',y,sr);print('dur',round(dur,1))
