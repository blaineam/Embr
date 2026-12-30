import {launch} from '/tmp/web/shot.mjs';import fs from 'fs';
const only=process.argv.slice(2);const D={hero:[1500,1500],debts:[1500,1000],schedule:[1500,1000],celebration:[1500,1000]};
const b=await launch();const p=await b.newPage();
await p.setContent('<canvas id=c></canvas>');await p.addScriptTag({content:fs.readFileSync('lib.js','utf8')+fs.readFileSync('scenes.js','utf8')});
for(const [k,[w,h]] of Object.entries(D)){if(only.length&&!only.includes(k))continue;
 const u=await p.evaluate(([k,w,h])=>{seed=11;const v=document.getElementById('c');v.width=w;v.height=h;const c=v.getContext('2d');S[k](c,w,h);c.setTransform(1,0,0,1,0,0);grain(c,w,h,6);return v.toDataURL('image/png')},[k,w,h]);
 fs.writeFileSync(k+'.png',Buffer.from(u.split(',')[1],'base64'));console.log(k)}
await b.close();
