import sys,re,numpy as np,soundfile as sf,musik4,json
e=sys.argv[1];s=open(e+'/build.py').read();s=s.replace("mu=raetsel(N,sr)","mu=np.zeros(N)+1e-9").replace("e/mix","e/mix")
i=s.index("m=(v+mu");s=s[:i]+f"sf.write('{e}/vfx.wav',v+fx,sr,subtype='FLOAT');sf.write('{e}/v.wav',v,sr,subtype='FLOAT')\n";exec(s,{'__name__':'b'})
a,sr=sf.read(e+'/vfx.wav');w,_=sf.read(e+'/v.wav');n=len(a);up=lambda x:np.fft.irfft(np.r_[np.fft.rfft(x),np.zeros(n-n//2-1+ (n//2+1)-(n//2+1)+ (n+1-(n//2+1)) -(n-n//2-1))],2*n)*2
a=up(a);w=up(w);x,_=musik4.musik(5,len(a)/48000,e+'/lofi.wav');x=x[:len(a)];x=np.pad(x,((0,len(a)-len(x)),(0,0)))
on=np.convolve(abs(w),np.ones(9600)/9600,'same');du=1.1-.2*np.clip(on/.04,0,1)
o=(a[:,None]+x*.0126*du[:,None])*2.2;k=int(.7*48000);o[-k:]*=np.linspace(1,0,k)[:,None];o=np.where(abs(o)>.6,np.sign(o)*(.6+.28*np.tanh((abs(o)-.6)/.28)),o);sf.write(e+'/mix.wav',o,48000);print(e,len(o)/48000,json.load(open(e+'/meta.json'))['dur'])
