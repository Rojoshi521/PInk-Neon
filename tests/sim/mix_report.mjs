// node tests/sim/mix_report.mjs tests/results/mix500 [--partial]
import fs from 'node:fs'
import assert from 'node:assert/strict'
process.chdir(process.argv[2] || 'tests/results/mix500')
const partial=process.argv.includes('--partial')
const heroes={protagonist:'Gunslinger',photographer:'Snapshot',volt:'Ronin',swarm:'Swarm',hotwire:'Hotwire',highscore:'Highscore'}
const paths={deadeye:'Deadeye',bulletstorm:'Bulletstorm',phantom:'Phantom Trigger',oracle:'Oracle',paparazzi:'Paparazzi',negative:'Negative',shogun:'Shogun',shinobi:'Shinobi',dragon:'Dragonheart',queen:'Hive King',plague:'Plague Doctor',warden:'Warden',meltdown:'Meltdown',juggernaut:'Juggernaut',tesla:'Tesla',jackpot:'Jackpot',glitch:'Glitch',master:'Game Master'}
const data=[],errors=[]
for(let i=0;i<500;i++){
 const file=i+'.jsonl'
 if(partial&&(!fs.existsSync(file)||!fs.statSync(file).size))continue
 const x=JSON.parse(fs.readFileSync(file,'utf8'))
 assert(x.run===i&&x.seed===85200+i&&x.start_round===(i<140?1:11)&&['died','stalled','won','timeout'].includes(x.result),file)
 assert(x.initial.augs.length===(i<140?1:3)&&new Set(x.initial.chips).size===(i<140?0:12))
 data.push(x)
 for(const line of fs.readFileSync(i+'.log','utf8').split(/\r?\n/)){
  if(/ERROR:|WARNING:|crash|Assertion failed/i.test(line))errors.push({run:i,seed:x.seed,message:line})
 }
}
fs.writeFileSync('runs.jsonl',data.map(x=>JSON.stringify(x)+'\n').join(''))
const {catalog,names}=data[0]
const round=n=>Number.isFinite(n)?Math.round(n*100)/100:''
const sum=(a,f)=>a.reduce((s,x)=>s+f(x),0)
const mean=(a,f)=>sum(a,f)/a.length
const distinct=a=>[...new Set(a)]
const groups=(a,f)=>[...Map.groupBy(a,f)]
const count=(a,f)=>a.filter(f).length
const q=(a,f,p=.5)=>{const v=a.map(f).sort((x,y)=>x-y),k=(v.length-1)*p,l=Math.floor(k);return round(v[l]+(k-l)*((v[l+1]??v[l])-v[l]))}
const pct=(a,f)=>round(count(a,f)*100/a.length)
const cleared=x=>x.rounds_cleared
const dps=x=>x.damage_dealt/x.combat_elapsed
const death=x=>x.result==='died',stall=x=>x.result==='stalled',win=x=>x.result==='won'
const hero=x=>heroes[x.character],path=x=>paths[x.initial.form]||'',form=x=>x.initial.trans?'Transcendent':path(x)?'Standard':'Base'
const start=x=>'R'+x.start_round,skill=x=>x.skill
const early=data.filter(x=>x.start_round===1),mid=data.filter(x=>x.start_round===11)
const gear=distinct(data.map(x=>x.equipment)),augs=distinct(data.flatMap(x=>x.initial.augs)),chips=distinct(mid.flatMap(x=>x.initial.chips))
const openPairs=distinct(early.map(x=>x.first_aug+' '+x.equipment)).length
const sets=distinct(mid.map(x=>[path(x),form(x),...x.initial.augs.toSorted()].join(' '))).length
if(!partial){
 assert.deepEqual([early.length,mid.length,gear.length,augs.length,chips.length,openPairs,sets],[140,360,18,30,70,84,360])
 for(const name of Object.values(paths)){
  const a=mid.filter(x=>path(x)===name)
  assert(a.length===20&&count(a,x=>x.initial.trans)===10&&[0,1,2,3].every(k=>count(a,x=>x.initial.rank===k)===5))
 }
}
const tables=[]
function table(title,note,rows){
 if(!rows.length)return
 tables.push({title,note,rows})
 writeCSV(title,rows)
}
function writeCSV(title,rows){
 const csv=v=>'"'+String(v??'').replaceAll('"','""')+'"'
 const keys=Object.keys(rows[0])
 fs.writeFileSync(title+'.csv','\ufeff'+[keys,...rows.map(r=>keys.map(k=>r[k]))].map(row=>row.map(csv).join(',')).join('\r\n'))
}
function stats(a){
 const reached=r=>count(a,x=>x.start_round+cleared(x)>r)
 return {N:a.length,Wins:count(a,win),Deaths:count(a,death),Stalls:count(a,stall),Timeouts:count(a,x=>x.result==='timeout'),
 'Avg clear':round(mean(a,cleared)),P25:q(a,cleared,.25),Median:q(a,cleared),P75:q(a,cleared,.75),P90:q(a,cleared,.9),Best:Math.max(...a.map(cleared)),
 '0 clear %':pct(a,x=>!cleared(x)),'5+ %':pct(a,x=>cleared(x)>=5),'10+ %':pct(a,x=>cleared(x)>=10),
 'Beat R10':a[0].start_round===1?reached(10):'','Beat R20':reached(20),'Beat R30':reached(30),
 'Median DPS':q(a,dps),'Median kills':q(a,x=>x.kills),'Median sec':q(a,x=>x.game_seconds),
 'Avg damage':round(mean(a,x=>x.damage_dealt)),'Avg HP lost':round(mean(a,x=>x.hp_lost)),
 'HP lost/min':round(60*sum(a,x=>x.hp_lost)/sum(a,x=>x.combat_elapsed)),
 'Avg hits':round(mean(a,x=>x.hits_taken)),'Avg dashes':round(mean(a,x=>x.dashes)),
 'Avg abilities':round(mean(a,x=>x.abilities_used)),'Avg end chips':round(mean(a,x=>x.chips.length)),
 'Ended trans':count(a,x=>x.transcendent)}
}
const cohorts=[early,mid].filter(a=>a.length)
const split=(f,k)=>cohorts.flatMap(a=>groups(a,f).map(([v,b])=>({Start:start(b[0]),[k]:v,...stats(b)})))
table('Overview','Clears count rounds completed since entry. Maximum 30 from R1 and 20 from R11. Percentiles include every outcome, including stalls.',cohorts.map(a=>({Start:start(a[0]),...stats(a)})))
table('Characters','Compare within each start only. DPS uses reported damage divided by the combat clock accumulated during the test.',split(hero,'Hero'))
table('Skill','Bot policies change aiming, movement and ability use. These are simulated play styles.',split(skill,'Skill'))
table('Hero by skill','Small groups. Look for differences that recur across several skill tiers.',split(x=>hero(x)+' / '+skill(x),'Group'))
table('Prestiges','R11 starts. Each path gets five runs at each skill level in the complete batch.',groups(mid,path).map(([p,a])=>({Hero:hero(a[0]),Path:p,...stats(a)})))
table('Forms','Starting state. Standard builds can transcend later. The chip colors and bot mix also vary between forms.',groups(mid,x=>path(x)+' / '+form(x)).map(([k,a])=>({Hero:hero(a[0]),Form:k,...stats(a)})))
table('Transcendence','Starting state, grouped across all paths.',groups(mid,form).map(([k,a])=>({Form:k,...stats(a)})))
table('Progress bounds','Observed clears are a lower bound. Ceiling assumes every stalled or timed-out bot would win. These are extreme scenarios, not forecasts. The five-round interval is usually tighter.',cohorts.flatMap(a=>[...groups(a,hero),...groups(a,skill),['All',a]].map(([k,b])=>{
 const stopped=x=>stall(x)||x.result==='timeout'
 return {Start:start(b[0]),Group:k,N:b.length,Interrupted:count(b,stopped),
  '5+ observed %':pct(b,x=>cleared(x)>=5),'5+ ceiling %':pct(b,x=>cleared(x)>=5||stopped(x)),
  '10+ observed %':pct(b,x=>cleared(x)>=10),'10+ ceiling %':pct(b,x=>cleared(x)>=10||stopped(x)),
  'Win %':pct(b,win),'Win ceiling %':pct(b,x=>win(x)||stopped(x))}
})))
table('Navigation','Distances at the progress cutoff. Beyond scan means all remaining enemies were farther away than the bot checks for a clear shot. A valid route at cutoff does not guarantee a bot could follow it.',cohorts.flatMap(a=>groups(a.filter(x=>stall(x)&&x.stall_info.length),skill).map(([k,b])=>{
 const nearest=x=>Math.min(...x.stall_info.map(e=>e.dist))
 const scan=[940,1100,1360,1550][b[0].initial.rank]
 return {Start:start(b[0]),Skill:k,Stalls:b.length,'One enemy':count(b,x=>x.stall_info.length===1),
  'No route to any':count(b,x=>x.stall_info.every(e=>!e.path)),'All routes valid':count(b,x=>x.stall_info.every(e=>e.path)),
  'Median nearest px':q(b,nearest),'Scan px':scan,'Beyond scan':count(b,x=>nearest(x)>scan)}
})))
// Use overlapping strata, weighting each by n_with * n_without / total.
function contrast(a,test,strata){
 let weight=0,diff=0,support=0
 const blocks=[]
 for(const [,g] of groups(a,strata)){
  const yes=g.filter(test),no=g.filter(x=>!test(x))
  if(!yes.length||!no.length)continue
  const w=yes.length*no.length/g.length
  weight+=w; support+=yes.length;diff+=w*(mean(yes,cleared)-mean(no,cleared))
  const avg=mean(g,cleared)
  blocks.push([g.map(x=>cleared(x)-avg),yes.length])
 }
 // Under exchangeability within strata, shuffle which outcomes have the item.
 // The weighted difference numerator equals the sum of exposed residuals.
 let seed=85200,exceed=0
 const draws=9999
 if(weight)for(let j=0;j<draws;j++){
  let score=0
  for(const [v,n] of blocks)for(let i=0;i<n;i++){
   seed=(Math.imul(1664525,seed)+1013904223)>>>0
   const k=i+Math.floor((v.length-i)*seed/4294967296)
   const tmp=v[k];v[k]=v[i];v[i]=tmp
   score+=v[i]
  }
  if(Math.abs(score)>=Math.abs(diff)-1e-8)exceed++
 }
 return {'Clear diff':round(diff/weight),Compared:support,'Raw p':weight?(1+exceed)/(1+draws):'','Holm p':''}
}
function items(ids,kind){
 return cohorts.flatMap(a=>ids.flatMap(id=>{
  const test=x=>kind==='Chip'?x.initial.chips.includes(id):kind==='Gear'?x.equipment===id:x.initial.augs.includes(id)
  const b=a.filter(test)
  if(!b.length)return []
  const cast=x=>x.audit.casts[id]||0
  return [{Start:start(b[0]),[kind]:kind==='Chip'?catalog[id][0]:names[id],
   ...(kind==='Chip'?{Color:catalog[id][1]}:{Hero:hero(b[0]),'Used %':pct(b,x=>cast(x)>0),Casts:sum(b,cast),'Casts/min':round(sum(b,cast)*60/sum(b,x=>x.combat_elapsed))}),
   ...contrast(a,test,x=>[hero(x),skill(x),form(x)].join('/')),...stats(b),ID:id}]
 }))
}
const note='Clear diff compares starts with and without the item within the same hero, skill, entry round and form status. Compared counts item starts with a comparison available. Raw p uses 9,999 two-sided within-group shuffles. Holm p adjusts across all three item tables per start. This assumes outcomes are exchangeable within groups. Other items and paths vary. Treat differences as leads only. '
table('Chips',note+'Only starting chips qualify. R1 starts empty.',items(chips,'Chip'))
table('Augments',note+'Used means at least one recorded charge spend.',items(augs,'Augment'))
table('Equipment',note+'Used means at least one recorded charge spend.',items(gear,'Gear'))
for(const cohort of cohorts){
 const rows=tables.slice(-3).flatMap(t=>t.rows).filter(r=>r.Start===start(cohort[0])&&r.Compared).sort((a,b)=>a['Raw p']-b['Raw p'])
 let prev=0
 rows.forEach((r,i)=>{
  prev=Math.min(1,Math.max(prev,(rows.length-i)*r['Raw p']))
  r['Holm p']=Number(prev.toFixed(4))
 })
}
for(const t of tables.slice(-3))writeCSV(t.title,t.rows)
table('Rounds','Conditional rates use runs reaching that round. Time is for completed rounds and includes transitions.',cohorts.flatMap(a=>Array.from({length:31-a[0].start_round},(_,i)=>{
 const g=a.filter(x=>cleared(x)>=i),pass=g.filter(x=>cleared(x)>i),stop=g.filter(x=>cleared(x)===i)
 if(!g.length)return null
 return {Start:start(a[0]),Round:i+a[0].start_round,Reached:g.length,Cleared:pass.length,'Clear %':pct(g,x=>cleared(x)>i),'Batch left %':round(100*pass.length/a.length),
 Deaths:count(stop,death),'Death %':round(100*count(stop,death)/g.length),Stalls:count(stop,stall),Timeouts:count(stop,x=>x.result==='timeout'),'Median sec':q(pass,x=>x.round_seconds[i])}
}).filter(Boolean)))

for(const [title,loss,killer] of [['Enemies','sources','killer'],['Damage types','loss','cause']]){
 table(title,'Fatal blows and recorded HP loss. Exposure varies. Unknown means the damage lacked source attribution.',cohorts.flatMap(a=>{
 const keys=distinct(a.flatMap(x=>[...Object.keys(x.audit[loss]),...(death(x)?[x.audit[killer]]:[])]))
 return keys.map(k=>{
 const hp=sum(a,x=>x.audit[loss][k]||0),kills=count(a,x=>death(x)&&x.audit[killer]===k)
 return {Start:start(a[0]),Source:k,Deaths:kills,'Death share %':round(100*kills/count(a,death)),'HP lost':round(hp),'Loss share %':round(100*hp/sum(a,x=>x.hp_lost)),'Runs hurt':count(a,x=>x.audit[loss][k]>0)}
 }).sort((a,b)=>b.Deaths-a.Deaths)
 }))
}
const base=x=>({Run:x.run,Seed:x.seed,Start:start(x),Hero:hero(x),Skill:skill(x),Path:path(x),Form:form(x),Result:x.result,Round:x.round_reached,Cleared:cleared(x),DPS:round(dps(x)),Kills:x.kills,Seconds:round(x.game_seconds)})
const kit=x=>({Equipment:names[x.equipment],Augments:x.initial.augs.map(id=>names[id]).join(' / '),Chips:x.initial.chips.map(id=>catalog[id][0]).join(' / ')})
table('Stalls','No qualifying enemy HP drop for 90 seconds or no phase change outside combat for 60 seconds. A path must end within 80 pixels. These are bot progress checks, not proof of an engine freeze.',data.filter(x=>stall(x)||x.result==='timeout').map(x=>({...base(x),Phase:x.phase,Left:x.stall_info.length,'No path':count(x.stall_info,e=>!e.path),Nearest:x.stall_info.length?Math.min(...x.stall_info.map(e=>e.dist)):'',Enemies:x.stall_info.map(e=>e.enemy+' @ '+e.dist+(e.path?'':' *')).join(' / '),...kit(x)})))
table('Extremes','Top three examples per metric per start. DPS requires at least 60 combat seconds. A single result is sensitive to map, bot and loadout.',cohorts.flatMap(a=>Object.entries({'Most clears':cleared,'Most kills':x=>x.kills,'Highest DPS':dps,'Most HP lost':x=>x.hp_lost,'Fastest death':x=>-x.game_seconds,'Longest run':x=>x.game_seconds}).flatMap(([k,f])=>a.filter(x=>f===dps?x.combat_elapsed>=60:k==='Fastest death'?death(x):true).sort((a,b)=>f(b)-f(a)).slice(0,3).map(x=>({Metric:k,Value:round(Math.abs(f(x))),...base(x),...kit(x)})))))
table('Runs','Search by seed, hero, build or enemy. Chips and Augments show starting builds. End chips include repeats.',data.map(x=>({...base(x),Killer:death(x)?x.audit.killer:'',Cause:death(x)?x.audit.cause:'',...kit(x),Damage:round(x.damage_dealt),'HP lost':round(x.hp_lost),Hits:x.hits_taken,Dashes:x.dashes,Dodges:x.dodges,Abilities:x.abilities_used,'Combat sec':round(x.combat_elapsed),'HP left':round(x.health_end),'Max HP':round(x.max_health),'End path':paths[x.prestige]||'','End trans':x.transcendent,'End chips':x.chips.join(' / '),'End augments':x.augments.join(' / '),Casts:JSON.stringify(x.audit.casts),Scrap:x.scrap,Map:x.map_seed,Phase:x.phase,'Wall sec':x.wall_seconds})))
table('Diagnostics','Engine messages from numbered Godot logs.',errors)
fs.writeFileSync('tables.json',JSON.stringify(Object.fromEntries(tables.map(t=>[t.title,t.rows]))))
const cards=[[data.length,partial?'Runs so far':'Verified runs'],[count(data,win),'Wins'],[count(data,death),'Deaths'],[count(data,stall),'Stalls'],[count(data,x=>x.result==='timeout'),'Timeouts'],[errors.length,'Log flags']]
const notes=fs.existsSync('findings.txt')?fs.readFileSync('findings.txt','utf8').trim().split(/\r?\n/):[]
const html=`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Pink Neon • Balance lab</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#0c0c16;color:#faf7fd;font:15px/1.5 system-ui;padding:3vw}main{max-width:1700px;margin:auto}header{letter-spacing:.19em;color:#ff75bf;font-weight:800}h1{font-size:clamp(32px,4vw,60px);letter-spacing:-.05em;margin:8px 0 12px;line-height:1.1}
p,details{color:#bab9d0;max-width:1060px}section{display:grid;grid-template-columns:repeat(auto-fit,minmax(115px,1fr));gap:8px;margin:22px 0}
article,details{background:#191926;border:1px solid #303046;border-radius:12px;padding:14px}article{color:#c5c4d9}strong{font-size:30px;color:#73edd8;display:block}button,input{font:inherit;background:#202032;color:inherit;border:1px solid #36354b;border-radius:7px;padding:6px 11px;margin:3px 2px;cursor:pointer}button:hover,button.on{background:#ff83c5;color:#12101e}summary{cursor:pointer;color:white}li{margin:8px 0}nav{margin:22px 0 10px}input{cursor:text;width:min(340px,100%)}#box{overflow:auto;max-height:68vh;border:1px solid #323046;border-radius:10px}table{border-spacing:0;width:100%;font-variant-numeric:tabular-nums;font-size:14px}td,th{padding:10px 14px;text-align:right;white-space:nowrap;border-bottom:1px solid #29283a}th{background:#302940;color:#ffd6eb;position:sticky;top:0;z-index:2;cursor:pointer}td{background:#14141f}tr:nth-child(even) td{background:#1a1a29}tr:hover td{background:#33263e}td:first-child,th:first-child{text-align:left;position:sticky;left:0}th:first-child{z-index:3}.name{text-align:left;color:#8cebdc}h2{margin-bottom:6px}small{color:#b7b4d1}#count{margin-left:10px}
</style><main><header>PINK NEON &nbsp; / &nbsp; SIMULATION LAB</header><h1>${partial?'Live sample':'500 runs'} · Balance report</h1>
<p>${early.length} fresh starts and ${mid.length} seeded prestige starts. Compare results within each group.</p><section>${cards.map(([v,k])=>'<article><strong>'+v+'</strong>'+k+'</article>').join('')}</section>
<ul>${notes.map(t=>'<li>'+t.replaceAll('&','&amp;').replaceAll('<','&lt;')+'</li>').join('')}</ul>
<details><summary>Coverage and interpretation</summary>
<p>${openPairs} opening augment and equipment pairs · ${distinct(mid.map(path)).length} prestige paths · ${sets} combinations of path, form and augment trio · ${chips.length} chips · ${augs.length} augments · ${gear.length} equipment options.</p>
<p>R1 starts with one eligible augment and no chips. R11 starts on fresh terrain with full health, 12 distinct chips, three augments and 240 seconds on the combat clock. No earlier terrain or reward history carries over. Each transcendent build starts with the required color synergies. Differences include those chip choices.</p>
<p>Godot headless, 60 fixed ticks per second. Each seed runs in a separate process. Bots skip optional stations. Simulated seconds include menus. HP loss excludes shields and can exceed maximum HP through healing. Stalls lower observed progress. Timeout is 25 simulated minutes. Item tables include Holm corrections. These runs cannot establish human win rates or causal effects. Small samples and extreme values need replication.</p>
<p>Clear diff uses weighted within-group mean differences. Each group receives weight equal to the product of the two sample sizes divided by their sum. Other build choices remain uncontrolled.</p></details>
<nav></nav><h2></h2><input placeholder="Filter this table…" aria-label="Filter this table"><button id="export">Save filtered CSV</button><small id="count"></small><p id="note"></p><div id="box"></div><small>Click any column name to sort. Scroll sideways for all metrics.</small></main>
<script>
const tables=${JSON.stringify(tables).replaceAll('<','\\u003c')}, $=q=>document.querySelector(q)
let tab,field,dir,rows,cols
const escapeText=v=>String(v??'').replaceAll('&','&amp;').replaceAll('<','&lt;')
function draw(){
 const term=$('input').value.toLowerCase()
 rows=tab.rows.filter(r=>Object.values(r).join(' ').toLowerCase().includes(term))
 if(field)rows.sort((a,b)=>dir*String(a[field]).localeCompare(String(b[field]),'en',{numeric:true}))
 if(field&&tab.rows.some(r=>typeof r[field]==='number'))rows.sort((a,b)=>a[field]===''?1:b[field]===''?-1:dir*(a[field]-b[field]))
 $('#count').textContent=rows.length+' rows'
 $('#box').innerHTML='<table><thead><tr>'+cols.map(k=>'<th>'+escapeText(k)+(field===k?(dir===1?' ↑':' ↓'):'')+'</th>').join('')+'</tr></thead><tbody>'+rows.map(r=>'<tr>'+cols.map(k=>'<td class="'+(typeof r[k]==='string'?'name':'')+'">'+escapeText(r[k])+'</td>').join('')+'</tr>').join('')+'</tbody></table>'
 document.querySelectorAll('th').forEach((el,i)=>el.onclick=()=>{dir=field===cols[i]?-dir:-1;field=cols[i];draw()})
}
tables.forEach(t=>{
 const b=document.createElement('button');b.textContent=t.title;$('nav').append(b)
 b.onclick=()=>{tab=t;field=null;cols=Object.keys(t.rows[0]);$('input').value='';$('h2').textContent=t.title;$('#note').textContent=t.note;document.querySelectorAll('nav button').forEach(e=>e.classList.toggle('on',e===b));draw();$('#box').scrollTo(0,0)}
})
$('input').oninput=draw;$('nav button').click()
$('#export').onclick=()=>{
 const csv=[cols,...rows.map(r=>cols.map(k=>r[k]))].map(row=>row.map(v=>'"'+String(v??'').replaceAll('"','""')+'"').join(',')).join('\\r\\n')
 const a=document.createElement('a');a.href=URL.createObjectURL(new Blob(['\\ufeff',csv],{type:'text/csv'}));a.download=tab.title+'.csv';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000)
}
</script></html>`
new Function(html.split('<script>')[1].split('</script>')[0])
fs.writeFileSync('Pink-Neon.html',html)
console.log(cards,{openPairs,sets})

