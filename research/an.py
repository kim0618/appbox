import json,re
d=json.load(open('out.json'))
big=re.compile(r'Google|Samsung|NAVER|Kakao|Microsoft|LG |Corp|Inc\.|주식회사|\(주\)|Co\.|Ltd|LLC|GmbH|Limited|Technolog|Studio|Labs|Team|Apps|Games',re.I)
def yr(s):
    m=re.search(r'(20\d\d)',s or ''); return int(m.group(1)) if m else 0
from collections import defaultdict
g=defaultdict(list)
for a in d: g[(a['cat'],a['kw'])].append(a)
rows=[]
for (c,k),L in g.items():
    L=sorted(L,key=lambda a:a['rank'])
    top=max(a.get('max') or 0 for a in L)
    tot=sum(a.get('max') or 0 for a in L)
    new=[a for a in L if yr(a.get('rel'))>=2023 and (a.get('max') or 0)>=100000]
    newsmall=[a for a in L if yr(a.get('rel'))>=2023 and (a.get('max') or 0)>=10000]
    ads=sum(1 for a in L if a.get('ad'))
    iap=sum(1 for a in L if a.get('iap'))
    rows.append((c,k,top,tot,len(new),len(newsmall),ads,iap,len(L),new))
rows.sort(key=lambda r:-r[3])
print('cat|kw|top1|sum8|2023+&10만+|2023+&1만+|광고|IAP')
for r in rows:
    nn='; '.join(f"{a['title'][:18]}({a.get('max')//10000}만,{yr(a.get('rel'))},{a['dev'][:12]})" for a in r[9][:3])
    print(f"{r[0]}|{r[1]}|{r[2]//10000}만|{r[3]//10000}만|{r[4]}|{r[5]}|{r[6]}/{r[8]}|{r[7]}/{r[8]}|{nn}")
