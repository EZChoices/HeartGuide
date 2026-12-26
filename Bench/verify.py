"""Static package integrity and synthetic pronunciation checks. No model imports."""
from pathlib import Path
import hashlib,json,sys
base=Path(__file__).resolve().parents[1]
app=base/'build/HeartGuide.app'
root=app/'Contents/Resources/Heart'
assert root.is_dir()
sys.path.insert(0,str(root))
import english
assert (root/'english.py').read_bytes()==(base/'english.py').read_bytes()
assert (root/'worker.py').read_bytes()==(base/'worker.py').read_bytes()
def digest(f):
    with f.open('rb') as fp: return hashlib.file_digest(fp,'sha256').hexdigest()
files=[f for f in app.rglob('*') if f.is_file()]
for f in files:
    assert not f.is_symlink() and not any(k in f.name.lower() for k in ['espeak','phonemizer'])
print('PASS no eSpeak/phonemizer names among',len(files),'files')
assert (root/"models.json").read_bytes()==(base/"models.json").read_bytes()
for entry in json.loads((root/'models.json').read_text()):
    assert digest(root/entry['filename'])==entry['sha256']
print('PASS model and voice bank hashes')
vocab=json.loads((root/'config.json').read_text())['vocab']
for token in english.WORDS:
    assert set(english.pronounce(token))<=vocab.keys()
assert english.pronounce('Heart, one!')=='hɑɹt, wʌn!'
assert english.pronounce('2')==english.pronounce('two')
for s in ['','   ','—','☃','bad\0.']:
    try: english.pronounce(s)
    except ValueError: continue
    raise AssertionError(s)
print('PASS',len(english.WORDS),'lexicon entries map to model vocabulary, punctuation, digits, invalid inputs')
cases=[
('Mix salt & pepper.','Mix salt and pepper.'),
('Add 10 % more.','Add ten percent more.'),
('Compare 3 - 2 and 4 + 5.','Compare three minus two and four plus five.'),
('−3.5% ± 2%','minus three point five percent plus or minus two percent'),
('1,200 > 012','one thousand two hundred greater than zero one two'),
('12 × 2 ÷ 3 = 8','twelve times two divided by three equals eight'),
('2026 09:30 7/8','two thousand twenty six nine thirty seven eighths'),
('$12.50 $0.01 $1.00','twelve dollars and fifty cents one cent one dollar'),
('x-y != 3','x minus y not equal to three'),
('(4 + 5) <= 10','open parenthesis four plus five close parenthesis less than or equal to ten'),
('3–5','three to five'),
('Wait — ready? Yes!','Wait — ready? Yes!'),
('A | B','A vertical bar B'),
('Do not stop; go: now!','Do not stop; go: now!'),
('2 ≥ 1','two greater than or equal to one'),
('US API NASA UNESCO','U S API Nassa Yunesco')]
for raw,expected in cases:
    assert english.expand(raw)==expected,(raw,english.expand(raw))
    assert english.pronounce(raw)==english.pronounce(expected)
    assert set(english.pronounce(raw))<=vocab.keys()
for token in english.SIGNS:
    assert set(english.pronounce('3 '+token+' 2'))<=vocab.keys(),token
print('PASS',len(cases),'expected expansions and phoneme equivalents,',len(english.SIGNS),'symbol vocabulary checks')
