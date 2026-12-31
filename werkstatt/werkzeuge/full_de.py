import subprocess,soundfile as sf,sherpa_onnx as s,json,sys
E,F=sys.argv[1:3];subprocess.run(['ffmpeg','-nostdin','-v','error','-y','-i',f'/home/user/shorts/{F}.mp4','-ac','1','-ar','16000',E+'/a.wav']);P='../work/sherpa-onnx-whisper-base/base-'
r=s.OfflineRecognizer.from_whisper(encoder=P+'encoder.int8.onnx',decoder=P+'decoder.int8.onnx',tokens=P+'tokens.txt',language='de',num_threads=2);a,sr=sf.read(E+'/a.wav',dtype='float32')
for l in json.load(open(E+'/meta.json'))['lines']:z=r.create_stream();z.accept_waveform(sr,a[int(max(0,l['s']-.1)*sr):int((l['e']+.25)*sr)]);r.decode_stream(z);print(l['id'],z.result.text)
