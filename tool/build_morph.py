# Çekimli biçim süzgeci (QA 28.11): no_answer_morph.dart listelerini üreten kurallar.
# Arapça için ayrıca hunspell dic_ar sözlüğünde bulunmayan biçimler listeye eklenir.
from qa_lex import *
VERB_TR=['mış','miş','muş','müş','dı','di','du','dü','tı','ti','tu','tü','dım','dim','dum','düm','tım','tim','tum','tüm','dın','din','dun','dün','tın','tin','tun','tün','dık','dik','duk','dük','tık','tik','tuk','tük','yor','ıyor','iyor','uyor','üyor','yorum','ıyorum','iyorum','uyorum','üyorum','acak','ecek','yacak','yecek','ıp','ip','up','üp','yıp','yip','sın','sin','sun','sün','malı','meli','ma','me','mam','mem','maz','mez','ar','er','ır','ir','ur','ür','dılar','diler','tılar','tiler','yın','yin','ın','in','un','ün','alım','elim','ayım','eyim','sa','se','mak','mek','dığı','diği','duğu','düğü','tığı','tiği','tuğu','tüğü','ması','mesi','arak','erek','ken','ınca','ince','unca','ünce','yınca','yince']
VERB_TR=[x for x in VERB_TR if x not in ('mak','mek','ma','me','ar','er','ır','ir','ur','ür','ın','in','un','ün','sa','se')]
NOUN_TR=['lar','ler','ları','leri','lara','lere','larda','lerde','dan','den','tan','ten','da','de','ta','te','nın','nin','nun','nün','ya','ye','yı','yi','yu','yü','ında','inde','unda','ünde','ını','ini','unu','ünü','ına','ine','una','üne','sı','si','su','sü','ım','im','um','üm','ın','in','un','ün','mız','miz','muz','müz','nız','niz','nuz','nüz','la','le','yla','yle','ki']
NOUN_TR=[x for x in NOUN_TR if x not in ('ın','in','un','ün')]
def tr_infl(w,S):
    if len(w)>=5 and w[-1] in ('ıiuüae' if w[-2]=='ğ' else 'ıiuü') and w[-2] in 'ğbc':
        base=w[:-2]+{'ğ':'k','b':'p','c':'ç'}[w[-2]]
        if base in S and len(base)>=4 and base not in ('edep','harp'): return 'M:'+base+'+'+w[-1]
    for suf in sorted(set(VERB_TR),key=len,reverse=True):
        if w.endswith(suf) and len(w)-len(suf)>=2:
            st=w[:-len(suf)]
            for s2 in {st, st[:-1]+'t' if st.endswith('d') else st, st[:-1]+'k' if st.endswith('ğ') else st}:
                if s2+'mek' in S or s2+'mak' in S: return 'V:'+s2+'+'+suf
    for suf in sorted(set(NOUN_TR),key=len,reverse=True):
        if w.endswith(suf) and len(w)-len(suf)>=(3 if len(suf)>=3 else 4):
            st=w[:-len(suf)]
            cands={st}
            if st.endswith('ğ'): cands.add(st[:-1]+'k')
            if st.endswith('b'): cands.add(st[:-1]+'p')
            if st.endswith('c'): cands.add(st[:-1]+'ç')
            if st.endswith('d'): cands.add(st[:-1]+'t')
            for s2 in cands:
                if s2 in S and len(s2)>=3: return 'N:'+s2+'+'+suf
    return None
PRE_AR=['و','ف','ب','ل','س','ال','وال','بال','لل','فال','كال','سا','سي','ست','سن','لا']
SUF_AR=['ني','ها','هم','هن','كم','كن','نا','ك','ه','تم','وا','ون','ين','ات','ا','تها','تك','ته','تي']
FUNC_AR=set('هذا هذه ذلك تلك انت انا انتم نحن هو هي هم ليس لست لدي لديك لدينا كان كانت كنت يكن ماذا كيف اين متى الان بعض كل لكن اني انه انها اذا هنا هناك'.split())
def ar_infl(w,S):
    for p in 'ولبف':
        if w.startswith(p) and w[1:] in FUNC_AR: return 'F:'+p+'+'+w[1:]
    for p in sorted(PRE_AR,key=len,reverse=True):
        if w.startswith(p) and len(w)-len(p)>=(4 if len(p)==1 else 3) and w[len(p):] in S: return 'P:'+p+'+'+w[len(p):]
    for s in sorted(SUF_AR,key=len,reverse=True):
        if w.endswith(s) and len(w)-len(s)>=3:
            st=w[:-len(s)]
            if st in S or st+'ة' in S: return 'S:'+st+'+'+s
    return None
