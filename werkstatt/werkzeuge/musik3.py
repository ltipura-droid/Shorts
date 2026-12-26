import mido,random,subprocess,numpy as np,soundfile as sf,os
TR=60/72/3  # Triolen-Achtel bei 72 bpm
# eigene Harmoniefolge (je 6 Achtel)
C=[(69,72,76),(69,74,77),(68,71,76),(69,72,76),(65,69,72),(69,73,76),(69,74,77),(68,74,76)]
A=[(0,2,1,2,1,0),(2,1,0,1,2,1),(0,1,2,1,2,0),(1,2,0,2,1,2)]
MEL=[(0,81,3),(3,84,2),(5,83,1),(6,81,4),(10,77,2),(12,80,3),(15,83,3),(18,81,6),(24,77,3),(27,81,2),(29,79,1),(30,76,4),(34,73,2),(36,77,3),(39,81,3),(42,80,6)]
def noten(v,sek):
    r=random.Random(9);N=[];n=int(sek/TR)+1
    def add(ch,t,d,m,vel):N.append((ch,max(0,t*TR+r.uniform(0,.012)),d*TR,m,max(1,min(127,int(vel*r.uniform(.9,1.08))))))
    for i in range(n):
        b=i//6;q=i%6;c=C[b%8];p=A[(b*3+b//8)%4][q];k=(b//8)%2
        if v==1:
            add(0,i,1.6,c[p],70 if q%3==0 else 56);add(0,i,1.6,c[(p+1)%3]+(12 if (p+1)%3==0 else 0),58 if q%3==0 else 42)
        elif v==2:
            add(0,i,3,c[p],62 if q%3==0 else 50);add(1,i,2,c[(p+2)%3]+12,44 if q%2==0 else 30)
            if q==0:add(2,i,6.2,c[0]-12,44);[add(2,i,6.2,m,38) for m in c]
        elif v==3:
            if q in(0,3):add(0,i,.7,c[0]-(12 if q==0 else 5)-12,78)
            if q in(1,2,4,5):add(0,i,.6,c[p],58)
            if q in(2,5):add(0,i,.6,c[(p+1)%3],50)
        else:
            if q==0:add(0,i,6,c[0]-24,58);add(2,i,6.2,c[0]-24,50);add(2,i,6.2,c[2]-12,40)
            add(0,i,3,c[p]-12,48 if q%3==0 else 38)
    for z in range(0,n,48):
        k=z//48
        for t,m,d in MEL:
            if z+t>=n or (k%2==1 and t%4==3):continue
            if v==1:add(1,z+t,d,m,60)
            elif v==2:add(3,z+t,d,m,66)
            elif v==3:add(1,z+t,d*.8,m-12,62);add(3,z+t,1,m,44)
            else:add(1,z+t,d*1.2,m,66)
    return N
PR={1:{0:12,1:8},2:{0:46,1:10,2:48,3:8},3:{0:45,1:71,3:9},4:{0:0,1:0,2:42}}
VO={1:{0:112,1:84},2:{0:104,1:72,2:58,3:88},3:{0:112,1:74,3:60},4:{0:96,1:100,2:74}}
def musik(v,sek,out):
    mf=mido.MidiFile(ticks_per_beat=480);tr=mido.MidiTrack();mf.tracks.append(tr);ev=[]
    for ch,p in PR[v].items():ev+=[(0,0,mido.Message('program_change',channel=ch,program=p)),(0,1,mido.Message('control_change',channel=ch,control=7,value=VO[v][ch])),(0,1,mido.Message('control_change',channel=ch,control=91,value=80)),(0,1,mido.Message('control_change',channel=ch,control=10,value={0:54,1:78,2:64,3:70}[ch]))]
    for ch,t,d,m,vel in noten(v,sek):ev+=[(t,3,mido.Message('note_on',channel=ch,note=m,velocity=vel)),(t+d,2,mido.Message('note_off',channel=ch,note=m))]
    ev.sort(key=lambda x:(x[0],x[1]));last=0
    for t,_,m in ev:k=int(round(t*960));m.time=k-last;last=k;tr.append(m)
    mf.save(out+'.mid');subprocess.run(['fluidsynth','-ni','-q','-g','.7','-r','48000','-o','synth.reverb.active=1','-o','synth.reverb.room-size=.7','-o','synth.reverb.level=.6','-F',out,'/usr/share/sounds/sf2/FluidR3_GM.sf2',out+'.mid'],check=True,stdout=subprocess.DEVNULL)
    a,sr=sf.read(out);n=int(sek*sr);a=a[:n];a=np.pad(a,((0,n-len(a)),(0,0)));return a/np.sqrt((a**2).mean()),sr
if __name__=='__main__':
    exec(open('e2/lines.py').read());import json;m=json.load(open('e2/meta.json'));sek=next(l['e'] for l in m['lines'] if l['id']=='b1')+.8
    v=np.zeros(int(sek*48000))
    for l in m['lines']:
        if l['e']<sek:
            a,s=sf.read(f"e2/lines/{l['id']}.wav");e=np.array([np.sqrt((a[k:k+240]**2).mean()) for k in range(0,len(a)-240,240)]);on=e>max(.008,e.max()*.045);i0=max(0,np.where(on)[0][0]-5)*240;a=a[i0:]*(.09/np.sqrt((a[np.repeat(on,240).nonzero()[0]]**2).mean()));a=np.interp(np.arange(len(a)*2)/2,np.arange(len(a)),a);k=int(l['s']*48000);v[k:k+len(a)]+=a[:len(v)-k]
    for q in(1,2,3,4):
        x,sr=musik(q,sek,f'../sep/m{q}.wav');o=(v[:,None]+x*.024)*2.2;o[-24000:]*=np.linspace(1,0,24000)[:,None];o=np.where(abs(o)>.6,np.sign(o)*(.6+.28*np.tanh((abs(o)-.6)/.28)),o);sf.write(f'../sep/p{q}.wav',o,sr);print(q,round(sek,1),'peak',round(abs(o).max(),2))
