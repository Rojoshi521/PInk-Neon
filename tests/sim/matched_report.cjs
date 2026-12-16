// node tests/sim/matched_report.cjs [--partial]
const fs=require('node:fs'),assert=require('node:assert/strict')
process.chdir('tests/results/matched')
const partial=process.argv.includes('--partial')
const records=[], warnings=[]
const sum=(a,f)=>a.reduce((s,x)=>s+f(x),0)
const total=o=>sum(Object.values(o||{}),v=>v)
const median=(a,f)=>{const v=a.map(f).sort((a,b)=>a-b),n=v.length;return n?(v[(n-1)>>1]+v[n>>1])/2:NaN}
const round=x=>Number.isFinite(x)?Math.round(x*100)/100:''
const groups=(a,f)=>Object.entries(Object.groupBy(a,f))
const count=(a,f)=>a.filter(f).length
const heroes={protagonist:'Gunslinger',photographer:'Snapshot',volt:'Ronin',swarm:'Swarm',highscore:'Highscore',hotwire:'Hotwire'}
const paths={bulletstorm:'Bulletstorm',phantom:'Phantom Trigger',deadeye:'Deadeye',juggernaut:'Juggernaut',meltdown:'Meltdown',tesla:'Tesla',queen:'Hive King',negative:'Negative',jackpot:'Jackpot',dragon:'Dragonheart'}
Object.assign(paths,{oracle:'Oracle',paparazzi:'Paparazzi',shogun:'Shogun',shinobi:'Shinobi',plague:'Plague Doctor',warden:'Warden',glitch:'Glitch',master:'Game Master'})
const variants={Neither:'Neither',Circuit:'Circuit Breaker',Failure:'System Failure',Both:'Both'}
const boss=x=>x.start_round===20?'DJ Prism':'RGB-01'
const label=x=>x.initial.test==='boss'?(x.initial.clock===1440?'24 min':x.initial.factor===1?'12 min':'12 min +50% HP'):x.initial.test==='chip'?variants[x.initial.variant]:paths[x.prestige]
const hero=x=>heroes[x.character]
const cleared=x=>x.result==='cleared',died=x=>x.result==='died',stalled=x=>x.result==='stalled'
const dps=x=>x.damage_dealt/x.combat_elapsed
const ratio=x=>x.health_end/x.entry_hp*100
const actions=x=>Object.keys(x.moves).filter(k=>!['walk','idle','run'].includes(k))
const ultimate=x=>actions(x).includes(x.start_round===20?'blackout':'meltdown')
const raw=[]
const auditDir='../matched_audit/'
const replays=new Map(),checks=[]
if(fs.existsSync(auditDir+'schedule.json')){
 for(const [i,b] of JSON.parse(fs.readFileSync(auditDir+'schedule.json')).entries()){
  const file=auditDir+i+'.jsonl'
  if(partial&&(!fs.existsSync(file)||!fs.statSync(file).size))continue
  assert(!/ERROR:/.test(fs.readFileSync(auditDir+i+'.log','utf8')))
  replays.set(b.original,JSON.parse(fs.readFileSync(file)))
 }
}
const hasRepeat=fs.existsSync('../matched_boss/schedule.json')
const folders=[['../matched_late/',0],['./',hasRepeat?72:0]]
if(hasRepeat)folders.unshift(['../matched_boss/',0])
for(const [dir,skip] of folders){
 const schedule=JSON.parse(fs.readFileSync(dir+'schedule.json'))
 for(const [i,build] of schedule.entries()){
  if(i<skip)continue
  const file=dir+i+'.jsonl'
  if(partial&&(!fs.existsSync(file)||!fs.statSync(file).size))continue
  const x=JSON.parse(fs.readFileSync(file))
  const key=(dir==='./'?'matched':dir.split('/')[1])+'/'+i
  const repeat=replays.get(key)
  if(repeat){
   // Keep the original balance results. Accept updated labels only for exact
   // replays of the damage, shield use, build, elapsed time and outcome.
   const keys=['seed','initial','map_seed','result','hp_lost','damage_dealt','combat_elapsed','entry_hp','health_end','end_shield','kills']
   const same=keys.every(k=>k==='initial'?Object.keys(x.initial).every(f=>JSON.stringify(x.initial[f])===JSON.stringify(repeat.initial[f])):x[k]===repeat[k])
    && JSON.stringify(x.audit.loss)===JSON.stringify(repeat.audit.loss)
    && Math.abs(total(x.audit.shield_sources)-total(repeat.audit.shield_sources))<.0001
    && Math.abs(total(x.audit.breaker_sources)-total(repeat.audit.breaker_sources))<.0001
   checks.push({Original:key,Seed:x.seed,Variant:label(x),'Same outcome':repeat.result===x.result,'Exact metrics':same,
    'Old unknown HP':round(x.audit.sources.Unknown||0),'Replay unknown HP':round(repeat.audit.sources.Unknown||0),
    'Old unknown shield':round(x.audit.shield_sources.Unknown||0),'Replay unknown shield':round(repeat.audit.shield_sources.Unknown||0)})
   if(same){
    for(const k of ['by_kind','sources','hits','shield_sources','breaker_sources','killer'])x.audit[k]=repeat.audit[k]
    x.verified_labels=repeat.run
   }
  }
  const log=fs.readFileSync(dir+i+'.log','utf8')
  if(/WARNING:|ERROR:/.test(log))warnings.push(file)
  assert(!/ERROR:/.test(log),file)
  assert(x.seed===build.seed&&x.run===i&&x.initial.hero===x.character&&x.equipment===build.gear&&x.prestige===build.form&&x.start_round===build.round&&x.audit.rounds[0]?.enemies>0&&x.combat_elapsed>0,file)
  assert.deepEqual(x.chips,build.chips)
  assert(paths[x.prestige]&&hero(x)&&label(x))
  assert.deepEqual(x.gold,build.gold)
  assert.deepEqual(x.augments,build.augs)
  assert(Math.abs(total(x.audit.sources)-x.hp_lost)<.001)
  assert(Math.abs(total(Object.fromEntries(Object.entries(x.audit.by_kind||{}).map(([k,v])=>[k,total(v)])))-x.hp_lost)<.001)
  raw.push(x)
 }
}
const blocks=groups(raw,x=>x.seed)
for(const [seed,a] of blocks){
 const base=a[0],test=base.initial.test
 if(partial&&a.length!==(test==='chip'?4:3))continue
 assert.equal(new Set(a.map(label)).size,test==='chip'?4:3,seed)
 for(const f of [x=>x.character,x=>x.map_seed,x=>x.skill,x=>x.equipment,x=>x.audit.rounds[0].enemies,x=>JSON.stringify(x.augments),x=>JSON.stringify(x.chips.filter(c=>test!=='chip'||!['system_failure','circuit_breaker'].includes(c)))])assert.equal(new Set(a.map(f)).size,1,seed)
 records.push(...a)
}
const [bosses,chips,prestiges]=['boss','chip','path'].map(t=>records.filter(x=>x.initial.test===t))
if(!partial)assert.deepEqual([bosses.length,chips.length,prestiges.length],[108,192,144])
console.log('Validated',bosses.length,chips.length,prestiges.length,'flags',warnings)
const sheets={}
function table(name,rows){
 if(!rows.length)return
 sheets[name]=rows
 const cols=Object.keys(rows[0]),quote=v=>'"'+String(v??'').replaceAll('"','""')+'"'
 fs.writeFileSync(name+'.csv','\ufeff'+[cols,...rows.map(r=>cols.map(k=>r[k]))].map(r=>r.map(quote).join(',')).join('\r\n'))
}
function stats(a){
 const c=a.filter(cleared)
 return {N:a.length,Clears:c.length,Deaths:count(a,died),Stalls:count(a,stalled),'Clear %':round(c.length*100/a.length),
 'Median clear s':round(median(c,x=>x.combat_elapsed)),'Median DPS':round(median(a,dps)),
 'Mean start HP':round(sum(a,x=>x.entry_hp)/a.length),'Mean start shield':round(sum(a,x=>x.entry_shield)/a.length),
 'Median HP left %':round(median(a,ratio)),'Mean HP lost':round(sum(a,x=>x.hp_lost)/a.length),
 'Mean shield spent':round(sum(a,x=>total(x.audit.shield_sources))/a.length),
 'No HP lost':count(a,x=>x.hp_lost===0),'Median kills':median(a,x=>x.kills)}
}
const aggregate=(a,f)=>groups(a,f).map(([k,b])=>({Group:k,...stats(b)}))
const bossRows=(a,f)=>groups(a,f).map(([k,b])=>({Group:k,...stats(b),'Median boss HP':round(median(b,x=>x.boss_start_hp)),
 'No attack observed':count(b,x=>actions(x).length===0),'Ultimate seen':count(b,ultimate),
 'Under 10s':count(b,x=>cleared(x)&&x.combat_elapsed<9.99999)}))
table('Bosses',bossRows(bosses,x=>boss(x)+' / '+label(x)))
table('Boss builds',bossRows(bosses,x=>hero(x)+' / '+boss(x)+' / '+label(x)))
table('Chips',groups(chips,label).map(([k,b])=>({Build:k,...stats(b),'Runs blocking spill':count(b,x=>x.audit.breaker_count>0),
 'Blocks':sum(b,x=>x.audit.breaker_count),'Damage blocked':round(sum(b,x=>total(x.audit.breaker_sources)))})))
table('Chips by hero',aggregate(chips,x=>hero(x)+' / '+label(x)))
table('Prestiges',aggregate(prestiges,x=>hero(x)+' / '+label(x)))
table('Prestige skill',aggregate(prestiges,x=>label(x)+' / '+x.skill))
const pairs=[]
function compare(a,left,right,group){
 const rows=groups(a,x=>x.seed).map(([,b])=>[b.find(x=>label(x)===left),b.find(x=>label(x)===right)]).filter(([l,r])=>l&&r)
 if(!rows.length)return
 const resolved=rows.filter(p=>p.every(x=>cleared(x)||died(x)))
 const both=rows.filter(p=>p.every(cleared))
 const delta=(pairs,f)=>round(median(pairs,([l,r])=>f(l)-f(r)))
 const better=count(resolved,([l,r])=>cleared(l)&&!cleared(r)),worse=count(resolved,([l,r])=>!cleared(l)&&cleared(r))
 const n=better+worse
 let p=0,choose=1
 for(let k=0;k<=Math.min(better,worse);k++){p+=choose;choose*=((n-k)/(k+1))}
 pairs.push({Group:group,Left:left,Right:right,Pairs:rows.length,Resolved:resolved.length,'Left only cleared':better,'Right only cleared':worse,'Both cleared':both.length,'Both died':resolved.length-better-worse-both.length,
 'Clear test p':Number(Math.min(1,2*p/2**n).toPrecision(4)),
 'Median DPS diff':delta(resolved,dps),'Median HP left diff pp':delta(resolved,ratio),'Median time diff s':delta(both,x=>x.combat_elapsed),
 'Median paired time change %':round(median(both,([l,r])=>100*(l.combat_elapsed/r.combat_elapsed-1)))})
}
for(const [k,g] of groups(bosses,boss))for(const l of ['24 min','12 min +50% HP'])compare(g,l,'12 min',k)
for(const [l,r] of [['Circuit Breaker','Neither'],['System Failure','Neither'],['Both','System Failure'],['Circuit Breaker','System Failure']])compare(chips,l,r,'Chips')
for(const [l,r] of [['Bulletstorm','Deadeye'],['Bulletstorm','Phantom Trigger'],['Juggernaut','Meltdown'],['Juggernaut','Tesla']])compare(prestiges,l,r,'Prestige')
table('Paired differences',pairs)
const sources={}
for(const x of records){
 const by=x.audit.by_kind||{}
 for(const [kind,hits] of Object.entries(by))for(const [name,amount] of Object.entries(hits)){
  const k=name+' / '+kind
  const row=sources[k]??={Source:name,Type:kind,HP:0,Incidents:0,Deaths:0}
  row.HP+=amount;row.Incidents++;row.Deaths+=Number(died(x)&&x.audit.killer===name&&x.audit.cause===kind)
 }
}
table('Damage',Object.values(sources).sort((a,b)=>b.HP-a.HP).map(x=>({...x,HP:round(x.HP)})))
table('Tracking checks',checks)
table('Trials',records.map(x=>({Test:x.initial.test,Seed:x.seed,Hero:hero(x),Prestige:paths[x.prestige],Variant:label(x),Skill:x.skill,Round:x.start_round,Result:x.result,Seconds:round(x.combat_elapsed),DPS:round(dps(x)),Kills:x.kills,'HP left %':round(ratio(x)),'Start HP':x.entry_hp,'Start shield':x.entry_shield,'HP lost':round(x.hp_lost),'Shield spent':round(total(x.audit.shield_sources)),Blocks:x.audit.breaker_count,'Damage blocked':round(total(x.audit.breaker_sources)),Killer:died(x)?x.audit.killer:'',Cause:died(x)?x.audit.cause:'','Boss HP':round(x.boss_start_hp),Moves:actions(x).join(' / '),Transcendent:x.transcendent,Map:x.map_seed,Enemies:x.audit.rounds[0].enemies,Equipment:x.equipment,Augments:x.augments.join(' / '),Chips:x.chips.join(' / '),Gold:x.gold.join(' / '),'Build source':x.initial.source})))
fs.writeFileSync('results.jsonl',records.map(x=>JSON.stringify(x)+'\n').join(''))
fs.writeFileSync('tables.json',JSON.stringify(sheets))
console.log('HP lost',round(sum(records,x=>x.hp_lost)),'unknown',round(sum(records,x=>x.audit.sources.Unknown||0)),'unknown kills',count(records,x=>died(x)&&x.audit.killer==='Unknown'))
if(!partial) require('./matched_html.cjs')(sheets)
