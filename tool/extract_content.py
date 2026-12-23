"""Rebuilds assets/ from the planner PDF. Usage: python3 tool/extract_content.py planner.pdf
Needs: poppler (pdftotext, pdftoppm, pdfimages), pillow, numpy."""
import re, json, subprocess, sys, glob, os, tempfile, calendar
import numpy as np
from PIL import Image
pdf = sys.argv[1]; tmp = tempfile.mkdtemp()
pages = subprocess.run(['pdftotext','-layout',pdf,'-'],capture_output=True,text=True).stdout.split('\f')
sq = lambda s: re.sub(r'\s+',' ',s).strip()
OPEN=[7,26,43,62,80,99,117,136,155,173,192,210]
SA='मत्स्य कूर्म वराह नरसिंह वामन परशुराम राम कृष्ण बलराम बुद्ध कल्कि वेदव्यास'.split()
TE='మత్స్య కూర్మ వరాహ నరసింహ వామన పరశురామ రామ కృష్ణ బలరామ బుద్ధ కల్కి వేదవ్యాస'.split()
DEEP='5d1514 1c284f 1a3f2b 682b12 104645 3f1938 4a370c 0f3b5c 4d2d1b 364017 232b36 5b1c29'.split()
ACC='9a4f46 52618d 50755a a7623f 437a78 7b4d70 a37f39 367093 8b5e42 707b45 5b6672 a05962'.split()
months=[]
for i,p in enumerate(OPEN):
    t=pages[p-1]
    m=re.search(r'([A-Z ]+?) AVATAR · (.+?) · \d+ OF 12\s*\n(.*?)(This month:.*)',t,re.S)
    months.append(dict(month=calendar.month_name[i+1],avatar=sq(m[1]).title(),epithet=sq(m[2]).title(),
      sanskrit=SA[i],telugu=TE[i],blurb=sq(m[3]),practice=sq(m[4]),deep=DEEP[i],accent=ACC[i]))
    subprocess.run(['pdfimages','-j','-f',str(p),'-l',str(p),pdf,f'{tmp}/a{i}'])
    im=Image.open(sorted(glob.glob(f'{tmp}/a{i}-*'))[0]).convert('RGB')
    im.save(f'assets/art/{i+1:02d}.jpg',quality=88)
    subprocess.run(['pdftoppm','-r','260','-gray','-f',str(p+1),'-l',str(p+1),'-singlefile','-png',pdf,f'{tmp}/s'])
    g=np.asarray(Image.open(f'{tmp}/s.png').convert('L')).astype(int); h,w=g.shape
    g=g[int(h*.195):int(h*.835), int(w*.1):int(w*.9)]
    a=np.clip((236-g)*255/200,0,255).astype('uint8')
    ys,xs=np.where(a>90); a=a[max(ys.min()-8,0):ys.max()+9, max(xs.min()-8,0):xs.max()+9]
    out=np.zeros(a.shape+(2,),'uint8'); out[...,1]=a
    Image.fromarray(out,'LA').save(f'assets/stories/{i+1:02d}.png',optimize=True)
days={}
for m in re.finditer(r'[A-Z]+DAY +· +(\d+) ([A-Z]+) 2027(?: *· *([A-Z ]+?))? *\n\s*MORAL OF THE DAY\s*\n(.*?)Dear diary, *(.*?)\n',' \n'.join('\n'.join(pages).split('\n')),re.S):
    mo=[x.upper() for x in calendar.month_name].index(m[2])
    d=dict(moral=sq(m[4]),prompt=sq(m[5]))
    if m[3]: d['festival']=sq(m[3]).title()
    days[f'{mo:02d}-{int(m[1]):02d}']=d
json.dump(dict(year=2027,months=months,days=days),open('assets/data/planner.json','w'),ensure_ascii=False,indent=1)
print(len(months),'months',len(days),'days')
