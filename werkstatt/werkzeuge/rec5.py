import torch,soundfile as sf,time
from qwen_tts import Qwen3TTSModel
A=[];W={'h3':'a0 d3','h4':'a1 e1','l3':'8 12','l4':'0 1 3b 6 7 7b 10b'}
for ep in('h3','l3','h4','l4'):
    exec(open(ep+'/lines.py').read());A+=[(l[0],l[1],l[2],l[3],l[4],ep) for l in L if l[0] in W[ep].split()]
torch.set_num_threads(4)
m=Qwen3TTSModel.from_pretrained('../voice/qwenbase',device_map='cpu',dtype=torch.bfloat16)
m.model.speech_tokenizer.model.float();m.model.speech_tokenizer.dtype=torch.float32
P=[m.create_voice_clone_prompt(ref_audio='../work/ref_f32.wav',ref_text="Was passiert, wenn du in ein schwarzes Loch fällst? Spoiler: Du wirst zur Spaghetti! Und das ist kein Witz. Forscher nennen das wirklich Spaghettisierung."),m.create_voice_clone_prompt(ref_audio='../ep/whisper2.wav',ref_text="Bleib ganz leise. Beweg dich nicht. Es steht direkt hinter dir, und es hört jedes Wort.")]
t=time.time()
for seed in(101,102,103):
  for w in(0,1):
    S=sorted([l for l in A if l[4]==w and l[0]!='h0'],key=lambda l:len(l[1]))
    for k in range(0,len(S),7):
        b=S[k:k+7];torch.manual_seed(seed*7+k);o,sr=m.generate_voice_clone(text=[x[2] or x[1] for x in b],language=['German']*len(b),voice_clone_prompt=P[w]*len(b),max_new_tokens=110)
        for x,a in zip(b,o):sf.write(f'{x[5]}/takes/{x[0]}_{seed}.wav',a,sr)
        print(seed,w,k,round(time.time()-t),flush=True)
print('FERTIG')
