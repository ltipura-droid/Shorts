import sys,numpy as np,soundfile as sf
e,take=sys.argv[1:3];a,sr=sf.read(f'intro/{take}.wav');H=240;q=np.array([np.sqrt((a[k:k+H]**2).mean()) for k in range(0,len(a)-H,H)]);on=q>q.max()*.05;i0=np.where(on)[0][0];g=[];k=i0+30
while k<i0+150:
    if not on[k]:
        j=k
        while not on[j]:j+=1
        g.append((j-k,k,j));k=j
    k+=1
g=max(g);print('Pause',g);a=np.r_[a[:(g[1]+7)*H],a[(g[2]-7)*H:]] if g[0]>16 else a
n=np.ones(len(a));c=g[1]*H+400;n[:c]=1.25;n[c:c+2400]=np.linspace(1.25,1,2400);a=a*n;sf.write(e+'/lines/a0.wav',a/max(1,abs(a).max()/.98),sr)
