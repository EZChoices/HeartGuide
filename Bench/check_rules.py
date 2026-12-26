"""Development checks, independent of the frozen labels."""
import json,sys,subprocess,re
from pathlib import Path
root=Path('build/HeartGuide.app/Contents/Resources/Heart')
sys.path.insert(0,str(root))
import english as e
v=json.loads((root/'config.json').read_text())['vocab']
for sample,expected in [('ˈrēdiNG','ɹˈiːdɪŋ'),('kənˈdiSHən','kəndˈɪʃən'),('ˌapləˈkāSHən','ˌæpləkˈeɪʃən'),('ˈfo͝ot','fˈʊt'),('ˈmo͞ov','mˈuːv'),('ˈweT͟Hər','wˈɛðɚ')]:
    got=e.nucleus_stress(e.respelling(sample))
    assert got==expected and set(got)<=v.keys(),(got,expected)
for raw in ('','???','ˈ','z','ɝ','abc!','several words','ˈtipˈin'):
    assert not e.respelling(raw)
assert e.role('the')==3 and e.role('can')==2 and e.role('')==1
assert e.resolve('pushed',{'pushed':['push','po͝oSH','','','ed']},v)[0]=='pʊʃt'
assert e.resolve('sample',{'sample':['sample','xxx???','','','']},v)[1]=='rules'
assert e.resolve('sample',{'sample':['sample','ˈsampəl','','','']},{})[1]=='rules'
assert e.pronounce('API')=='eɪ piː aɪ'
assert e.pronounce('−3.5%')==e.pronounce('minus three point five percent')
for text in ['🙂','\x00','Ж','\u202e']:
    try:e.pronounce(text)
    except e.Unsupported:continue
    raise AssertionError(text)
src=Path('Bench/dev.txt').read_text()
h=list(map(json.loads,subprocess.check_output(['bash','hints.sh','dev'],text=True).splitlines()))
ps=[e.pronounce(t,d,v) for t,d in zip(src.splitlines(),h)]
assert len(ps)==18
for p in ps:
    assert set(p)<=v.keys() and len(p)<=400
    assert not re.search('[ˈˌ][^'+e.VOWELS+']',p)
for k,verb,noun in [(0,2,1),(2,3,1),(4,3,2),(6,1,2)]:
    assert ps[k].split()[verb].strip('.')!=ps[k+1].split()[noun].strip('.')
assert 'sˈaʊndɪd' in ps[13] and 'səksˈɛs' in ps[13]
assert 'ˌʌnˈiːvən' in ps[16] and 'ˌʌnəvˈɛntfəl' in ps[16]
print('PASS 18 development phrases, stress, dictionary notation, malformed entries, vocabulary guard, inflection, contractions, role pairs, symbols and prior examples')
