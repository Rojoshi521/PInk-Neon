// Run node tools/player_audio.js then Godot --headless --script res://tools/pack_player_audio.gd
// Render original mono one-shots offline. No sampled instruments or runtime synthesis.
const {rate,air,tone,punch,notes,strike,motor,shutter,cue,wav,bank}=require('./audio_synth')('player');
const {tanh}=Math;
cue('pistol',()=>{punch(0,83,.22,.93);strike(.017,1150,.49);tone(.006,.14,1450,320,.27,1.1);strike(.128,1830,.15)},.84,.053);
cue('rifle',()=>{punch(0,125,.129,.95);air(.003,.11,.54,.36);strike(.042,830,.37,.06)},.71,.039,.09);
cue('photographer',()=>{shutter(0,.8);punch(.012,58,.41,1.18);tone(.015,.29,1260,149,.5,2.5);shutter(.148,.38);air(.035,.45,.29,.2)},.91,.108,.22);
cue('volt',()=>{air(0,.058,.85,.49);tone(0,.084,670,135,.68,1.9);strike(.016,1910,.27,.068)},.58,.024,.085);
cue('swarm',()=>{motor(0,.144,218,.42);tone(0,.105,1460,363,.36,.36);air(0,.09,.27,.65)},.52,.035,.08);
cue('hotwire',()=>{air(0,.178,.91,.18,2);tone(0,.105,420,65,.45,1.8);motor(.002,.1,99,.33);punch(.084,64,.218,.83);strike(.086,444,1.1,.29);strike(.11,933,.55)},.83,.064);
cue('highscore',()=>{tone(0,.117,880,147,.45,.29);notes(.007,440,[7,0,-5],.023,.039,.17,true)},.48,.033,.1);
cue('reload',()=>{strike(0,569,.76);air(.03,.16,.48,.35,1);strike(.106,910,.45,.08)},.46);
cue('loaded',()=>{strike(0,660,.8);strike(.047,1209,.8);tone(.04,.12,300,128,.57)},.46);
cue('hive_ready',()=>{motor(0,.12,242,.3);tone(.018,.094,320,704,.28)},.24);
cue('recharged',()=>notes(0,330,[0,7,12],.035,.08,.36,true),.31);
cue('empty',()=>notes(0,220,[0,-7],.06,.08,.38,true),.38);
// Each dash has the same quick rush of air with a different signature.
for(const [hero,f,accent] of [
  ['protagonist',133,()=>strike(.05,914,.57)],
  ['photographer',173,()=>shutter(.011,.39)],
  ['volt',240,()=>tone(.014,.27,3400,726,.33,.28)],
  ['swarm',198,()=>motor(0,.214,164,.36)],
  ['hotwire',89,()=>{strike(.011,375,.84);punch(.07,61,.18,.41)}],
  ['highscore',295,()=>notes(0,294,[12,7,5,0],.036,.061,.22,true)]
])cue('dash_'+hero,()=>{air(0,.245,.69,.18,2);tone(0,.22,f*2,f*.65,.5);accent()},.49);
cue('quickdraw',()=>{strike(0,1290,.7);tone(.02,.14,390,845,.23)},.39);
cue('encore',()=>strike(0,1540,.58,.11),.24);
cue('hot_swap',()=>{punch(0,49,.49,.98);tone(0,.26,143,541,.33,3);air(.02,.31,.48)},.77);
cue('freeze_frame',()=>{shutter(0,.8);air(.024,.36,.34,.66);notes(.04,880,[0,7,12,16],.026,.49,.18)},.65,.091,.23);
cue('perfect_focus',()=>notes(0,784,[0,5],.052,.112,.3),.22);
cue('double_exposure',()=>{shutter(0,.8);shutter(.085,.46)},.43,.073,.21);
cue('perfect_step',()=>{air(0,.22,.53,.52,1);strike(.043,981,.92,.51);tone(.02,.236,2370,497,.29)},.68);
cue('lone_wolf',()=>tone(0,.29,294,147,.44,1.6),.25);
cue('shadow_walker',()=>{air(0,.43,.38,.09,1);tone(0,.41,478,73,.49,1.1)},.43,.108,.3);
cue('hive_mind',()=>{motor(0,.36,185,.26);notes(.01,392,[0,4,7],.06,.22,.17)},.38);
cue('honeycomb',()=>{strike(0,643,.72,.36);tone(0,.26,980,98,.71,2);air(.01,.27,.32)},.67);
cue('pollination',()=>{motor(0,.18,322,.34);tone(0,.13,548,902,.19)},.23);
cue('overclock',()=>{motor(0,.27,111,.31);tone(0,.33,93,399,.37,2)},.46);
cue('scrap_metal',()=>{strike(0,749,.77);strike(.069,1124,.49)},.4);
cue('short_circuit',()=>{punch(0,61,.39,.72);for(let j=0;j<6;j++)tone(.022*j,.068,950+j*210,130,.35,4)},.64);
cue('combo_counter',()=>notes(0,523.25,[0,7],.04,.078,.29,true),.29);
cue('power_up',()=>notes(0,392,[0,4,7,12,16],.052,.13,.29,true),.49);
cue('extra_life',()=>{notes(0,329.63,[0,3,7,12,7,12,15,19],.076,.18,.26,true);tone(.31,.6,110,165,.35)},.59,.114,.18);

// Augments and equipment use a palette of gestures, each with its own
// pitch contour, rhythm, chord and delay. Times are in seconds.
const patches={
  blackout:['sink',94,.74,[7,0,-12]],
  refraction:['glass',622,.41,[0,7,14,19]],
  spectral_pulse:['pulse',147,.47,[0,12,7]],
  chromatic_override:['code',349,.43,[0,4,7,11,14,19]],
  false_reality:['veil',277,.86,[12,5,9,0]],
  cellular_repair:['heal',330,.64,[0,4,7,12]],
  life_drain:['sink',196,.56,[12,10,7,3]],
  adrenal_surge:['heart',83,.55,[7,12,19]],
  contagion:['swarm',137,.47,[0,1,6]],
  mutation:['heart',104,.76,[12,13,18,24]],
  hardlight_dome:['shield',294,.73,[0,7,12]],
  repulsion:['pulse',98,.33,[12,7,0]],
  mirror_field:['glass',440,.66,[0,12,0,12,7]],
  shield_surge:['shield',392,.39,[0,4,7,16]],
  singularity:['sink',69,.97,[12,7,6,0,-5]],
  time_fracture:['clock',554,.78,[12,7,0,-5]],
  neural_echo:['veil',370,.63,[0,7,0,7]],
  reboot_aug:['code',220,.53,[0,7,12,19,24]],
  neural_hijack:['code',311,.29,[7,6,12,0]],
  deja_vu:['clock',330,.6,[0,5,10,12]],
  phase_dash:['rush',262,.26,[12,5,0]],
  blink:['rush',587,.16,[0,12]],
  kinetic_slam:['rush',123,.41,[0,7,12]],
  afterimage_aug:['veil',494,.36,[0,7,12]],
  velocity:['rush',196,.52,[0,5,12,17]],
  rupture:['blast',82,.65,[0,3,6]],
  bullet_storm:['burst',196,.43,[7,12,7,12,19,24]],
  deathmark:['glass',415,.38,[12,6,0]],
  ricochet_array:['burst',659,.31,[12,0,7,12]],
  execution:['blast',147,.32,[12,0]],
  overdrive:['pulse',185,.79,[0,7,12,14,19]],
  landing:['blast',55,.56,[0,-5,-12]],
  sentry_turret:['deploy',165,.43,[0,7]],
  seeker_drone:['swarm',220,.59,[0,7,12]],
  rail_cannon:['blast',110,.84,[0,7,13,24]],
  thruster_pack:['rush',92,.63,[12,0,-5]],
  extraction_beacon:['deploy',440,.48,[0,12,0]],
  recall:['rush',440,.34,[12,0]],
  kinetic_launchpad:['deploy',131,.36,[0,12]],
  interference_drone:['swarm',185,.64,[0,6,0,6]],
  stasis_projector:['clock',466,.91,[12,4,0]],
  signal_scrambler:['code',233,.42,[13,1,7,6,0]],
  guardian_drone:['swarm',262,.55,[0,4,12]],
  interceptor_array:['burst',330,.44,[0,7,0,7]],
  magnetic_barrier:['shield',220,.6,[12,7,0]],
  medical_station:['deploy',392,.59,[0,4,7,12]],
  nanite_canister:['heal',523,.39,[0,7,12,19]],
  life_support:['heart',73,.81,[12,16,19,24]],
  portable_emitter:['deploy',277,.45,[0,5,12]],
  spectrum_drone:['swarm',330,.67,[0,2,4,7,9]],
  lumen_transmitter:['pulse',247,.52,[0,7,12,16]]
};
for(const [id,[mode,f,d,pattern]] of Object.entries(patches)){
  cue(id,()=>{
    const chord=(at=0,g=.18,base=f,step=d*.58/pattern.length,decay=d*.56)=>notes(at,base,pattern,step,decay,g);
    switch(mode){
      case 'pulse': punch(0,f/2,d,.66);tone(.015,d,f*5,f,.48,1.5);chord(.02);break;
      case 'glass': strike(0,f*1.6,.75,d);air(.01,d,.24,.74);chord(.01,.21,f,.037,d);break;
      case 'sink': tone(0,d,f*4,f*.58,.69,1.8,2);air(.02,d,.34,.1,2);chord(.035,.19,f*2);break;
      case 'code': notes(0,f,pattern,d/pattern.length,.085,.22,true);air(0,.084,.52,.66);strike(d,2*f,.34);break;
      case 'veil': air(0,d,.35,.13,2);chord(.03,.19,f,d*.15,d);tone(0,d,f*1.5,f/2,.26,.5,1.6);break;
      case 'heal': tone(0,d,f*.5,f,.23);chord(0,.27);chord(.075,.1,f*2.01);break;
      case 'heart': punch(0,f,d*.48,.54);punch(.165,f*.85,d*.6,.45);chord(.09,.18,f*2);break;
      case 'swarm': motor(0,d,f*.65,.3);motor(.05,d*.75,f,.22);chord(.08,.18,f*2);break;
      case 'shield': strike(.01,f,.67,d);tone(0,d*.7,f/4,f,.56,.37);chord(.04,.23,f,.04,d);break;
      case 'clock': pattern.forEach((n,i)=>strike(d*(1-.65**i),f*2**(n/12),.6,.14));air(0,d,.28,.21,2);chord(.045,.13,f,.12);break;
      case 'rush': air(0,d,.6,.28,2);tone(0,d,f*2.8,f*.42,.43,1);chord(0,.2);break;
      case 'blast': air(0,.09,.44,.7,1);punch(.043,f*.69,d,1);strike(.04,f*5,.52);chord(.05,.28,f*1.5,.034);break;
      case 'burst': pattern.forEach((n,i)=>{strike(i*d/pattern.length,f*2**(n/12),.56,.105);air(i*d/pattern.length,.065,.4)});tone(0,d,275,83,.56);break;
      case 'deploy': strike(0,481,.69);motor(.022,d*.47,147,.32);strike(d*.38,730,.55);chord(d*.36,.23);break;
    }
  },.64,.052+.09*d,mode==='veil'?.34:.17);
}
// Audition reel: each rider gets a four-second section.
// A glassy double ping above the attack mix. Keep the tail short for bursts.
cue('critical_hit',()=>{
  strike(0,1568,.69,.073);
  tone(0,.075,760,255,.44,.8);
  tone(.009,.08,1020,1175,.32,.24);
  tone(.045,.152,1775,1760,.32,.28,3.8);
  tone(.045,.094,3550,3520,.085);
},.64,.024,.08);
const demo=new Float64Array(rate*24);
function put(id,at,g=1,pitch=1){
  const samples=bank[id];
  for(let i=0;i*pitch<samples.length;i++)demo[Math.round(at*rate)+i]+=g*samples[Math.floor(i*pitch)];
}
function burst(id,at,count,interval){
  for(let i=0;i<count;i++)put(id,at+i*interval,.9,.97+.016*(i%5));
}
burst('pistol',.12,3,.23);put('quickdraw',.96);burst('rifle',1.24,6,.1);put('hot_swap',1.81);put('dash_protagonist',3);
put('photographer',4.12);put('perfect_focus',4.87);put('photographer',5.25);put('double_exposure',5.47);put('freeze_frame',6.32);put('dash_photographer',7.24);
burst('volt',8.12,10,1/15);put('dash_volt',9.02);put('perfect_step',9.19);burst('volt',10,6,1/15);put('shadow_walker',10.9);
burst('swarm',12.12,6,.125);put('hive_ready',13.12);put('hive_mind',13.55);put('honeycomb',14.3);put('dash_swarm',15.19);
for(let i=0;i<4;i++)put('hotwire',16.12+i*.31,1,1+.026*i);
put('short_circuit',17.14,.8);put('scrap_metal',17.95);put('overclock',18.39);put('dash_hotwire',19.2);
burst('highscore',20.12,6,1/6);put('combo_counter',20.85);put('power_up',21.46);put('dash_highscore',22.11);put('extra_life',22.55);
wav('tests/results/player_preview.wav',demo.map(x=>tanh(x*1.2)));
console.log(Object.keys(bank).length,'cues');
const skills=['blackout','refraction','cellular_repair','life_drain','hardlight_dome','repulsion','singularity','time_fracture','blink','velocity','rupture','bullet_storm','sentry_turret','seeker_drone','rail_cannon','stasis_projector','medical_station','spectrum_drone'];
demo.fill(0);
skills.forEach((id,i)=>put(id,.1+1.3*i));
wav('tests/results/ability_preview.wav',demo);
