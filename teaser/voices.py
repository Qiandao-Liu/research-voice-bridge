from kokoro_onnx import Kokoro
import soundfile as sf
from pathlib import Path
import sys
p=Path(sys.argv[1])
model=Kokoro(str(p/'kokoro-v1.0.int8.onnx'),str(p/'voices-v1.0.bin'))
for n,(v,s) in enumerate([
('af_heart',"Step away from the keyboard. Talk research with one of Codex's strongest reasoning models."),
('am_michael',"Hmm. Why is our test accuracy so high?"),
('af_bella',"Maybe some training samples leaked into the test set."),
('am_michael',"Run a quick smoke test. Check for overlap."),
('af_bella',"Found three matches. Let's fix the split and test again."),
('af_heart',"Research Voice Bridge. Talk it through. Put Codex to work.")]):
 a,r=model.create(s,voice=v,speed=1.03,lang='en-us')
 sf.write('audio/%s.wav'%n,a,r)
 print(n,len(a)/r,flush=True)
