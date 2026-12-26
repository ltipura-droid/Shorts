import torch,soundfile as sf
from qwen_tts import Qwen3TTSModel
torch.set_num_threads(4)
m=Qwen3TTSModel.from_pretrained('../voice/qwenbase',device_map='cpu',dtype=torch.bfloat16)
m.model.speech_tokenizer.model.float();m.model.speech_tokenizer.dtype=torch.float32
P=m.create_voice_clone_prompt(ref_audio='../eng/ref_en.wav',ref_text="Oh my God, you guys, you won't believe this! It moved! It actually moved! I screamed: No! Get away from me! And then... it smiled.")
T={'e1':["IN THIS TOWN! Everyone has a glowing number above their head!","In THIS town, everyone has a glowing number above their head!"],'e2':["IN THIS TOWN! Your shadow leaves you every single night!","In THIS town, your shadow leaves you every single night!"]}
k=0
for seed in(301,302):
    X=[(e,t) for e in T for t in T[e]]*2;torch.manual_seed(seed);o,sr=m.generate_voice_clone(text=[x[1] for x in X],language=['English']*8,voice_clone_prompt=P*8,max_new_tokens=75,temperature=1.0)
    for x,a in zip(X,o):sf.write(f'intro/{x[0]}_{k:02d}.wav',a,sr);k+=1
