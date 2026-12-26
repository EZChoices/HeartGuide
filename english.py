"""Small, offline American English approximation. No native pronunciation engine."""
import re
import unicodedata
class Unsupported(ValueError):
    def __init__(self, code):
        self.code=code
        super().__init__('pronunciation input rejected')

WORDS=dict(item.split('=') for item in """
lantern=lˈæntɚn glow=ɡlˈoʊ river=ɹˈɪvɚ
a=ə an=æn and=ænd are=ɑɹ as=æz at=æt be=biː been=bɪn being=bˈiːɪŋ by=baɪ but=bʌt
can=kæn could=kʊd do=duː does=dʌz doing=dˈuːɪŋ done=dʌn did=dɪd for=fɔɹ from=fɹʌm
had=hæd has=hæz have=hæv he=hiː her=hɚ here=hɪɹ him=hɪm his=hɪz how=haʊ i=aɪ if=ɪf
in=ɪn into=ɪntuː is=ɪz it=ɪt its=ɪts just=ʤʌst me=miː my=maɪ no=noʊ not=nɑt
of=əv on=ɑn or=ɔɹ our=aʊɚ out=aʊt she=ʃiː so=soʊ some=sʌm should=ʃʊd than=ðæn
that=ðæt the=ðə their=ðɛɹ them=ðɛm then=ðɛn there=ðɛɹ these=ðiːz they=ðeɪ this=ðɪs
through=θɹuː those=ðoʊz to=tuː too=tuː up=ʌp us=ʌs was=wʌz we=wiː were=wɚ
what=wʌt when=wɛn where=wɛɹ which=wɪʧ who=huː why=waɪ will=wɪl with=wɪð would=wʊd
you=juː your=jʊɹ yes=jɛs don't=doʊnt can't=kænt won't=woʊnt i'm=aɪm it's=ɪts
you're=jʊɹ i'll=aɪl i've=aɪv that's=ðæts let's=lɛts here's=hɪɹz
all=ɔːl also=ˈɔlsoʊ any=ˈɛni another=ənˈʌðɚ answer=ˈænsɚ ask=æsk around=ɚˈaʊnd
about=əbˈaʊt back=bæk because=bɪkˈʌz before=bɪfˈɔɹ below=bɪlˈoʊ beside=bɪsˈaɪd
bird=bɚd black=blæk blue=bluː both=boʊθ button=bˈʌtən change=ʧeɪnʤ check=ʧɛk
choose=ʧuːz come=kʌm cover=kˈʌvɚ covered=kˈʌvɚd direct=dɚˈɛkt each=iːʧ
eight=eɪt even=ˈiːvən every=ˈɛvɹi example=ɪɡzˈæmpəl file=faɪl find=faɪnd
first=fɚst five=faɪv flower=flˈaʊɚ four=fɔɹ full=fʊl garden=ɡˈɑɹdən get=ɡɛt
give=ɡɪv go=ɡoʊ good=ɡʊd great=ɡɹeɪt green=ɡɹiːn growing=ɡɹˈoʊɪŋ
hear=hɪɹ heart=hɑɹt hello=həlˈoʊ help=hɛlp hidden=hˈɪdən hide=haɪd high=haɪ
keep=kiːp know=noʊ last=læst like=laɪk little=lˈɪtəl live=laɪv local=lˈoʊkəl
look=lʊk make=meɪk many=mˈɛni message=mˈɛsɪʤ more=mɔɹ morning=mˈɔɹnɪŋ
most=moʊst move=muːv much=mʌʧ need=niːd new=nuː next=nɛkst nine=naɪn now=naʊ
off=ɔf often=ˈɔfən once=wʌns one=wʌn only=ˈoʊnli open=ˈoʊpən other=ˈʌðɚ
over=ˈoʊvɚ page=peɪʤ people=pˈiːpəl play=pleɪ please=pliːz private=pɹˈaɪvət
question=kwˈɛsʧən quiet=kwˈaɪət read=ɹiːd ready=ɹˈɛdi real=ɹˈiːəl
region=ɹˈiːʤən reply=ɹɪplˈaɪ replies=ɹɪplˈaɪz reveal=ɹɪvˈiːl right=ɹaɪt
rose=ɹoʊz roses=ɹˈoʊzɪz run=ɹʌn screen=skɹiːn second=sˈɛkənd select=sɪlˈɛkt
sentence=sˈɛntəns seven=sˈɛvən show=ʃoʊ six=sɪks
small=smɔl sound=saʊnd speak=spiːk speech=spiːʧ start=stɑɹt stop=stɑp
system=sˈɪstəm take=teɪk ten=tɛn test=tɛst text=tɛkst thank=θæŋk
third=θɚd three=θɹiː time=taɪm today=tədˈeɪ try=tɹaɪ two=tuː use=juːz
very=vˈɛɹi voice=vɔɪs want=wɑnt way=weɪ well=wɛl while=waɪl window=wˈɪndoʊ
word=wɚd work=wɚk world=wɚld write=ɹaɪt zero=zˈɪɹoʊ
""".split())
DIGITS='zero one two three four five six seven eight nine'.split()
LETTERS='eɪ biː siː diː iː ɛf ʤiː eɪʧ aɪ ʤeɪ keɪ ɛl ɛm ɛn oʊ piː kjuː ɑɹ ɛs tiː juː viː dˈʌbəljuː ɛks waɪ ziː'.split()
RULES=dict(x.split('=') for x in """
tion=ʃən sion=ʒən ture=ʧɚ ight=aɪt igh=aɪ tch=ʧ dge=ʤ air=ɛɹ ear=ɪɹ
ch=ʧ sh=ʃ th=θ ph=f ck=k ng=ŋ qu=kw wh=w ee=iː ea=iː oo=uː oa=oʊ oi=ɔɪ oy=ɔɪ
ai=eɪ ay=eɪ aw=ɔ au=ɔ ow=aʊ ou=aʊ ar=ɑɹ er=ɚ ir=ɚ ur=ɚ or=ɔɹ
a=æ e=ɛ i=ɪ o=ɑ u=ʌ c=k g=ɡ j=ʤ q=k r=ɹ x=ks y=j
""".split())
LONG=dict(a='eɪ',e='iː',i='aɪ',o='oʊ',u='uː')
def word(s):
    if len(s)>1 and s.isupper() and len(s)<=5 and s.lower() not in WORDS:
        return ' '.join(LETTERS[ord(c)-65] for c in s if c.isalpha())
    s=s.lower()
    if s in WORDS: return WORDS[s]
    for suffix in ("'s","ing","ed","s"):
        if s.endswith(suffix) and s[:-len(suffix)] in WORDS:
            base=WORDS[s[:-len(suffix)]]
            if suffix=='ing': return base+'ɪŋ'
            if suffix=='ed': return base+('ɪd' if base[-1] in 'td' else 't' if base[-1] in 'pfθskʃʧ' else 'd')
            return base+('ɪz' if base[-1] in 'szʧʤʃʒ' else 's' if base[-1] in 'ptkfθ' else 'z')
    s=re.sub('^(kn|wr|gn)',lambda m:m[0][1],s.replace("'",""))
    pieces=[]
    while s:
        c=s[0]
        if len(s)==3 and c in LONG and s[1] not in LONG and s[2]=='e':
            pieces.append(LONG[c]);s=s[1:];continue
        if pieces and s=='e': break
        if pieces and s=='y':
            pieces.append('i' if len(pieces)>2 else 'aɪ');break
        if len(s)>1 and c=='c' and s[1] in 'eiy':
            pieces.append('s');s=s[1:];continue
        if len(s)>1 and c==s[1] and c not in LONG: s=s[1:]
        key=next((s[:n] for n in (4,3,2,1) if s[:n] in RULES),s[0])
        pieces.append(RULES.get(key,key));s=s[len(key):]
    return ''.join(pieces)

# Tokens are expanded before phonemization. Never discard an unknown symbol.
WORDS.update(dict(x.split('=') for x in """
eleven=ɪlˈɛvən twelve=twɛlv thirteen=θɚtˈiːn fourteen=fɔɹtˈiːn fifteen=fɪftˈiːn
sixteen=sɪkstˈiːn seventeen=sɛvəntˈiːn eighteen=eɪtˈiːn nineteen=naɪntˈiːn
twenty=twˈɛnti thirty=θˈɚti forty=fˈɔɹti fifty=fˈɪfti sixty=sˈɪksti seventy=sˈɛvənti
eighty=ˈeɪti ninety=nˈaɪnti hundred=hˈʌndɹəd thousand=θˈaʊzənd million=mˈɪljən
billion=bˈɪljən trillion=tɹˈɪljən point=pɔɪnt percent=pɚsˈɛnt minus=mˈaɪnəs
negative=nˈɛɡətɪv plus=plʌs times=taɪmz divided=dɪvˈaɪdɪd over=ˈoʊvɚ
equals=ˈiːkwəlz equal=ˈiːkwəl less=lɛs greater=ɡɹˈeɪtɚ dollar=dˈɑlɚ cent=sɛnt
oh=oʊ o'clock=əklˈɑk half=hæf quarter=kwˈɔɹtɚ eighth=eɪtθ fifth=fɪfθ sixth=sɪksθ
seventh=sˈɛvənθ ninth=naɪnθ tenth=tɛnθ slash=slæʃ dot=dɑt correction=kɚˈɛkʃən
third=θɚd pounds=paʊndz euros=jˈʊɹoʊz than=ðæn brace=bɹeɪs colon=kˈoʊlən
doctor=dˈɑktɚ choir=kwˈaɪɚ quay=kiː yacht=jɑt colonel=kˈɝnəl recipe=ɹˈɛsəpi
quinoa=kˈiːnwɑ rhythm=ɹˈɪðəm epitome=ɪpˈɪtəmi window=wˈɪndoʊ
table=tˈeɪbəl door=dɔɹ said=sɛd old=oʊld yellow=jˈɛloʊ percentage=pɚsˈɛntɪʤ
""".replace('ɝ','ɚ').split()))
SMALL=DIGITS+'ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen'.split()
TENS='zero ten twenty thirty forty fifty sixty seventy eighty ninety'.split()
SIGNS={'&':'and','%':'percent','+':'plus','-':'minus','−':'minus','±':'plus or minus',
       '*':'times','×':'times','÷':'divided by','/':'slash','=':'equals','==':'equals',
       '!=':'not equal to','≠':'not equal to','<':'less than','>':'greater than',
       '<=':'less than or equal to','>=':'greater than or equal to','≤':'less than or equal to',
       '≥':'greater than or equal to','@':'at','#':'number','$':'dollars','£':'pounds',
       '€':'euros','°':'degrees','|':'vertical bar','_':'underscore','^':'to the power of',
       '→':'to','≈':'approximately','–':'—','—':'—'}
SPECIAL={'US':'U S','NASA':'Nassa','UNESCO':'Yunesco','U.S.':'U S','U.K.':'U K',
         'Dr.':'doctor','Mr.':'mister','Ms.':'miz','p.m.':'P M','a.m.':'A M'}
WORDS.update(halves='hævz',eighths='eɪtθs',bracket='bɹˈækɪt',parenthesis='pɚˈɛnθəsɪs',vertical='vˈɚtɪkəl',degrees='dɪɡɹˈiːz',bar='bɑɹ')
WORDS.update(nassa='nˈæsə',yunesco='juːnˈɛskoʊ',number='nˈʌmbɚ',cafe='kæfˈeɪ')
def cardinal(n):
    if n<20:return SMALL[n]
    if n<100:return TENS[n//10]+(' '+SMALL[n%10] if n%10 else '')
    for unit,label in [(10**12,'trillion'),(10**9,'billion'),(10**6,'million'),(1000,'thousand'),(100,'hundred')]:
        if n>=unit:
            return cardinal(n//unit)+' '+label+(' '+cardinal(n%unit) if n%unit else '')
def digits(s): return ' '.join(DIGITS[int(c)] for c in s)
def number(s):
    whole,sep,part=s.replace(',','').partition('.')
    whole=whole or '0'
    base=digits(whole) if len(whole)>15 or (whole.startswith('0') and len(whole)>1) else cardinal(int(whole))
    return base+(' point '+digits(part) if sep else '')
def money(s):
    w,sep,p=s.replace(',','').partition('.')
    if len(p)>2:return number(s)+' dollars'
    cents=int(p.ljust(2,'0'))
    dollars=int(w or '0')
    a=number(w)+(' dollar' if dollars==1 else ' dollars') if dollars or not cents else ''
    b=cardinal(cents)+(' cent' if cents==1 else ' cents') if cents else ''
    return ' and '.join(x for x in (a,b) if x)
def fraction(s):
    a,b=s.split('/')
    units={2:'half',3:'third',4:'quarter',5:'fifth',6:'sixth',7:'seventh',8:'eighth',9:'ninth',10:'tenth'}
    if int(b) not in units:return number(a)+' over '+number(b)
    unit=units[int(b)]
    if int(a)!=1:unit='halves' if unit=='half' else unit+'s'
    return number(a)+' '+unit
NUM=r'(?:(?:[0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)(?:\.[0-9]+)?|\.[0-9]+)'
TOKEN=re.compile(r"U\.S\.|U\.K\.|Dr\.|Mr\.|Ms\.|[ap]\.m\.|[A-Za-z]+(?:'[A-Za-z]+)*|[0-9]{1,2}:[0-9]{2}(?![0-9])|[0-9]+/[0-9]+(?![0-9/])|\$\s*"+NUM+'|'+NUM+r'|<=|>=|!=|==|[^\s]')
def expand(text):
    text=re.sub(r"(?<=\w)\.(?=[A-Za-z])",lambda m:" dot " if '@' in text else ".",text)
    text=text.replace('’',"'").replace('‘',"'")
    text=re.sub(r'\b([a-zA-Z])-(?=[a-zA-Z]\b)',r'\1 minus ',text)
    text=re.sub(r'(?<=\d)\s*–\s*(?=\d)',' to ',text)
    text=re.sub(r'(?<=[a-zA-Z])-(?=[a-zA-Z])',' ',text)
    text=re.sub(r'(?<=\d)[xX](?=\d)','×',text)
    out=[]
    for m in TOKEN.finditer(text):
        t=m[0]
        if t in SPECIAL:v=SPECIAL[t]
        elif t.startswith('$') and len(t)>1:v=money(t[1:].strip())
        elif t[0].isdigit() and ':' in t:
            hour,minute=map(int,t.split(':'))
            if hour>23 or minute>59:v=number(t.split(':')[0])+' colon '+number(t.split(':')[1])
            else:v=cardinal(hour)+' '+("o'clock" if not minute else ('oh ' if minute<10 else '')+cardinal(minute))
        elif t[0].isdigit() and '/' in t:v=fraction(t)
        elif re.fullmatch(NUM,t):v=number(t)
        elif t in SIGNS:v=SIGNS[t]
        elif t in '.,!?;:…':
            if out:out[-1]+=t
            continue
        elif t in '"“”()[]{}«»\'':
            if t in '()[]{}' and re.search(r'[0-9]',text):
                v={'(':'open parenthesis',')':'close parenthesis','[':'open bracket',']':'close bracket','{':'open brace','}':'close brace'}[t]
            else:continue
        elif t.isascii() and t[0].isalpha():v=t
        else:raise Unsupported(9 if t.isalpha() else 10 if unicodedata.category(t).startswith('C') else 2)
        out.append(v)
    if not out:raise Unsupported(6)
    return ' '.join(out)
# Convert a single American dictionary respelling, never arbitrary prose.
# Longest symbols first. No entry or ambiguous notation keeps the old rules.
GUIDE={
    'o͞o':'uː','o͝o':'ʊ','T͟H':'ð','CH':'ʧ','SH':'ʃ','TH':'θ','ZH':'ʒ','NG':'ŋ',
    'ou':'aʊ','oi':'ɔɪ','ər':'ɚ','ā':'eɪ','ē':'iː','ī':'aɪ','ō':'oʊ',
    'ä':'ɑ','ô':'ɔ','a':'æ','e':'ɛ','i':'ɪ','ə':'ə','j':'ʤ','y':'j','r':'ɹ',
    **{s:s for s in 'bdfɡhklmnps tvwzˈˌ' if s!=' '}
}
VOWELS='ɑæɛəɪɔʊɚaiueoʌ'
_GUIDE_LENGTHS=sorted({len(key) for key in GUIDE},reverse=True)
def _guide_tokens(raw):
    tokens=[]
    while raw:
        key=next((raw[:n] for n in _GUIDE_LENGTHS if len(raw)>=n and raw[:n] in GUIDE),None)
        if not key:return
        tokens.append(GUIDE[key])
        raw=raw[len(key):]
    return tokens

def respelling(raw):
    if not raw or len(raw)>60:return
    # Retain optional sounds using the same alphabet as ordinary ones.
    # Validate before flattening. One pass leaves nested/unpaired brackets
    # for the main tokenizer to reject. No unsupported sound is discarded.
    if '(' in raw:
        def include(group):
            sounds=_guide_tokens(group[1])
            if not sounds or any(s in ('ˈ','ˌ') for s in sounds):
                return group[0]
            return group[1]
        raw=re.sub(r'\(([^()]*)\)',include,raw)
    tokens=_guide_tokens(raw)
    if not tokens:return
    vowels=sum(t[0] in VOWELS for t in tokens)
    if not vowels or tokens.count('ˈ')>1 or (vowels>1 and 'ˈ' not in tokens):return
    stress=vowels==1
    out=[]
    for t in tokens:
        if t in ('ˈ','ˌ'):stress=True
        elif t[0] in VOWELS:
            if t=='ə' and stress:t='ʌ'
            stress=False
        out.append(t)
    if stress:return
    return ''.join(out)

def inflect(base,suffix):
    if suffix=='ing':ending='ɪŋ'
    elif suffix=='ed':ending='ɪd' if base[-1] in 'td' else 't' if base[-1] in 'pfθskʃʧ' else 'd'
    elif suffix in ('s','es',"'s"):ending='ɪz' if base[-1] in 'szʧʤʃʒ' else 's' if base[-1] in 'ptkfθ' else 'z'
    elif suffix=='ness':ending='nəs'
    elif suffix=='ly':ending='li'
    else:return
    if any(c in VOWELS for c in ending) and 'ˈ' not in base:
        base='ˈ'+base
    if suffix in ('ness','ly') and base[-1]==ending[0]:ending=ending[1:]
    return base+ending

# Dictionary marks precede syllables. Feed one consistent position to the
# model, directly before the stressed nucleus. Never change the vowel order.
def nucleus_stress(phones):
    out=[]
    mark=''
    for c in phones:
        if c in 'ˈˌ':
            if mark:return phones
            mark=c
            continue
        if c in VOWELS and mark:
            out.append(mark)
            mark=''
        out.append(c)
    return phones if mark else ''.join(out)

def role(previous):
    if previous in {'a','an','the','my','our','your','their','his','her','its','this','that'}:return 3
    if previous in {'to','please','can','could','will','would','shall','should','may','might','must'}:return 2
    return 1

def resolve(token,hints,vocab,previous=''):
    key=token.lower()
    if key in WORDS or (token.isupper() and len(token)<=5):return word(token),'existing'
    info=(hints or {}).get(key)
    if info and len(info)==5:
        head,raw,verb,noun,ending=info
        # Do not force a different sense unless the dictionary supplies
        # both forms and this token has a local grammatical cue.
        idx=role(previous) if not ending and verb and noun else 1
        base=WORDS.get(head) or respelling(info[idx]) or respelling(raw)
        phones=inflect(base,ending) if base and ending else base
        if phones and vocab and set(phones)<=vocab.keys():
            return phones,('inflection' if ending else 'context' if idx!=1 else 'dictionary')
    if key.endswith("'s") and len(key)>2:
        base,source=resolve(key[:-2],hints,vocab)
        if source!='rules' and base:return inflect(base,"'s"),'clitic'
    for ending in ('ing','ed','s'):
        if key.endswith(ending) and key[:-len(ending)] in WORDS:
            return inflect(WORDS[key[:-len(ending)]],ending),'regular'
    return word(token),'rules'

def pronounce(text,hints=None,vocab=None):
    parts=[]
    previous=''
    for t in re.findall(r"[A-Za-z]+(?:'[A-Za-z]+)*|[^\s]",expand(text)):
        if t.isascii() and t[0].isalpha():
            value=LETTERS[ord(t)-65] if len(t)==1 and t.isupper() and t not in ('A','I') else resolve(t,hints,vocab,previous)[0]
            parts.append(nucleus_stress(value))
            previous=t.lower()
        elif t in '.,!?;:—…':
            if parts:parts[-1]+=t
            previous=''
        else:raise Unsupported(2)
    if not parts:raise Unsupported(6)
    return ' '.join(parts)
