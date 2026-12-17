// Build original terrain in half-tile coordinates. Run node tools/cell_art.js,
// then Godot --headless --script res://tools/pack_cell_art.gd.
const fs = require('fs');
const out = {};
const ink='#0b0c20', coal='#16162d', deep='#222442', shade='#303455', steel='#475275',
      cap='#65779a', rim='#9bacca', white='#fff6eb', gold='#ffb338', flame='#fe6848',
      mint='#45eade', blue='#53bfff', pink='#ff478e', violet='#bd77ff', jade='#88ee94';
const round=n=>Math.round(n*100)/100;
const iso=(x,y,z=0)=>[x-y,(x+y)*.5-z];
const mix=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t];
const raise=(p,z)=>[p[0],p[1]-z];
const ring=(x,y,w,d,z)=>[iso(x,y,z),iso(x+w,y,z),iso(x+w,y+d,z),iso(x,y+d,z)];
let data,points,W,D,sign,layout;
function shape(pts,color,line=0,edge=ink,closed=true,alpha=1) {
  points.push(...pts);
  const path=pts.map(p=>p.map(round).join(',')).join(' ');
  data.push('<'+(closed?'polygon':'polyline')+' points="'+path+'" fill="'+color+'"'+
    (line?' stroke="'+edge+'" stroke-width="'+line+'"':'')+
    (alpha===1?'':' opacity="'+alpha+'"')+'/>');
}
const line=(a,b,c,t=2)=>shape([a,b],'none',t,c,false);
function tube(a,b,c,t=3) {
  shape([a,b],'none',t*3,c,false,.15); line(a,b,c,t);
  if(t>=3)line(a,b,white,t*.26);
}
function oval(p,w,h,c,edge=ink,t=1.4) {
  shape(Array.from({length:24},(_,i)=>[p[0]+Math.cos(i*Math.PI/12)*w,p[1]+Math.sin(i*Math.PI/12)*h]),c,t,edge);
}
function box(x,y,z,w,d,h,top=steel,left=shade,right=deep,t=2) {
  const a=ring(x,y,w,d,z),b=ring(x,y,w,d,z+h);
  shape([a[2],a[3],b[3],b[2]],left,t);
  shape([a[1],a[2],b[2],b[1]],right,t);
  shape(b,top,t);
  if(t>=1.5) {line(b[3],b[2],cap,.9);line(b[2],b[1],rim,.7)}
  return [[a[3],a[2]],[a[2],a[1]]];
}
function panel([a,b],l,r,z,h,c,t=0,edge=ink) {
  const p=raise(mix(a,b,l),z),q=raise(mix(a,b,r),z);
  shape([p,q,raise(q,h),raise(p,h)],c,t,edge);
}
function stripe([a,b],l,r,z,c,t=2) {tube(raise(mix(a,b,l),z),raise(mix(a,b,r),z),c,t)}
function grille(f,l,r,z,h,n=5) {
  panel(f,l,r,z,h,ink,1);
  for(let i=1;i<n;i++)panel(f,l+.013,r-.013,z+i*h/n,h/n*.36,steel);
}
function vents(x,y,w,d,z,n=6) {
  shape(ring(x,y,w,d,z),ink,1.6);
  for(let i=0;i<n;i++)shape(ring(x+w*(i+.2)/n,y+1,w*.49/n,d-2,z+.2),steel);
}
function fan(p,r) {
  oval(p,r,r*.5,deep,rim,2);oval(p,r*.82,r*.41,ink,steel);
  for(let i=0;i<8;i++) {
    let v=(a,s)=>[p[0]+Math.cos(a+i*Math.PI/4)*s*r,p[1]+Math.sin(a+i*Math.PI/4)*s*r*.5];
    shape([p,v(.1,.72),v(.55,.75),v(.77,.5)],cap);
  }
  oval(p,r*.24,r*.12,mint);
}
function hazard(f,z,h,c=gold,n=6) {
  panel(f,.04,.96,z,h,ink,1);
  for(let i=0;i<n;i++){
    const p=t=>raise(mix(...f,.05+(t+i)*.9/n),z);
    shape([p(0),p(.46),raise(p(.93),h),raise(p(.48),h)],c);
  }
}
function model(key,w,d,draw,size=300,span=w+d) {
  data=[];points=[];W=w;D=d;sign=null;layout={};
  draw();
  const center=iso(w/2,d/2);
  const bound=(axis,dir)=>Math.ceil(Math.max(...points.map(p=>(p[axis]-center[axis])*dir))+4);
  const x=bound(0,-1), y=bound(1,-1), r=x+bound(0,1), h=y+bound(1,1);
  const k=size/span, sw=Math.ceil(r*k),sh=Math.ceil(h*k);
  const svg='<svg xmlns="http://www.w3.org/2000/svg" width="'+sw+'" height="'+sh+'" viewBox="0 0 '+(sw/k)+' '+(sh/k)+'"><g stroke-linejoin="round" stroke-linecap="round" transform="translate('+(x-center[0])+' '+(y-center[1])+')">'+data.join('')+'</g></svg>';
  if(sign)sign=[(sign[0]+x-center[0])*k,(sign[1]+x-center[0])*k,(sign[2]+y-center[1])*k,sign[3]*k];
  if(out[key])throw Error('Duplicate model '+key);
  for(const [name,poly] of Object.entries(layout)){
    layout[name]=poly.map(([px,py])=>[round((px-center[0])*k),round((py-center[1])*k)]);
  }
  out[key]={svg,anchor:[x*k,y*k],span:size,base:[w/span,d/span],sign,layout};
}
// Five-row hand-set marquee alphabet. Keep the text inside the lit inset so
// the renderer can reverse just the lettering on mirrored buildings.
const letters={A:'25755',B:'65656',C:'34443',D:'65556',E:'74647',F:'74644',G:'34553',H:'55755',I:'72227',J:'11152',K:'55655',L:'44447',M:'57755',N:'57775',O:'25552',P:'65644',Q:'25573',R:'65655',S:'34216',T:'72222',U:'55557',V:'55552',W:'55775',X:'55255',Y:'55222',Z:'71247','+':'02720','9':'75717','0':'75557','1':'26227','2':'71247','3':'71717','4':'55711','5':'74717','6':'74757','7':'71111','8':'75757'};
function marquee(f,word,z,c) {
  let [a,b]=f, len=b[0]-a[0], unit=Math.min(3.7,len*.82/(word.length*4-1));
  const height=unit*5, width=unit*(word.length*4-1),mid=raise(mix(a,b,.5),z);
  panel(f,.025,.975,z-height*.5-6,height+12,ink,2.3);
  panel(f,.042,.958,z-height*.5-4,height+8,coal,1.3,c);
  sign=[mid[0]-width*.5-1,mid[0]+width*.5+1,mid[1],height*.5+1];
  [...word].forEach((ch,i)=>[...letters[ch]].forEach((row,j)=>{
    for(let k=0;k<3;k++)if(row&(4>>k)){
      let u=.5+((i*4+k)*unit-width*.5)/len;
      panel(f,u,u+unit*1.015/len,z+unit*(1.5-j),unit*1.03,white,.42,c);
    }
  }));
}
function windowRow(f,z,h,n,c,shutters=false) {
  for(let j=0;j<n;j++){
    const l=.035+.93*(j+.08)/n,r=.035+.93*(j+.93)/n;
    panel(f,l,r,z,h,ink,1.7);
    panel(f,l+.015,r-.015,z+2,h-4,shutters?deep:'#124467');
    if(!shutters || j%2) {
      panel(f,l+.02,r-.02,z+3,h*.58,c);
      panel(f,l+.02,r-.02,z+h*.48,h*.07,white);
    }
    panel(f,l+.01,r-.01,z+h*.72,1.6,ink);
    panel(f,l+.03,l+.048,z+3,h-7,shade);
  }
}
function awning(x,y,z,len,c) {
  for(let i=0;i<9;i++) {
    let a=x+i*len/9,b=a+len/9;
    shape([iso(a,y,z),iso(b,y,z),iso(b,y+17,z-5),iso(a,y+17,z-5)],i%2?shade:c,1.2);
    panel([iso(a,y+17,z-12),iso(b,y+17,z-12)],0,1,0,7,i%2?deep:c,1);
  }
}
function pipe(x,y,z,h,c,r=5) {
  const p=iso(x,y,z);
  for(let i=0;i<10;i++){
    const a=raise(p,i*h/10);
    shape([[a[0]-r,a[1]],[a[0]+r,a[1]],[a[0]+r,a[1]-h*.1-1],[a[0]-r,a[1]-h*.1-1]],i===7?c:shade);
  }
  for(let dx of [-r,-r*.48,r*.54,r])line([p[0]+dx,p[1]],[p[0]+dx,p[1]-h],Math.abs(dx)===r?ink:cap,1.4);
  oval(raise(p,h),r+1,(r+1)/2,ink,cap);
}


// Sign, trim, street level, skyline, number of storeys, front width (%).
const buildings={
  clinic:['MED+',mint,'shop','unit',2,54],workshop:['FIX',gold,'shutter','fan',1,46],
  security:['SEC',blue,'shutter','dish',2,56],grid:['POWER',gold,'shutter','stack',2,56],
  server:['DATA',mint,'tech','unit',2,47],relay:['LINK',pink,'tech','dish',2,50],
  bar:['BAR',pink,'cafe','deck',1,62],club:['BASS',pink,'club','deck',2,53],
  hotel:['HOTEL',gold,'shop','unit',3,60],factory:['MFG',gold,'shutter','stack',2,48],
  plant:['PWR',flame,'tech','stack',2,44],freezer:['ICE',mint,'shutter','fan',2,53],
  salvage:['YARD',gold,'tech','dish',1,55],metro:['METRO',mint,'metro','flat',1,57],
  shelter:['BUS',gold,'metro','flat',1,34],subway:['RAIL',blue,'metro','unit',1,62],
  hq:['HQ',pink,'tower','dish',3,50],office:['NET',mint,'tower','fan',3,38],
  bank:['BANK',gold,'tower','flat',2,54],corner:['24H',pink,'cafe','unit',2,55],
  museum:['ART',violet,'tower','deck',2,57],diner:['DINER',pink,'cafe','fan',1,53],
  ramen:['RAMEN',flame,'noodle','pipe',1,48],arcade:['ARCADE',mint,'club','dish',2,58],
  boutique:['MODE',pink,'cafe','flat',1,60],electronics:['BYTE',blue,'tech','fan',1,62],
  market:['MART',gold,'cafe','deck',1,57],store:['SHOP',mint,'shop','unit',1,57],
  vend:['VEND',pink,'tech','flat',1,51],kiosk:['HOT',gold,'noodle','flat',1,57],
  repair:['TECH',mint,'shutter','pipe',1,56],grocery:['FRESH',jade,'cafe','flat',1,54],
  pharmacy:['RX+',mint,'shop','fan',1,49],flats:['09',gold,'flats','unit',3,42],
  corner_flats:['84',pink,'flats','pipe',3,47],garage:['P',gold,'shutter','fan',1,58],
  parking:['P',blue,'shutter','flat',3,53],tunnel:['EXIT',gold,'metro','flat',1,57],
  hut:['OPS',blue,'shop','unit',1,41],noodles:['SOBA',flame,'noodle','stack',2,42]
};
function facade(word,c,style,roof,floors) {
  const w=W,d=D,h=85+39*(floors-1),warm=[gold,pink,flame].includes(c)?'#ffbf69':mint;
  const f=box(0,0,0,w,d,8,steel,deep,coal,3);
  let [a,b]=box(3,3,8,w-6,d-6,h-8,steel,shade,deep,3);
  for(const wall of [a,b]){
    panel(wall,.035,.965,3,h-17,coal,2);
    for(const l of [.02,.92])panel(wall,l,l+.06,2,h-12,steel,1.1);
    panel(wall,.06,.94,56,5,steel,1.6);
    stripe(wall,.04,.96,h-13,c,2.2);
  }
  for(let i=1;i<floors;i++){
    let z=77+39*(i-1);
    if(style==='shutter'||style==='tech')grille(a,.12,.88,z,23);
    else windowRow(a,z,25,4,warm,style!=='tower');
    windowRow(b,z,25,4,i%2?gold:mint,true);
    if(style==='flats') {
      const rail=box(7,d-3,z+5,w-14,9,4,steel)[0];
      for(let j=0;j<6;j++)panel(rail,j*.19,j*.19+.02,0,13,ink);
      stripe(rail,0,1,13,c);
    }
  }
  if(['shutter','tech'].includes(style)) {
    grille(a,.11,.85,1,42,10);
    hazard(a,1,7,c,7);
    stripe(a,.16,.8,46,c,4);
    for(let i of [.06,.89])stripe(a,i,i+.05,12,c,4);
  } else if(style==='metro') {
    panel(a,.1,.9,0,49,ink);
    for(let i=0;i<5;i++)panel(a,.12+i*.045,.88-i*.045,1+i*3,2.3,cap);
    for(let i of [.14,.82])panel(a,i,i+.04,0,39,c);
    stripe(a,.16,.82,40,mint,4);
    hazard(a,46,7,gold,8);
  } else {
    windowRow(a,5,36,3,warm);
    panel(a,.38,.66,0,40,steel,2);
    panel(a,.415,.625,1,35,ink);
    panel(a,.43,.61,10,24,'#144862');
    panel(a,.46,.49,11,21,blue);
    stripe(a,.44,.6,7,c,1.7);
    box(w*.34,d-2,0,w*.33,8,5,cap,deep,ink,1.5);
    if(style==='cafe')awning(3,d-2,52,w-6,c);
    else if(style==='noodle') {
      box(0,d-4,47,w,13,5,flame,coal,shade);
      for(let j of [9,w-10]) {
        let p=iso(j,d+5,34);
        line(raise(p,14),p,ink,2);
        oval(p,6,10,flame);line(raise(p,-4),raise(p,4),gold,3);
      }
    } else {
      stripe(a,.09,.91,44,c,4);
      if(style==='club')for(let j=0;j<6;j++)panel(a,.1+j*.135,.19+j*.135,49,4+j%3*2,j%2?mint:pink);
    }
  }
  marquee(a,word,62,c);
  if(style==='club'||style==='tech'){
    for(let j=0;j<7;j++){
      const x=.12+j*.11;
      panel(b,x,x+.07,8,12+(j*17%34),j%3===1?pink:c);
    }
  } else if(style==='cafe'||style==='flats'||style==='tower') {
    windowRow(b,8,30,4,warm,true);stripe(b,.1,.89,43,c);
  } else {
    grille(b,.13,.54,10,34);panel(b,.63,.87,7,39,steel,2);
    stripe(b,.68,.83,39,gold,2.5);
    for(let j=0;j<3;j++)panel(b,.67,.84,13+j*4,2,ink);
  }
  box(0,0,h,w,d,7,cap,shade,deep,3);
  shape(ring(5,5,w-10,d-10,h+7),deep,1.8);
  vents(w*.18,d*.62,w*.55,d*.22,h+8,9);
  if(roof==='stack'||roof==='pipe'){
    for(let i=0;i<(roof==='stack'?3:1);i++)pipe(w*.28+i*17,d*.34,h+8,29+i*13,c,6);
  } else if(roof==='deck') {
    const screen=box(w*.16,d*.36,h+8,w*.7,6,30,cap)[0];
    panel(screen,.04,.96,3,24,ink);
    for(let i=0;i<4;i++)stripe(screen,.12+i*.17,.22+i*.17,12+(i%2)*7,i%2?mint:c,6);
  } else if(roof!=='flat') {
    let unit=box(w*.24,d*.12,h+8,w*.52,d*.36,16,steel,shade,deep,1.8);
    grille(unit[0],.07,.93,2,12,4);
    if(roof==='fan')fan(iso(w*.5,d*.29,h+24),15);
    else vents(w*.29,d*.17,w*.4,d*.22,h+24);
    if(roof==='dish'){
      const p=iso(w*.35,d*.23,h+24);
      line(p,raise(p,38),ink,4);line(p,raise(p,38),cap,2);
      oval(raise(p,38),2.4,2.4,pink);
      oval(raise(p,16),15,8,cap);oval(raise(p,18),12,5,deep);
      line(raise(p,14),raise(p,24),mint,2);
    }
  }
  for(const s of f)stripe(s,.08,.91,4,c,1.6);
}
for(const [key,[word,c,style,roof,n,size]] of Object.entries(buildings)){
  model(key,size*2,200-size*2,()=>facade(word,c,style,roof,n),560);
}
function auto(kind,c) {
  const truck=['truck','buggy','tow'].includes(kind),van=kind==='van';
  const [front,side]=box(1,1,11,72,124,27,steel,shade,deep,3);
  panel(front,.04,.96,2,7,ink);stripe(front,.11,.89,6,c,2.4);
  grille(front,.3,.7,10,12,3);
  for(let l of [.045,.735])stripe(front,l,l+.205,18,c,6);
  for(let l of [.07,.89])panel(side,l,l+.035,2,22,c);
  const start=truck?43:6,end=93;
  if(truck) {
    box(3,2,38,68,39,7,ink,shade,deep);
    for(let j=0;j<4;j++)box(6+j*16,5,45,13,33,2,steel,ink,ink,.8);
  }
  const roof=van?80:truck?68:60;
  const base=ring(5,start,64,end-start,38),top=ring(10,start+4,54,end-start-22,roof);
  shape([base[2],base[3],top[3],top[2]],'#173459',3);
  shape([base[2],base[1],top[1],top[2]],'#0d2344',3);
  line(mix(top[2],top[3],.65),mix(base[2],base[3],.57),blue,2.5);
  line(mix(top[2],top[3],.74),mix(base[2],base[3],.66),blue,1.2);
  line(mix(top[1],top[2],.5),mix(base[1],base[2],.5),ink,5);
  if(van)shape([base[1],mix(base[1],base[2],.64),mix(top[1],top[2],.64),top[1]],shade,2);
  shape(top,cap,2.4);
  shape(ring(15,start+8,44,end-start-30,roof+.1),steel,1);
  if(kind==='patrol'||truck) {
    box(18,61,roof,38,9,3,ink);
    box(19,61,roof+3,17,8,4,truck?gold:blue);
    box(38,61,roof+3,17,8,4,truck?gold:pink);
  }
  for(let j of [17,49])shape(ring(j,96,8,25,38.2),c,.9);
  stripe(side,.33,.66,10,c,3);
  for(let j of [23,100]){
    const p=iso(74,j,15);
    for(let [r,tone] of [[16,ink],[12,steel],[8,coal],[4,c]])oval(p,r*.78,r,tone,ink,1.3);
  }
  if(kind==='tow'){
    line(iso(37,33,46),iso(37,4,84),ink,12);line(iso(37,33,46),iso(37,4,84),gold,6);
    line(iso(37,4,84),iso(37,4,58),ink,3);oval(iso(37,4,56),4,5,gold);
  }
}
for(let [id,c] of Object.entries({coupe:pink,truck:flame,van:gold,patrol:violet,buggy:mint,tow:gold}))model(id,74,126,()=>auto(id,c),430);


// Utility cabinets, freight, bins and the first generation of cover.
function crate(x,y,z,w,d,h,c,lid=true) {
  const faces=box(x,y,z,w,d,h,steel,shade,deep,2.7);
  for(const f of faces){
    panel(f,.07,.93,5,h-10,coal,1);
    panel(f,.13,.87,9,h-18,shade);
    for(const l of [.1,.8]){
      panel(f,l,l+.09,0,h,cap,1.6);
      panel(f,l,l+.09,h*.55,5,c);
    }
    stripe(f,.32,.68,h*.33,c,2.5);
  }
  if(lid){
    shape(ring(x+4,y+4,w-8,d-8,z+h+.2),shade,1.6);
    for(const i of [.09,.79])shape(ring(x+w*i,y,w*.1,d,z+h+.5),cap,1);
    vents(x+w*.35,y+d*.42,w*.3,d*.18,z+h+1,4);
  }else shape(ring(x+6,y+6,w-12,d-12,z+h),ink,2);
}
// Drums share the kit's steel, enamel and tube lighting. Build the front
// facets once so the hoops and striped collars follow the tank in both views.
function barrel(kind) {
  const center=iso(W/2,D/2);
  const p=(x,z)=>[center[0]+x,center[1]-z];
  const poly=(pts,c,t=0,e=ink)=>shape(pts.map(([x,z])=>p(x,z)),c,t,e);
  const wire=(pts,c,t)=>shape(pts.map(([x,z])=>p(x,z)),'none',t,c,false);
  const lit=(x,y,u,v,c,t=3)=>tube(p(x,y),p(u,v),c,t);
  const front=(r,z)=>[[-1,.08],[-.86,.27],[-.4,.5],[.4,.5],[.86,.27],[1,.08]]
    .map(([x,y])=>p(r*x,z-r*y));
  const lid=(r,z)=>front(r,z).concat(front(r,z).reverse().map(([x,y])=>[x,2*p(0,z)[1]-y]));
  const shell=[shade,steel,shade,deep,coal], silver=[steel,cap,steel,shade,deep];
  const band=(r,z,h,colors=silver,trim=2.4)=>{
    const a=front(r,z),b=front(r,z+h);
    for(let i=0;i<5;i++){
      const color=colors[i];
      shape([a[i],a[i+1],b[i+1],b[i]],color,.5,color);
    }
    shape(a.concat(b.slice().reverse()),'none',trim);
    if(colors===silver)shape(b.slice(1,4).map(v=>raise(v,-1.6)),'none',1,rim,false);
  };
  const stripes=(r,z,h)=>{
    const a=front(r,z);
    for(let i=0;i<5;i++){
      const f=[a[i],a[i+1]];
      panel(f,0,1,0,h,ink,1);
      const n=[1,2,3,2,1][i];
      for(let j=0;j<n;j++){
        const q=(u,v)=>raise(mix(...f,(j+u)/n),h*v);
        shape([q(0,0),q(.53,0),q(1,1),q(.47,1)],i===0||i===4?'#b86831':gold);
      }
    }
  };
  const plate=(x,z,w,h,c,cut=3,t=2,e=ink)=>{
    const a=x-w/2,b=x+w/2,l=z-h/2,u=z+h/2;
    poly([[a,l+cut],[a+cut,l],[b-cut,l],[b,l+cut],[b,u-cut],[b-cut,u],[a+cut,u],[a,u-cut]],c,t,e);
  };
  const capPlug=(x,z,r,c)=>{
    oval(p(x,z),r+1,r*.5+1,deep,ink,2);
    oval(p(x,z+4),r,r*.5,c,ink,2);
    line(p(x-r*.45,z+4-r*.22),p(x+r*.45,z+4+r*.22),ink,2.5);
  };
  const badge=(x,z)=>{
    const mark=(pts,c,t=0)=>poly(pts.map(([u,v])=>[u+x,v+z]),c,t);
    mark([[-19,-12],[-19,-9],[-2,19],[2,19],[19,-9],[19,-12],[17,-14],[-17,-14]],gold,2.6);
    if(kind==='chemical'){
      mark([[-4,10],[4,10],[4,7],[3,7],[3,3],[10,-8],[9,-10],[-9,-10],[-10,-8],[-3,3],[-3,7],[-4,7]],ink);
      mark([[-1,7],[1,7],[1,2],[3,-1],[-3,-1],[-1,2]],gold);
    }else if(kind==='fire'){
      mark([[0,11],[5,4],[5,0],[8,2],[9,-5],[5,-10],[-5,-10],[-9,-6],[-9,-1],[-5,5],[-4,0],[0,6]],ink);
      mark([[-4,-10],[0,-2],[4,-10]],gold);
    }else{
      mark([[0,11],[8,-3],[7,-8],[3,-11],[-3,-11],[-7,-8],[-8,-3]],ink);
      line(p(x-4,z-4),p(x-2,z-7),gold,1.8);
    }
  };
  const hose=pts=>{
    wire(pts,ink,12);wire(pts,steel,7);
    wire(pts.map(([x,y])=>[x-1,y+1.5]),rim,1.5);
  };
  const frost=kind==='frost', fuel=kind==='fuel', fire=kind==='fire';
  const r=frost?42:fuel?46:49, h=frost?94:fuel?92:99;
  const paint={
    drum:['#3e3454','#604767','#503a5d','#382c4b','#2a243e'],
    chemical:['#5a254f','#9d3666','#7c2a59','#551f46','#391b38'],
    fire:['#742535','#bf3746','#9d2437','#641c32','#39172d'],
    toxic:['#47354e','#73536c','#573c5c','#39294b','#27223b']
  };
  // Side hardware stands behind the cylinder, clear of the contact point.
  if(frost){
    for(let s of [-1,1]){
      const x=s*48;
      plate(x,49,19,61,steel,5,2.8);
      plate(x,49,15,40,deep,3);
      for(let z of [30,64,71])lit(x-6,z,x+6,z,mint,3.3);
    }
  }
  band(r,0,h,paint[kind]||shell,3);
  band(r+3,0,12);
  band(r+3,h-12,12);
  shape(lid(r+3,h),cap,2.8);
  shape(lid(r-4,h),steel,2.2);
  shape(front(r-4,h).slice(1,5),'none',1.3,rim,false);
  if(kind==='drum'){
    for(let z of [27,67])band(r+2,z,7);
    for(let z of [4,31,71,94])wire([[-40,z-14],[-23,z-22.5]],rim,1.4);
    capPlug(-19,h-4,11,shade);
    capPlug(17,h+2,6,deep);
    for(let z of [11,59]){
      plate(-27,z,10,21,steel,2);
      for(let v of [-6,6])oval(p(-27,z+v),1.8,1.8,ink,cap,.8);
    }
    lit(21,31,36,38.5,blue,2);
  }else if(kind==='chemical'){
    stripes(r+1,13,13);
    band(r+2,26,5);
    for(let s of [-1,1]){
      plate(s*38,40,11,41,coal,3);
      lit(s*38,26,s*38,54,pink,4);
      plate(s*30,74,11,16,cap,3);
      oval(p(s*30,74),2,2,ink);
    }
    badge(0,33);
    plate(0,67,33,11,coal,3);
    lit(-12,67,12,67,mint,3);
    plate(0,-13,24,21,steel);
    for(let i=0;i<3;i++)line(p(-7,-18+i*5),p(7,-18+i*5),ink,2.5);
    capPlug(16,h+5,8,shade);
    for(let x of [-32,32])oval(p(x,h),4,2,deep);
  }else if(fire){
    for(let z of [7,77])stripes(r+2,z,11);
    for(let z of [18,72])band(r+2,z,5);
    capPlug(-18,h+3,13,flame);
    capPlug(18,h-5,6,coal);
    badge(0,23);
    plate(29,9,14,20,steel,2);
    for(let z of [5,9,13])line(p(25,z),p(33,z+4),ink,2);
  }else if(kind==='toxic'){
    band(r+2,30,6);
    band(r+2,69,5);
    capPlug(-18,h-2,11,shade);
    oval(p(18,94),10,5,deep,ink,2);
    hose([[18,94],[18,112],[23,118],[34,118],[51,110],[56,102],[56,64]]);
    plate(48,43,24,50,steel,5,3);
    lit(42,56,54,62,mint);
    for(let z of [27,32,37])line(p(43,z),p(54,z+5.5),ink,2.5);
    plate(30,33,17,62,coal,6,2.8);
    const lime='#c5f64d';
    plate(30,26,10,40,'#779d29',4,0);
    lit(30,12,30,39,lime,4);
    for(let [x,z] of [[28,53],[32,43],[28,23]])oval(p(x,z),2,2,lime,ink,0);
    badge(-5,28);
    plate(-7,-3,22,13,steel,3);
    hose([[-7,-3],[-7,-14],[-13,-17]]);
    oval(p(-13,-17),6,5,coal,cap,2);
    lit(-9,0,6,4,flame,3);
    wire([[-34,72],[-34,64]],lime,3);
    wire([[-28,69],[-28,56]],lime,2);
  }else{
    // Lit glass panel with beveled corners and armored uprights.
    const c=frost?blue:mint;
    const glass=frost?'#1251a0':'#087b85';
    plate(0,24,60,69,coal,10,3);
    plate(0,24,49,58,glass,8,2,c);
    for(let s of [-1,1]){
      plate(s*33,30,10,72,steel,3,2.5);
      lit(s*33,11,s*33,46,c,2.2);
    }
    if(frost){
      for(let s of [-1,1]){
        oval(p(s*34,h),6,3,deep,ink,2);
        hose([[s*34,h],[s*34,h+12],[s*42,h+16],[s*48,h+10],[s*48,81]]);
      }
      const spoke=(a,r)=>p(Math.sin(a)*r,24+Math.cos(a)*r);
      for(let i=0;i<6;i++){
        const a=i*Math.PI/3;
        tube(spoke(a,0),spoke(a,20),'#c9faff',3);
        for(let s of [-1,1])line(spoke(a,11),spoke(a+s*.34,16),white,2.5);
      }
      oval(p(0,h),30,15,deep,ink,3);
      plate(0,h,60,22,shade,6,2.5);
      for(let x of [-19,0,19])lit(x-4,h-6,x+4,h-6,mint,3);
      fan(p(0,h+10),30);
    }else{
      poly([[-23,24],[23,24],[23,5],[16,-3],[-16,-3],[-23,5]],'#0ac5bf');
      oval(p(0,24),23,6,mint,white,1.7);
      for(let [x,z,r] of [[-9,32,3],[0,12,4],[9,42,2],[-6,6,1.6]])oval(p(x,z),r,r,'#b2fff0',ink,0);
      lit(-17,9,-17,43,'#9ffff4',2.5);
      for(let s of [-1,1]){
        plate(s*43,44,11,20,cap);
        plate(s*43,4,11,16,steel);
      }
      // Carry handle and fuel indicator follow the two axes of the lid.
      const grip=[[-22,h+6],[-22,h+17],[-15,h+24],[13,h+10],[17,h+3],[17,h-9]];
      wire(grip,ink,13);wire(grip,steel,8);wire(grip.slice(1,5),rim,1.6);
      line(p(-17,h-13),p(0,h-4.5),ink,8);
      lit(-17,h-13,0,h-4.5,mint,3.5);
    }
    plate(0,-13,32,18,shade,4);
    for(let z of [-16,-11])lit(-8,z,8,z,c,2.3);
  }
}
for(const key of ['drum','chemical','fuel','fire','frost','toxic'])model(key,56,56,()=>barrel(key));

function turbine(x,y,z,r,h,c) {
  let base=iso(x,y,z);
  const p=(t,dy)=>[base[0]+t*r,base[1]-dy];
  oval(base,r,r*.5,ink);
  for(let j=0;j<16;j++){
    const q=(i,v)=>p(Math.cos(Math.PI*i/16),v-r*.5*Math.sin(Math.PI*i/16));
    shape([q(j,0),q(j+1,0),q(j+1,h),q(j,h)],j<6?deep:j>10?steel:shade,.5,j<6?deep:j>10?steel:shade);
  }
  for(let dy of [2,h*.24,h*.74,h-2]){
    const pts=Array.from({length:17},(_,i)=>p(Math.cos(Math.PI*i/16),dy-r*.5*Math.sin(Math.PI*i/16)));
    shape(pts,'none',7,ink,false);
    shape(pts,'none',3,dy===h*.24?c:cap,false);
  }
  oval(p(0,h),r,r*.5,steel);
  fan(p(0,h),r*.8);
}
for(const [i,key] of ['chest','cargo','crate','chip','boxes','stack','pallets','open','cardboard','small','tools'].entries()){
  const c=[gold,blue,pink,mint,pink,flame,gold,gold,pink,mint,blue][i];
  model(key,96,64,()=>{
    if(key==='pallets'){
      for(let z of [0,19,38])for(let j=0;j<5;j++)box(0,j*13,z,96,11,11,steel,cap,deep);
      return;
    }
    if(i===4||i===5||key==='tools'){
      crate(0,0,0,96,64,49,c);crate(2,1,49,44,59,35,gold);crate(50,3,49,43,55,31,mint);
      if(i===5)crate(2,5,84,42,42,32,pink);
    }else crate(0,0,0,96,64,i===6?46:i===3?85:65,c,key!=='open');
    if(key==='chip'){
      const f=[iso(0,64),iso(96,64)];
      panel(f,.23,.77,25,42,ink,2,cap);
      for(let i=0;i<5;i++)stripe(f,.29+i*.09,.32+i*.09,46,mint,4);
    }
  });
}
for(const [i,key] of ['dumpster','bin','cart','recycle','scrap','crusher','trolley','cage'].entries()){
  const w=i===2||i===3?68:114, h=i===6?17:i===7?106:i===4?43:65,c=[mint,gold,pink,jade,flame,gold,mint,violet][i];
  model(key,w,64,()=>{
    for(let x of [9,w-10])for(let y of [7,56])oval(iso(x,y,6),6,8,deep);
    const fs=box(0,0,11,w,64,h,cap,shade,deep,3);
    for(let f of fs){
      if(i===7){
        for(let j=0;j<8;j++)panel(f,.05+j*.12,.1+j*.12,4,h-9,ink,1);
        for(let j=1;j<6;j++)panel(f,.04,.96,j*16,2,cap);
      }else if(h>20) {
        hazard(f,4,11,c);
        grille(f,.14,.86,19,h-24,4);
      }else stripe(f,.12,.88,9,c);
    }
    if([4,6].includes(i)){
      if(i===4){pipe(26,22,54,27,mint,10);crate(44,20,54,51,32,31,gold);}
      else {for(let x of [7,106])pipe(x,5,28,48,gold,3);line(iso(7,5,76),iso(106,5,76),cap,5)}
    }else{
      box(-2,-2,h+11,w+4,68,7,steel,shade,coal);
      for(let j=0;j<5;j++)shape(ring(4+j*(w-6)/5,6,(w-6)*.15,50,h+19),deep,1);
      stripe(fs[0],.23,.77,h+14,c,2.8);
    }
  });
}
for (const [i,key] of ['bench','lockers','generator','cabinet','vending','dispenser','phone','holo','terminal','cash','tickets','booth','billboard'].entries()){
  const w=[108,105,105,84,82,87,77,77,82,75,90,106,126][i],d=i===12?16:60,h=[100,129,74,130,138,129,160,147,135,132,135,123,102][i];
  const c=[mint,pink,gold,gold,blue,gold,pink,mint,mint,blue,flame,gold,pink][i];
  model(key,w,d,()=>{
    box(0,0,0,w,d,7,cap,deep,ink);
    const [f,s]=box(2,2,7,w-4,d-4,h,steel,shade,deep,2.6);
    box(0,0,h+7,w,d,5,cap,shade,deep);
    grille(s,.14,.87,8,h*.4,6);
    stripe(s,.1,.88,h-8,c);
    for(let x of [.06,.87])panel(s,x,x+.06,3,h-7,steel,1);
    panel(f,.06,.94,5,h-11,ink,1.6);
    if(i===1||i===3){
      for(let j=0;j<3;j++){
        let l=.075+j*.29;
        panel(f,l,l+.27,7,h-15,steel,1.2);grille(f,l+.035,l+.24,h-31,16,4);
        stripe(f,l+.07,l+.19,h*.54,c,2.5);
      }
    }else if(i===2){
      grille(f,.09,.91,7,h-17,6);hazard(f,6,11,c);
      for(let x of [6,w-13]){
        for(let y of [1,d-5])box(x,y,0,6,5,h+15,gold,flame,gold,1.6);
        box(x,0,h+12,6,d,5,gold,flame,gold,1.6);
      }
      fan(iso(w/2,d/2,h+12),20);
    } else {
      marquee(f,['KIT','','','','POP','EAT','CALL','NET','LINK','ATM','PASS','INFO','NEON'][i],h-17,c);
      panel(f,.11,.89,27,h-59,'#183b5b',1.5,c);
      if(i===4||i===11||i===0){
        for(let row=0;row<3;row++){
          for(let j=0;j<6;j++)panel(f,.15+j*.12,.22+j*.12,31+row*(h-60)/3,(h-69)*.23,[c,gold,pink,mint][(row+j)%4]);
        }
      }else if(i===7) {
        oval(raise(mix(...f,.5),67),16,21,deep,c,2.6);
        oval(raise(mix(...f,.5),67),9,11,c);
      }else {
        for(let j=0;j<4;j++)stripe(f,.19,.73-j%3*.14,34+j*(h-70)/4,j%2?c:mint,2);
      }
      if(i===0||i===8||i===9||i===11)box(3,d,26,w-6,10,5,cap);
      grille(f,.16,.84,8,14,3);
    }
    vents(w*.23,d*.23,w*.54,d*.5,h+12,7);
  });
}
// Slender objects run along the receding axis, including mirrored barriers.
function fence(kind,c,h,w,d){
  const gate=kind.includes('gate'),mesh=kind.includes('chain')||gate;
  const posts=gate?3:2;
  const f=box(1,0,0,w-2,d,6,cap,steel,ink)[1];
  if(mesh){
    panel(f,.03,.97,8,h-12,deep,3);
    for(let k=-6;k<18;k++){
      let l=Math.max(.025,k/18),r=Math.min(.975,(k+6)/18);
      if(l>=r)continue;
      for(let flip of [true,false]){
        const pt=t=>raise(mix(...f,t),8+(h-14)*(flip?1-(t*18-k)/6:(t*18-k)/6));
        if(kind!=='fences_chain_torn'||k<6||k>9)line(pt(l),pt(r),steel,1.3);
      }
    }
    for(let j=0;j<posts-1;j++){
      let a=(j+.05)/(posts-1),b=(j+.95)/(posts-1);
      line(raise(mix(...f,a),10),raise(mix(...f,b),h-4),ink,5);
      line(raise(mix(...f,a),10),raise(mix(...f,b),h-4),cap,2);
    }
  }else if(kind.startsWith('fences_')){
    for(let j=1;j<8;j++){
      let y=d*j/8;
      box(6,y,5,5,4,h-5,cap,steel,shade);
      if(kind.includes('spike'))shape([iso(6,y,h),iso(9,y,h+15),iso(12,y,h)],cap,1.3);
    }
    panel(f,0,1,h*.45,4,cap,1.2);
  }else if(kind.startsWith('wall')||kind==='parapet'){
    let wall=box(0,0,4,w,d,h,steel,shade,deep)[1];
    for(let j=0;j<4;j++){
      let l=.014+j*.25;
      panel(wall,l,l+.225,6,h-10,shade,1.6);
      if(kind==='walls_02'||kind==='walls_08')panel(wall,l+.02,l+.21,15,h-29,'#306684',1.2);
      else grille(wall,l+.025,l+.201,11,15,3);
      stripe(wall,l+.02,l+.2,h-14,c,2.5);
    }
    if(kind==='walls_16'){
      for(let j=0;j<11;j++)panel(wall,.34,.66,j*11,3,cap,1);
      for(let j of [.33,.65])panel(wall,j,j+.02,0,h+9,gold,1);
    }
  }else{
    const wall=box(0,0,5,w,d,h-6,steel,shade,deep)[1];
    hazard(wall,6,h-18,c,8);
    for(let y of [6,d-7])box(4,y,h,8,6,9,c,white,c,1.4);
  }
  for(let j=0;j<posts;j++){
    let y=(d-9)*j/(posts-1);
    const post=box(0,y,0,w,9,h+5,cap,steel,shade)[1];
    stripe(post,0,1,h-6,c,3.5);
  }
  const rail=box(0,0,h,w,d,5,cap,steel,ink)[1];
  stripe(rail,.05,.95,3,c,1.8);
}
for(let [i,k] of ['fences_chain','fences_chain_rust','fences_chain_torn','fences_double_gate','fences_door_gate','fences_rail','fences_rail2','fences_bike_rack','fences_spike','jersey','striped','rail_yellow','rail_stop','parapet','walls_01','walls_02','walls_03','walls_04','walls_07','walls_08','walls_09','walls_10','walls_16'].entries()){
  const h=[93,98,87,101,123,43,55,66,85,43,25,41,31,44,108,100,134,113,68,88,106,92,125][i],w=i>=9?24:14;
  model(k,w,180-w,()=>fence(k,[pink,gold,mint,gold,blue,pink,mint,flame,gold,pink,pink,gold,mint,blue][i]||[pink,mint,gold,blue][i%4],h,w,180-w),380);
}
model('walls_05',100,100,()=>{
  layout.armA=ring(0,0,100,14,0);
  layout.armB=ring(0,0,14,100,0);
  const a=box(0,0,0,100,14,98,cap)[0],b=box(0,0,0,14,100,98,steel)[1];
  for(const f of [a,b]){grille(f,.1,.9,13,51,8);stripe(f,.05,.95,84,pink,4)}
});


// Air handling and rooftop furniture. Four fan blades, ribbed ducting,
// insulated pipes, glass, antenna spars and beacons keep the silhouettes distinct.
for(let [i,id] of ['vent','turbine','blower','duct','motor','condenser','pipes','chimney','column','antenna','solar','dish','tower','skylight','hatch','bollard','scissor','compressor'].entries()){
  let w=[70,75,95,60,72,100,82,68,65,42,90,80,80,84,76,31,88,93][i],d=[70,75,60,128,88,65,60,68,65,42,145,100,80,142,76,31,90,72][i];
  model(id,w,d,()=>{
    const h=[42,14,45,27,51,58,8,65,12,9,9,14,27,12,14,10,22,48][i];
    const fs=box(0,0,0,w,d,h,steel,shade,deep);
    for(const f of fs){
      if(h>25)grille(f,.11,.89,6,h-15);
      stripe(f,.08,.92,h-3,i%2?mint:gold,1.8);
    }
    if([0,2,4,5,17].includes(i)){
      fan(iso(w*.5,d*.5,h),Math.min(w,d)*.53);
      if(i===5||i===17)for(let j of [8,d-9])pipe(w*.85,j,h,14,gold,4);
    }else if(i===1)turbine(w/2,d/2,h,43,55,blue);
    else if(i===3)for(let j=1;j<5;j++)box(-1,d*j/5,h,62,3,3,cap);
    else if(i===6)for(let j=0;j<3;j++)pipe(15+j*24,27,h,119-j*15,[gold,mint,pink][j],14);
    else if(i===7)box(-3,-3,h,w+6,d+6,7,cap);
    else if(i===8||i===15)pipe(w*.5,d*.5,h,i===15?93:194,i===15?pink:gold,w*.5);
    else if(i===9||i===12){
      for(let j=0;j<3;j++){
        let x=w*.23+j*w*.25;
        pipe(x,d*.5,h,102+(j===1?40:0),mint,4);
        line(iso(x,d*.5,h+102),iso(x,d*.5,h+141+(j===1?36:0)),steel,2);
        oval(iso(x,d*.5,h+141+(j===1?36:0)),2.5,2.5,pink);
      }
    }else if(i===10||i===13){
      for(let j=0;j<5;j++)for(let k=0;k<3;k++){
        let x=4+k*(w-8)/3,y=4+j*(d-8)/5;
        shape(ring(x,y,(w-9)/3,(d-8)/5,h+1),i===10?'#275890':'#49718c',2);
        line(iso(x+5,y+6,h+1),iso(x+14,y+6,h+1),i===10?mint:gold,1.7);
      }
    }else if(i===14||i===11){
      pipe(38,36,h,i===11?44:6,gold,10);
      oval(iso(38,36,h+2),37,18,ink,cap);
      const p=iso(38,33,h+(i===11?64:33));
      oval(p,34,29,cap);oval(raise(p,3),31,24,shade);
      if(i===11){line(p,raise(p,28),steel,6);oval(raise(p,28),5,4,pink)}
      else for(let j=-2;j<=2;j++)line(raise(p,10*j),[p[0]+17,p[1]-10*j],steel,2);
    }else{
      for(let x of [8,w-8]){
        line(iso(x,6,h),iso(x,d-6,h+61),steel,9);
        line(iso(x,d-6,h),iso(x,6,h+61),cap,9);
      }
      for(const f of box(0,0,h+61,w,d,13,cap))hazard(f,2,9);
    }
  });
}
function rail(x,y,z,x2,y2,z2,c) {
  for(let j=0;j<=4;j++){
    let p=mix(iso(x,y,z),iso(x2,y2,z2),j*.25);
    line(p,raise(p,26),ink,4);line(p,raise(p,26),cap,1.7);
  }
  let a=iso(x,y,z+26),b=iso(x2,y2,z2+26);
  line(a,b,ink,6);tube(a,b,c,2);
}
function flight(x,y,w,d,z,steps,c){
  const A=iso(x,y+d),B=iso(x+w,y+d),C=iso(x+w,y,z),E=iso(x,y,z);
  shape([B,C,iso(x+w,y)],deep,2);
  if(!steps){
    shape([A,B,C,E],steel,2);
    for(let i=1;i<7;i++)line(mix(A,E,i/7),mix(B,C,i/7),shade,2.7);
  }
  for(let j=steps-1;j>=0;j--){
    const y0=y+d-j*d/steps,z0=j*z/steps;
    panel([iso(x,y0),iso(x+w,y0)],0,1,z0,z/steps,shade,1.4);
    shape(ring(x,y0-d/steps,w,d/steps,z0+z/steps),cap,1.4);
    stripe([iso(x,y0),iso(x+w,y0)],.06,.94,z0+z/steps,c,1.2);
  }
  for(let p of [0,1]){
    const l=mix(A,B,p),r=mix(E,C,p);
    line(l,r,ink,5);tube(l,r,c,2);
  }
}
for(let [i,key] of ['ramp','service_ramp','steps','glass_steps','metal','broad','landing','deck','escalator','gantry','bridge','junction','corner_walk','walk','platform'].entries()){
  const flat=i>=9, w=[85,90,90,80,64,136,94,101,67,48,56,126,120,56,91][i],d=206-w;
  const h=[51,54,67,85,92,45,48,65,75,108,110,106,109,79,85][i],c=[mint,gold,pink][i%3];
  model(key,w,d,()=>{
    if(key==='junction'||key==='corner_walk'){
      const cross=key==='junction', lane=38;
      const x=cross?(w-lane)/2:0, y=cross?(d-lane)/2:0;
      layout.north=ring(x,0,lane,d,0);
      layout.east=ring(0,y,w,lane,0);
      for(const [u,v] of [[x,d-10],[x+lane-9,d-10],[w-9,y],[w-9,y+lane-9],[x,0],[0,y]]){
        box(u,v,0,8,8,h-9,cap,steel,deep,1.4);
        box(u-1,v-1,0,10,10,9,steel);
      }
      for(const f of box(x,0,h-10,lane,d,10,steel))hazard(f,1,7,c);
      for(const f of box(0,y,h-10,w,lane,10,steel))hazard(f,1,7,c);
      vents(x+3,3,lane-6,d-6,h);
      vents(3,y+3,w-6,lane-6,h,16);
      shape(ring(x,y,lane,lane,h),shade,2);
      const center=iso(x+lane/2,y+lane/2,h);
      oval(center,17,8,ink,c,2);
      oval(center,8,4,c);
      for(let v of [y,y+lane])rail(x+lane,v,h,w,v,h,c);
      for(let u of [x,x+lane])rail(u,y+lane,h,u,d,h,c);
      if(cross){
        for(let v of [y,y+lane])rail(0,v,h,x,v,h,c);
      }else{
        rail(0,0,h,lane,0,h,c);
        rail(0,0,h,0,lane,h,c);
      }
      return;
    }
    let length=flat?d:Math.round(d*([0,2,4,5,8].includes(i)?.1:.57));
    for(let a of [2,w-9])for(let b of [2,length-9]){
      if(length<20)continue;
      box(a,b,0,8,8,h-8,steel,steel,deep,1.4);
      box(a-2,b-2,0,12,12,9,cap,shade,deep,1.5);
    }
    if(flat) {
      line(iso(w-3,10,7),iso(w-3,d-8,h-8),steel,5);
      line(iso(w-3,d-8,7),iso(w-3,10,h-8),cap,4);
    }
    const faces=box(0,0,h-10,w,length,10,steel,deep,shade);
    for(const f of faces)hazard(f,1,7,c);
    vents(5,6,w-10,length-10,h,Math.round(w/8));
    if(i===7)oval(iso(w/2,length/2,h),20,10,deep,mint,2);
    if(!flat){
      flight(0,length,w,d-length,h,i<=1?0:9,c);
      if([3,4,8].includes(i))for(let x of [2,w-2])rail(x,length,h,x,d,0,c);
    }
    if(flat||length>40)for(let x of [0,w])rail(x,0,h,x,length,h,c);
  },410);
}
for(let [i,key] of ['lift','glass','grate','damaged','broken','ladder'].entries()){
  const c=i===3||i===4?flame:i===5?gold:mint;
  model(key,26,129,()=>{
    let f=box(0,0,0,26,129,114,steel)[1];
    panel(f,.05,.95,0,104,coal,3);
    for(let j=0;j<2;j++){
      const l=.08+j*.43;
      if(i===4&&j===0)continue;
      panel(f,l,l+.4,2,87,i===1?'#256582':shade,2);
      grille(f,l+.04,l+.36,16,i===2?65:12,6);
      stripe(f,l+.09,l+.32,82,c,2.7);
    }
    if(i===5)for(let j=0;j<12;j++)panel(f,.35,.65,j*10,3,gold,1);
    if(i===3||i===4)hazard(f,4,11,c);
    stripe(f,.27,.73,98,c,4);
  });
}


// Cutaways have an open floor. Keep all furniture in the two wall strips.
for(const [i,id] of ['bar','kitchen','living','office','bathroom','entry','stairwell','utility'].entries()){
  const c=[pink,gold,flame,blue,mint,violet,gold,mint][i];
  model('room_'+id,120,120,()=>{
    box(0,0,-4,120,120,4,shade);
    for(let j=0;j<8;j++)for(let k=0;k<8;k++){
      shape(ring(j*15,k*15,15,15,0),j%2===k%2?shade:steel,1,deep);
    }
    const a=box(0,0,0,120,6,105,cap)[0],b=box(0,6,0,6,114,105,steel)[1];
    for(let f of [a,b]){
      panel(f,.03,.97,5,91,coal,2);
      stripe(f,.02,.98,99,c,2.3);
      for(let j=0;j<5;j++)panel(f,j*.18+.06,j*.18+.225,12,72,shade,1);
    }
    windowRow(b,42,34,4,i%2?blue:c);
    if(i===0||i===1){
      for(let k=0;k<3;k++){
        for(let j=0;j<9;j++){
          let l=.12+j*.09;
          panel(a,l,l+.047,33+k*16,7+j%3,[gold,mint,flame][(k+j)%3],1);
          panel(a,l+.015,l+.032,39+k*16,5,cap);
        }
        panel(a,.07,.93,30+k*16,3,cap,1);
      }
      box(8,6,0,110,14,24,cap);
      if(i===0)for(let j of [27,67,101])oval(iso(j,15,25),7,3.5,gold);
      else {fan(iso(27,12,25),8);box(80,6,24,30,12,18,cap)}
    }else if(i===2||i===3){
      panel(a,.12,.88,34,44,ink,2);
      for(let j=0;j<6;j++)stripe(a,.19,.52+.22*Math.sin(j*2),39+j*6,j%2?mint:c,1.7);
      box(12,7,0,95,13,23,steel);
      for(let j of [14,41,68])box(7,j,0,13,24,16,i===2?pink:deep);
      if(i===3)for(let j=0;j<3;j++)box(24+j*26,11,23,18,4,13,cap,blue);
    }else if(i===4) {
      for(let j of [12,40,68]){
        box(j,6,0,25,13,25,cap);
        oval(iso(j+13,13,26),9,4,coal,rim);
        panel(a,j/120,(j+22)/120,32,35,'#326884',2,mint);
      }
      box(7,60,0,14,44,22,rim);
    }else if(i===5){
      panel(a,.26,.8,0,74,ink,3,c);
      for(let j of [.3,.55])panel(a,j,j+.21,0,69,steel,1);
      stripe(a,.43,.64,82,jade,3);
      for(let j=0;j<4;j++)box(7,j*22+20,0,13,18,32,steel);
    }else if(i===6){
      flight(7,12,16,97,63,12,gold);
      rail(23,12,63,23,109,0,gold);
      hazard(a,33,16,gold);
    }else{
      for(let j of [24,47,69,92])pipe(j,13,0,77,c,7);
      for(let j of [30,65,95])box(7,j,0,11,21,34,cap);
    }
    for(let p of [a,b])stripe(p,.06,.94,7,c,2);
  },650);
}
// Freestanding stairs and the original walk-under bridge.
for(const [i,key] of ['loading_dock','metal_stairs','concrete_stairs','access_ramp','walkway_bridge'].entries()){
  let w=[86,62,87,81,45][i],d=210-w,h=[225/1236,350/.42/1173,145/.36/1230,110/.36/1233,.36][i]*210,flat=[.52,.39,.3,.37,.75][i]*d;
  model(key,w,d,()=>{
    layout.path=[iso(w*.5,d),iso(w*.5,flat),iso(w*.5,flat,h)];
    layout.slope=ring(0,flat,w,d-flat,0);
    for(let x of [4,w-10])for(let y of [3,flat-10]){
      box(x,y,0,6,6,h,cap);
      layout['leg'+x+'_'+y]=ring(x,y,6,6,0);
    }
    box(0,0,h-7,w,flat,7,steel);
    vents(3,4,w-6,flat-9,h,14);
    flight(0,flat,w,d-flat,h,i===3?0:12,gold);
    for(let x of [0,w]){
      rail(x,0,h,x,flat,h,pink);
      if(i!==3)rail(x,flat,h,x,d,0,mint);
    }
  },820);
}
// Walkable balconies share their exact stair endpoints with CellBuilder.
for(let [i,name] of ['garage','fire_escape','balcony','rooftop_deck'].entries()){
  const w=[98,79,69,88][i], d=[86,103,98,83][i], lane=31, depth=d*.57;
  const h=[193/1248,245/1238,205/1218,202/1243][i]*(w+d+lane);
  const c=[gold,flame,mint,pink][i];
  model('bldg_'+name,w+lane,d,()=>{
    layout.body=ring(0,0,w,d,0);
    layout.bottom=[iso(w,d),iso(w+lane,d)];
    layout.top=[iso(w,depth),iso(w+lane,depth)];
    layout.landing=ring(w,0,lane,depth,0);
    layout.rise=[iso(w,depth),iso(w,depth,h)];
    W=w;
    facade(['PARK','EXIT','HOME','SKY'][i],c,['shutter','tower','flats','club'][i],['fan','stack','unit','deck'][i],i===3?1:2);
    const side=[iso(w,d),iso(w,0)];
    panel(side,.57,.88,h,34,ink,2,c);
    panel(side,.61,.83,h+3,28,shade);
    stripe(side,.64,.8,h+23,mint,2);
    for(let y of [0,depth-6])box(w+lane-6,y,0,6,6,h-6,steel);
    box(w,0,h-6,lane,depth,6,cap);
    flight(w,depth,lane,d-depth,h,9,c);
    rail(w+lane,0,h,w+lane,depth,h,c);
    rail(w+lane,depth,h,w+lane,d,0,c);
  },1000);
}
// Low cover and rooftop aliases from early terrain sheets.
model('bollard_tall',40,40,()=>pipe(20,20,0,190,pink,21));
model('wall_pink',20,52,()=>{const f=box(0,0,0,20,52,128,steel)[1];panel(f,.22,.78,9,110,pink,2);panel(f,.41,.59,12,104,white)});
model('wall_blue',20,52,()=>{const f=box(0,0,0,20,52,128,steel)[1];panel(f,.22,.78,9,110,blue,2);panel(f,.41,.59,12,104,white)});
model('trim',14,135,()=>{const f=box(0,0,0,14,135,22,steel)[1];stripe(f,.06,.94,12,pink,5)});
model('strip',22,133,()=>{box(0,0,0,22,133,7,steel);shape(ring(3,5,16,123,8),pink);shape(ring(8,7,6,119,8),white)});
model('drain',68,68,()=>{shape(ring(0,0,68,68,0),deep,2);vents(6,6,56,56,1,10)});
model('pad',74,74,()=>{box(0,0,0,74,74,8,steel);oval(iso(37,37,8),41,20.5,ink,mint,3);oval(iso(37,37,8),33,16.5,shade,cap)});
fs.mkdirSync('tests/results',{recursive:true});
fs.writeFileSync('tests/results/cell_art.json',JSON.stringify(out));
console.log(Object.keys(out).length+' projected models');
