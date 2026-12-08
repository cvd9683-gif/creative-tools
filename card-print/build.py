import json, copy
from lxml import etree
NS='http://www.w3.org/2000/svg'
PT=72.0
CW,CH=2.5*PT,3.5*PT          # card trim size, pt
GAP=0.25*PT; BLEED=PT/16; MARGIN=1.0*PT; COLS=14
bb=json.load(open('bbox.json'))
CAT={'#FFE074':'chance','#F290CA':'trap','#D6E257':'event','#FEC600':'chance','#EC008C':'trap','#BECF00':'event'}

def extract(fname):
    root=etree.parse(fname).getroot()
    g=root.find(f'{{{NS}}}g')
    kids=[('svg',i,c) for i,c in enumerate(root)]+([('g',i,c) for i,c in enumerate(g)] if g is not None else [])
    info={(e['parent'],e['idx']):e for e in bb[fname]}
    cards=[];defs=[]
    for par,i,el in kids:
        e=info[(par,i)]; tag=etree.QName(el).localname
        if tag in('mask','defs','clipPath'): defs.append(el);continue
        if not e['bb'] or tag=='g' or (tag=='rect' and e['bb'][2]==420): continue
        x,y,w,h=e['bb']
        if 60<w<70 and 85<h<95 and e['fill'] in CAT: cards.append({'bb':e['bb'],'fill':e['fill'],'els':[el]})
    for par,i,el in kids:
        e=info[(par,i)]
        if not e['bb'] or any(el is c['els'][0] for c in cards) or etree.QName(el).localname in('mask','defs','g'): continue
        x,y,w,h=e['bb'];cx,cy=x+w/2,y+h/2
        for c in cards:
            X,Y,W,H=c['bb']
            if X<=cx<=X+W and Y<=cy<=Y+H: c['els'].append(el);break
    cards.sort(key=lambda c:(int((c['bb'][1]+20)//90),c['bb'][0]))
    for c in cards:c['cat']=CAT[c['fill']]
    return cards,defs

fronts,fdefs=extract('8f4734d7-Frame_6.svg')
backs,bdefs=extract('640cb640-Frame_7.svg')
# give each front a back of the same category, keeping order
pool={k:[b for b in backs if b['cat']==k] for k in('chance','trap','event')}
backs_ordered=[pool[f['cat']].pop(0) for f in fronts]
assert len(fronts)==27 and all(not v for v in pool.values())


COLS=14
def layout(n,sheet_w,gap):
    rows=-(-n//COLS)
    gw=COLS*CW+(COLS-1)*gap; gh=rows*CH+(rows-1)*gap
    x0=(sheet_w-gw)/2; y0=MARGIN
    pos=[(x0+(i%COLS)*(CW+gap), y0+(i//COLS)*(CH+gap)) for i in range(n)]
    return pos,x0,y0,gw,gh,gh+2*MARGIN

def build(cards,defs,sheet_in,out,mode):
    W=sheet_in*PT
    gap=0 if mode=='paper' else STICKER_GAP
    pos,x0,y0,gw,gh,H=layout(len(cards),W,gap)
    svg=etree.Element(f'{{{NS}}}svg',nsmap={None:NS},width=f'{W}pt',height=f'{H}pt',viewBox=f'0 0 {W} {H}')
    d=etree.SubElement(svg,'defs')
    for x in defs:
        if etree.QName(x).localname=='defs': d.extend(copy.deepcopy(list(x)))
        else: d.append(copy.deepcopy(x))
    bl=etree.SubElement(svg,'g',id='Bleed')
    art=etree.SubElement(svg,'g',id='Cards',fill='none')
    occupied={(round(p[0]),round(p[1])) for p in pos}
    for i,(c,(px,py)) in enumerate(zip(cards,pos)):
        X,Y,Wc,Hc=c['bb']
        if mode=='paper':  # butted grid: bleed only on outside edges of the block
            has=lambda dx,dy:(round(px+dx),round(py+dy)) in occupied
            l=0 if has(-CW,0) else PAPER_BLEED; r=0 if has(CW,0) else PAPER_BLEED
            t=0 if has(0,-CH) else PAPER_BLEED; b=0 if has(0,CH) else PAPER_BLEED
        else: l=r=t=b=STICKER_BLEED
        etree.SubElement(bl,'rect',x=str(px-l),y=str(py-t),width=str(CW+l+r),height=str(CH+t+b),fill=c['fill'])
        g=etree.SubElement(art,'g',id=f'card-{i+1:02d}-{c["cat"]}',transform=f'translate({px} {py}) scale({CW/Wc} {CH/Hc}) translate({-X} {-Y})')
        for el in c['els']: g.append(copy.deepcopy(el))
    if mode=='paper':
        m=etree.SubElement(svg,'g',id='Crop_Marks',stroke='#000',fill='none',**{'stroke-width':'0.5'})
        xs=sorted({round(x0+k*CW,3) for k in range(COLS+1)}); rows=-(-len(cards)//COLS)
        ys=sorted({round(y0+k*CH,3) for k in range(rows+1)})
        L=0.5*PT; off=PAPER_BLEED+0.0625*PT
        for x in xs:
            for ya,yb in((y0-off-L,y0-off),(y0+gh+off,y0+gh+off+L)):
                etree.SubElement(m,'line',x1=str(x),y1=str(ya),x2=str(x),y2=str(yb))
        for y in ys:
            for xa,xb in((x0-off-L,x0-off),(x0+gw+off,x0+gw+off+L)):
                etree.SubElement(m,'line',x1=str(xa),y1=str(y),x2=str(xb),y2=str(y))
        cut={'lines':[[x,y0-PAPER_BLEED,x,y0+gh+PAPER_BLEED] for x in xs]+[[x0-PAPER_BLEED,y,x0+gw+PAPER_BLEED,y] for y in ys]}
    else:
        cut={'rects':pos}
    etree.ElementTree(svg).write(out,xml_declaration=True,encoding='utf-8')
    return {'W':W,'H':H,'cut':cut,'pos':pos}

PAPER_BLEED=0.125*PT; STICKER_BLEED=0.125*PT; STICKER_GAP=0.375*PT
# two copies of every card, copies side by side
fronts2=[c for c in fronts for _ in (0,1)]; backs2=[c for c in backs_ordered for _ in (0,1)]
O='/home/user/creative-tools/card-print/'
a=build(fronts2,fdefs,42,O+'card-fronts_paper-42in.svg','paper')
b=build(backs2,bdefs,50.6,O+'card-backs_stickers-50.6in.svg','sticker')
json.dump({'fronts':a,'backs':b,'CW':CW,'CH':CH,'radius':1.8984*CW/64.5},open('layout.json','w'))
print('paper',a['W']/PT,a['H']/PT,'sticker',b['W']/PT,b['H']/PT,len(fronts2),len(backs2))
