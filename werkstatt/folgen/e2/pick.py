import sherpa_onnx as s,soundfile as sf,re,difflib,glob,shutil,numpy as np
exec(open('e2/lines.py').read());P='../work/sherpa-onnx-whisper-base/base-'
r=s.OfflineRecognizer.from_whisper(encoder=P+'encoder.int8.onnx',decoder=P+'decoder.int8.onnx',tokens=P+'tokens.txt',language='en',num_threads=4)
def n(x):
    x=x.lower()
    for a,b in(('nine hundred','900'),('five','5'),('three','3'),('zero','0'),('one','1')):x=x.replace(a,b)
    return re.sub(r'[^a-zäöüß0-9]','',x)
for l in L:
    R=[]
    for f in sorted(glob.glob(f'e2/takes/{l[0]}_*.wav')):
        a,sr=sf.read(f,dtype='float32');z=r.create_stream();z.accept_waveform(sr,np.r_[a,np.zeros(sr//2,'f4')]);r.decode_stream(z);R.append((round(difflib.SequenceMatcher(None,n(l[2] or l[1]),n(z.result.text)).ratio(),2),f,round(len(a)/sr,1),z.result.text))
    if R:b=max(R,key=lambda x:x[0]);shutil.copy(b[1],f'e2/lines/{l[0]}.wav');print(l[0],[x[0] for x in R],b[2],b[3])
