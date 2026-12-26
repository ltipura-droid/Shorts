import numpy as np,soundfile as sf,json
exec(open('n1/lines.py').read());sr=24000;pos=.25;V=[];ML=[];WT={'3:07':20,'3:07.':20}
for n,cp,sp,p,wh in L:
    p*=1.3
    a,_=sf.read(f'n1/lines/{n}.wav');H=240;e=np.array([np.sqrt((a[k:k+H]**2).mean()) for k in range(0,len(a)-H,H)]);on=e>max(.008,e.max()*.045);ix=np.where(on)[0];i0=max(0,ix[0]-5);i1=min(len(e),ix[-1]+12);a=a[i0*H:i1*H].copy();on=on[i0:i1];a[:120]*=np.linspace(0,1,120);a[-1200:]*=np.linspace(1,0,1200);a*=(.066 if wh else .09)/np.sqrt((a**2)[np.repeat(on,H)[:len(a)]].mean())
    w=cp.split();q=np.array([WT.get(x,len(x)+1.5+(3 if x[-1] in'.,:!?' else 0)) for x in w],float);c=np.r_[0,np.cumsum(q)/q.sum()];v=np.cumsum(on)/on.sum();t=[pos+np.searchsorted(v,min(z,1)-1e-9)*H/sr for z in c]
    d=len(a)/sr;ML.append(dict(id=n,s=pos,e=pos+d,words=[[x,round(t[k],3),round(t[k+1],3)] for k,x in enumerate(w)]));V.append((pos,a,wh));pos+=d+p
B={l['id']:l for l in ML};s=lambda i:B[i]['s'];e=lambda i:B[i]['e'];W=lambda i,w:next(x[1] for x in B[i]['words'] if x[0].startswith(w));dur=pos
json.dump(dict(dur=dur,lines=ML),open('n1/meta.json','w'),ensure_ascii=False)
N=int(dur*sr);T=lambda d:np.arange(int(d*sr))/sr;r=np.random.default_rng(2);vo=np.zeros(N+9*sr);mu=vo.copy();fx=vo.copy()
def add(b,t,x,g):i=max(0,int(t*sr));z=min(len(x),len(b)-i);b[i:i+z]+=g*x[:z]
for p,a,_ in V:add(vo,p,a,1)
def tone(f,d,k):x=T(d);return np.sin(2*np.pi*f*x)*np.exp(-k*x)*np.minimum(1,x*150)
bell=lambda f,d,k,h=.3:(lambda x:(np.sin(2*np.pi*f*x)+h*np.sin(4*np.pi*f*x)*np.exp(-3*x))*np.exp(-k*x)*np.minimum(1,x*80))(T(d))
C=[(261.6,329.6,392,523.3),(220,261.6,329.6,440),(174.6,220,261.6,349.2),(196,246.9,293.7,392)]
for q,t0 in enumerate(np.arange(0,dur,.3)):
    if q%8 in(0,2,3,5,6):add(mu,t0,bell(C[(q//16)%4][[0,0,2,1,0,3,2,0][q%8]]*(1 if q%8 else .5),1.2,4.5),1)
mu*=.049/abs(mu).max();g=1
for t0,fs in((W('h0','ihr'),(1568,2093)),(s('6')+.6,(1047,1319)),(s('9'),(1047,1319,1568,2093)),(s('A')-.1,(1047,1568)),(s('B')-.1,(1175,1760)),(s('C')-.1,(1319,1976)),(s('10'),(1047,1319,1568)),(s('13'),(1568,2093))):
    for j,f in enumerate(fs):add(fx,t0+j*(.28 if fs[0]==1319 else .09),bell(f,.8,6),.055)
x=T(.7);bm=np.sin(2*np.pi*(60*x+20*(1-np.exp(-x*12))/12))*np.exp(-x*7)*np.minimum(1,x*300)
for t0 in(W('h1','muss')-.05,s('3')-.1,W('12','Schere')-.1):add(fx,t0,bm,.33)
for t0 in[*np.arange(s('2'),e('3'),.35),*np.arange(s('12'),e('12')+.3,.35)]:
    x=T(.05);add(fx,t0,r.standard_normal(len(x))*np.exp(-x*90)*np.sin(2*np.pi*4200*x),.035);add(fx,t0+.09,r.standard_normal(len(x))*np.exp(-x*110),.025)
x=T(.25);add(fx,s('5')+.5*(s('6')-s('5')),r.standard_normal(len(x))*np.exp(-x*22),.06)
for j,f in enumerate((311,294,277)):add(fx,W('4','Nico')-.3+j*.12,bell(f,.6,6,.5),.08)
m=(vo+mu*g+fx)[:N]*2.3;m[-int(.5*sr):]*=np.linspace(1,0,int(.5*sr));y=np.where(abs(m)>.6,np.sign(m)*(.6+.28*np.tanh((abs(m)-.6)/.28)),m);sf.write('n1/mix.wav',y,sr);print('dur',round(dur,1),[(l['id'],round(l['s'],1)) for l in ML])
