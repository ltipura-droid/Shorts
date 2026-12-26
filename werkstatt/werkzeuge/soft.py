import sys,soundfile as sf,numpy as np
f=sys.argv[1]+'/mix.wav';a,sr=sf.read(f);k0=int(.03*sr);k=int(.02*sr);a[:k0]=0;a[k0:k0+k]*=(np.linspace(0,1,k)**2)[:,None];sf.write(f,a,sr)
