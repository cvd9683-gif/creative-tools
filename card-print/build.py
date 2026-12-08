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

def slots(n,sheet_w):
    rows=-(-n//COLS)
    grid_w=COLS*CW+(COLS-1)*GAP; grid_h=rows*CH+(rows-1)*GAP
    x0=(sheet_w-grid_w)/2; y0=MARGIN
    return [(x0+(i%COLS)*(CW+GAP), y0+(i//COLS)*(CH+GAP)) for i in range(n)], x0,y0,grid_w,grid_h, grid_h+2*MARGIN

def build(cards,defs,sheet_in,out,marks):
    W=sheet_in*PT
    pos,x0,y0,gw,gh,H=slots(len(cards),W)
    svg=etree.Element(f'{{{NS}}}svg',nsmap={None:NS},width=f'{W}pt',height=f'{H}pt',viewBox=f'0 0 {W} {H}')
    d=etree.SubElement(svg,'defs')
    for x in defs:
        if etree.QName(x).localname=='defs': d.extend(copy.deepcopy(list(x)))
        else: d.append(copy.deepcopy(x))
    bl=etree.SubElement(svg,'g',id='Bleed')
    art=etree.SubElement(svg,'g',id='Cards',fill='none')
    for i,(c,(px,py)) in enumerate(zip(cards,pos)):
        X,Y,Wc,Hc=c['bb']
        etree.SubElement(bl,'rect',x=str(px-BLEED),y=str(py-BLEED),width=str(CW+2*BLEED),height=str(CH+2*BLEED),fill=c['fill'])
        g=etree.SubElement(art,'g',id=f'card-{i+1:02d}-{c["cat"]}',transform=f'translate({px} {py}) scale({CW/Wc} {CH/Hc}) translate({-X} {-Y})')
        for el in c['els']: g.append(copy.deepcopy(el))
    if marks:
        m=etree.SubElement(svg,'g',id='Crop_Marks',stroke='#000',fill='none',**{'stroke-width':'0.5'})
        rows=-(-len(cards)//COLS)
        xs=sorted({p[0] for p in pos}|{p[0]+CW for p in pos}); ys=sorted({p[1] for p in pos}|{p[1]+CH for p in pos})
        L=0.375*PT; off=BLEED+0.0625*PT
        for x in xs:
            etree.SubElement(m,'line',x1=str(x),y1=str(y0-off-L),x2=str(x),y2=str(y0-off))
            etree.SubElement(m,'line',x1=str(x),y1=str(y0+gh+off),x2=str(x),y2=str(y0+gh+off+L))
        for y in ys:
            etree.SubElement(m,'line',x1=str(x0-off-L),y1=str(y),x2=str(x0-off),y2=str(y))
            etree.SubElement(m,'line',x1=str(x0+gw+off),y1=str(y),x2=str(x0+gw+off+L),y2=str(y))
    etree.ElementTree(svg).write(out,xml_declaration=True,encoding='utf-8')
    return {'W':W,'H':H,'pos':pos}

O='/home/user/creative-tools/card-print/'
a=build(fronts,fdefs,42,O+'cards-fronts_paper-42in.svg',True)
b=build(backs_ordered,bdefs,50.6,O+'card-backs_stickers-50.6in.svg',False)
json.dump({'fronts':a,'backs':b,'CW':CW,'CH':CH,'radius':1.8984*CW/64.5},open('layout.json','w'))
print(a['H']/PT, [f['cat'] for f in fronts])
