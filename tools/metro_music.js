// Render the seamless 16-bar Midnight Metro loop. Run from project root with Node.
const rate = 33600, beat = rate * 60 / 140, length = beat * 64;
const mix = new Float64Array(length);
const tau = Math.PI * 2, sin = Math.sin, exp = Math.exp;
const hz = n => 440 * 2 ** ((n-69)/12);
let seed = 75;
function noise() {
  seed = (Math.imul(seed,1664525)+1013904223) >>> 0;
  return seed / 2147483648 - 1;
}
function note(start, beats, voice) {
  const offset = Math.round(start * beat), count = Math.round(beats * beat);
  for(let i=0;i<count;i++){
    const t=i/rate;
    mix[(offset+i)%length] += voice(t,i/count)*Math.min(1,i/35,(count-i)/180);
  }
}
const chords = [[26,53,57,60,64],[22,53,57,60,62],[29,53,57,60,67],[24,52,55,60,62]];
const riff = [76,81,77,72,74,69,72,76];
for(let bar=0;bar<16;bar++){
  const b=4*bar, [root,...chord]=chords[bar%4];
  const drop=bar>=4 && bar<12;
  for (const n of chord) note(b,4.6,(t,x)=>{
    const p=tau*hz(n)*t;
    return .036*(sin(p)+sin(p*1.004)+.25*sin(2*p))*sin(Math.PI*x)**.65;
  });
  for(const k of (drop?[0,1.5,3.25]:[0,1,1.5,2.75,3.5])){
    const f=hz(riff[(bar*3+Math.floor(k*2))%8]);
    for(let echo=0;echo<4;echo++)note(b+k+.75*echo,2,t=>{
      const p=tau*f*t;
      return .115*.39**echo*exp(-6*t)*(sin(p+1.4*exp(-13*t)*sin(p*2))+.28*sin(2.004*p));
    });
  }
  // Retrigger the modulator at changing subdivisions for a syncopated bass line.
  const cuts = !drop?[0,4]:bar%2?[0,.75,1.5,2,2.75,3,3.5,4]:[0,1.5,2,3,3.5,4];
  for(let j=1;j<cuts.length;j++){
    const f=hz(root+(j===4?12:0));
    note(b+cuts[j-1],cuts[j]-cuts[j-1],(t,x)=>{
      const p=tau*f*t, wob=.5-.5*Math.cos(tau*x*(j===1?3:1));
      const growl=Math.tanh(2*sin(2*p+(.4+3*wob)*sin(3*p)));
      return Math.min(1,t*22,(1-x)*9)*(.32*sin(p)+(drop?.16:.035)*growl*(.3+.7*wob));
    });
  }
  if(bar===15) continue;
  for(const k of (bar%2?[0,1.75,3.5]:[0,1.5]))
    note(b+k,1,t=>.79*exp(-12*t)*sin(tau*(49*t+2.6*(1-exp(-58*t))))+.12*noise()*exp(-300*t));
  for(const k of (bar%4===3?[2,3.5,3.75]:[2]))
    note(b+k,.95,t=>(k===2?1:.46)*(.46*sin(tau*183*t)*exp(-21*t)+.48*noise()*exp(-11*t)));
  let prev=0;
  for(let j=0;j<16;j+=drop?1:2)note(b+j/4,.4,t=>{
    const n=noise(), high=n-prev; prev=n;
    return (j%4===2?.115:.047)*high*exp(-(j%4===2?33:86)*t);
  });
}
const wav=Buffer.alloc(44+2*length);
wav.write('RIFF'); wav.writeUInt32LE(wav.length-8,4); wav.write('WAVEfmt ',8);
wav.writeUInt32LE(16,16); wav.writeUInt16LE(1,20); wav.writeUInt16LE(1,22);
wav.writeUInt32LE(rate,24); wav.writeUInt32LE(rate*2,28); wav.writeUInt16LE(2,32);
wav.writeUInt16LE(16,34); wav.write('data',36); wav.writeUInt32LE(length*2,40);
for(let i=0;i<length;i++)wav.writeInt16LE(Math.round(30000*Math.tanh(mix[i]*1.35)),44+i*2);
require('fs').writeFileSync('art/ui/metro/midnight.wav',wav);
