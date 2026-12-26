import musik3 as m3,random,json,numpy as np,soundfile as sf
# Neutrale Dauer-Hintergruende: Lo-Fi, moderner Story-Beat, ruhige Flaeche
BPM={5:84,6:100,7:80}
CH=[(57,64,67,71,72),(53,60,64,67,69),(50,60,65,69,76),(52,59,62,67,71)]
def noten(v,sek):
    r=random.Random(4);S=60/BPM[v]/4;N=[];n=int(sek/S)+1
    def add(ch,i,d,m,vel,sw=0):N.append((ch,max(0,(i+sw)*S+r.uniform(0,.01)),d*S,m,max(1,min(127,int(vel*r.uniform(.88,1.1))))))
    for i in range(n):
        b=i//16;q=i%16;c=CH[(b//(2 if v==7 else 1))%4];sw=.22 if v==5 and q%2 else 0
        if v==5:
            if q in(0,10):[add(0,i,6 if q==0 else 5,x,46 if q==0 else 34) for x in c[1:]]
            if q in(0,7,10):add(1,i,3,c[0]-12,70)
            if q in(0,7,10):add(9,i,1,36,72,sw)
            if q in(4,12):add(9,i,1,37,62)
            if q%2==0:add(9,i,1,42,34 if q%4 else 44)
            if q==15 and b%2:add(9,i,1,42,28,sw)
        elif v==6:
            if q in(0,3,6,8,11,14):add(0,i,1.5,c[1+(q*3+b)%4]+12,58 if q%8==0 else 46)
            if q==0:[add(2,i,16.2,x,42) for x in c[1:4]]
            if q in(0,6,8):add(1,i,2.5,c[0]-12,72)
            if q in(0,8):add(9,i,1,36,74)
            if q in(4,12):add(9,i,1,39,40)
            if q%4==2:add(9,i,1,42,34)
        else:
            if q==0 and b%2==0:[add(2,i,33,x,50) for x in c];add(0,i,33,c[0]-12,46)
            if q in(0,4,8,12):add(1,i,6,c[2+(q//4+b)%3],34 if q else 42)
    return N
P={5:{0:4,1:33,2:89,3:0},6:{0:28,1:38,2:89,3:0},7:{0:89,1:4,2:95,3:0}}
V={5:{0:92,1:92,2:60,3:0},6:{0:84,1:84,2:72,3:0},7:{0:80,1:78,2:90,3:0}}
m3.PR.update(P);m3.VO.update(V);alt=m3.noten;m3.noten=lambda v,s:noten(v,s) if v>4 else alt(v,s)
def musik(v,sek,out):
    x,sr=m3.musik(v,sek,out);n=len(x);F=np.fft.rfftfreq(n,1/sr);g=1/np.sqrt(1+(F/{5:3200,6:5500,7:2600}[v])**4)*np.minimum(1,(F/70)**2);x=np.fft.irfft(np.fft.rfft(x,axis=0)*g[:,None],n,axis=0);return x/np.sqrt((x**2).mean()),sr
def stimme(e,sek):
    m=json.load(open(e+'/meta.json'));v=np.zeros(int(sek*48000))
    for l in m['lines']:
        if l['e']<sek:
            a,s=sf.read(f"{e}/lines/{l['id']}.wav");q=np.array([np.sqrt((a[k:k+240]**2).mean()) for k in range(0,len(a)-240,240)]);on=q>max(.008,q.max()*.045);i0=max(0,np.where(on)[0][0]-5)*240;a=a[i0:]*(.09/np.sqrt((a[np.repeat(on,240).nonzero()[0]]**2).mean()));a=np.interp(np.arange(len(a)*2)/2,np.arange(len(a)),a);k=int(l['s']*48000);v[k:k+len(a)]+=a[:len(v)-k]
    return v
if __name__=='__main__':
    m=json.load(open('e2/meta.json'));sek=next(l['e'] for l in m['lines'] if l['id']=='b1')+.8;v=stimme('e2',sek)
    for i,q in enumerate((5,6,7),1):
        x,sr=musik(q,sek,f'../sep/m{q}.wav');o=(v[:,None]+x*.02)*2.2;o[-24000:]*=np.linspace(1,0,24000)[:,None];o=np.where(abs(o)>.6,np.sign(o)*(.6+.28*np.tanh((abs(o)-.6)/.28)),o);sf.write(f'../sep/p{i}.wav',o,sr);F=np.fft.rfftfreq(len(x),1/sr);S=abs(np.fft.rfft(x.mean(1)))**2;S/=S.sum();print(i,'peak',round(abs(o).max(),2),{f'{a}-{b}':round(float(S[(F>=a)&(F<b)].sum()),2) for a,b in((0,150),(150,500),(500,2000),(2000,9000))})
