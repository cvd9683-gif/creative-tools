const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();const p=await b.newPage();
for(const f of ['card-fronts_paper-42in.svg','card-backs_stickers-50.6in.svg']){await p.goto('file:///home/user/creative-tools/card-print/'+f);
const r=await p.evaluate(()=>{const svg=document.querySelector('svg');const gs=[...document.querySelectorAll('g[id^=card-]')];
return gs.map(g=>{const el=g.firstElementChild;const bb=el.getBBox();const m=svg.getScreenCTM().inverse().multiply(el.getScreenCTM());const s=svg.viewBox.baseVal.width/svg.getBoundingClientRect().width;
return [(bb.width*m.a/72).toFixed(4),(bb.height*m.d/72).toFixed(4)]})});
const u=[...new Set(r.map(x=>x.join('x')))];console.log(f,r.length,'card sizes (in):',u);}
await b.close();})();
