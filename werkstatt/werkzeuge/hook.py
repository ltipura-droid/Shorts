import sys,json,math,re,shutil,subprocess,os,numpy as np,soundfile as sf
e,take=sys.argv[1:3];old=json.load(open(e+'/meta.json'));s1=old['lines'][1]['s'];json.dump(old,open(e+'/meta_alt.json','w'))
a,sr=sf.read(f'intro/{take}.wav');H=240;q=np.array([np.sqrt((a[k:k+H]**2).mean()) for k in range(0,len(a)-H,H)]);on=q>q.max()*.05;i0=np.where(on)[0][0]
# Pause nach TOWN
g=[];k=i0+30
while k<i0+150:
    if not on[k]:
        j=k
        while not on[j]:j+=1
        g.append((j-k,k,j));k=j
    k+=1
g=max(g) if g else None;print('Pause nach town',g)
end=g[1] if g else i0+75
if g and g[0]>16:a=np.r_[a[:(g[1]+8)*H],a[(g[2]-8)*H:]]
env=np.ones(len(a))*1.0;c=end*H+400;env[:c]=1.75;env[c:c+2400]=np.linspace(1.75,1,len(env[c:c+2400]));a=a*env;sf.write(e+'/lines/a0.wav',a/max(1,abs(a).max()/.98),sr)
b=open(e+'/build.py').read()
if 'HOOK' not in b:
    b=b.replace("ix=np.where(on)[0]","ix=np.where(on)[0]",1)
    b=b.replace("*=(.066 if wh else .09)/","*=(.066 if wh else .108 if n=='a0' else .09)/")
    b=b.replace("p*=.9","p*=.9\n    if n=='a0':p=json.load(open(E0+'/hook.json'))['p'] #HOOK").replace("sr=24000;",f"sr=24000;E0='{e}';",1)
    k=b.index("m=(v+mu");b=b[:k]+"x=T(.7);add(fx,.2,np.sin(2*np.pi*(60*x+20*(1-np.exp(-x*12))/12))*np.exp(-x*7)*np.minimum(1,x*300),.42)\n"+b[k:]
    open(e+'/build.py','w').write(b)
def bau():
    subprocess.run(['../venv/bin/python','lofi.py',e],check=True,capture_output=True);return json.load(open(e+'/meta.json'))
json.dump({'p':.2},open(e+'/hook.json','w'));m=bau();en=m['lines'][0]['e'];d=math.ceil((en+.16-s1)*30-1e-6);json.dump({'p':s1+d/30-en},open(e+'/hook.json','w'));m=bau();n1=m['lines'][1]['s'];print(e,'Verschiebung Bilder',d,'a1',round(s1,3),'->',round(n1,3),'Satzende',round(en,2),'dur',m['dur'])
assert abs(n1-s1-d/30)<2e-3
# alte Bilder ab Schnitt verschieben
F=sorted(os.listdir(e+'/f'));cut=math.floor((s1-.13)*30);shutil.rmtree(e+'/f2',ignore_errors=True);os.mkdir(e+'/f2')
for i in range(cut,len(F)):os.link(f'{e}/f/{i:05d}.jpg',f'{e}/f2/{i+d:05d}.jpg')
open(e+'/cut','w').write(str(cut+d+6))
