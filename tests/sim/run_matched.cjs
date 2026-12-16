// From project root, run node tests/sim/run_matched.cjs <Godot console path>
// once each with no switch, --late, and optionally --audit after fixing sources.
// --boss-only regenerates the 12-minute set separately for validation.
const fs=require('node:fs'),cp=require('node:child_process'),path=require('node:path'),os=require('node:os')
const late=process.argv.includes('--late')
const bosses=late||process.argv.includes('--boss-only')
const audit=process.argv.includes('--audit')
const out=audit?'tests/results/matched_audit/':late?'tests/results/matched_late/':bosses?'tests/results/matched_boss/':'tests/results/matched/',exe=process.argv[2]||'godot'
fs.mkdirSync(out,{recursive:true})
const data=fs.readFileSync('tests/results/mix500/runs.jsonl','utf8').trim().split(/\r?\n/).map(JSON.parse)
const heroes=Array.from(new Set(data.map(x=>x.character)))
const schedule=[]
for(const [h,hero] of heroes.entries()){
 const runs=data.filter(x=>x.character===hero&&x.start_round===11)
 const top=runs.filter(x=>x.result==='won').sort((x,y)=>y.damage_dealt/y.combat_elapsed-x.damage_dealt/x.combat_elapsed)[0]
 const kit=top.audit.rounds.at(-1)
 for(const round of [20,30])for(const rank of [1,2,3])for(const factor of (late?[1]:[1,1.5])){
  schedule.push({test:'boss',seed:92000+100*h+round+rank,round,rank,factor,hero,clock:late?1440:720,source:top.seed,
   gear:top.equipment,augs:kit.augs,chips:kit.chips,gold:top.gold,form:top.prestige})
 }
 const pool=Object.keys(top.catalog).filter(k=>top.catalog[k][1]!=='corrupted'&&k!=='circuit_breaker')
 function base(i,seed){
  const r=runs[i],chips=r.initial.chips.filter(k=>pool.includes(k))
  for(let j=0;chips.length<12;j++){
   const id=pool[(seed+j)%pool.length]
   if(!chips.includes(id))chips.push(id)
  }
  return {hero,seed,round:11,factor:1,source:r.seed,clock:240,rank:i%4,form:r.initial.form,
    gear:r.equipment,augs:r.initial.augs,chips,gold:[]}
 }
 for(let i=0;i<8;i++){
  const b=base(i,93000+h*100+i)
  for(const [variant,add] of Object.entries({Neither:[],Circuit:['circuit_breaker'],Failure:['system_failure'],Both:['circuit_breaker','system_failure']}))
   schedule.push({...b,test:'chip',variant,chips:b.chips.concat(add)})
 }
 if(['protagonist','hotwire'].includes(hero)){
  const forms=Array.from(new Set(runs.map(x=>x.initial.form)))
  for(let i=0;i<24;i++){
   const b=base(i,94000+h*100+i)
   for(const form of forms)schedule.push({...b,test:'path',form})
  }
 }
}
schedule.sort((a,b)=>a.test.localeCompare(b.test))
if(bosses)schedule.splice(schedule.findIndex(x=>x.test!=='boss'))
if(audit){
 schedule.length=0
 for(const folder of ['matched_boss','matched_late','matched']){
  const dir='tests/results/'+folder+'/'
  if(!fs.existsSync(dir+'schedule.json'))continue
  for(const [i,build] of JSON.parse(fs.readFileSync(dir+'schedule.json')).entries()){
   if(folder==='matched'&&i<72&&fs.existsSync('tests/results/matched_boss/schedule.json'))continue
   const file=dir+i+'.jsonl'
   if(!fs.existsSync(file)||!fs.statSync(file).size)continue
   const r=JSON.parse(fs.readFileSync(file))
   if(r.audit.sources.Unknown||r.audit.shield_sources.Unknown||r.audit.breaker_sources.Unknown)
    schedule.push({...build,original:folder+'/'+i})
  }
 }
}
fs.writeFileSync(out+'schedule.json',JSON.stringify(schedule))
const queue=schedule.map((_,i)=>i).filter(i=>!fs.existsSync(out+i+'.jsonl')||!fs.statSync(out+i+'.jsonl').size)
let live=0,failed=0,done=0
function pump(){
 if(live<(bosses||audit?2:5)&&queue.length&&failed<3&&(os.freemem()>1300e6||live===0)){
  const i=queue.shift(),build=schedule[i],stem=out+i
  live++
  const env=Object.fromEntries(Object.entries(process.env).filter(([k])=>!k.startsWith('SIM_')))
  const child=cp.spawn(exe,['--headless','--audio-driver','Dummy','--fixed-fps','60','--disable-render-loop','--path','.','--log-file',path.resolve(stem+'.log'),'--script','res://tests/sim/sim_runs.gd'],{windowsHide:true,stdio:'ignore',env:{...env,SIM_BALANCE:'1',SIM_FOCUS:'matched',SIM_SEED:String(build.seed-i),SIM_RUNS:'1',SIM_START:String(i),SIM_OUT:'res://'+stem+'.jsonl',SIM_BUILD:JSON.stringify(build)}})
  const timer=setTimeout(()=>child.kill(),180000)
  child.on('close',code=>{
   clearTimeout(timer);live--
   try{
    const r=JSON.parse(fs.readFileSync(stem+'.jsonl','utf8'))
    if(code||r.seed!==build.seed||r.run!==i||!r.initial||!['cleared','died','stalled','timeout'].includes(r.result)||/ERROR:/.test(fs.readFileSync(stem+'.log','utf8')))throw Error()
    done++
   }catch{failed++;console.log('failed',i)}
   pump()
  })
 }
 if(!live&&(!queue.length||failed>=3)){clearInterval(loop);console.log({done,failed,left:queue.length});process.exitCode=Number(failed>0)}
}
const loop=setInterval(pump,1500);pump()
