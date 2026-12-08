import json, pypdfium2 as pdfium
from pypdf import PdfReader, PdfWriter
from reportlab.pdfgen import canvas
from reportlab.lib.colors import CMYKColorSep
L=json.load(open('layout.json'));O='/home/user/creative-tools/card-print/'
for key,src,dst in(('fronts','fronts.pdf','card-fronts_paper-42in.ai'),('backs','backs.pdf','card-backs_stickers-50.6in.ai')):
    d=L[key];W,H=d['W'],d['H']
    pg=PdfReader(src).pages[0];Hp=float(pg.mediabox[3]);Wp=float(pg.mediabox[2])
    c=canvas.Canvas('cut.pdf',pagesize=(Wp,Hp))   # Chromium page is a hair larger; art is anchored top-left
    c.setStrokeColor(CMYKColorSep(0,1,0,0,spotName='CutContour',density=1));c.setLineWidth(0.25);c.setStrokeOverprint(True)
    if 'rects' in d['cut']:
        for x,y in d['cut']['rects']: c.roundRect(x,Hp-y-L['CH'],L['CW'],L['CH'],L['radius'],stroke=1,fill=0)
    else:
        for x1,y1,x2,y2 in d['cut']['lines']: c.line(x1,Hp-y1,x2,Hp-y2)
    c.save()
    pg.merge_page(PdfReader('cut.pdf').pages[0])
    pg.mediabox.lower_left=(0,Hp-H);pg.mediabox.upper_right=(W,Hp)   # exact sheet size
    pg.cropbox.lower_left=(0,Hp-H);pg.cropbox.upper_right=(W,Hp)
    w=PdfWriter();w.add_page(pg);w.write(O+dst)
    p=PdfReader(O+dst).pages[0];print(dst,'sheet in:',float(p.mediabox.width)/72,'x',float(p.mediabox.height)/72)
    pdfium.PdfDocument(O+dst)[0].render(scale=0.3).to_pil().save(dst+'.png')
