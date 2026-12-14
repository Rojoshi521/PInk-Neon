// node tools/city_ambience.js then Godot --headless --script res://tools/pack_city_ambience.gd
const fs=require('node:fs'),dir='tests/results/city_audio/';
fs.mkdirSync(dir,{recursive:true});fs.writeFileSync(dir+'.gdignore','');
const rate=32000,{sin,cos,exp,sqrt,PI,min,max,abs}=Math,tau=2*PI,bank={};
let seed=923;
function noise(){seed=(1664525*seed+1013904223)>>>0;return seed/2147483648-1}
function stereo(seconds){return [new Float32Array(rate*seconds),new Float32Array(rate*seconds)]}
function wav(path,[l,r]){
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
// Spectrally shaped air, with an independent filter history for each source.
function band(lo,hi){
  const a=1-exp(-tau*lo/rate),b=1-exp(-tau*hi/rate);
  let low=0,high=0,smooth=0;
  return ()=>{
    const z=noise();low+=a*(z-low);high+=b*(z-high);
    smooth+=b*(high-low-smooth);return smooth/sqrt(b);
  };
}
function place([l,r],i,v,pan){
  l[i]+=v*sqrt(1-pan);r[i]+=v*sqrt(1+pan);
}
function save(id,a,peak){
  let m=0,sum=0;
  for(const ch of a)for(const v of ch)m=max(m,abs(v));
  for(const ch of a)for(let i=0;i<ch.length;i++){ch[i]*=peak/m;sum+=ch[i]**2}
  console.log(id,'rms',sqrt(sum/(2*a[0].length)).toFixed(3));
  bank[id]=a;wav(dir+id+'.wav',a);
}
// Elevated highway. Wrap passing vehicles and crossfade filtered noise across the loop point.
const bed=stereo(48),N=bed[0].length;
for(const [c,ch] of bed.entries()){
  const road=band(54,340),wind=band(220,1490),hiss=band(1250,5900);
  for(let i=0;i<N+rate;i++){
    const t=i/rate,idx=i%N;
    const x=.26*road()+.094*wind()+.029*hiss();
    const fade=i<rate?sin(PI*t/2):i>=N?cos(PI*(t-48)/2):1;
    ch[idx]+=x*fade*(1+.15*sin(tau*t/12+c));
  }
  for(let i=0;i<N;i++){
    const t=i/rate;
    ch[i]+=.043*sin(tau*60*t+c*.14)+.023*sin(tau*120*t+.34*sin(tau*t/6))+
      .014*sin(tau*483*t+c)*(.5+.5*cos(tau*t/8+c));
  }
}
for(let k=0;k<65;k++){
  const at=Math.floor((noise()+1)*N*.5),d=Math.round(rate*(5+noise()*2));
  const f=123+noise()*55,dir=k%2?1:-1,tires=band(390,2800),gain=.13+noise()*.056;
  let p=0;
  for(let i=0;i<d;i++){
    const x=i/d,y=(x-.5)*6,u=y/sqrt(1+y*y);
    p+=tau*f*(1-.086*u)/rate;
    const v=gain*sin(PI*x)**2*(.52*tires()+.39*sin(p)+.14*sin(p*2.01));
    place(bed,(at+i)%N,v,dir*u*.76);
  }
}
save('traffic',bed,.65);

// Spatial reflections off glass towers. End each clip after the last delayed tap.
function event(id,d,peak,voice){
  const a=stereo(d+1);
  let phase=0;
  for(let i=0;i<d*rate;i++){
    const t=i/rate,x=t/d,y=(x-.5)*9,u=y/sqrt(1+y*y);
    const osc=f=>(phase+=tau*f/rate);
    const [value,pan]=voice(t,x,u,osc);
    const v=value*sin(PI*x)**1.4;
    place(a,i,v,pan);
    place(a,i+2423,v*.23,-pan*.64);
    place(a,i+5641,v*.146,pan*.42);
    place(a,i+9697,v*.087,-.38);
    place(a,i+15131,v*.058,.56);
    place(a,i+22123,v*.036,-.19);
  }
  save(id,a,peak);
}
for(const [id,d,f,side,speed] of [['skimmer',4,184,1,.22],['courier',3,273,-1,.27],['hauler',7,87,-1,.14]]){
  const jet=band(75,610),air=band(480,4800),fan=band(105,1600);
  event(id,d,.77,(t,x,u,osc)=>{
    const p=osc(f*(1-speed*u+.011*sin(4*t))),near=1-u*u;
    const engine=.34*sin(p)+.22*sin(p*1.503)+.11*sin(3*p+.44*sin(t*34))+.058*sin(6.04*p);
    const rush=jet()*.78+air()*(.13+.67*near)+fan()*(.38+.18*sin(p*.31));
    return [(engine+rush)*(.33+.67*near),side*u*.95];
  });
}
for(const [id,d,side,cycles] of [['wail',10,1,3],['patrol',8,-1,6]]){
  event(id,d,.39,(t,x,u,osc)=>{
    const bend=cos(tau*(x*cycles+.035*sin(t*2)));
    const f=(id==='wail'?754+223*bend:694+137*Math.tanh(3*bend))*(1-.065*u);
    const p=osc(f);
    return [(.72*sin(p)+.106*sin(2*p)+.043*sin(3*p))*(.72+.19*sin(t*3)+.09*sin(t*7)),side*(.25+.53*u)];
  });
}
event('horn',4,.41,(t,x,u,osc)=>{
  const p=osc(354*(1-.034*u));
  const honk=(at,len)=>max(0,min(1,(t-at)*36,(at+len-t)*28));
  return [(honk(1.05,.23)+honk(1.52,.53))*(sin(p)+.8*sin(1.198*p)+.29*sin(p*2)),.65];
});
const rails=band(90,760),brakes=band(970,4700);
event('skyrail',9,.59,(t,x,u,osc)=>{
  const p=osc(90*(1-.061*u)),clack=exp(-22*(t%.43))+exp(-24*((t+.095)%.43));
  return [.25*sin(p)+.17*sin(4*p)+.06*sin(13.04*p)+rails()*(.9+1.35*clack)+brakes()*.23,-u*.82];
});
event('platform',5,.34,(t,x)=>{
  let a=0;
  for(const [at,f] of [[.85,659],[1.18,494],[1.58,587],[2.36,370]]){
    const s=t-at;
    if(s>0)a+=min(1,s*98)*exp(-2.8*s)*(sin(tau*f*s)+.14*sin(tau*f*2.01*s));
  }
  return [a,-.61];
});
// Short, intentionally event-rich audition. Gameplay randomizes spacing and pitch.
const preview=stereo(36);
for(const [at,id,gain] of [[0,'traffic',.65],[.4,'skimmer',.69],[3,'wail',.45],[9,'horn',.48],
  [12,'hauler',.65],[17,'platform',.54],[20,'skyrail',.62],[25,'patrol',.39],[30,'courier',.65]]){
  preview.forEach((ch,c)=>{
    const a=bank[id][c];
    for(let i=0;i<a.length&&i+at*rate<ch.length;i++)ch[i+at*rate]+=a[i]*gain;
  });
}
for(const ch of preview)for(let i=0;i<ch.length;i++)ch[i]=Math.tanh(ch[i]*1.36)*min(1,i/rate,(ch.length-i)/rate);
wav('tests/results/city_ambience.wav',preview);
