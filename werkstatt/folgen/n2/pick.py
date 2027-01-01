import sherpa_onnx as s,soundfile as sf,re,difflib,glob,shutil,numpy as np
exec(open('n2/lines.py').read());P='../work/sherpa-onnx-whisper-base/base-'
r=s.OfflineRecognizer.from_whisper(encoder=P+'encoder.int8.onnx',decoder=P+'decoder.int8.onnx',tokens=P+'tokens.txt',language='de',num_threads=4)
def n(x):
    x=x.lower()
    for a,b in(('siebennachdrei','307'),('achtnachdrei','308'),('sieben','7'),('fünf','5'),('acht nach drei','8nach3'),('zwei','2'),('drei','3'),('neunzig','90'),('hunderttausend','100000'),('achthundert','800'),('vierzig','40'),('sechzig','60'),('sechzehn','16'),('zwölf','12')):x=x.replace(a,b)
    return re.sub(r'[^a-zäöüß0-9]','',x)
for l in L:
    R=[]
    for f in sorted(glob.glob(f'n2/takes/{l[0]}_*.wav')):
        a,sr=sf.read(f,dtype='float32');z=r.create_stream();z.accept_waveform(sr,np.r_[a,np.zeros(sr//2,'f4')]);r.decode_stream(z);R.append((round(difflib.SequenceMatcher(None,n(l[2] or l[1]),n(z.result.text)).ratio(),2),f,round(len(a)/sr,1),z.result.text))
    if R:b=max(R,key=lambda x:x[0]);shutil.copy(b[1],f'n2/lines/{l[0]}.wav');print(l[0],[x[0] for x in R],b[2],b[3])
