import torch,soundfile as sf,time,itertools
from qwen_tts import Qwen3TTSModel
torch.set_num_threads(4);t=time.time();A=[]
for ep in('e9',):
    exec(open(ep+'/lines.py').read())
    for g,ls in itertools.groupby([l for l in L if not l[4]],key=lambda l:l[0][0]):
        ls=list(ls);A.append((ep,g,' '.join(l[2] or l[1] for l in ls),0))
    A+=[(ep,l[0],l[2] or l[1],1) for l in L if l[4]]
m=Qwen3TTSModel.from_pretrained('../voice/qwenbase',device_map='cpu',dtype=torch.bfloat16)
m.model.speech_tokenizer.model.float();m.model.speech_tokenizer.dtype=torch.float32
P=[m.create_voice_clone_prompt(ref_audio='../eng/ref_en.wav',ref_text="Oh my God, you guys, you won't believe this! It moved! It actually moved! I screamed: No! Get away from me! And then... it smiled."),m.create_voice_clone_prompt(ref_audio='../ep/whisper2.wav',x_vector_only_mode=True)]
for seed in(211,212):
  for w in(0,1):
    for ep in('e9',):
      S=sorted([x for x in A if x[3]==w and x[0]==ep],key=lambda x:len(x[2]))
      for k in range(0,len(S),5):
        b=S[k:k+5];torch.manual_seed(seed+k);o,sr=m.generate_voice_clone(text=[x[2] for x in b],language=['English']*len(b),voice_clone_prompt=P[w]*len(b),max_new_tokens=290,temperature=.95)
        for x,a in zip(b,o):sf.write(f'{ep}/para/{x[1]}_{seed}.wav',a,sr)
        print('\nOK',seed,w,ep,k,round(time.time()-t),flush=True)
print('\nFERTIG',flush=True)
torch.manual_seed(432);o,sr=m.generate_voice_clone(text=["In THIS town, someone is waiting behind every mirror!"]*8,language=['English']*8,voice_clone_prompt=[P[0][0]]*8,max_new_tokens=75,temperature=1.0)
for k,a in enumerate(o):sf.write(f'intro/e9_{k:02d}.wav',a,sr)
print('\nINTRO',flush=True)
