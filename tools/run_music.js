// Render from the project root with node tools/run_music.js, then run pack_run_music.gd.
// All layers use the same 14,400 frames per beat. Circular writes preserve tails across the seam.
const fs=require('node:fs'), dir='tests/results/score/';
fs.mkdirSync(dir,{recursive:true});fs.writeFileSync(dir+'.gdignore','');
const {sin,cos,exp,tanh,PI,min,max}=Math, tau=2*PI, B=14400;
const hz=n=>440*2**((n-69)/12);
let L,R,rate,N,seed;
function begin(bpm,bars){
  rate=bpm*240;N=B*bars*4;seed=193;
  L=new Float32Array(N);R=new Float32Array(N);
}
function rand(){seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed/2147483648-1}
function hit(b,d,g,pan,voice,send=0){
  let off=Math.round(b*B),count=Math.round(d*B),l=g*Math.sqrt(1-pan),r=g*Math.sqrt(1+pan);
  for(let i=0;i<count;i++){
    const j=(off+i)%N,x=i/count,t=i/rate,v=voice(t,x)*min(1,i/28,(count-i)/132);
    L[j]+=v*l;R[j]+=v*r;
    if(send){
      const a=(j+B*.75)%N,c=(j+B*1.5)%N,e=(j+B*2.25)%N;
      R[a]+=v*l*send;L[c]+=v*r*send*.58;R[e]+=v*l*send*.29;
    }
  }
}
function kick(b,g=1){
  hit(b,1,.74*g,0,t=>tanh(1.5*sin(tau*(48*t+2.9*(1-exp(-58*t)))))*exp(-10*t)+.27*rand()*exp(-350*t));
}
function snare(b,g=1){
  let lp=0;
  hit(b,.91,g*.53,0,t=>{
    const z=rand();lp+=.46*(z-lp);
    return .94*sin(tau*(176*t+.81*(1-exp(-60*t))))*exp(-23*t)+(z-lp)*1.27*exp(-13*t)*(1+.35*sin(314*t));
  },.09);
}
function hat(b,g,open=false,p=.22){
  let z=0;
  hit(b,open?.68:.26,g,p,t=>{const w=rand(),v=w-z;z=w;return v*exp(-(open?16:78)*t)});
}
function sweep(b,d,g,up){
  let z=0;
  hit(b,d,g,-.14,(t,x)=>{
    let s=up?x:1-x;
    z+=(rand()-z)*(.06+.53*s);
    return z*s*s*(.77+.23*cos(tau*8*x));
  },.24);
}
function pluck(b,n,g,pan=0,d=1.2){
  const w=tau*hz(n);
  hit(b,d,g,pan,(t,x)=>exp(-5*x)*(sin(w*t+2.1*exp(-19*t)*sin(w*t*2.005))+.25*sin(w*t*1.996)),.34);
}
function pad(b,ns,d,g){
  ns.forEach((n,k)=>{
    const w=tau*hz(n);
    hit(b,d,g,k%2?.6:-.6,(t,x)=>sin(PI*x)**.64*(sin(w*t)+.65*sin(w*1.006*t)+.29*sin(2*w*t+.7*sin(6*t))),.18);
  });
}
function bass(b,n,d,g,cycles=0){
  const w=tau*hz(n);
  hit(b,d,g,0,(t,x)=>{
    const p=w*t,m=.5-.5*cos(tau*x*cycles);
    const growl=tanh(2*sin(2*p+(.45+3.8*m)*sin(3*p+.4*sin(13*t))));
    return min(1,t*48,(1-x)*14)*(sin(p)+.22*sin(2*p)+(.14+.69*m)*growl);
  });
}
// Detuned, gently low-passed saw stacks, retriggered with a pumping envelope.
function saw(b,n,d,g,pan){
  for(const side of [-1,1]){
    const f=hz(n)*(1+.006*side),p=pan+.32*side;
    let lp=0;
    hit(b,d,g,p,(t,x)=>{
      let a=t*f;
      lp+=.34*((a%1)+((a*1.0037+.22)%1)-1-lp);
      return lp*min(1,t*100,(1-x)*7)*(.66+.34*exp(-14*t));
    },.25);
  }
}
function bongo(b,hi,g,mute=false){
  const f=(hi?354:217)*(1+.016*rand());
  hit(b,.73,g,hi?.37:-.31,t=>{
    const p=tau*f*(t+.0016*(1-exp(-93*t)));
    return exp(-(mute?54:18)*t)*(sin(p)+.52*sin(1.59*p)*exp(-10*t)+.32*sin(2.14*p))+.68*rand()*exp(-117*t);
  },.115);
}
// Double-tracked power chords through a nonlinear amp and a band-limited cabinet.
function guitar(b,n,d,g,mute){
  for(const side of [-1,1]){
    const f=hz(n)*(1+side*.003);
    let hi=0,mid=0,lp=0;
    hit(b+.009*(side+1),d,g,side*.71,(t,x)=>{
      const p=tau*f*(t+.00085*(1-exp(-80*t))+.00021*sin(21*t));
      const strings=sin(p)+.79*sin(1.5*p+.12)+.45*sin(2.002*p)+.24*sin(3.008*p)+.48*rand()*exp(-100*t);
      const v=tanh((mute?6:4)*strings*exp(-(mute?3:.8)*x));
      hi+=.027*(v-hi);mid+=.49*(v-hi-mid);lp+=.4*(mid-lp);
      return lp*min(1,(1-x)*11)*(mute?exp(-1.72*x):1);
    });
  }
}
function render(id,gain=1,drive=false){
  let sum=0,peak=0;
  for(let i=0;i<N;i++){
    const v=gain;
    L[i]=drive?.94*tanh(L[i]*v):L[i]*v;
    R[i]=drive?.94*tanh(R[i]*v):R[i]*v;
    sum+=L[i]**2+R[i]**2;
    peak=max(peak,Math.abs(L[i]),Math.abs(R[i]));
  }
  console.log(id,'rms',Math.sqrt(sum/(2*N)).toFixed(3),'peak',peak.toFixed(3));
  if(peak>1)throw Error(id+' clipped');
  wav(dir+id+'.wav',L,R);
}
function wav(path,l,r){
  const w=Buffer.alloc(44+l.length*4);
  w.write('RIFF');w.writeUInt32LE(w.length-8,4);w.write('WAVEfmt ',8);
  w.writeUInt32LE(16,16);w.writeUInt16LE(1,20);w.writeUInt16LE(2,22);
  w.writeUInt32LE(rate,24);w.writeUInt32LE(rate*4,28);w.writeUInt16LE(4,32);
  w.writeUInt16LE(16,34);w.write('data',36);w.writeUInt32LE(w.length-44,40);
  for(let i=0;i<l.length;i++){
    w.writeInt16LE(Math.round(32766*l[i]),44+i*4);
    w.writeInt16LE(Math.round(32766*r[i]),46+i*4);
  }
  fs.writeFileSync(path,w);
}

// F minor. The second half changes the bass progression and answers the opening motif.
const chords=[[29,53,56,60,67],[25,53,56,61,65],[32,51,56,60,63],[27,51,55,58,65],[22,53,56,58,61],[24,51,55,60,63]];
const motif=[72,79,77,75,72,68,70,67, 65,68,72,75,77,79,80,75];
// node tools/run_music.js --flow, then pack_flow.gd. Keep the cues and
// additional stem separate so existing tracks need no re-encoding.
if(process.argv.includes('--flow')){
  begin(144,1);
  pluck(0,65,.43,-.16,.34);pluck(.095,72,.33,.18,.46);
  render('rank');
  begin(144,1);
  [53,60,65,68,72,79].forEach((n,i)=>pluck(i*.105,n,.35,i%2?.28:-.28,1.12));
  sweep(0,.56,.24,true);kick(.54,.76);
  render('activate',.92,true);
  for(const [name,note] of [['flow',72],['steel',69],['circuit',71]]){
    begin(144,4);
    for(let bar=0;bar<4;bar++){
      const b=bar*4;
      for(let j=0;j<16;j++){
        const t=b+j/4;
        if(j%4)hat(t,j%4===2?.094:.048,false,j%2?-.55:.55);
        if([0,3,6,8,11,14].includes(j)){
          pluck(t,note+(j===11&&bar%2?12:j===0||j===8?-12:0),.18,j%2?-.46:.46,.54);
        }
      }
      bongo(b+.5,true,.43);bongo(b+2.75,false,.42);
      if(bar===3)sweep(b+3,1,.13,true);
    }
    render(name,1.1,true);
  }
  process.exit(0);
}
const layers=[];
for(let stage=0;stage<5;stage++){
  begin(144,64);
  for(let bar=0;bar<64;bar++){
    const b=bar*4,k=bar%8,section=bar>>3;
    const idx=[[0,1,2,3],[0,4,1,3],[1,3,0,5],[0,1,4,5]][section%4][k>>1];
    const [root,...ch]=chords[idx],breakdown=section===3&&k<4||section===6&&k<2;
    const drop=section%2===1&&!breakdown,fill=k===7;
    if(stage===0){
      pad(b,ch,4.6,.046);
      if(!breakdown||k%2===0)kick(b);
      if(!breakdown){
        if(!fill)kick(b+(bar%2?1.75:1.5),.71);
        snare(b+2,.82);
        for(let j=0;j<8;j++)hat(b+j*.5,j%2?.056:.031,j===5);
      }
      for(let j=0;j<2;j++)bass(b+j*2,root,fill&&j?1.25:1.93,.29,drop?2:0);
      const rhythm=drop?[0,1.5,3.25]:[0,.75,1.5,2.5,3.5];
      rhythm.forEach((q,j)=>pluck(b+q,motif[(j+4*(k%4)+section*2)%16]-(section===4?12:0),.136,j%2?.27:-.27));
      if(fill)sweep(b,4,.22,true);
      if(!k)sweep(b,2,.21,false);
    }else if(stage===1){
      for(let j=0;j<8;j++){
        const n=ch[[0,2,1,3,2,1,3,1][j]];
        pluck(b+j*.5,n+12,.081,j%2?.58:-.58,.53);
        if(!breakdown)hat(b+j*.5+.25,j%3?.038:.069,false,-.41);
      }
      if(k%2)snare(b+3.75,.32);
      if(!breakdown)kick(b+3.25,.46);
    }else if(stage===2){
      const cuts=k%2?[0,.75,1.5,2,2.5,3.5,4]:[0,1.5,2,3.25,4];
      for(let j=1;j<cuts.length;j++){
        const d=cuts[j]-cuts[j-1],w=tau*hz(root+(j===3?12:0));
        hit(b+cuts[j-1],d,.211,.06,(t,x)=>{
          const p=w*t,m=.5-.5*cos(tau*x*(d>=1?drop?4:2:1));
          return min(1,t*72,(1-x)*13)*(.22+.78*m)*tanh(2.5*sin(3*p+(1+5*m)*sin(2*p)+.35*sin(7*p)));
        });
      }
      if(fill)for(let j=0;j<4;j++)snare(b+3+j*.25,.23+j*.09);
    }else if(stage===3){
      for(const j of (drop?[0,3,6,7,10,12,14]:[0,3,6,10,14])){
        const n=motif[(k*2+(j>>1)+section)%16];
        saw(b+j/4,n,j===0?.68:.36,.113,-.06);
        saw(b+j/4,n-12,.34,.076,.19);
      }
      if(!breakdown){snare(b+1,.49);snare(b+3,.5);kick(b+2.75,.52)}
    }else{
      for(let j=0;j<16;j++){
        if(j%4===0||j===7||j===14)kick(b+j/4,.42);
        hat(b+j/4,.046,j%4===2,-.16);
        if((0xb6d9>>j)&1)guitar(b+j/4,root+12,j%4?.22:.45,.117,true);
      }
      if(fill)sweep(b+2,2,.28,true);
    }
  }
  render('stage'+stage,[.73,.79,.89,.87,.8][stage]);
  layers.push([L,R]);
}
// A condensed audition with four bars at each of the five HUD levels.
begin(144,20);
for(let i=0;i<N;i++){
  const bar=i/(B*4),j=i+8*4*B;
  for(let s=0;s<5;s++){
    const gain=(s?min(1,max(0,(bar-4*s)*3)):1)*.84;
    L[i]+=layers[s][0][j]*gain;R[i]+=layers[s][1][j]*gain;
  }
}
wav('tests/results/run_progression.wav',L,R);
layers.length=0;

for(const id of ['rampage','prism','rgb01']){
  begin({rampage:144,prism:138,rgb01:168}[id],32);
  for(let bar=0;bar<32;bar++){
    const b=bar*4,k=bar%8,section=bar>>3,fill=k===7,build=section===2&&k<4;
    if(!k)sweep(b,2.5,.34,false);
    if(fill)sweep(b,4,.31,true);
    if(id==='rampage'){
      const root=[26,26,29,24,26,26,22,24][k];
      const pattern=bar%2?[0,2,3,5,6,9,10,12,14,15]:[0,3,4,6,7,9,11,12,14];
      for(const j of pattern){
        const accent=[0,3,6,10,12,14].includes(j);
        bongo(b+j*.25+(j%2?.023:0),[2,3,6,7,9,10,14].includes(j),accent?.315:.164,!accent);
      }
      if(fill||build)for(let j=0;j<8;j++)bongo(b+3+j*.125,j%3===0,.12+j*.022);
      if(build)continue;
      for(const j of [0,1.5,2.75])kick(b+j);
      snare(b+2);
      for(let j=0;j<8;j++)hat(b+j*.5,.055,j%3===1);
      bass(b,root,1.49,.38,section===3?4:2);
      bass(b+1.5,root,1.2,.37,1);bass(b+2.75,root+(k%2?7:0),1.19,.36,3);
      for(const j of (section%2?[0,.75,1.5,3]:[0,2.75])){
        saw(b+j,root+24,.62,.22,.05);saw(b+j,root+31,.53,.13,-.26);
      }
    }else if(id==='prism'){
      const [root,...ch]=chords[[0,1,2,3,4,1,0,3][k]];
      pad(b,ch,4.5,.071);
      if(!build)for(let j=0;j<4;j++){
        kick(b+j);bass(b+j+.46,root,.49,.355);
        hat(b+j+.5,.116,true);hat(b+j+.75,.055);
        if(j%2)snare(b+j,.58);
      }
      for(let j=0;j<16;j++){
        const n=ch[[0,2,3,1,0,3,2,1][j%8]]+(j%3===0?12:0);
        pluck(b+j/4,n,.096,j%2?.46:-.46,.41);
      }
      const lead=[77,79,80,84,82,80,75,72,73,75,77,80,79,75,72,70];
      for(const [j,q] of [0,.75,1.5,2.5,3.25].entries()){
        const n=lead[(k*2+j+(section%2)*4)%16];
        if(build)pluck(b+q,n,.17);
        else{
          saw(b+q,n,j===2?.91:.61,.18,0);
          saw(b+q,n-12,.58,.12,-.15);
        }
      }
      if(fill)for(let j=0;j<8;j++)snare(b+2+j/4,.18+j*.058);
    }else{
      const root=[28,28,29,26,28,31,29,23][k];
      const pattern=[[0,2,3,6,8,9,12,14],[0,1,4,6,7,10,12,13,15],[0,3,6,8,12],[0,1,2,4,6,7,8,10,11,12,14,15]][section];
      for(const j of pattern){
        const ring=j===12||j===6&&section===2,n=root+(j===12?7:j===6?3:0);
        guitar(b+j/4,n+12,ring?.92:.235,ring?.29:.34,!ring);
        if(!build&&j%4!==0)kick(b+j/4,.56);
      }
      for(let j=0;j<4;j++){
        if(!build||j===0)kick(b+j);
        if(j%2)snare(b+j,.96);
        hat(b+j+.5,.11,true,-.22);
        bass(b+j,root,.93,.28,j%2?2:1);
      }
      for(let j=0;j<8;j++){
        const n=root+[36,48,43,39,36,37,39,43][j];
        saw(b+j/2,n,.28,.101,j%2?.23:-.23);
      }
      if(fill)for(let j=0;j<4;j++)snare(b+3+j/4,.54);
    }
  }
  render(id,1.12,true);
}

