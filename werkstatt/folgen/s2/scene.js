import {T,R,lerp,cl,ss,M,E,box,cyl,sph,grp,tex,pic,tx,guy,set,pl,tree,house,look,label,ctx,start} from '../lib2.js';
const m=META;m.lines.forEach(l=>l.id=String(l.id));const by=Object.fromEntries(m.lines.map(l=>[l.id,l])),at=i=>by[i].s,en=i=>by[i].e,wd=(i,w,o=0)=>by[i].words.find(x=>x[0].startsWith(w))[1]+o;
const L3=(u,a,b,c,f=46,r=0)=>look(...a.map((v,i)=>lerp(v,b[i],u)),...c,f,r);
const BO={top:0xf08a20,leg:0x28407a,hair:0xe8b850,hood:true,stil:1},LIL={top:0xf0c040,leg:0x6a4a9a,hair:0x17120f,long:true};
const SK=[0xe8b08a,0x7a4a2e,0xf0c09a,0xc88a5a,0x9a6040],HR=[0x20140e,0xf0c860,0x8a4a20,0x14100e,0xc0c0c8,0x6a3a20],TP=[0x2fae6a,0x3a8af0,0x9a4ad8,0xf07a3a,0x18b0a8,0xe86aa0,0x5a6a8a];

const volk=(p,n)=>[...Array(n)].map((_,i)=>guy(p,{top:TP[i%7],skin:SK[(i*3+1)%5],hair:HR[(i*5+2)%6],long:i%3==1,leg:[0x2a3458,0x4a3a4a,0x33404a][i%3]}));
// Strasse
const A=set(0x5cbcff,.012,{hemi:[0xeaf5ff,0x9a9a80,1.7],sun:[0xfff0d0,2.2,6,12,9],exp:1.0,bloom:.25,th:.95,vig:.24});box(A,60,.1,90,M(0x74c060),0,-.06,-15,0);box(A,6.4,.04,80,M(0xd8c8a8),0,.01,-15,0);for(let i=0;i<26;i++)for(const x of[-2.1,0,2.1])box(A,2,.02,1.4,M([0xe2d4b6,0xd2c09c,0xdccba8][(i+(x>0?1:0))%3]),x+(i%2?.12:0),.035,5-i*1.5,.01);
const FC=[0xff9a9a,0x8ad8e8,0xffd88a,0xb8a0f0,0x9ae0b0,0xffb8d8,0xa0c0ff,0xffc09a],hs=[];for(let i=0;i<5;i++)for(const s of[-1,1])hs.push(house(A,s*6.6,-i*6.2+1,-s*Math.PI/2,FC[(i*2+(s>0?1:0))%8],[0xc8483a,0x3a6ab0,0x7a4a9a][i%3],0));for(const[x,z]of[[-3.7,-2],[3.7,-5],[-3.7,-9],[3.7,-14],[-3.7,-17]])tree(A,x,z,.8,0x52b04a);const la=[[-3.3,1.5],[3.3,-2],[-3.3,-6],[3.3,-10],[-3.3,-14]].map(([x,z],i)=>{box(A,.1,3.2,.1,M(0x1c3a34),x,1.6,z);const h=box(A,.32,.46,.32,E(0xffc877,.2),x,3.4,z,.05);box(A,.44,.08,.44,M(0x1c3a34),x,3.68,z);return{h,p:i<4?pl(A,0xffb060,0,12,x,3.2,z):null}});
const rat=(p,x,z)=>{const g=grp(p,x,0,z),w=M(0xf6f0e0);box(g,10,.6,3.4,M(0xd8d0c0),0,.3,0);box(g,9.4,5,2.4,w,0,3,-.6);for(let i=0;i<6;i++){cyl(g,.24,.28,3.6,M(0xffffff),-3.9+i*1.56,2.4,1.1);}box(g,9.8,.5,3,M(0xe8dcc0),0,4.45,.1);const d=new T.Mesh(new T.CylinderGeometry(0,5.4,1.6,3,1),M(0x4a7ab8,{flatShading:true}));d.scale.set(1,1,.32);d.rotation.y=0;d.position.set(0,5.5,0);g.add(d);box(g,1.7,2.7,.2,M(0x7a4628),0,1.95,.62);pic(g,4.6,.62,tex(1024,140,c=>tx(c,'TOWN HALL',512,74,120,'#5a4630')),0,4.45,1.62,1);return g};rat(A,0,-30);
const cu=[...Array(36)].map((_,i)=>{const o=box(A,.13,.13,.13,E([0xff3040,0xffb020,0xffffff][i%3],.7),0,0,0,0);o.visible=false;o.q=[(R()-.5)*3,R()*3.4,(R()-.5)*2.4];return o});
const nacht=n=>{A.background.set(n?0x0a1030:0x5cbcff);A.fog.color.set(n?0x101a48:0x5cbcff);A.fog.density=n?.035:.012;A.hemi.intensity=n?1:1.7;A.hemi.color.set(n?0x6a80ff:0xeaf5ff);A.sun.intensity=n?.55:2.2;A.sun.color.set(n?0x8fa8ff:0xfff0d0);la.forEach(l=>{l.h.material.emissiveIntensity=n?3:.2;if(l.p)l.p.intensity=n?14:0});A.userData.bloom=n?.5:.25;A.userData.th=n?.82:.95;hs.forEach((h,i)=>h.win.forEach(w=>{const l=n&&i%3==0;w.material.color.set(l?0xffb84d:n?0x182048:0xa8dcf5);w.material.emissive.set(l?0xffb84d:0);w.material.emissiveIntensity=l?1.4:0}))};
// Klasse
const S=set(0xf6e6c0,0,{hemi:[0xfffaf0,0xa09070,1.6],sun:[0xffffff,1.8,3,7,8],exp:.86,bloom:.2,th:.97,vig:.28});box(S,12,.1,12,M(0xc89a68),0,-.05,0,0);box(S,12,5,.1,M(0xf0dca8),0,2.5,-2.4,0);box(S,5.4,2.4,.1,M(0x1f5a44),0,2.6,-2.33);box(S,5.6,.1,.16,M(0x9a6238),0,1.36,-2.28);pic(S,4.8,2,tex(1024,430,c=>{tx(c,'2+2',190,250,120,'#e8fff0');tx(c,'=4',850,250,120,'#ffe88a')}),0,2.6,-2.27,.95);
// Schattenwesen
const SM=c=>new T.ShaderMaterial({uniforms:{c:{value:new T.Color(c)}},vertexShader:'varying vec3 n,v;void main(){vec4 p=modelViewMatrix*vec4(position,1.);n=normalize(normalMatrix*normal);v=normalize(-p.xyz);gl_Position=projectionMatrix*p;}',fragmentShader:'uniform vec3 c;varying vec3 n,v;void main(){float f=pow(1.-max(0.,dot(normalize(n),normalize(v))),1.7);gl_FragColor=vec4(vec3(.006,.004,.016)+c*f*1.5,1.);}'});
const finger=(g,m,l)=>{g.fi=g.arms.map(a=>[0,1,2,3].map(i=>{const o=box(a.hand,.05,l,.05,m,-.09+i*.06,-l/2+.06,.02,.015);return o}))};
const schatten=(p,{c=0x4aa8ff,boese=false,lang=false}={})=>{const g=guy(p,{long:lang}),m=SM(boese?0xff2030:c);g.traverse(o=>{if(o.isMesh&&o!==g.fp){if(o.geometry.type=='PlaneGeometry')o.visible=false;o.material=m}});g.fp.visible=false;const em=E(boese?0xff2020:0xffffff,boese?3:.75);g.au=[-1,1].map(q=>{const o=box(g.head,.12,boese?.09:.15,.04,em,q*.14,.33,.3,.02);if(boese)o.rotation.z=q*.35;return o});g.em=em;if(boese){g.arms.forEach(a=>{a.children[0].scale.y=2;a.children[0].position.y=-.52;a.children[1].position.y=-1.12;a.hand.position.y=-1.2});finger(g,m,.55)}return g};
const N=[0x4aa8ff,0xb06aff,0x40e0c0,0xff8ad0,0xffc050,0x6a8aff],sh=N.map((c,i)=>schatten(A,{c,lang:i%3==1})),vo=volk(A,8);
const piz=grp(sh[2].arms[1].hand);{const k=new T.Mesh(new T.CylinderGeometry(.42,.42,.06,3),M(0xffc83a,{emissive:0x7a5000,emissiveIntensity:.7}));k.scale.z=.8;k.rotation.x=1.57;piz.add(k);for(const[x,y]of[[-.1,.05],[.12,0],[0,-.14]]){const q=cyl(piz,.07,.07,.03,M(0xd02a20,{emissive:0x600800}),x,y,.05,14);q.rotation.x=1.57}piz.position.set(0,-.1,.2)}
const herz=pic(A,.8,.8,tex(256,256,c=>{c.fillStyle='#ff4a80';c.beginPath();c.moveTo(128,220);c.bezierCurveTo(-30,110,50,10,128,80);c.bezierCurveTo(206,10,286,110,128,220);c.fill()}),0,3,0,1.6);
const licht=k=>{nacht(k=='n');A.hemi.groundColor.set(0x9a9a80);if(k=='a'){A.background.set(0xff8a50);A.fog.color.set(0xff9a68);A.fog.density=.02;A.hemi.color.set(0xffb890);A.hemi.intensity=1.2;A.sun.color.set(0xff9a50);A.sun.intensity=2}if(k=='m'){A.background.set(0xffc8a0);A.fog.color.set(0xffd0b0);A.hemi.color.set(0xffe0d0);A.sun.color.set(0xffd090)}cu.forEach(c=>c.visible=false);sh.forEach(g=>g.visible=false);vo.forEach(g=>g.visible=false);herz.visible=piz.visible=false};
const leg=(g,x,y,z,k,ry=0)=>{g.put(x,y+.06*(1-k),z,ry);g.rotation.set(-1.57*(1-k),ry,0);g.scale.set(1,1,lerp(.06,1,k))};
// Zimmer
const Z=set(0x0a1030,.02,{hemi:[0x7a90f0,0x2a2040,.95],sun:[0x9ab0ff,.8,3,6,6],exp:1.15,bloom:.5,vig:.5});box(Z,9,.1,9,M(0x6a4a3a),0,-.05,0,0);box(Z,9,5,.1,M(0x4a5a90),0,2.5,-2.5,0);box(Z,.1,5,9,M(0x42528a),-3.1,2.5,0,0);box(Z,.1,5,9,M(0x42528a),3.1,2.5,0,0);box(Z,3,.03,2.4,M(0x9a3a5a),.6,.01,.8,.01);
const bett=grp(Z,-1.5,0,-1.2);box(bett,1.7,.4,2.5,M(0x7a4a2a),0,.2,0,.04);box(bett,1.6,.24,2.4,M(0xe8e8f4),0,.48,0,.08);box(bett,1.75,1.4,.12,M(0x7a4a2a),0,.7,-1.22,.05);box(bett,1.66,.36,1.6,M(0x2a7ad0),0,.6,.42,.12);box(bett,1.67,.1,.2,M(0xf0f4ff),0,.74,-.36,.04);
const fen=grp(Z,-.1,2.6,-2.44);box(fen,1.2,1.3,.04,E(0x4a70f0,.35),0,0,0);sph(fen,.2,E(0xfff4d0,.9),.25,.25,.03);box(fen,.07,1.3,.08,M(0xe8e8f0),0,0,.04);box(fen,1.2,.07,.08,M(0xe8e8f0),0,0,.04);
const tu=grp(Z,1.0,0,-2.42);box(tu,1.4,2.75,.1,M(0xd8d0c8),.6,1.37,0,.02);const tl=box(tu,1.2,.12,.14,E(0xffb050,2.5),.6,.05,.01,0);const tb=grp(tu,0,.1,.07);box(tb,1.16,2.5,.08,M(0x8a5232),.6,1.27,0,.03);for(const y of[.75,1.85])box(tb,.8,.75,.04,M(0x7a4628),.6,y,.05,.02);sph(tb,.06,M(0xe8c050,{metalness:.7}),1.02,1.22,.1);
box(Z,.7,.75,.6,M(0x7a4a2a),-.25,.37,-2.05,.04);cyl(Z,.05,.12,.3,M(0xd0a040),-.25,.9,-2.05);const lk=cyl(Z,.16,.26,.3,E(0xffc070,1.6),-.25,1.18,-2.05);const ll=pl(Z,0xffa850,9,6,-.2,1.4,-1.6),vl=pl(Z,0xc0ccff,9,9,.6,3,3.4),rl=pl(Z,0xff2030,0,8,1,2.4,-.6);
pic(Z,.9,1.2,tex(256,340,c=>{c.fillStyle='#ffd23a';c.fillRect(0,0,256,340);c.fillStyle='#e0402a';c.beginPath();c.arc(128,130,70,0,7);c.fill();tx(c,'GO!',128,270,90,'#28304a')}),-2.4,3.2,-2.43,.6);
const bo=guy(Z,BO),fr=schatten(Z),mo=schatten(Z,{boese:true}),fl=schatten(Z);finger(fl,fl.bod.children[0].material,.55);const pf=new T.Mesh(new T.CircleGeometry(.5,32),new T.MeshBasicMaterial({color:0x050208}));pf.rotation.x=-1.57;Z.add(pf);
const zi=(o={})=>{bo.visible=!!o.b;bo.legs.forEach(l=>l.visible=true);fr.visible=!!o.f;mo.visible=!!o.m;fl.visible=!!o.l;pf.visible=!!o.p;tb.rotation.y=-(o.t||0);const d=o.d??1;Z.hemi.intensity=.95*d;Z.sun.intensity=.8*d;ll.intensity=9*d;vl.intensity=9*d;lk.material.emissiveIntensity=1.6*d;rl.intensity=o.r||0;[...fr.au,...fl.au].forEach(a=>a.scale.y=1);fr.em.color.set(0xffffff);fr.em.emissive.set(0xffffff);fl.em.color.set(0xffffff);fl.em.emissive.set(0xffffff);mo.scale.set(1,1,1);fl.em.emissiveIntensity=.75;fl.arms.forEach(a=>a.hand.visible=false)};
const imB=(t,hx=0,hy=0,hz=0)=>{bo.put(-1.5,-.1,-1.75);bo.idle(t,hx,hy,hz);bo.legs.forEach(l=>l.visible=false)};
const sitz=(g,t,hy=0,ry=.55)=>{g.put(.1,-.42,-.55,ry);g.idle(t,0,hy);g.legs.forEach(l=>l.rotation.x=-1.5);g.arms.forEach(a=>a.rotation.x=-.5)};
const sk=volk(S,5),sb=guy(S,BO),sf=schatten(S);

// Zusatz Teil 2
const Kk=set(0xffe0b0,0,{hemi:[0xfff4e6,0xb08a6a,1.6],sun:[0xfff0d8,2,3,6,8],exp:.88,bloom:.25,th:.95,vig:.3});box(Kk,10,.1,10,M(0xd8a870),0,-.05,0,0);box(Kk,10,5,.1,M(0x9ad0c8),0,2.5,-2.4,0);box(Kk,1.7,1.3,.06,E(0xc8ecff,.6),-1.5,2.8,-2.33,0);box(Kk,.06,1.3,.08,M(0xffffff),-1.5,2.8,-2.29);for(const[x,c]of[[1.5,0xff7a5a],[2.4,0xffd23a]])box(Kk,.7,.9,.04,M(c),x,2.9,-2.32);box(Kk,2.6,.12,1,M(0xb87a48),0,.92,1.1,.04);for(const x of[-1.1,1.1])box(Kk,.12,.9,.7,M(0x9a6238),x,.45,1.1);cyl(Kk,.3,.2,.2,M(0xffffff),0,1.08,1.2,24);cyl(Kk,.26,.26,.03,M(0xffd890),0,1.17,1.2,24);cyl(Kk,.13,.11,.32,M(0xff9a30),.62,1.14,1.2,20);
const bk=guy(Kk,BO),mk=schatten(Kk,{boese:true}),ba=guy(A,BO),ma=schatten(A,{boese:true}),fa=schatten(A),f2=schatten(A),ms=schatten(S,{boese:true}),leh=guy(S,{top:0x7a4ad0,leg:0x33304a,hair:0xb0522a,long:true}),ks=[0,1,2,3].map(i=>schatten(S,{c:N[i+1],lang:i%2==1}));
const Bl=new T.MeshStandardMaterial({color:0x060409,roughness:.4,emissive:0x5a0010,emissiveIntensity:.6}),hs1=[bk,ba,sb,bo].map(g=>[g.arms[1].children[1],g.arms[1].children[1].material,g.arms[1].children[0],g.arms[1].children[0].material]);
const blk=k=>hs1.forEach(([h,m,o,n])=>{h.material=k>0?Bl:m;o.material=k>1?Bl:n});
// Laterne mit Kette
const LP=grp(A,0,0,-3),lpk=E(0xfff0c0,.1);box(LP,.16,3.5,.16,M(0x1c3a34),0,1.75,0);box(LP,.44,.6,.44,lpk,0,3.75,0,.05);box(LP,.6,.1,.6,M(0x1c3a34),0,4.1,0);const lpl=pl(LP,0xfff0c8,0,16,0,3.4,1),ket=grp(LP),km=M(0xc0c8d8,{metalness:.6,roughness:.3,emissive:0x303848});for(let i=0;i<22;i++){const a=i/22*Math.PI*2,o=new T.Mesh(new T.TorusGeometry(.1,.032,8,14),km);o.position.set(Math.sin(a)*.72,1.15+Math.sin(a*2)*.12,.35+Math.cos(a)*.5);o.rotation.set(i%2*1.57,a,0);ket.add(o)}
const schl=box(LP,.3,.32,.14,M(0xe8b838,{metalness:.6,roughness:.3}),0,1.1,.95,.04);
const st=(k,o={})=>{licht(k);[ba,ma,fa,f2].forEach((g,i)=>{g.visible=!!o['bmfg'[i]];g.rotation.order='XYZ';g.scale.set(1,1,1);g.legs.forEach(l=>l.visible=true)});ma.em.emissiveIntensity=3;LP.visible=o.p!=null;const p=o.p||0;lpk.emissiveIntensity=p>.1?.1+p*4:.0;lpk.color.set(p>.1?0xfff0c0:0x39424c);lpl.intensity=p*60;ket.visible=schl.visible=!!o.k;blk(o.h||0)};
const fing=(g,t,k=1)=>g.fi.forEach(f=>f.forEach((q,i)=>q.rotation.x=Math.sin(t*10+i)*.3*k));
const kl=(t,o={})=>{sk.forEach((g,i)=>{g.visible=!!o.k;g.put([-1.7,1.7,-1.1,1.1,0][i],0,[-.9,-.9,-1.6,-1.6,-1.9][i]);g.idle(t+i,0,Math.sin(t*2+i)*.2);g.mood(i%2?'shock':'ok',.76)});sf.visible=false;sb.visible=!!o.b;ms.visible=!!o.m;leh.visible=!!o.l;ks.forEach(g=>g.visible=!!o.s);blk(o.h||0)};
const blitz=(q,d=.5)=>(c,u,t)=>{const a=cl(1-(t-q)/d);if(t>=q&&a>0){c.fillStyle=`rgba(255,250,225,${a})`;c.fillRect(0,0,1080,1920)}};
const laufB=(g,t,s=11)=>{g.walk(t,s);g.bod.rotation.x=.12};
const boden=(g,x,z,a)=>{g.put(x,.05,z);g.idle(0);g.rotation.order='YXZ';g.rotation.set(-1.57,a,0);g.scale.set(1,1,.05)};

// Stadt ohne Schlaf
const PJ={top:0x4a78e0,leg:0x3a5ab8,hair:0x2a1810,stil:1},MU={top:0xc84a6a,leg:0x3a3a4a,hair:0x8a4a20,long:true,stil:2},OP={top:0x7a6a50,leg:0x4a4038,hair:0xd8d8e0,stil:3,skin:0xd8a080};
const ringe=g=>{g.ri=[-1,1].map(s=>{const o=new T.Mesh(new T.CircleGeometry(.07,16),new T.MeshBasicMaterial({color:0x5a3a6a,transparent:true,opacity:.55}));o.scale.y=.42;o.position.set(s*.108,.195,.3045);g.head.add(o);return o});return g};
const bart=g=>{for(const s of[-1,1]){const o=box(g.head,.2,.08,.08,M(0xe4e4ea),s*.1,.13,.33,.03);o.rotation.z=-s*.25}return g};
const pj=ringe(guy(Z,PJ)),op=bart(guy(Z,OP)),mu=guy(Z,MU),pa=ringe(guy(A,PJ)),hu=guy(A,{top:0x1c2c6a,leg:0x141c3a,hair:0x20140e,stil:3}),pkp=ringe(guy(Z,PJ));pkp.visible=false;
{const h=grp(hu.head,0,.72,0);box(h,.9,.2,.72,M(0x141c4a),0,.06,0,.05);box(h,.7,.06,.3,M(0x0a0a14),0,-.03,.46,.02);box(h,.16,.14,.04,M(0xf0c040),0,.07,.37,.02);const k=grp(hu.head,0,.93,0);for(let i=0;i<3;i++)sph(k,.1,M(0xe02a30),0,.03+(i==1?.05:0),.16-i*.16);const s=new T.Mesh(new T.ConeGeometry(.09,.24,4),M(0xffa020));s.rotation.x=1.57;s.position.set(0,.2,.4);hu.head.add(s)}
const fe=[...Array(16)].map(()=>{const o=box(A,.2,.02,.08,M(0xffffff),0,0,0,.01);o.q=[(R()-.5)*3,R()*2.5,(R()-.5)*1.5,R()*6];return o});
const dl=[0xff3070,0x30a0ff,0x50ff60,0xffc020].map((c,i)=>pl(A,c,0,12,-2.4+i*1.6,3,1.2));
const kaf=[...Array(5)].map((_,i)=>{const g=grp(Z,-.62+(i%3)*.17,.76,-1.9+(i>2?.2:0));cyl(g,.06,.05,.14,M([0xffffff,0xff7a5a,0x5ad0c0][i%3]),0,.07,0,16);return g});
const ast=(k)=>{licht(k);[ba,ma,fa,f2].forEach(g=>g.visible=false);LP.visible=false;lpl.intensity=0;scbW.visible=false;pa.visible=hu.visible=false;fe.forEach(o=>o.visible=false);dl.forEach(l=>l.intensity=0)},scbW=grp(A);
const zs=(o={})=>{zi({d:o.d??1,r:o.r||0});pj.visible=!!o.p;op.visible=!!o.o;mu.visible=!!o.m;pj.legs.forEach(l=>l.visible=true);op.legs.forEach(l=>l.visible=true);Z.hemi.intensity*=1.75;vl.intensity=24*(o.d??1);ll.intensity*=.55};
const inBett=(g,t,hx=0,hy=0,hz=0)=>{g.put(-1.5,-.1,-1.75);g.idle(t,hx,hy,hz);g.legs.forEach(l=>l.visible=false)};
const lid=(c,k)=>{if(k<=0)return;c.fillStyle='#07050c';const h=1000*k;c.beginPath();c.moveTo(0,0);c.lineTo(1080,0);c.lineTo(1080,h*.8);c.quadraticCurveTo(540,h*1.2,0,h*.8);c.fill();c.beginPath();c.moveTo(0,1920);c.lineTo(1080,1920);c.lineTo(1080,1920-h*.8);c.quadraticCurveTo(540,1920-h*1.2,0,1920-h*.8);c.fill()};
const zzz=(c,u,t,x,y)=>{for(let i=0;i<3;i++){const p=(t*.5+i/3)%1;c.save();c.globalAlpha=Math.sin(p*3.14);tx(c,'Z',x+p*170+Math.sin(p*7)*30,y-p*330,70+p*90,'#bcd4ff');c.restore()}};
const wa='A:',wb='B:';

// Teil 2: Wahrheit sagen
const cop=(p)=>{const g=guy(p,{top:0x1c2c6a,leg:0x141c3a,hair:0x20140e,stil:3}),h=grp(g.head,0,.72,0);box(h,.9,.2,.72,M(0x141c4a),0,.06,0,.05);box(h,.7,.06,.3,M(0x0a0a14),0,-.03,.46,.02);box(h,.16,.14,.04,M(0xf0c040),0,.07,.37,.02);const k=grp(g.head,0,.93,0);for(let i=0;i<3;i++)sph(k,.1,M(0xe02a30),0,.03+(i==1?.05:0),.16-i*.16);const s=new T.Mesh(new T.ConeGeometry(.09,.24,4),M(0xffa020));s.rotation.x=1.57;s.position.set(0,.2,.4);g.head.add(s);return g};
const hz=cop(Z),blZ=pl(Z,0x3060ff,0,9,-1.6,2.6,1.4),rdZ=pl(Z,0xff2030,0,9,1.6,2.6,1.4),fz=[...Array(14)].map(()=>{const o=box(Z,.18,.02,.07,M(0xffffff),0,0,0,.01);o.q=[(R()-.5)*2.4,R()*2.5,(R()-.5)*1.2,R()*6];return o});
const z2=(o={})=>{zs(o);hz.visible=!!o.h;tb.rotation.y=-(o.t||0);const k=Math.sin(o.bl*12)>0;blZ.intensity=o.bl?(k?16:0):0;rdZ.intensity=o.bl?(k?0:16):0;fz.forEach(f=>f.visible=false)};
const gack=(t,x,z,ry)=>{hz.put(x,Math.abs(Math.sin(t*9))*.14,z,ry);hz.walk(t,12);hz.bod.rotation.x=.22;hz.head.rotation.x=Math.max(0,Math.sin(t*9))*.45-.15;hz.arms.forEach((a,i)=>a.rotation.set(0,0,(i?1:-1)*(.9+Math.sin(t*22)*.5)));hz.mood('shock',.78);fz.forEach(o=>{const[a,b,c,r]=o.q;o.visible=true;o.position.set(x+a,((b+3-t*.7)%2.6),z+c+.3);o.rotation.set(t*2+r,r,t)})};
const qa=wd('e0','A',-.45),qb=wd('e0','B',-.45);

const shots=[
{a:0,s:Z,f(u,t){z2({o:1,d:1.1});inBett(op,t,0,Math.sin(t*6)*.3,Math.sin(t*34)*.015);op.mood('shock',.82);op.arms.forEach((a,i)=>a.rotation.set(-2.3,0,(i?-1:1)*.25));L3(ss(0,1,u),[-.9,2.1,1.3],[-1.4,1.95,.3],[-1.5,1.7,-1.75],48)}},
{a:wd('a0','Körper',-.1),s:Z,f(u,t){const k=Math.floor(t*7)%2;z2({o:k,p:!k,d:1.1});[op,pj].forEach(g=>{inBett(g,t);g.mood('shock',.82)});L3(u,[-1.3,2,.6],[-1.5,1.95,-.2],[-1.5,1.72,-1.75],48)}},
{a:at('b0')-.1,s:Z,f(u,t){z2({o:1,m:1,d:1.1});op.put(-.6,0,0,.7);op.idle(t,0,0,Math.sin(t*6)*.06);op.mood('sad',.8);op.arms.forEach((a,i)=>a.rotation.set(-1.2+Math.sin(t*8+i)*.2,0,(i?1:-1)*.3));mu.put(.65,0,-.1,-.7);mu.idle(t);mu.mood('angry',.78);L3(u,[.2,2.2,4.6],[0,2.1,3.9],[0,1.85,0],50)}},
{a:at('b1')-.1,s:Z,f(u,t){z2({o:1,d:1.1});op.put(0,0,.2,.15);op.idle(t,-.05,0,Math.sin(t*14)*.03);op.mood('sad',.82);op.arms.forEach((a,i)=>a.rotation.set(-1.9,0,(i?-1:1)*.35));L3(u,[.15,2.1,3],[0,2.05,2.1],[0,1.93,.2],48)}},
{a:at('b2')-.1,s:Z,f(u,t){z2({m:1,d:1.1});mu.put(0,0,0);mu.idle(t,0,Math.sin(t*7)*.3);mu.mood('angry',.8);mu.arms.forEach((a,i)=>a.rotation.set(0,0,(i?1:-1)*.75));L3(u,[.1,2.1,3.4],[0,2.1,2.7],[0,1.95,0],48)}},
{a:by.b2.words[5][1]-.1,s:Z,f(u,t){z2({m:1,o:1,d:.9,bl:t});mu.put(.55,0,.2,.1);mu.idle(t);mu.mood('shock',.8);mu.arms[1].rotation.set(-2.5,0,-.3);op.put(-.65,0,-.5,.5);op.idle(t);op.mood('shock',.78);L3(u,[.1,2.2,4.3],[.1,2.1,3.7],[0,1.9,0],50)}},
{a:at('c0')-.1,s:Z,f(u,t){z2({t:lerp(.1,1.5,ss(.2,.9,u)),d:.9,bl:t});L3(u,[.7,2.1,2.2],[1.3,2,1.3],[1.6,1.5,-2.4],50)}},
{a:wd('c0','Das',-.1),s:Z,f(u,t){z2({h:1,t:1.5,d:1.2,bl:t});gack(t,.5+Math.sin(t*3)*.35,-.5,Math.sin(t*2.6)*.5);L3(u,[.3,2.1,4.6],[.4,2.1,3.8],[.45,1.7,-.5],52)}},
{a:at('c1')-.1,s:Z,f(u,t){z2({h:1,o:1,d:1.1,bl:t});hz.put(lerp(.9,.42,ss(0,.8,u)),0,0,-1.2);hz.idle(t,.05,0,Math.sin(t*2.5)*.25);hz.mood('ok',.8);op.put(-.5,0,0,1.1);op.idle(t,-.1);op.mood('shock',.78);L3(u,[.1,2.2,4],[0,2.1,3],[0,1.92,0],50)}},
{a:at('c2')-.1,s:Z,f(u,t){z2({h:1,d:.6,r:3});hz.put(0,0,0);hz.idle(t*.5,.05);hz.mood('sad',.84);L3(ss(0,1,u),[.1,2.1,2.9],[0,2.05,1.9],[0,1.95,0],48)}},
{a:at('d0')-.15,s:Z,f(u,t){z2({h:1,o:1,d:.7});const k=Math.max(0,Math.sin(t*9));tu.position.x=1+k*.012;hz.put(-.9,0,-.3,1);hz.idle(t);hz.mood('shock',.78);op.put(-.15,0,-.1,1);op.idle(t);op.mood('shock',.78);L3(u,[-1.1,2.2,4.4],[-.3,2.1,3.5],[.6,1.7,-1.4],52,k*.006)}},
{a:at('d1')-.1,s:Z,f(u,t){z2({p:1,t:1.6*ss(0,.35,u),d:.9,r:4});tu.position.x=1;pj.put(1.55,0,-2.0,-.25);pj.idle(t*.6);pj.mood('ok',.76);L3(ss(0,1,u),[.2,2,2.2],[.95,1.95,.9],[1.5,1.75,-2],50)}},
{a:wd('d1','Mit',-.1),s:Z,f(u,t){z2({p:1,t:1.6,d:1});pj.put(1.2,0,-1.2,-.1);pj.idle(t*.6,0,0,.1*u);pj.mood('ok',.8);L3(u,[1,2.05,1.5],[1.05,2,.7],[1.2,1.9,-1.2],48)}},
{a:at('d2')-.25,s:Z,f(u,t){const q=at('d2')+.35;z2({p:1,t:1.6,d:.55,r:t>q?14:5});pj.put(1.1,0,-1,0);pj.idle(t*.4,.06,0,.22*ss(0,.6,u));pj.mood(t>q?'evil':'happy',.76);L3(ss(0,1,u),[1.05,2.05,1.7],[1.1,2,.95],[1.1,1.92,-1],46)}},
{a:at('e0')-.1,s:Z,f(u,t){z2({m:1,d:1.1});mu.put(0,0,0);mu.idle(t,.05,Math.sin(t*6)*.5);mu.mood('shock',.8);mu.arms.forEach((a,i)=>a.rotation.set(-2.3,0,(i?-1:1)*.4));L3(u,[.1,2.1,3.2],[0,2.1,2.5],[0,1.95,0],48)}},
{a:qa,s:Z,f(u,t){z2({m:1,o:1,p:1,d:1.15});op.put(-.95,0,.3,.25);op.idle(t);op.mood('sad',.8);op.arms[0].rotation.set(0,0,-2.3-Math.sin(t*8)*.2);pj.put(.95,0,.3,-.25);pj.idle(t);pj.mood('ok',.78);pj.arms[1].rotation.set(0,0,2.3+Math.sin(t*8+1)*.2);mu.put(0,0,-.8);mu.idle(t,0,Math.sin(t*3.5)*.55);mu.mood('shock',.78);L3(u,[0,2.3,6.2],[0,2.3,5.7],[0,2.05,0],50)}}];
start({meta:m,shots,red:['falschen','Körper','alles','nicht','Polizei','Huhn','klopfte','meinem','Gesicht','Mama','Wem','ich'],overlay(t){
 if(t<at('b0')-.1)label('FALSCHER KÖRPER!',540,290,102,'#ff3040',1,-.03);
 if(t>=at('b0')-.1&&t<at('b1')-.1){label('B: ALLES SAGEN',540,290,112,'#ffe81a')}
 if(t>=wd('c0','Das',0)&&t<at('c1')-.1)label('GACK! GACK!',540,290,120,'#ffe81a',1,Math.sin(t*14)*.05);
 if(t>=at('d0')-.1&&t<at('d1')-.1)label('KLOPF KLOPF!',540,290,124,'#fff',1,Math.sin(t*22)*.03);
 if(t>=qa)label('A',235,400,230,'#4ac8ff');if(t>=qb)label('B',845,400,230,'#ffe81a');if(t>=qa)label('WEM GLAUBST DU?',540,190,100,'#fff')}});
