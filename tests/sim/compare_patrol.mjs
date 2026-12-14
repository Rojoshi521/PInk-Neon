// First run balance_report.mjs on each of the two result directories.
// node tests/sim/compare_patrol.mjs [before-dir] [after-dir]
import fs from 'node:fs'
import path from 'node:path'
import assert from 'node:assert/strict'
import {fileURLToPath} from 'node:url'
const before=process.argv[2]||'tests/results/balance500'
const after=process.argv[3]||'tests/results/patrol500'
const read=(dir,file)=>fs.readFileSync(path.join(dir,file),'utf8')
const out=(file,s)=>fs.writeFileSync(path.join(after,file),s)
const reports=[before,after].map(dir=>JSON.parse(read(dir,'statistics.json')))
const [a,b]=reports.map(r=>r.summary)
const [old,fresh]=[before,after].map(dir=>read(dir,'runs.jsonl').trim().split(/\r?\n/).map(JSON.parse))
const n=fresh.length
assert.equal(n,500)
assert.equal(old.length,n)
const pairs=fresh.map((y,id)=>{
 const x=old[id]
 assert.equal(y.run,id)
 assert.equal(y.seed,id+73100)
 assert.equal(y.exploration_enabled,true)
 for (const k of ['run','seed','character','weapon','equipment','first_aug','start_round'])assert.equal(x[k],y[k],k+' mismatch at '+id)
 return [x,y]
})
const total=(xs,f)=>xs.reduce((s,x)=>s+f(x),0)
const count=(xs,f)=>xs.filter(f).length
const pct=(k,d)=>d?100*k/d:null
const round=v=>typeof v==='number'?Number(v.toFixed(2)):v
const dif=(x,y)=>x==null||y==null?null:y-x
const outcomes=['stalled','died','timeout','won']
const stalled=x=>x.result==='stalled'
const ended=(x,result)=>x.result===result
const get=(side,key)=>reports[side].tables[key].data
for(const [side,r] of reports.entries()){
 const {summary:s}=r
 assert.equal(s.stalls+s.d+s.wins+s.timeouts,n)
 for(const [t,k,value] of [['Characters','Runs',n],['Equipment','Runs',n],['Starting augments','Runs',n],['Fights','Kills',s.kills],['Rounds','Entered',s.fights],['Rounds','Deaths',s.d],['Enemies','Player deaths',s.d],['Enemies','Defeated',s.kills],['Special terrain','Used',s.used],['Special terrain','Placed',s.placed],['Runs','Casts',s.casts]]){
  assert.equal(total(get(side,t),r=>r[k]||0),value,t+' '+k)
 }
}
const tables={}
function table(key,note,rows){
 tables[key]={note,data:rows.map(row=>Object.fromEntries(Object.entries(row).map(([k,v])=>[k,round(v??null)])))}
}
function overview(label,x,y){return {Metric:label,Before:x,Patrol:y,Change:dif(x,y)}}
const byPhase=(rows,phase)=>count(rows,x=>stalled(x)&&x.stall_phase===phase)
const perFight=reports.map(r=>pct(r.summary.stalls,r.summary.fights))
// Every nonfinal victory yields a chest. Choosing a chip advances round_num.
const chestEntries=[old,fresh].map(xs=>total(xs,x=>x.round_reached-1+Number(x.stall_phase===2)))
const weighted=reports.map(r=>total(r.tables.Rounds.data.slice(0,10),y=>y.Entered?y.Stalls/y.Entered:0)*10)
const oldOnly=count(pairs,([x,y])=>stalled(x)&&!stalled(y))
const newOnly=count(pairs,([x,y])=>!stalled(x)&&stalled(y))
const both=a.stalls-oldOnly
const change=(newOnly-oldOnly)/n
const margin=1.96*Math.sqrt(((newOnly+oldOnly)/n-change**2)/(n-1))
const interval=[change-margin,change+margin].map(v=>round(v*100))
const note='Change is patrol minus baseline. Rate changes use percentage points. The paired stall-rate difference has an approximate 95% interval of '+interval[0]+' to '+interval[1]+' points across these seeds. Bot behavior and the 25-minute cap limit generalization.'
table('Overview',note,[
 overview('Stalls',a.stalls,b.stalls),
 overview('Stalls per 100 starts',a.stalls/5,b.stalls/5),
 overview('Combat stalls',byPhase(old,1),byPhase(fresh,1)),
 overview('Chest stalls',byPhase(old,2),byPhase(fresh,2)),
 overview('Chest phases reached',...chestEntries),
 overview('Chest stalls per 100 chest phases',pct(byPhase(old,2),chestEntries[0]),pct(byPhase(fresh,2),chestEntries[1])),
 overview('Combat stalls per 100 fight entries',pct(byPhase(old,1),a.fights),pct(byPhase(fresh,1),b.fights)),
 overview('All stalls per 100 fight entries',...perFight),
 overview('Mean stall % across rounds 1–10',...weighted),
 overview('Deaths',a.d,b.d),overview('Deaths per 100 starts',a.d/5,b.d/5),
 overview('Timeouts',a.timeouts,b.timeouts),overview('Wins',a.wins,b.wins),
 ...[6,10,20,30].map(i=>overview('Reached round '+i,...reports.map(r=>r.tables.Rounds.data[i-1].Entered))),
 overview('Median round of death',a.median,b.median),overview('Median combat seconds at death',a.medtime,b.medtime),
 overview('Mean rounds cleared',...[old,fresh].map(xs=>total(xs,x=>x.rounds_cleared)/n)),
 overview('Fights entered',a.fights,b.fights),overview('Combat hours',a.m/60,b.m/60),
 overview('Enemy spawns',a.spawns,b.spawns),overview('Enemies defeated',a.kills,b.kills),
 overview('Kills / combat minute',a.kills/a.m,b.kills/b.m),overview('Player-credited kills',a.credited,b.credited),
 overview('Deaths without named attacker',a.unknown,b.unknown),overview('HP lost',a.lost,b.lost),
 overview('Outgoing damage',a.damage,b.damage),overview('Dashes',a.dash,b.dash),overview('Charges spent',a.casts,b.casts),
 overview('Special stations placed',a.placed,b.placed),overview('Menus opened',a.visits,b.visits),
 overview('Station uses',a.used,b.used),overview('Stations used %',pct(a.used,a.placed),pct(b.used,b.placed)),overview('Runs with a station use',a.using,b.using)
])
table('Outcomes','Follow the same seed across both batches. A prior stall that now ends in death means combat resolved, possibly in an earlier round. Compare individual routes in Matched runs.',outcomes.map(k=>{
 const c=pairs.filter(([x])=>ended(x,k))
 return {'Before':k,Starts:c.length,...Object.fromEntries(outcomes.map(v=>['Now '+v,count(c,([,y])=>ended(y,v))])),
 'Went further':count(c,([x,y])=>y.rounds_cleared>x.rounds_cleared),'Same progress':count(c,([x,y])=>y.rounds_cleared===x.rounds_cleared),'Earlier end':count(c,([x,y])=>y.rounds_cleared<x.rounds_cleared)}
}))
const heroes={protagonist:'Gunslinger',photographer:'Snapshot',volt:'Ronin'}
table('Stall pairs','New stalls occurred on seeds that did not stall before. A repeated stall can be in a different round. The two columns for clearing and dying before the original obstacle count previously stalled seeds only.',Object.entries({All:pairs,...Object.groupBy(pairs,([x])=>heroes[x.character])}).map(([Character,g])=>({
 Character,Starts:g.length,'Old stalls':count(g,([x])=>stalled(x)),'New total':count(g,([,y])=>stalled(y)),
 'Repeated':count(g,([x,y])=>stalled(x)&&stalled(y)),'No longer stalled':count(g,([x,y])=>stalled(x)&&!stalled(y)),
 'New stalls':count(g,([x,y])=>!stalled(x)&&stalled(y)),'Never stalled':count(g,([x,y])=>!stalled(x)&&!stalled(y)),
 'Cleared old stall round':count(g,([x,y])=>stalled(x)&&y.rounds_cleared>=x.round_reached),
 'Died earlier':count(g,([x,y])=>stalled(x)&&y.result==='died'&&y.round_reached<x.round_reached),
 'Died same round':count(g,([x,y])=>stalled(x)&&y.result==='died'&&y.round_reached===x.round_reached)
})))
const stallMetrics=reports.map(r=>{
 const all=r.tables.Stalls.data, combat=all.filter(y=>y.Phase==='Fight')
 const median=a=>a.length?a.sort((x,y)=>x-y)[Math.round(.5*(a.length-1))]:null
 return {'All stalls':all.length,'Combat stalls':combat.length,'Chest stalls':count(all,y=>y.Phase==='Chest'),'Combat stalls with all enemies on 2D paths':count(combat,y=>y.Remaining&&y.Remaining===y['With path']),'Combat stalls beyond 1,100 px':count(combat,y=>y['Nearest px']>1100),'Combat stalls with one enemy left':count(combat,y=>y.Remaining===1),'Median distance to nearest enemy (px)':median(combat.map(y=>y['Nearest px']).filter(Number.isFinite)),'Median enemies left':median(combat.map(y=>y.Remaining)),'Median stall round':median(all.map(y=>y.Round))}
})
table('Stall details','Distances use enemy positions at the cutoff. The bot searches for a clear shot within 1,100 pixels. The 2D check cannot confirm a traversable path across heights.',Object.keys(stallMetrics[0]).map(k=>overview(k,stallMetrics[0][k],stallMetrics[1][k])))
function compare(k,id,cols,note='',title=k){
 const keys=id.split('|')
 const index=r=>keys.map(key=>r[key]).join('|')
 const [u,v]=reports.map(rep=>new Map(rep.tables[k].data.map(r=>[index(r),r])))
 const data=[...new Set([...v.keys(),...u.keys()])].map(key=>{
  const x=u.get(key),y=v.get(key)
  const obj=Object.fromEntries(keys.map(h=>[h,(x||y)[h]]))
  for(const c of cols){
   obj['Old '+c]=x?.[c];obj['New '+c]=y?.[c]
   if(typeof x?.[c]==='number'||typeof y?.[c]==='number'||x?.[c]==null||y?.[c]==null)obj['Change '+c]=dif(x?.[c],y?.[c])
  }
  return obj
 })
 // Ensure rows for unobserved enemies and rounds have the same schema.
 const fields=[...new Set(data.flatMap(r=>Object.keys(r)))]
 table(title,(note||reports[1].tables[k].note)+' Changes in rates use percentage points.',data.map(obj=>Object.fromEntries(fields.map(f=>[f,obj[f]]))))
}
const progress=['Runs','Stalls','Stall %','Deaths','Death %','Avg clears','R6 %','R10 %','Median death round','Median death sec','Kills/min','Damage/sec','HP lost/min','Stations used']
compare('Characters','Character',progress)
compare('Weapons','Weapon',progress)
compare('Rounds','Round',['Entered','Stalls','Deaths','Death %','Median combat sec','Avg kills','Median entry HP','Next fight'])
compare('Character by round','Character|Round',['Entered','Deaths','Death %','Stalls','Median combat sec'])
compare('Death timing','Minute starting',['Remaining','Deaths','Stalls','Death %'])
compare('Stall exposure','Layout',['Entries','Stalls','Stall %','Deaths','Death %','Avg round'])
for(const [k,id] of [['Equipment','Equipment'],['Starting augments','Starting augment']])compare(k,id,['Runs','Δ clears','Avg clears','Adjusted p','Stalls','Death %','R10 %','Used %','Casts/start','Kills/min'])
compare('Enemies','Enemy',['Player deaths','Deaths/100 spawns','Spawns','Defeated','Player credited','HP removed','HP/spawn','At stalls'])
compare('Special terrain','Station',['Used','Placed','Used/placed %','Opened','Runs used','Net scrap spent'])
compare('Damage types','Type',['HP lost','HP share %','Deaths','Runs hit'])
compare('Final hits','Source',['Deaths','Share %','Median round'])
compare('All augments','Augment',['Runs','Total casts','Fight entries','Death %','Δ pp','Kills/min'])
compare('Chips','Chip',['Runs','Fight entries','Death %','Δ pp','Kills/min'])
compare('Map choices','Layout',['Entries','Deaths','Stalls','Death %','Median sec'])
table('Matched runs','Compare identical starting seeds and loadouts. Matches count shared cells at the same history index, including the opening cell. Paths, choices and combat can diverge after the start.',pairs.map(([x,y],i)=>{
 const r=get(0,'Runs')[i]
 return {Seed:x.seed,Character:r.Character,Weapon:r.Weapon,Equipment:r.Equipment,Augment:r['Starting augment'],'Old outcome':x.result,'New outcome':y.result,'Old round':x.round_reached,'New round':y.round_reached,'Change clears':y.rounds_cleared-x.rounds_cleared,'Old kills':x.kills,'New kills':y.kills,'Old combat sec':x.combat,'New combat sec':y.combat,'Old killer':x.result==='died'?x.audit.killer:'','New killer':y.result==='died'?y.audit.killer:'','Old uses':total(x.audit.actions,z=>+z[3]),'New uses':total(y.audit.actions,z=>+z[3]),'Cell matches':count(x.pieces,(p,j)=>JSON.stringify(p.cells)===JSON.stringify(y.pieces[j]?.cells))}
}))
const stalledRounds=reports.map(r=>r.tables.Rounds.data.map(row=>{
 const cases=r.tables.Stalls.data.filter(x=>x.Round===row.Round)
 return {...row,combat:count(cases,x=>x.Phase==='Fight'),chest:count(cases,x=>x.Phase==='Chest')}
}))
table('Stalls by round','Combat rates use the number of fight entries that round. Chest counts include any stall in the reward phase, including unfinished station encounters. Late-round samples are small.',stalledRounds[0].map((x,i)=>{
 const y=stalledRounds[1][i]
 return {Round:i+1,'Before entrants':x.Entered,'Patrol entrants':y.Entered,'Before combat stalls':x.combat,'Patrol combat stalls':y.combat,'Before combat %':pct(x.combat,x.Entered),'Patrol combat %':pct(y.combat,y.Entered),'Before chest stalls':x.chest,'Patrol chest stalls':y.chest}
}))
const comp={oldOnly,newOnly,both,interval,tables}
out('comparison.json',JSON.stringify(comp))
const dir=path.join(after,'comparison')
fs.mkdirSync(dir,{recursive:true})
const csv=x=>'"'+String(x??'').replaceAll('"','""')+'"'
for(const [key,{data}] of Object.entries(tables)){
 const keys=Object.keys(data[0])
 fs.writeFileSync(path.join(dir,key+'.csv'),'\ufeff'+[keys,...data.map(r=>keys.map(k=>r[k]))].map(row=>row.map(csv).join(',')).join('\r\n')+'\r\n')
}
const html=fs.readFileSync(fileURLToPath(new URL('balance_template.html',import.meta.url)),'utf8')
out('Exploration comparison.html',html.replace('/*DATA*/',()=>JSON.stringify({...reports[1],previous:reports[0],comparison:comp}).replaceAll('<','\\u003c')))
console.log({oldOnly,newOnly,both,interval,tables:Object.keys(tables).length})

