"""One process per active reading session. Binary pipes only, no reply logging."""
import sys, os, struct, time, hashlib, json
from pathlib import Path

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root/'packages'))
sys.path.insert(0,str(root))
# Keep stdout exclusively for framed PCM even if a library prints.
out = os.fdopen(os.dup(1), 'wb')
os.dup2(2, 1)
import numpy as np
import onnxruntime as ort
from english import pronounce, Unsupported
from trim import trim

for entry in json.loads((root/'models.json').read_text()):
    with (root/entry['filename']).open('rb') as fp:
        if hashlib.file_digest(fp,'sha256').hexdigest()!=entry['sha256']:
            raise ValueError('invalid model asset')
options = ort.SessionOptions()
options.intra_op_num_threads = 4
options.inter_op_num_threads = 1
options.add_session_config_entry('session.intra_op.allow_spinning','0')
session=ort.InferenceSession(str(root/'kokoro-v1.0.onnx'),options,providers=['CPUExecutionProvider'])
bank=np.load(root/'voices-v1.0.bin',allow_pickle=False)
voice=bank['af_heart']
vocab=json.loads((root/'config.json').read_text())['vocab']
if session.get_providers()!=['CPUExecutionProvider'] or {i.name for i in session.get_inputs()}!={'tokens','style','speed'}:
    raise RuntimeError('unexpected engine')
def render(phones):
    ids=[vocab[p] for p in phones]
    result=session.run(None,{'tokens':np.array([[0,*ids,0]],dtype=np.int64),
        'style':voice[len(ids)],'speed':np.ones(1,dtype=np.float32)})[0]
    return trim(result)[0],24000
while True:
    header=sys.stdin.buffer.read(8)
    if not header: break
    ticket,size=struct.unpack('<II',header)
    if not 0<size<=16384: break
    data=sys.stdin.buffer.read(size)
    if len(data)!=size: break
    started=time.perf_counter_ns()
    code=1
    try:
        packet=json.loads(data)
        phrase=packet['phrase'].strip()
        if len(phrase.encode())>512: raise ValueError()
        if not phrase or '\0' in phrase: raise ValueError()
        code=8
        phones=pronounce(phrase,packet["hints"],vocab)
        code=7
        if any(p not in vocab for p in phones): raise ValueError()
        code=3
        if not 1<=len(phones)<=400: raise ValueError()
        code=4
        pcm,rate=render(phones)
        code=5
        if rate!=24000 or pcm.ndim!=1 or not 0<len(pcm)<=480000 or not np.isfinite(pcm).all():
            raise ValueError()
        peak=float(np.max(np.abs(pcm)))
        if peak<=0.0001: raise ValueError()
        payload=(pcm/max(1.0,peak)).astype('<f4').tobytes()
    except Unsupported as error:
        code=error.code
        payload=b''
    except Exception:
        payload=b''
    out.write(struct.pack('<IIQ',ticket,len(payload),time.perf_counter_ns()-started if payload else code))
    out.write(payload)
    out.flush()
