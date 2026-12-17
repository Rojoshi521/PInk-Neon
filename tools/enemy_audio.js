// node tools/enemy_audio.js, then Godot --headless --script res://tools/pack_player_audio.gd -- enemy
const {rate,noise,layer,air,tone,punch,notes,strike,motor,cue,wav,bank}=require('./audio_synth')('enemy');
const {sin,exp,PI,tanh}=Math;

// Growling resonances, wet bubbles, flutters and turntable sweeps.
function throat(at,f,d,g){
  let phase=0;
  layer(at,d,g,(t,u)=>{
    phase+=2*PI*f*(1.35-.68*u+.07*sin(76*t)+.12*noise())/rate;
    return sin(PI*u)**.6*tanh(1.3*sin(phase+sin(phase*2.03))+.54*sin(phase*3.1)+noise()*.24);
  });
  air(at,d,.42*g,.13,1);
}
function liquid(f,d){
  for(let i=0;i<10;i++){
    const k=f*(1+.55*noise());
    tone(i*d*.068,d*.27,k*.63,k*1.82,.32,1.07);
  }
  air(0,d,.51,.27,1);
}
function sweep(f,d,cycles){
  let phase=0;
  layer(0,d,.48,(t,u)=>{
    const lfo=sin(2*PI*u*cycles);
    phase+=2*PI*f*(1+.66*lfo)/rate;
    return sin(PI*u)**.5*(sin(phase+1.8*sin(phase*1.5))+.19*sin(phase*2.005))*(.76+.22*lfo);
  });
}
function build(id,mode,f,d,pattern=[0,7],peak=.72){
  cue(id,()=>{
    const arp=(at=0,base=f,g=.23,step=d*.6/pattern.length)=>notes(at,base,pattern,step,d*.48,g);
    switch(mode){
      case 'shot':
        punch(0,f,d,.95);air(.005,d*.8,.74,.38);strike(.016,pattern[0],.71,d*.7);
        tone(.001,d*.61,pattern[1],f*.8,.34,1.8);break;
      case 'scatter':
        punch(0,f,d,.91);air(.004,d,.71,.27);
        pattern.forEach((k,i)=>strike(.013*i,k,.52,d*.82));strike(.56*d,f*6,.42);break;
      case 'clank':
        strike(0,f,.86,d);strike(d*.26,f*.63,.57,d*.65);punch(.026,f*.16,d*.75,.49);break;
      case 'blast':
        punch(0,f,d,1);air(.01,d,.95,.19);throat(.012,f*.8,d*.62,.32);
        pattern.forEach((k,i)=>strike(.05+.046*i,k,.3,d*.3));break;
      case 'dash':
        air(0,d,.88,.3,1.7);tone(.016,d,f,f*.2,.68,1.5);strike(d*.36,f*3,.36);break;
      case 'whirl':
        sweep(f,d,pattern[0]);air(0,d,.52,.47,1);strike(0,f*2,.29);break;
      case 'cut':
        air(0,d,.85,.48,2);strike(.019,f,.54,d);
        pattern.forEach((k,i)=>tone(.018*i,d*.8,k,k*.16,.34));break;
      case 'snarl':
        throat(0,f,d,.64);tone(0,d,f*3,f*.74,.34,2);break;
      case 'bite':
        throat(0,f,d*.6,.31);punch(d*.28,f*.45,d*.56,.58);strike(d*.31,f*3,.59,.062);break;
      case 'wet': liquid(f,d);throat(0,f*.3,d*.6,.39);break;
      case 'pop':
        punch(0,f/3,d*.52,.65);liquid(f,d);air(.03,d,.57,.52);break;
      case 'arc':
        pattern.forEach((n,i)=>tone(i*d*.63/pattern.length,d*.29,f*2**(n/12),f*.28,.49,4));
        air(0,d,.44,.87);break;
      case 'servo': motor(0,d,f,.47);strike(0,3*f,.69);strike(d*.65,5*f,.48);break;
      case 'deploy': strike(0,677,.62);motor(.045,d*.52,f,.38);arp(d*.33,2*f);strike(d*.6,f*4.6,.62);break;
      case 'radio': air(0,.085,.49,.65);notes(.013,f,pattern,d*.77/pattern.length,.09,.22,true);air(d*.81,.09,.35,.52);break;
      case 'glass': strike(0,f*1.36,.59,d);arp(.01,f,.25,.034);air(0,d,.21,.7);break;
      case 'ring': arp(0,f,.36);tone(0,d,f*.5,f*.25,.33,.72);break;
      case 'beam': tone(0,d*.47,f*4,f,.35,2);sweep(f,d,pattern[0]);air(0,d,.26,.28,1);break;
      case 'pulse': punch(0,f*.55,d,.75);arp(.02,2*f,.26,.058);tone(.007,d,f*6,f,.41,2);break;
      case 'charge': motor(0,d,f*.6,.26);tone(0,d,f*.5,f*2.5,.36,1.7,.38);arp(.01,f*1.3,.16);break;
      case 'bass': punch(0,f,d,.97);sweep(f*1.9,d,2);tone(.025,d,f*2,f,.5,1.9,1.2);break;
      case 'vinyl': sweep(f,d,1.4);air(0,d,.19,.62,1);arp(.02,f*.5,.18);break;
      case 'wing':
        for(let i=0;i<pattern[0];i++)air(i*d/pattern[0],d/3,.6,.26,2);
        throat(0,f,d,.2);break;
    }
  },peak,.034+d*.095,luminosity(mode));
}
function luminosity(mode){return ['ring','glass','beam','charge'].includes(mode)?.23:.115}
// Short dry transients keep bursts separable. The last two numbers in
// each shot patch tune its metallic resonator and downward pitch envelope.
const patches={
  h1:['shot',102,.185,[797,1130]],h2:['shot',168,.092,[1160,703],.53],
  hacker_rush:['radio',617,.32,[0,-7,2,10,12]],h3_rush:['radio',289,.38,[7,0,0,12]],
  h1_rush:['radio',342,.31,[0,5,12]],h2_rush:['radio',462,.29,[0,0,7,12]],
  h3_lock:['ring',808,.37,[0,7,12]],h3:['shot',61,.61,[1740,2190],.88],
  h3_throw:['clank',889,.21],h3_blast:['blast',63,.55,[435,1160,871]],
  h4_roll:['dash',327,.36],h4:['shot',72,.32,[424,411]],h4_blast:['blast',48,.72,[283,550,740,319]],
  teleport:['whirl',365,.32,[1]],
  hacker:['shot',119,.112,[1895,922],.56],hacker_throw:['radio',718,.34,[12,6,7,0,1]],hacker_emp:['arc',721,.51,[7,-4,0,-8,12,15,6,3]],
  techie:['servo',285,.34],techie_pulse:['beam',369,.49,[2]],techie_blast:['pulse',173,.27,[0,6]],
  mercenary:['scatter',85,.28,[516,801,663,422]],mercenary_deploy:['deploy',149,.66,[0,5,0]],mercenary_turret:['shot',176,.127,[783,441],.51],
  celebrity:['pulse',124,.42,[0,7,12]],celebrity_encore:['ring',440,.71,[0,4,7,12,16]],
  billionaire:['shot',76,.335,[2037,781]],billionaire_call:['radio',523,.51,[0,4,7,12,7]],
  hermit:['wet',362,.28],hermit_cloud:['pop',284,.59],hermit_rage:['snarl',92,.62],hermit_charge:['dash',231,.36],
  ruffian:['arc',532,.196,[7,4,0]],ruffian_drink:['wet',235,.54],ruffian_beam:['beam',149,.68,[5]],
  shinobi:['whirl',869,.19,[3]],shinobi_leap:['dash',620,.33],shinobi_strike:['cut',1080,.39,[3540,2250,1720]],
  gearhead:['whirl',304,.31,[4]],gearhead_deploy:['deploy',202,.74,[12,6,0]],gravity_blast:['bass',63,.58],
  contractor:['shot',92,.253,[1378,1662]],contractor_deploy:['deploy',264,.49,[0,12,0,7]],dog_warn:['radio',590,.32,[0,12,0,12]],dog_blast:['blast',69,.47,[943,352]],
  surge:['arc',341,.147,[0,12,4],.57],surge_charge:['charge',211,.48,[0,7,12]],surge_rocket:['beam',96,.52,[2]],
  brute:['clank',357,.237],brute_frenzy:['snarl',73,.78],
  wretch:['cut',463,.29,[1480,1230,1620]],wretch_dash:['dash',449,.29],wretch_warn:['snarl',208,.33],
  rat_bite:['bite',627,.122],rat_shock:['arc',1027,.29,[0,8,-2,5,14]],
  ferret_swipe:['cut',786,.152,[1646,2600]],ferret_bite:['bite',374,.209],
  cat_claw:['cut',1469,.196,[3050,2990,2750]],cat:['wet',611,.231],
  pigeon:['pop',666,.15],pigeon_flight:['wing',259,.59,[4]],pigeon_drop:['whirl',478,.22,[1],.47],pigeon_blast:['pop',470,.26],
  toad_tongue:['whirl',191,.31,[.84]],toad_burst:['pop',169,.47],
  crab_claw:['clank',866,.145],crab_lock:['charge',339,.36,[0,1,7]],crab_beam:['beam',275,.47,[4],.55],
  moth_dive:['wing',450,.67,[9]],moth_blast:['blast',89,.555,[1393,1670,940]],
  overseer:['shot',56,.423,[488,1186]],overseer_warp:['whirl',199,.62,[1.5]],overseer_return:['pulse',236,.248,[0,3]],
  addict_lock:['ring',719,.31,[7,3,0]],addict_beam:['beam',421,.53,[1]],addict_buff:['glass',339,.76,[0,4,6,9,12,16]],
  mirror:['glass',983,.225,[0,6,12]],mirror_split:['glass',395,.72,[0,7,14,21,24]],mirror_guard:['ring',330,.64,[0,12,0,12]],mirror_reflect:['glass',694,.18,[7,12]],
  lamplighter:['scatter',70,.385,[345,781,880,549,1132]],lamp_flood:['charge',175,.69,[0,3,10,15]],lamp_launch:['whirl',523,.32,[2.5]],
  chemist_spit:['wet',498,.28],chemist_mix:['wet',298,.79],chemist_pressure:['charge',101,.795,[0,6,7,13]],chemist_ring:['pop',302,.67],
  rusher:['scatter',107,.209,[610,1157,472]],rusher_inject:['servo',335,.28],rusher_slide:['dash',155,.44],rusher_dash:['dash',782,.22],rusher_stun:['clank',243,.36],
  seer_orb:['glass',582,.33,[0,7,9]],seer_bolt:['arc',476,.195,[6,7,12]],seer_reveal:['ring',293,.71,[12,7,3,0,-5]],seer_predict:['glass',830,.62,[0,6,0,6]],seer_hit:['pulse',98,.34,[0,6,7]],seer_rapid:['radio',664,.31,[0,3,7,11,14,19]],seer_blind:['snarl',316,.49],
  clipper_wind:['servo',136,.47],clipper_lock:['charge',247,.59,[0,6,12]],clipper_warn:['radio',368,.65,[7,0,7,0,7]],clipper_hot:['dash',118,.71],
  clipper:['shot',154,.091,[899,1195],.45],clipper_charged:['arc',267,.176,[0,4,10],.57],
  inventor_factory:['deploy',121,.671,[7,3,0]],inventor_serum:['wet',425,.494],inventor_reactor:['deploy',77,.85,[0,6,12,18]],
  invention:['arc',822,.164,[0,12,7]],crawler:['clank',498,.169],bulwark:['ring',184,.327,[0,7,14],.46],reactor_wave:['pulse',119,.67,[0,6,10]],reactor_blast:['blast',52,.76,[738,921,450]],
  rampage_slam:['servo',96,.64],rampage_shield:['clank',240,.72],rampage_punch:['charge',116,1.1,[0,3,7,12,15]],rampage_overdrive:['snarl',132,.84],
  rampage_crush:['blast',47,.82,[198,754,351],.94],rampage_hit:['bass',79,.54,[],.88],
  prism_mirror:['glass',466,.75,[0,7,12,19]],prism_bass:['vinyl',171,.49,[7,0]],prism_spotlight:['ring',392,.86,[0,4,7,11]],prism_lasers:['charge',294,.72,[0,3,7,10]],
  prism_vinyl:['vinyl',462,.88,[0,12,7]],prism_pulse:['radio',392,.28,[0,7,12]],prism_blackout:['bass',44,1.15],
  prism_kick:['bass',58,.51,[],.92],prism_flash:['pulse',392,.41,[0,7,12]],prism_ray:['beam',392,.66,[2]],prism_volley:['arc',587,.314,[0,3,7,12]],
  rgb01_bite:['snarl',111,.28],rgb01_mortar:['wing',98,.84,[3]],rgb01_breath:['charge',144,1.46,[0,2,5,8,10]],rgb01_sweep:['cut',271,.64,[925,573]],
  rgb01_dive:['wing',111,.92,[5]],rgb01_nest:['glass',272,.91,[0,5,8,13,17]],rgb01_siphon:['whirl',263,1.4,[3]],
  rgb01_meltdown:['snarl',63,1.03],rgb01_snap:['bite',126,.286],rgb01_impact:['blast',68,.51,[912,526,217]],rgb01_roar:['beam',105,.79,[3]],
  rgb01_crystal:['glass',761,.43,[0,4,8,12]],rgb01_dive_pass:['dash',178,.54],rgb01_drain:['pulse',113,.49,[0,7,10,14]],
  // Gridlock and the armored convoy inherit the streetlight burst. Leave
  // space between its 150 ms shots and keep the existing noise sequence.
  event_vehicle:['shot',88,.128,[617,1372],.66]
};
for(const [id,params] of Object.entries(patches))build(id,...params);
console.log(Object.keys(bank).length,'enemy sounds');


// Audition the complete banks without launching a run. Each phrase is one encounter.
const heard=new Set();
function reel(name,phrases){
  const events=[];
  let cursor=.15;
  for(const phrase of phrases){
    let end=cursor;
    for(const id of phrase.split(' ')){
      heard.add(id);
      const samples=bank[id];
      events.push([Math.round(cursor*rate),samples]);
      end=Math.max(end,cursor+samples.length/rate);
      cursor+=Math.max(.29,samples.length/rate*.64);
    }
    cursor=end+.22;
  }
  const mix=new Float64Array(Math.ceil(cursor*rate));
  for(const [start,samples] of events)
    samples.forEach((v,i)=>mix[start+i]+=v);
  wav('tests/results/'+name+'.wav',mix.map(v=>tanh(v)));
  console.log(name,cursor.toFixed(1),'seconds');
}
reel('enemy_streets',[
  'h1 h1_rush','h2 h2 h2 h2_rush','h3_rush h3_lock h3 h3_throw h3_blast','h4_roll h4 h4_blast',
  'hacker_rush hacker hacker_throw hacker_emp','techie techie_blast techie_pulse','mercenary mercenary_deploy mercenary_turret',
  'celebrity celebrity_encore','billionaire billionaire_call','hermit hermit_cloud hermit_charge hermit_rage',
  'ruffian ruffian_drink ruffian_beam','shinobi shinobi_leap shinobi_strike','gearhead gearhead_deploy gravity_blast',
  'contractor contractor_deploy dog_warn dog_blast','surge surge_charge surge_rocket'
]);
reel('enemy_creatures',[
  'brute_frenzy brute','wretch_warn wretch_dash wretch','rat_bite rat_shock','ferret_swipe ferret_bite',
  'cat cat_claw','pigeon pigeon_flight pigeon_drop pigeon_blast','toad_tongue toad_burst',
  'crab_claw crab_lock crab_beam crab_beam','moth_dive moth_blast'
]);
reel('enemy_specialists',[
  'addict_lock addict_beam addict_buff','overseer_warp overseer_return overseer','mirror_split mirror mirror_guard mirror_reflect',
  'lamplighter lamp_flood lamp_launch','chemist_mix chemist_spit chemist_pressure chemist_ring',
  'rusher_inject rusher_slide rusher rusher_dash rusher_stun','seer_predict seer_hit seer_reveal seer_rapid seer_bolt seer_orb seer_blind',
  'clipper_wind clipper clipper_warn clipper_lock clipper_charged clipper_hot',
  'inventor_factory invention crawler bulwark inventor_serum inventor_reactor reactor_wave reactor_blast','teleport'
]);
reel('enemy_bosses',[
  'rampage_slam rampage_crush','rampage_shield rampage_punch rampage_hit rampage_overdrive',
  'prism_mirror prism_volley prism_pulse','prism_bass prism_kick prism_kick prism_kick',
  'prism_spotlight prism_flash','prism_lasers prism_ray prism_vinyl prism_blackout',
  'rgb01_bite rgb01_snap rgb01_sweep','rgb01_mortar rgb01_impact rgb01_impact rgb01_impact',
  'rgb01_dive rgb01_dive_pass','rgb01_nest rgb01_crystal rgb01_siphon rgb01_drain',
  'rgb01_breath rgb01_roar rgb01_meltdown rgb01_roar',
  'event_vehicle event_vehicle event_vehicle'
]);
if(heard.size!==Object.keys(bank).length)throw Error('Incomplete preview');
