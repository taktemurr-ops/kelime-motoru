import re,sys,os
import os as _os
D=_os.path.dirname(_os.path.abspath(__file__))+'/../lib/src/data/'
src=open(D+'../words.dart').read()
def dartstr(path,name=None):
    t=open(path).read()
    m=re.findall(r"=\s*'((?:[^'\\]|\\.)*)'",t,re.S)
    return m
def words(lang):
    return dartstr(D+f'words_{lang}.dart')[0].replace("\\'","'")
def accept(lang):
    p=D+f'accept_{lang}.dart'
    return dartstr(p)[0].replace("\\'","'") if os.path.exists(p) else ''
bl=open(D+'blocklist.dart').read()
BW={m[0]:set(m[1].replace("\\'","'").split()) for m in re.findall(r"'(\w+)':\s*'((?:[^'\\]|\\.)*)'",bl.split('kBlockedStems')[0])}
BS={m[0]:re.findall(r"'([^']*)'",m[1]) for m in re.findall(r"'(\w+)':\s*\[([^\]]*)\]",bl.split('kBlockedStems')[1])}
# fold maps
fm={}
for m in re.finditer(r"'(\w+)':\s*\{([^}]*)\}",src.split('const Map<String, Map<String, String>> _fold')[1].split('/// Arapça')[0]):
    fm[m.group(1)]=dict(re.findall(r"'(.)':\s*'(.)'",m.group(2)))
fm['ar'].update({'أ':'ا','إ':'ا','آ':'ا','ٱ':'ا'})
def fold(w,l):
    m=fm.get(l,{})
    w=''.join(m.get(c,c) for c in w)
    if l in('ar','fa','ur'): w=re.sub('[ً-ْٰـ]','',w)
    return w
def blocked(w,l):
    if w in {fold(x,l) for x in BW.get(l,())}: return True
    return any(w.startswith(s) for s in BS.get(l,()))
NOANS={'en':set('gonna wanna gotta gimme lemme dunno kinda sorta outta haven hasn wasn isn aren doesn didn couldn shouldn wouldn ain yeah yep nope okay whoa huh hmm ooh aah ohh'.split())}
def load(l):
    seen=set();lst=[];bset={fold(x,l) for x in BW.get(l,())}
    for w0 in words(l).split():
        w=fold(w0,l)
        if len(w)<3 or w in bset or any(w.startswith(s) for s in BS.get(l,())): continue
        if w in NOANS.get(l,()): continue
        if w in seen: continue
        seen.add(w);lst.append(w)
    return lst
def pool(lst,n,d):
    a=[w for w in lst if len(w)==n]
    k=max(40,round(len(a)*(0.18+0.08*(d-1))));return a[:min(k,len(a))]

import re as _re
_na=open(D+'no_answer.dart').read()
NAMESET=set(_re.search(r"kNoAnswerNames = '([^']*)'",_na).group(1).split())
NAW={m[0]:set(m[1].split()) for m in _re.findall(r"  '(\w+)': '((?:[^'\\]|\\.)*)'",_na.split('kNoAnswerWords')[1])}
LATIN={'tr','en','de','es','fr','it','pt','nl','sv','da','nb','pl','cs','ro','hu','fi','id','ms','fil'}
def load2(l):
    na={fold(w,l) for w in NAW.get(l,set())|NOANS.get(l,set())|(NAMESET if l in LATIN and l!='en' else set())}
    bl=open(D+'blocklist.dart').read()
    bw={m[0]:set(m[1].split()) for m in _re.findall(r"'(\w+)':\s*'((?:[^'\\]|\\.)*)'",bl.split('kBlockedStems')[0])}
    bset={fold(x,l) for x in bw.get(l,())}
    seen=set();lst=[]
    for w0 in words(l).split():
        w=fold(w0,l)
        if len(w)<3 or w in bset or any(w.startswith(s) for s in BS.get(l,())): continue
        if w in na or (l=='ar' and len(w)>=5 and w.startswith('ال')): continue
        if w in seen: continue
        seen.add(w);lst.append(w)
    return lst
