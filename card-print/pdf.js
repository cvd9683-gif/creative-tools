const {chromium}=require('playwright');const fs=require('fs');(async()=>{const b=await chromium.launch();const p=await b.newPage();
for(const [svg,out,win] of [['card-fronts_paper-42in.svg','fronts.pdf',42],['card-backs_stickers-50.6in.svg','backs.pdf',50.6]]){
 const src=fs.readFileSync('/home/user/creative-tools/card-print/'+svg,'utf8').replace(/^<\?xml[^>]*>/,'');
 const L=JSON.parse(fs.readFileSync('layout.json'));const H=(win===42?L.fronts.H:L.backs.H)/72;
 await p.setContent(`<html><head><style>@page{size:${win}in ${H}in;margin:0}html,body{margin:0}svg{display:block;width:${win}in;height:${H}in}</style></head><body>${src}</body></html>`);
 await p.pdf({path:out,width:win+'in',height:H+'in',printBackground:true,margin:{top:0,bottom:0,left:0,right:0}});
 await p.screenshot({path:out+'.png',fullPage:true});}
await b.close();})();
