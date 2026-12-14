// Shared offline sound synthesis. Each bank uses an independent noise sequence.
module.exports = function createSynth(name){
const fs = require('node:fs');
const dir = 'tests/results/'+name+'_audio/';
fs.mkdirSync(dir, {recursive:true});
fs.writeFileSync(dir+'.gdignore','');
const rate=32000, tau=2*Math.PI, {sin,exp,abs,tanh}=Math;
let seed=303;
function noise(){
  seed=(Math.imul(seed,1664525)+1013904223)>>>0;
  return seed/2147483648-1;
}
function wav(name, samples){
  const b=Buffer.alloc(44+samples.length*2);
  b.write('RIFF'); b.writeUInt32LE(b.length-8,4); b.write('WAVEfmt ',8);
  b.writeUInt32LE(16,16); b.writeUInt16LE(1,20); b.writeUInt16LE(1,22);
  b.writeUInt32LE(rate,24); b.writeUInt32LE(rate*2,28); b.writeUInt16LE(2,32);
  b.writeUInt16LE(16,34); b.write('data',36); b.writeUInt32LE(b.length-44,40);
  samples.forEach((v,i)=>b.writeInt16LE(Math.round(32766*v),44+2*i));
  fs.writeFileSync(name,b);
}
const bank={};
let buf, end;
function cue(id,build,peak=.78,delay=.067,wet=.13){
  buf=new Float64Array(2*rate);
  end=0;
  build();
  const tap=Math.round(delay*rate);
  end=Math.min(buf.length,end+tap*3);
  let last=0,hp=0,max=.001;
  for(let i=0;i<end;i++){
    const v=buf[i];
    hp=.994*hp+v-last; last=v;
    buf[i]=tanh(1.45*hp+(buf[i-tap]||0)*wet);
    max=Math.max(max,abs(buf[i]));
  }
  bank[id]=buf.slice(0,end).map((x,i)=>x*peak/max*Math.min(1,(end-i)/300));
  wav(dir+id+'.wav',bank[id]);
}
function layer(at,len,gain,fn){
  const start=Math.round(at*rate), n=Math.round(len*rate);
  end=Math.max(end,start+n);
  for(let i=0;i<n;i++){
    const u=i/n;
    buf[start+i]+=gain*fn(i/rate,u)*Math.min(1,i/14,(n-i)/90);
  }
}
// Exponential pitch envelope, with optional FM bite and a detuned upper partial.
function tone(at,len,a,b,g,grit=0,decay=4){
  let phase=0;
  layer(at,len,g,(t,u)=>{
    phase+=tau*(b+(a-b)*exp(-6*u))/rate;
    return exp(-decay*u)*(sin(phase+grit*exp(-5*u)*sin(phase*2.37))+.14*sin(phase*2.012));
  });
}
function air(at,len,g,cut=.25,rise=0){
  let low=0,base=0;
  layer(at,len,g,(t,u)=>{
    low+=cut*(noise()-low);
    base+=.065*(low-base);
    return (low-base)/Math.sqrt(cut)*(rise?Math.pow(sin(Math.PI*u),rise):exp(-6*u));
  });
}
function strike(at,f,g,d=.15){
  air(at,.029,.54*g,.85);
  for(const k of [1,1.51,2.73,3.82])tone(at,d/k**.5,f*k*1.06,f*k,.31*g/k**.55,.65);
}
function notes(at,f,steps,spacing,len,g,chip=false){
  steps.forEach((n,i)=>{
    const hz=f*2**(n/12);
    if(chip)layer(at+i*spacing,len,g,(t,u)=>tanh(3*sin(tau*hz*t))*exp(-3*u));
    else tone(at+i*spacing,len,hz*1.01,hz,g,1.1);
  });
}
function punch(at,base,len,g){
  tone(at,len,base*4.8,base,g,.42);
  air(at,len*.83,g*.71,.13);
  air(at,.045,g*.8,.8);
}
function motor(at,len,f,g){
  let p=0;
  layer(at,len,g,(t,u)=>{
    p+=tau*f*(1+.38*sin(Math.PI*u)+.05*sin(112*t))/rate;
    return sin(Math.PI*u)**.7*(sin(p+1.38*sin(3*p))+.3*sin(2.01*p))*(.62+.38*sin(232*t));
  });
}
function shutter(at,g){
  strike(at,1390,g,.052);air(at,.032,g,.58);
  strike(at+.037,680,g*.9,.08);air(at+.045,.045,.67*g,.42);
}
return {rate,noise,layer,air,tone,punch,notes,strike,motor,shutter,cue,wav,bank};
};
