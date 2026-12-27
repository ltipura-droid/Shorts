import sherpa_onnx as s,soundfile as sf,re,difflib,glob,sys,itertools,numpy as np
ep=sys.argv[1];exec(open(ep+'/lines.py').read());P='../work/sherpa-onnx-whisper-base/base-'
r=s.OfflineRecognizer.from_whisper(encoder=P+'encoder.int8.onnx',decoder=P+'decoder.int8.onnx',tokens=P+'tokens.txt',language='en',num_threads=4)
def n(x):
    x=x.lower()
    for a,b in(('nine hundred','900'),('two','2'),('five','5'),('three','3'),('zero','0'),('one','1')):x=x.replace(a,b)
    return re.sub('[^a-z0-9]','',x)
def asr(a,sr):z=r.create_stream();z.accept_waveform(sr,np.r_[a,np.zeros(sr//2,'f4')]);r.decode_stream(z);return z.result.text
sc=lambda l,a,sr:(lambda q:(round(difflib.SequenceMatcher(None,n(l[2] or l[1]),n(q)).ratio(),2),q))(asr(a,sr))
H=240
GO=sys.argv[2:]
G=[(g,list(ls)) for g,ls in itertools.groupby([l for l in L if not l[4]],key=lambda l:l[0][0])]+[(l[0],[l]) for l in L if l[4]]
for g,ls in G:
    if GO and g not in GO:continue
    best=None
    for f in sorted(glob.glob(f'{ep}/para/{g}_*.wav')):
        a,sr=sf.read(f,dtype='float32');e=np.array([np.sqrt((a[k:k+H]**2).mean()) for k in range(0,len(a)-H,H)]);on=e>max(.004,e.max()*.035);ix=np.where(on)[0];i0,i1=ix[0],ix[-1]
        gaps=[];k=i0
        while k<i1:
            if not on[k]:
                j=k
                while not on[j]:j+=1
                if j-k>=7:gaps.append((k,j))
                k=j
            else:k+=1
        ln=np.array([len(n(l[2] or l[1]))+4 for l in ls],float);tg=i0+np.cumsum(ln)/ln.sum()*(i1-i0)
        m=len(ls)-1;C=[(0,[])]
        if len(gaps)<m:print(g,f,'zu wenig Pausen');continue
        D={(-1,0):(0,())}
        for c in range(m):
            E={}
            for (q,_),(v,p) in D.items():
                for i in range(q+1,len(gaps)):
                    mid=sum(gaps[i])/2;w=v+abs(mid-tg[c])-min(gaps[i][1]-gaps[i][0],50)*.6
                    if (i,0) not in E or E[(i,0)][0]>w:E[(i,0)]=(w,p+(i,))
            D=E
        for p in [q[1] for q in sorted(D.values())[:8]]+[p for p in itertools.combinations(range(len(gaps)),m) if len(gaps)<14 and m<3][:60]:
         cuts=[i0]+[x for i in p for x in gaps[i]]+[i1+1]
         seg=[a[max(0,cuts[2*c]-3)*H:(cuts[2*c+1]+9)*H] for c in range(m+1)]
         R=[sc(l,x,sr) for l,x in zip(ls,seg)];v=min(x[0] for x in R)+.1*np.mean([x[0] for x in R])
         if best is None or v>best[0]:best=(v,f,R,seg,sr)
    if best:
        for l,q,x in zip(ls,best[2],best[3]):sf.write(f'{ep}/lines/{l[0]}.wav',x,best[4]);print(l[0],best[1][-7:-4],q[0],round(len(x)/best[4],1),q[1] if q[0]<.97 else '')
