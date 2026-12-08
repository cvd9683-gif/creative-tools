const {chromium}=require('playwright');const fs=require('fs');(async()=>{const b=await chromium.launch();const p=await b.newPage();const out={};
for(const f of ['8f4734d7-Frame_6.svg','640cb640-Frame_7.svg']){await p.goto('file://'+process.cwd()+'/'+f);
out[f]=await p.evaluate(()=>{const svg=document.querySelector('svg');let root=svg;const g=svg.querySelector(':scope > g[clip-path]');const kids=[...svg.children].concat(g?[...g.children]:[]);
return kids.map((el,i)=>{let bb=null;try{const r=el.getBBox();bb=[r.x,r.y,r.width,r.height]}catch(e){}return {parent:el.parentNode===svg?'svg':'g',idx:[...el.parentNode.children].indexOf(el),tag:el.tagName,fill:el.getAttribute('fill'),bb}})});}
fs.writeFileSync('bbox.json',JSON.stringify(out));await b.close();})();
