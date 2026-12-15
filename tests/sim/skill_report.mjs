// node tests/sim/skill_report.mjs tests/results/skill96 [--partial]
import fs from 'node:fs'
import path from 'node:path'
import assert from 'node:assert/strict'
const dir=process.argv[2]||'tests/results/skill96'
const read=name=>fs.readFileSync(path.join(dir,name),'utf8').replace(/^\uFEFF/,'')
const write=(name,data)=>fs.writeFileSync(path.join(dir,name),data)
const heroes={protagonist:'Gunslinger',photographer:'Snapshot',volt:'Ronin',swarm:'Swarm',hotwire:'Hotwire',highscore:'Highscore'}
const tiers=['Beginner','Average','Advanced','Expert']
const first=[], logs=[], runs=[]
const raw=[]
for(let i=0;i<96;i++){
 if(!fs.existsSync(path.join(dir,i+'.jsonl'))||!read(i+'.jsonl').trim())continue
 const redo=path.join(dir,'..','recheck',String(i))
 const replayed=fs.existsSync(redo+'.jsonl')&&fs.statSync(redo+'.jsonl').size>0
 const a=JSON.parse(replayed?fs.readFileSync(redo+'.jsonl','utf8'):read(i+'.jsonl'))
 const log=replayed?fs.readFileSync(redo+'.log','utf8'):read(i+'.log')
 if(replayed){
  const original=JSON.parse(read(i+'.jsonl'))
  assert.match(read(i+'.log'),/SCRIPT ERROR|^ERROR:/m)
  for(const key of ['seed','character','skill','first_aug','equipment','map_seed'])assert.equal(original[key],a[key])
 }
 if(/SCRIPT ERROR|^ERROR:/m.test(log)) logs.push(i)
 const name=heroes[a.character], slot=i%4
 assert.equal(a.run,i)
 assert.equal(name,Object.values(heroes)[Math.floor(i/16)])
 assert.equal(a.skill,tiers[Math.floor(i/4)%4])
 assert.equal(a.seed,6100+slot)
 assert.equal(a.start_round,1)
 assert.ok(['won','died','timeout','stalled'].includes(a.result))
 const pair=[a.equipment,a.first_aug,a.map_seed,a.pieces[0]]
 const key=Math.floor(i/16)*4+slot
 if(first[key]) assert.deepEqual(first[key],pair)
 first[key]=pair
 const reached=a.round_reached
 const clear=a.rounds_cleared+(['timeout','stalled'].includes(a.result) && [2,3].includes(a.stall_phase) ? 1:0)
 const id=i+1
 const stalled=['timeout','stalled'].includes(a.result)
 const phase=['Setup','Combat','Chest','Picker','Won'][a.stall_phase]
 const r={id,rerun:replayed?"Yes":"No",character:name,skill:a.skill,seed:a.seed,result:a.result,interruption:stalled?phase:"",enemies_left:stalled?a.stall_info.length:"",cleared:clear,reached,kills:a.kills,first_three_s:a.audit.rounds.find(w=>w.r===4)?.t??"",combat_s:a.combat,damage:a.damage_dealt,dps:a.damage_dealt/Math.max(a.combat,.001),hp_lost:a.hp_lost,casts:a.abilities_used,dashes:a.dashes,synergies:a.unlocks,chips:a.chips.length,legendary:a.gold.length,equipment:a.names[a.equipment],starter:a.names[a.first_aug],killer:a.result==='died'?a.audit.killer:'',cause:a.result==='died'?a.audit.cause:'',scrap:a.scrap,game_s:a.game_seconds,augments:a.augments.map(k=>a.names[k]).join(' / '),chip_ids:a.chips.join(' / '),gold_ids:a.gold.join(' / '),map_seed:a.map_seed}
 for(const k in r)if(typeof r[k]==='number')assert.ok(Number.isFinite(r[k]),k)
 runs.push(r)
 raw.push(a)
}
const partial=process.argv.includes('--partial')
if(!partial){assert.equal(runs.length,96);assert.deepEqual(logs,[]);assert.equal(new Set(runs.map(x=>[x.character,x.skill,x.seed].join('/'))).size,96)}
function summarize(xs){
 const sum=k=>xs.reduce((s,x)=>s+x[k],0)
 const mean=k=>sum(k)/xs.length
 const count=(key,value)=>xs.filter(x=>x[key]===value).length
 const result={runs:xs.length,won:count('result','won'),died:count('result','died'),stalled:count('result','stalled'),timeout:count('result','timeout'),best_clear:Math.max(...xs.map(x=>x.cleared)),total_kills:sum('kills'),total_combat_s:sum('combat_s'),total_damage:sum('damage'),pooled_dps:sum('damage')/sum('combat_s')}
 const early=xs.map(x=>x.first_three_s).filter(Number.isFinite).sort((a,b)=>a-b)
 result.completed_first_three=early.length
 result.median_first_three_s=early.length?(early[Math.floor((early.length-1)/2)]+early[Math.floor(early.length/2)])/2:""
 for(const n of [5,10,20,30]){
  result['reached_'+n]=xs.filter(x=>x.reached>=n).length
  result['cleared_'+n]=xs.filter(x=>x.cleared>=n).length
 }
 for(const k of ['cleared','reached','kills','combat_s','damage','dps','hp_lost','casts','dashes','synergies','chips']) result['avg_'+k]=mean(k)
 return result
}
const groups=[]
for(const character of ['All',...Object.values(heroes)])for(const skill of ['All',...tiers]){
 const xs=runs.filter(x=>(character==='All'||x.character===character)&&(skill==='All'||x.skill===skill))
 if(xs.length)groups.push({character,skill,...summarize(xs)})
}
const format=v=>typeof v==='number'?Math.round(v*100)/100:'"'+String(v).replaceAll('"','""')+'"'
function csv(name,xs){
 const keys=Object.keys(xs[0])
 write(name,[keys.join(','),...xs.map(x=>keys.map(k=>format(x[k])).join(','))].join('\r\n')+'\r\n')
}
console.log('Rows',runs.length,'errors',logs)
console.table(groups.filter(x=>x.character==='All'||x.skill==='All').map(g=>[g.character,g.skill,g.runs,g.died,g.stalled,g.timeout,g.won,format(g.avg_cleared),format(g.avg_kills),format(g.pooled_dps),g.cleared_10,g.cleared_20]))
if(!partial){
 csv('Runs.csv',runs)
 csv('Summary.csv',groups)
 write('Raw.jsonl',raw.map(a=>JSON.stringify(a)).join('\n')+'\n')
 csv('Rounds.csv',raw.flatMap(a=>a.audit.rounds.map((x,i)=>({
  id:a.run+1,character:heroes[a.character],skill:a.skill,seed:a.seed,round:x.r,
  hp_start:x.hp,combat_start_s:x.t,combat_s:(a.audit.rounds[i+1]?.t??a.combat)-x.t,
  kills:(a.audit.rounds[i+1]?.kills??a.kills)-x.kills,augments:x.augs.join(' / '),chips:x.chips.join(' / '),
  result:x.r<=runs[a.run].cleared?'cleared':a.result
 }))))
 const template=fs.readFileSync(new URL('./skill_report.html',import.meta.url),'utf8')
 write('Pink-Neon.html',template.replace('/*DATA*/',JSON.stringify(runs).replaceAll('<','\\u003c')))
}
