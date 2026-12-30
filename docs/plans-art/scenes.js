const S={};
S.hero=(c,w,h)=>{night(c,w,h,w*.5,h*.62,w*.52);
  // a few far stars
  for(let i=0;i<70;i++){const x=R(0,w),y=R(0,h*.55);c.setTransform(1,0,0,1,0,0);c.globalAlpha=R(.15,.7);c.fillStyle='#FFD9D0';c.beginPath();c.arc(x,y,R(.8,2.4),0,7);c.fill()}c.globalAlpha=1;
  const s=2.5,ox=w*.41,oy=h*.375;
  const f=()=>{};
  card(c,ox,oy+66*s,s,'plum',{shadow:.75});card(c,ox,oy+44*s,s,'rose',{shadow:.45});card(c,ox,oy+22*s,s,'orange',{shadow:.45});
  dissolve(c,ox,oy,s,'red',{from:.34,rise:390});
  for(let i=0;i<70;i++){const t=rnd();ember(c,w*.62+R(-.26,.26)*w*(1-t*.2)+t*w*.05,h*(.46-.44*t),R(1.4,4.6)*(1-t*.4),R(.35,1)*(1-t*.5))}
  sparkle(c,w*.73,h*.13,40);sparkle(c,w*.44,h*.20,22);sparkle(c,w*.86,h*.29,20)};
const GL={ // glyphs in a 100 box, stroked
 car(c){c.beginPath();c.moveTo(12,66);c.lineTo(12,52);c.quadraticCurveTo(14,44,24,42);c.lineTo(34,26);c.lineTo(66,26);c.lineTo(78,42);c.quadraticCurveTo(88,44,88,52);c.lineTo(88,66);c.closePath();c.stroke();c.beginPath();c.arc(30,68,8,0,7);c.moveTo(78,68);c.arc(70,68,8,0,7);c.fill();c.stroke()},
 cap(c){c.beginPath();c.moveTo(50,24);c.lineTo(94,44);c.lineTo(50,64);c.lineTo(6,44);c.closePath();c.stroke();c.beginPath();c.moveTo(26,55);c.lineTo(26,74);c.quadraticCurveTo(50,88,74,74);c.lineTo(74,55);c.stroke();c.beginPath();c.moveTo(94,44);c.lineTo(94,70);c.stroke()},
 home(c){c.beginPath();c.moveTo(10,50);c.lineTo(50,16);c.lineTo(90,50);c.stroke();c.beginPath();c.moveTo(22,42);c.lineTo(22,84);c.lineTo(78,84);c.lineTo(78,42);c.stroke();c.beginPath();c.roundRect(42,58,16,26,2);c.stroke()},
 bag(c){c.beginPath();c.roundRect(20,36,60,50,8);c.stroke();c.beginPath();c.moveTo(35,46);c.lineTo(35,30);c.arc(50,30,15,Math.PI,0);c.lineTo(65,46);c.stroke()},
 med(c){c.beginPath();c.roundRect(14,30,72,54,10);c.stroke();c.beginPath();c.moveTo(38,30);c.lineTo(38,18);c.lineTo(62,18);c.lineTo(62,30);c.moveTo(50,44);c.lineTo(50,70);c.moveTo(37,57);c.lineTo(63,57);c.stroke()}};
const face=(g,p)=>c=>{ if(g){c.save();c.translate(30,30);c.scale(.74,.74);c.strokeStyle='rgba(255,244,240,.95)';c.fillStyle='rgba(255,244,240,.95)';c.lineWidth=7;c.lineJoin=c.lineCap='round';GL[g](c);c.restore()}else chip(c,34,36,1.25);
  c.fillStyle='rgba(40,0,10,.35)';rr(c,30,H-46,W-60,16,8);c.fill();c.fillStyle='#FFF1EC';rr(c,30,H-46,Math.max(16,(W-60)*p),16,8);c.fill()};
S.debts=(c,w,h)=>{night(c,w,h,w*.5,h*.5,w*.5);const s=1.28;
  const at=(i,j,z=0)=>P(w*.50,h*.5,s,i*(W+34)-W/2,j*(H+34)-H/2,z);
  const pal=['plum','orange','rose','coral','red'],gs=['home','car','bag','cap','med'];const L=[];
  for(let j=-2;j<=2;j++)for(let i=-2;i<=2;i++){const m=i==0&&j==0;L.push([i,j,m?'red':pal[(i*2+j+10)%4],m?null:gs[(i+j*2+10)%5],m?.74:R(.2,.92),m?54:R(0,24)])}
  L.sort((a,b)=>(a[0]+a[1])-(b[0]+b[1]));
  for(const [i,j,,,,z] of L){const [x,y]=at(i,j,z);c.save();iso(c,x,y+(z+22)*s,s);c.filter='blur(16px)';c.fillStyle='rgba(8,0,5,.6)';rr(c,6,6,W-12,H-12,26);c.fill();c.restore()}
  for(const [i,j,p,g,v,z] of L){const [x,y]=at(i,j,z);if(i==0&&j==0)glow(c,x+20,y+170,360,'rgba(255,60,40,.6)');card(c,x,y,s,p,{face:face(g,v),shadow:0})}
  for(let i=0;i<26;i++)ember(c,R(.1,.9)*w,R(.05,.95)*h,R(1.2,3.2),R(.3,.9))};
S.schedule=(c,w,h)=>{night(c,w,h,w*.5,h*.52,w*.5);const s=1.5;
  // months as steps going down, each with its own calendar leaf
  const pal=['red','coral','ember','orange','orange'];const n=5;const bw=118,gap=26;
  const [bx,by]=[w*.225,h*.235];
  for(let i=0;i<n;i++){const height=[250,192,138,86,30][i];const ox=bx+i*(bw+gap)*X[0]*s*1.02,oy=by+i*(bw+gap)*X[1]*s*.50+ (250-height)*.55*s;
    const [hi,mid,lo]=PAL[pal[i]];
    const base=by+i*(bw+gap)*X[1]*s*.50+250*.55*s+60*s; // floor
    // block: side faces
    const T=[ox,oy],A=[ox+X[0]*bw*s,oy+X[1]*bw*s],B=[ox+Y[0]*bw*s,oy+Y[1]*bw*s],C=[A[0]+B[0]-ox,A[1]+B[1]-oy];const hh=height*s*.72;
    c.setTransform(1,0,0,1,0,0);
    c.save();c.filter='blur(22px)';c.fillStyle='rgba(8,0,5,.55)';c.beginPath();c.moveTo(B[0],B[1]+hh);c.lineTo(C[0],C[1]+hh);c.lineTo(A[0],A[1]+hh);c.lineTo(T[0],T[1]+hh+20);c.closePath();c.fill();c.restore();
    c.fillStyle=lin(c,B[0],B[1],B[0],B[1]+hh+60,[[0,mid],[1,lo]]);c.beginPath();c.moveTo(...B);c.lineTo(...C);c.lineTo(C[0],C[1]+hh);c.lineTo(B[0],B[1]+hh);c.closePath();c.fill();
    c.fillStyle=lin(c,A[0],A[1],A[0],A[1]+hh+60,[[0,lo],[1,'#4A0A14']]);c.beginPath();c.moveTo(...C);c.lineTo(...A);c.lineTo(A[0],A[1]+hh);c.lineTo(C[0],C[1]+hh);c.closePath();c.fill();
    c.save();iso(c,ox,oy,s);c.fillStyle=lin(c,0,0,bw,bw,[[0,hi],[1,mid]]);c.fillRect(0,0,bw,bw);c.strokeStyle='rgba(255,235,225,.5)';c.lineWidth=1.5;c.strokeRect(.7,.7,bw-1.4,bw-1.4);c.restore();
    // calendar leaf standing above the step
    const z=34*s,lx=ox-10*s,ly=oy-z;const cs=s*.86;
    c.save();iso(c,ox,oy-6*s,s);c.fillStyle='rgba(20,0,8,.28)';c.filter='blur(6px)';rr(c,14,14,bw-28,bw-28,14);c.fill();c.restore();
    for(let k=6;k>0;k--){iso(c,ox,ly+k*s,s);c.fillStyle='#C98F88';rr(c,10,10,bw-20,bw-20,14);c.fill()}
    iso(c,ox,ly,s);c.fillStyle=lin(c,0,0,bw,bw,[[0,'#FFF8F5'],[1,'#FFDCD2']]);rr(c,10,10,bw-20,bw-20,14);c.fill();
    c.save();rr(c,10,10,bw-20,bw-20,14);c.clip();c.fillStyle=mid;c.fillRect(10,10,bw-20,22);c.restore();
    for(let a=0;a<4;a++)for(let b=0;b<3;b++){const due=a==2&&b==1;c.fillStyle=due?mid:'rgba(120,40,50,.22)';if(due){c.beginPath();c.arc(24+a*21+6,44+b*18+6,10.5,0,7);c.fill();c.strokeStyle='#fff';c.lineWidth=2.6;c.lineCap='round';c.lineJoin='round';c.beginPath();c.moveTo(24+a*21+1.5,44+b*18+6.5);c.lineTo(24+a*21+5,44+b*18+10);c.lineTo(24+a*21+11,44+b*18+2.6);c.stroke()}else{rr(c,24+a*21,44+b*18,12,10,3);c.fill()}}
  }
  for(let i=0;i<30;i++)ember(c,R(.05,.95)*w,R(.05,.95)*h,R(1.2,3.4),R(.3,.9));sparkle(c,w*.80,h*.27,34);sparkle(c,w*.66,h*.16,18)};
S.celebration=(c,w,h)=>{night(c,w,h,w*.5,h*.46,w*.55);const cx=w*.5,cy=h*.46;
  const burst=(x,y,r,cols,n)=>{for(let i=0;i<n;i++){const a=i/n*Math.PI*2+R(-.04,.04),l=r*R(.78,1.08),q=.22*r;c.setTransform(1,0,0,1,0,0);c.save();c.globalCompositeOperation='lighter';const col=cols[i%cols.length];const ex=x+Math.cos(a)*l,ey=y+Math.sin(a)*l+l*l*.00012;c.strokeStyle=lin(c,x+Math.cos(a)*q,y+Math.sin(a)*q,ex,ey,[[0,'rgba(255,90,50,0)'],[.65,col],[1,'#FFE9E0']]);c.lineWidth=r*.013;c.lineCap='round';c.beginPath();c.moveTo(x+Math.cos(a)*q,y+Math.sin(a)*q);c.quadraticCurveTo(x+Math.cos(a)*l*.6,y+Math.sin(a)*l*.6,ex,ey);c.stroke();c.restore();ember(c,ex,ey,r*.012,.9)}};
  burst(w*.2,h*.27,h*.27,['#FF4F7B','#FF6A3A'],30);burst(w*.82,h*.24,h*.25,['#FF6A3A','#FF3D55'],28);burst(cx,cy,h*.56,['#FF3B30','#FF7A28','#FF4F7B'],54);
  // confetti: tiny cards from the icon
  for(let i=0;i<90;i++){const a=R(0,7),d=R(.24,.62)*w,x=cx+Math.cos(a)*d,y=cy+Math.sin(a)*d*.66;if(y<-20||y>h+20)continue;const k=R(.05,.115);const p=['red','coral','orange','rose','plum'][i%5];c.save();c.setTransform(1,0,0,1,x,y);c.rotate(R(0,6.3));c.scale(k*W/1.2,k*H*R(.35,1)/1.2);const [hi,mid]=PAL[p];c.fillStyle=lin(c,0,0,1,1,[[0,hi],[1,mid]]);c.globalAlpha=R(.7,1);c.beginPath();c.roundRect(-.5,-.5,1,1,.12);c.fill();c.restore()}
  // the paid card, facing us at the icon's angle, with a check
  const s=1.72;glow(c,cx,cy+10,430,'rgba(255,70,40,.8)');
  const [x,y]=P(cx,cy,s,-W/2,-H/2);
  card(c,x,y+20*s,s,'orange',{shadow:.6});card(c,x,y,s,'red',{shadow:.3});c.save();c.setTransform(1,0,0,1,cx,cy);c.strokeStyle='#FFF6F2';c.lineWidth=40;c.lineCap=c.lineJoin='round';c.shadowColor='rgba(90,0,10,.55)';c.shadowBlur=26;c.shadowOffsetY=8;c.beginPath();c.moveTo(-86,6);c.lineTo(-24,66);c.lineTo(92,-62);c.stroke();c.restore();
  sparkle(c,w*.33,h*.2,34);sparkle(c,w*.69,h*.66,28);sparkle(c,w*.62,h*.12,20)};
