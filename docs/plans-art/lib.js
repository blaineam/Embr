// Embr art kit: the icon's isometric cards, drawn on canvas.
let seed=7; const rnd=()=>{seed=(seed*1664525+1013904223)%4294967296;return seed/4294967296};
const R=(a,b)=>a+(b-a)*rnd();
const X=[0.773,0.590],Y=[-0.675,0.675];          // the icon's axes
function iso(ctx,ox,oy,s){ctx.setTransform(X[0]*s,X[1]*s,Y[0]*s,Y[1]*s,ox,oy)}
const P=(ox,oy,s,x,y,z=0)=>[ox+(X[0]*x+Y[0]*y)*s, oy+(X[1]*x+Y[1]*y)*s - z*s];
function rr(c,x,y,w,h,r){c.beginPath();c.roundRect(x,y,w,h,r)}
function lin(c,x0,y0,x1,y1,st){const g=c.createLinearGradient(x0,y0,x1,y1);st.forEach(([o,k])=>g.addColorStop(o,k));return g}
function rad(c,x,y,r,st){const g=c.createRadialGradient(x,y,0,x,y,r);st.forEach(([o,k])=>g.addColorStop(o,k));return g}
function glow(c,x,y,r,col,a=1){c.save();c.setTransform(1,0,0,1,0,0);c.globalCompositeOperation='lighter';c.globalAlpha=a;c.fillStyle=rad(c,x,y,r,[[0,col],[0.35,col.replace(/[\d.]+\)$/,m=>(parseFloat(m)*0.4)+')')],[1,col.replace(/[\d.]+\)$/,'0)')]]);c.fillRect(x-r,y-r,2*r,2*r);c.restore()}
const W=317,H=200;
const PAL={red:['#FF2A2A','#E3001B','#8E0014'],coral:['#FF5B45','#F03A2E','#9C1420'],orange:['#FF8A3C','#FF5F1F','#A82C10'],rose:['#FF4F7B','#DE2358','#840F3A'],plum:['#B23A72','#7E1F55','#44102F'],ember:['#FF6F4A','#FF3D2E','#9A1218']};
function chip(c,x,y,k=1){c.save();c.translate(x,y);c.scale(k,k);c.fillStyle=lin(c,0,0,40,32,[[0,'#F3ECEC'],[1,'#B9AEB2']]);rr(c,0,0,40,31,7);c.fill();c.strokeStyle='rgba(90,60,70,.55)';c.lineWidth=1.6;rr(c,0,0,40,31,7);c.stroke();c.beginPath();c.moveTo(0,11);c.lineTo(13,11);c.moveTo(0,20);c.lineTo(13,20);c.moveTo(40,11);c.lineTo(27,11);c.moveTo(40,20);c.lineTo(27,20);c.moveTo(13,0);c.lineTo(13,31);c.moveTo(27,0);c.lineTo(27,31);c.stroke();c.restore()}
// one card with a little thickness; opts: pal, face(ctx) draws on the card in card units
function card(c,ox,oy,s,pal,{t=7,face,shadow=.5,w=W,h=H,r=26}={}){
  const [hi,mid,lo]=PAL[pal]||pal;
  c.save();
  if(shadow){iso(c,ox,oy+26*s,s);c.filter=`blur(${14*s}px)`;c.fillStyle=`rgba(10,0,6,${shadow})`;rr(c,4,4,w-8,h-8,r);c.fill();c.filter='none'}
  for(let i=t;i>0;i--){iso(c,ox,oy+i*s,s);c.fillStyle=lo;rr(c,0,0,w,h,r);c.fill()}
  iso(c,ox,oy,s);c.fillStyle=lin(c,0,0,w,h,[[0,hi],[1,mid]]);rr(c,0,0,w,h,r);c.fill();
  c.save();rr(c,0,0,w,h,r);c.clip();c.fillStyle=lin(c,0,0,w,h*1.1,[[0,'rgba(255,255,255,.26)'],[.42,'rgba(255,255,255,.05)'],[.43,'rgba(255,255,255,0)'],[1,'rgba(0,0,0,.10)']]);c.fillRect(0,0,w,h);if(face)face(c);c.restore();
  c.strokeStyle='rgba(255,235,225,.45)';c.lineWidth=1.4;rr(c,.7,.7,w-1.4,h-1.4,r);c.stroke();
  c.restore();
}
function sparkle(c,x,y,r,col='#FFE3D6',a=1){c.save();c.setTransform(1,0,0,1,x,y);c.globalCompositeOperation='lighter';c.globalAlpha=a;c.fillStyle=col;c.beginPath();for(let i=0;i<4;i++){const q=i*Math.PI/2;c.lineTo(Math.cos(q)*r,Math.sin(q)*r);c.lineTo(Math.cos(q+Math.PI/4)*r*.16,Math.sin(q+Math.PI/4)*r*.16)}c.closePath();c.fill();c.restore();glow(c,x,y,r*1.5,'rgba(255,120,80,.5)',a)}
function ember(c,x,y,r,a=1){glow(c,x,y,r*5,'rgba(255,74,40,.55)',a);c.save();c.setTransform(1,0,0,1,0,0);c.globalAlpha=a;c.fillStyle='#FFD9C8';c.beginPath();c.arc(x,y,r,0,7);c.fill();c.restore()}
function grain(c,w,h,a=5){const d=c.getImageData(0,0,w,h),p=d.data;for(let i=0;i<p.length;i+=4){const n=(rnd()-.5)*a;p[i]+=n;p[i+1]+=n;p[i+2]+=n}c.putImageData(d,0,0)}
function night(c,w,h,gx,gy,gr){c.setTransform(1,0,0,1,0,0);c.fillStyle=lin(c,0,0,0,h,[[0,'#12060C'],[.55,'#250A14'],[1,'#3A0D14']]);c.fillRect(0,0,w,h);glow(c,gx,gy,gr,'rgba(255,60,40,.55)');glow(c,gx-gr*.35,gy+gr*.1,gr*.8,'rgba(200,20,80,.30)');glow(c,gx+gr*.4,gy-gr*.1,gr*.6,'rgba(255,110,40,.28)')}
// card dissolving into sparks toward its far corner
function dissolve(c,ox,oy,s,pal,{from=.35,rise=360,n=5}={}){
  const off=document.createElement('canvas');off.width=W*4;off.height=H*4;const o=off.getContext('2d');o.scale(4,4);
  const [hi,mid,lo]=PAL[pal];o.fillStyle=lin(o,0,0,W,H,[[0,hi],[1,mid]]);rr(o,0,0,W,H,26);o.fill();
  o.fillStyle=lin(o,0,0,W,H*1.1,[[0,'rgba(255,255,255,.26)'],[.42,'rgba(255,255,255,.05)'],[.43,'rgba(255,255,255,0)'],[1,'rgba(0,0,0,.1)']]);rr(o,0,0,W,H,26);o.fill();
  o.strokeStyle='rgba(255,235,225,.5)';o.lineWidth=1.4;rr(o,.7,.7,W-1.4,H-1.4,26);o.stroke();chip(o,34,H-78,1.15);
  const bits=[];const inside=(x,y)=>{const r=26,dx=Math.max(r-x,0,x-(W-r)),dy=Math.max(r-y,0,y-(H-r));return dx*dx+dy*dy<=r*r};
  for(let y=0;y<H;y+=n)for(let x=0;x<W;x+=n){
    const u=x/W, v=1-y/H; const d=(u*.75+v*.35-from)/(1.1-from)+R(-.13,.13);
    if(d<=0&&inside(x+n/2,y+n/2)){iso(c,ox,oy+5*s,s);c.fillStyle=lo;c.fillRect(x-.3,y-.3,n+.6,n+.6);}
    if(inside(x+n/2,y+n/2)||d<=0)bits.push({x,y,d});
  }
  for(const b of bits.filter(b=>b.d<=0)){iso(c,ox,oy,s);c.drawImage(off,b.x*4,b.y*4,n*4,n*4,b.x-.2,b.y-.2,n+.4,n+.4)}
  for(const b of bits.filter(b=>b.d>0).sort((a,b)=>a.d-b.d)){
    if(rnd()<b.d*.55)continue;
    const q=Math.pow(b.d,1.45),lift=q*rise*R(.45,1.25),drift=q*R(-20,150);
    const [px,py]=P(ox,oy,s,b.x,b.y,lift);const k=Math.max(.14,1-b.d*.75)*R(.75,1.1);
    const xx=px+drift*s;
    c.save();c.setTransform(X[0]*s*k,X[1]*s*k,Y[0]*s*k,Y[1]*s*k,xx,py);c.rotate(q*R(-1.6,1.6));c.globalAlpha=Math.max(.15,1-b.d*.55);
    c.fillStyle=b.d<.3?hi:b.d<.65?'#FF6A3A':'#FFB59A';c.fillRect(0,0,n+.4,n+.4);c.restore();
    if(rnd()<.13)glow(c,xx,py,R(8,24)*s,'rgba(255,66,40,.55)',Math.min(1,.3+b.d*.6));
  }
}
