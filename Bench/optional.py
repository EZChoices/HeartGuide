"""Synthetic notation tests against the packaged frontend."""
import importlib.util
import json
from pathlib import Path

base = Path(__file__).resolve().parents[1]
resources = base / 'build/HeartGuide.app/Contents/Resources/Heart'
vocab = json.loads((resources / 'config.json').read_text())['vocab']

def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path / 'english.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

after = load('after', resources)
guide = 'mə(ɡ)ˈjest'
assert after.respelling(guide) == 'məɡˈʤɛst'
for ending, tail in [('', ''), ('s', 's'), ('ed', 'ɪd'), ('ing', 'ɪŋ')]:
    token = 'muggest' + ending
    hint = {token: ['muggest', guide, '', '', ending]}
    result, route = after.resolve(token, hint, vocab)
    assert route == ('inflection' if ending else 'dictionary')
    assert after.nucleus_stress(result) == 'məɡʤˈɛst' + tail
    assert set(result) <= vocab.keys()
    if ending == 'ed':
        assert 'məɡʤˈɛstɪd' in after.pronounce('She muggested a picnic.', hint, vocab).split()
        assert after.resolve(token, hint, {})[1] == 'rules'

# Constructed notation controls, not assumptions about actual dictionary entries.
for group in ('ɡ', 'SH', 'TH', 'CH', 'NG', 'T͟H', 'ō', 'o͞o', 'ə', 't', 'əl'):
    raw = 'ˈba(' + group + ')'
    parsed = after.respelling(raw)
    assert parsed is not None and parsed == after.respelling('ˈba' + group)
for raw,want in [('ˈtāb(ə)l','ˈteɪbəl'),('ˈna','ˈnæ'),('ˈa(n)(t)','ˈænt'),
                 ('ˈbərd','ˈbɚd'),('ˈfo͝ot','ˈfʊt'),('ˈweT͟Hər','ˈwɛðɚ')]:
    assert after.respelling(raw)==want,(raw,after.respelling(raw))
for raw in ('ba()', 'ba(ɡ', 'baɡ)', 'ba((ɡ))', 'ba(ˈ)', 'ba(ɡ?)', 'ba(🙂)',
            'ba(ɝ)', 'ba( )', 'ba(ɡ)(!)', 'ba(\x00)', 'ba(' + 't'*60 + ')'):
    assert after.respelling(raw) is None
print('PASS 4 forms, 11 optional groups, 6 controls, 12 malformed entries and vocabulary guard')
for key,phone in after.GUIDE.items():
    if key in ('ˈ','ˌ'): continue
    assert after.respelling('ˈba('+key+')')=='ˈbæ'+phone,key
print('PASS all',len(after.GUIDE)-2,'non-stress guide symbols inside optional groups')
