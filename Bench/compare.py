"""Aggregate synthetic target scores without storing dictionary hints."""
import csv,json,re,subprocess,sys
from pathlib import Path
from collections import Counter,defaultdict
subprocess.run(['shasum','-a','256','-c','Bench/fixtures.sha256'],check=True)
root=Path('build/HeartGuide.app/Contents/Resources/Heart')
sys.path.insert(0,str(root))
import english as e
cfg=json.loads((root/'config.json').read_bytes())
v=cfg['vocab']
rows=[r for path in ['Bench/held.tsv','Bench/new.tsv'] for r in csv.reader(open(path),delimiter='|')]
assert len(rows)==104 and len(set(r[3] for r in rows))==104
hints=list(map(json.loads,subprocess.check_output(['bash','hints.sh','suite'],text=True).splitlines()))
assert len(hints)==len(rows)
def norm(p):
    return p.translate(str.maketrans('','','ˈˌː'))
def stress(p):
    units=re.findall('ˈ|aɪ|aʊ|oʊ|eɪ|ɔɪ|[ɑæɛəɪɔʊɚaiueoʌ]',p)
    return units.index('ˈ')+1 if 'ˈ' in units else 1 if len(units)==1 else 0
def score(p,refs):
    return [int(x) for x in (any(norm(p)==norm(r) for r in refs),any(stress(p)==stress(r) for r in refs),any(norm(p)==norm(r) and stress(p)==stress(r) for r in refs))]
stats=defaultdict(Counter)
for i,((group,target,ref,text),h) in enumerate(zip(rows,hints)):
    terms=re.findall(r"[A-Za-z]+(?:'[A-Za-z]+)*",text)
    assert e.expand(text)==text and [w.lower() for w in terms].count(target.lower())==1
    k=[w.lower() for w in terms].index(target.lower())
    phone=e.pronounce(text,h,v)
    assert len(phone.split())==len(terms) and len(phone)<=400 and all(0<v[c]<cfg['n_token'] for c in phone)
    p=phone.split()[k].rstrip('?!.,;:')
    raw,path=e.resolve(terms[k],h,v,terms[k-1].lower() if k else '')
    assert e.nucleus_stress(raw)==p
    guide=h.get(target.lower(),['',''])[1]
    opt='(' in guide
    refs=ref.split('/')
    seg,st,joint=score(p,refs)
    for g in [group,'original' if i<80 else 'new']:
        stats[g].update(n=1,segments=seg,stress=st,joint=joint,optional=int(opt))
for g,s in stats.items(): print(g,dict(s))
