// node tools/ui_audio.js then Godot --headless --script res://tools/pack_player_audio.gd -- ui
const {rate,layer,air,tone,punch,notes,strike,motor,cue,wav,bank}=require('./audio_synth')('ui');
const tick=(t=0,f=1568)=>{strike(t,f,.36,.045);air(t,.018,.24,.7)};
const ping=(id,f,steps,spacing=.048,peak=.53,chip=false)=>cue(id,()=>{
  tick(0,f*2.4);
  notes(.008,f,steps,spacing,spacing*2.9,.38,chip);
  tone(0,.105,f*.74,f*.49,.22);
},peak,.056,.085);
ping('hover',784,[0],.019,.21);
ping('page',587,[0,5],.032,.35);
ping('back',740,[0,-7],.043,.43);
ping('open',392,[0,7,14],.045);
ping('on',659,[0,7],.034,.45,true);
ping('off',587,[0,-5],.034,.41,true);
ping('denied',196,[0,-1],.075,.48,true);
ping('inspect',494,[0,7,12,14],.035,.42);
ping('slot',523,[0,5,7],.037);
ping('route',330,[0,7,12,19],.048);
ping('augment',440,[0,12,7,16],.044,.56,true);
ping('equipment',294,[0,7,12],.067,.56);
ping('reveal',523,[0,4,7,12,16],.06,.59);
ping('reward',392,[0,4,7,12,14,19],.068,.65);
ping('reroll',622,[12,7,2,5,10],.032,.48,true);
ping('sell',988,[7,0,12],.054);
ping('swap',349,[12,7,0,4,12],.038,.49,true);
ping('tune',440,[0,12,19],.064);
ping('contract',330,[0,0,7,12],.059,.52,true);
ping('heal',523,[0,4,9,16],.075);
ping('bonus',370,[0,7,11,14,19],.057);
cue('start',()=>{
  motor(0,.43,91,.23);air(.04,.39,.23,.25,1);
  notes(.01,392,[0,7,14,19],.087,.31,.38);
  punch(.26,77,.36,.52);
},.68,.105,.2);
for(const [id,f,steps] of [
  ['swarm',587,[0,12,7,14]],['photographer',440,[7,0,12]],
  ['protagonist',392,[0,7,16]],['volt',494,[12,0,7]],
  ['hotwire',294,[0,3,10]],['highscore',523,[0,4,7,12]]
])ping('hero_'+id,f,steps,.055,.57,id==='highscore'||id==='swarm');
for(const [id,f,steps] of [
  ['pink',523,[0,7,12,16]],['red',262,[0,0,7,12]],['orange',440,[0,4,7,14]],
  ['blue',330,[12,7,14,19]],['purple',415,[0,12,7,15]],['green',392,[0,5,9,12]]
])cue('chip_'+id,()=>{
  tick();strike(.045,1160,.32,.09);
  notes(.065,f,steps,.053,.215,.4,id==='orange'||id==='red');
  tone(.058,.28,f*.49,f*.5,.34);
  strike(.224,f*2,.16,.32);
},.62,.082,.16);
cue('chip_corrupted',()=>{
  tick();tone(.04,.39,287,58,.52,2.1);
  for(let i=0;i<6;i++){
    air(.06+i*.044,.024,.38,.43);
    tone(.06+i*.044,.033,811-i*85,492-i*31,.43,2);
  }
  notes(.25,147,[0,-1],.065,.29,.38,true);
},.64);
ping('gold',392,[0,7,12,16,19,24],.071,.64,true);
ping('jackpot',494,[0,4,7,12,7,12,16,19,24],.064,.68,true);
const machines={
  exchange:[392,[7,12,19,24]],
  microchips:[553,[0,7,12]], generator:[98,[0,7,0]], tuner:[659,[0,2,7,14]],
  vault:[131,[0,-5,0]], beacon:[440,[0,12,0,12]], bounty:[330,[0,0,10]],
  fence:[247,[12,7,3]], rehab:[494,[0,3,7,12]], workbench:[175,[7,0,7]], slots:[784,[0,4,7,12]]
};
for(const [id,[f,steps]] of Object.entries(machines))cue('station_'+id,()=>{
  strike(0,2*f,.46,.094);strike(.059,3.1*f,.32,.076);
  if(f<300) motor(.02,.31,f*.69,.42);
  else air(0,.146,.18,.46);
  notes(.086,f,steps,.063,.173,.39,['slots','beacon','bounty'].includes(id));
},.53);
for(const [id,f,end,len] of [
  ['chest',142,606,.31],['fuse',219,1174,.28],['upgrade',168,740,.37],
  ['dark',386,42,.47],['vault',86,41,.54],['beacon',277,1108,.46]
])cue(id,()=>{
  strike(0,f*4,.41,.078);motor(.025,len,f*.51,.33);
  tone(.05,len,f,end,.36,.86,.6);air(.08,len,.24,.35,1);
  punch(len,72,.18,.39);strike(len,end*2,.31,.24);
},.61);
cue('spin',()=>{
  for(let i=0;i<8;i++)tick(i*.021+i*i*.004,865+i*75);
  motor(0,.36,156,.28);
},.49);
const groups={
  menus:'hover hover page open on off denied back inspect hero_swarm hero_photographer hero_protagonist hero_volt hero_hotwire hero_highscore start augment equipment slot route',
  chips:'chest reveal chip_pink chip_red chip_orange chip_blue chip_purple chip_green chip_corrupted reward',
  stations:'station_microchips reroll station_generator dark bonus station_tuner tune station_vault vault station_beacon beacon station_bounty contract station_fence sell fuse station_rehab swap station_workbench upgrade station_slots spin heal'
};
for(const [name,ids] of Object.entries(groups)){
  const samples=ids.split(' ').flatMap(id=>[...bank[id],...new Array(rate*.1).fill(0)]);
  wav('tests/results/ui_'+name+'.wav',samples);
}
console.log(Object.keys(bank).length,'interface sounds');
