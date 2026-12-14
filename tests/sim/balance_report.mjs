// node tests/sim/balance_report.mjs tests/results/balance500 [--partial]
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
const dir = process.argv[2] || 'tests/results/balance500'
const read = f => fs.readFileSync(path.join(dir,f),'utf8')
const write = (f,s) => fs.writeFileSync(path.join(dir,f),s)
const rows = fs.readdirSync(dir).filter(f => /^b\w+\.jsonl$/.test(f)).flatMap(f=>read(f).split(/\r?\n/).filter(Boolean).map(x=>JSON.parse(x))).sort((a,b)=>a.run-b.run)
// Keep the original logs. Only replace interrupted trials that had script errors.
for(const f of fs.readdirSync(dir).filter(f=>/^retry\d+\.jsonl$/.test(f))){
 const s=read(f).trim()
 if(!s)continue
 const trial=JSON.parse(s)
 const i=rows.findIndex(r=>r.run===trial.run)
 const old=rows[i]
 if(!old||[ 'seed','character','equipment','first_aug','weapon' ].some(k=>old[k]!==trial[k])||/ERROR:/.test(read(f.replace('.jsonl','.log'))))throw Error('Invalid replay '+f)
 rows[i]=trial
}
const n=rows.length
if(!n || new Set(rows.map(x=>x.run)).size!==n || rows.some(x=>x.run<0||x.run>=500||x.seed!==73100+x.run||!x.audit) || n!==500&&!process.argv.includes('--partial')) throw Error('Check missing, duplicate or invalid trials')
const sum=(a,f=x=>x)=>a.reduce((s,x)=>s+f(x),0)
const count=(a,f)=>a.filter(f).length
const mean=(a,f)=>a.length?sum(a,f)/a.length:null
const quant=(a,p=.5)=>a.length?a.slice().sort((a,b)=>a-b)[Math.round(p*(a.length-1))]:null
const pct=(v,d)=>d?100*v/d:null
const uniq=a=>[...new Set(a)]
const groups=(a,f)=>Object.entries(Object.groupBy(a,f))
const round=x=>typeof x==='number'?Math.round(100*x)/100:x
const tidy=x=>x.replaceAll('_',' ').toLowerCase().replace(/\b[a-z]/g,c=>c.toUpperCase())
const names=rows[0].names
const name=x=>tidy(names[x]||x)
const hero=x=>({protagonist:'Gunslinger',photographer:'Snapshot',volt:'Ronin'})[x.character]
const gun=x=>({volt:'SMG',photographer:'Marksman rifle'})[x.character]||tidy(x.weapon)
const died=x=>x.result==='died', stall=x=>x.result==='stalled', won=x=>x.result==='won'
const terminal=x=>x.round_reached
const cleared=x=>x.rounds_cleared
const lost=x=>sum(Object.values(x.audit.loss))
const duration=x=>x.combat
const hits=x=>sum(Object.values(x.audit.hits))
const total=(a,metric)=>sum(a,x=>sum(Object.values(x.audit[metric])))
const metric=(a,k,id)=>sum(a,x=>x.audit[k][id]||0)
const ids=(a,k)=>uniq(a.flatMap(x=>Object.keys(x.audit[k])))
const by=(key,order=-1)=>(a,b)=>order*((a[key]??-1e9)-(b[key]??-1e9))
const tables={}
const table=(title,note,data)=>{tables[title]={note,data:data.map(o=>Object.fromEntries(Object.entries(o).map(([k,v])=>[k,round(v)])))}}
for(const x of rows){
 if(sum(Object.values(x.audit.kills))!==x.kills)throw Error('Kills mismatch '+x.run)
 if(x.audit.actions.length!==sum(Object.values(x.audit.opened)))throw Error('Station mismatch '+x.run)
 x.fights=x.audit.rounds.map((r,i,a)=>{
  const next=a[i+1]
  return {...r,dt:(next?.t??x.combat)-r.t,dk:(next?.kills??x.kills)-r.kills,death:died(x)&&r.r===terminal(x),pass:!!next||won(x)||x.stall_phase===2&&r.r===terminal(x),x}
 })
}
const fights=rows.flatMap(x=>x.fights)
const deaths=rows.filter(died)
const stalls=rows.filter(stall)
const d=deaths.length
const m=sum(rows,duration)/60
const stats=a=>({
 Runs:a.length,Deaths:count(a,died),'Death %':pct(count(a,died),a.length),Stalls:count(a,stall),'Stall %':pct(count(a,stall),a.length),Wins:count(a,won),
 'Avg clears':mean(a,cleared),'Median clears':quant(a.map(cleared)),'P90 clears':quant(a.map(cleared),.9),
 'R6 %':pct(count(a,x=>x.fights.some(r=>r.r===6)),a.length),'R10 %':pct(count(a,x=>x.fights.some(r=>r.r===10)),a.length),
 'Median death round':quant(a.filter(died).map(terminal)),'Median death sec':quant(a.filter(died).map(duration)),
 'Avg kills':mean(a,x=>x.kills),'Kills/min':60*sum(a,x=>x.kills)/sum(a,duration),
 'Damage/sec':sum(a,x=>x.audit.outgoing)/sum(a,duration),'HP lost/min':60*sum(a,lost)/sum(a,duration),
 'Avg combat sec':mean(a,duration),'Avg casts':mean(a,x=>x.abilities_used),'Avg dashes':mean(a,x=>x.dashes),'Avg chips held':mean(a,x=>x.chips.length),'Avg scrap left':mean(a,x=>x.scrap),'Stations used':total(a,'used')
})
const intro='Deaths and stalls use all starts as the denominator. Clears count transitions recorded by the simulator. R6 and R10 measure actual fight entry. Damage and kill rates use the combat clock, including time stuck in fights.'
table('Characters',intro,groups(rows,hero).map(([Character,a])=>({Character,...stats(a)})).sort(by('Avg clears')))
table('Weapons','Each weapon belongs to one character. Only Gunslinger can compare two weapons within the same character. '+intro,groups(rows,gun).map(([Weapon,a])=>({Weapon,Character:hero(a[0]),...stats(a)})))
const wilson=(k,n,sign)=>n?100*((k+1.9208)+sign*1.96*Math.sqrt(k*(1-k/n)+.9604))/(n+3.8416):null
const roundData=Array.from({length:30},(_,i)=>{
 const r=i+1, a=fights.filter(y=>y.r===r),ends=rows.filter(x=>terminal(x)===r), dead=ends.filter(died),k=dead.length
 return {Round:r,Encounter:({10:'Rampage',20:'DJ Prism',30:'RGB-01'})[r]||'City',Entered:a.length,'Reached %':pct(a.length,n),Deaths:k,'Death %':pct(k,a.length),'Low 95%':wilson(k,a.length,-1),'High 95%':wilson(k,a.length,1),'Share of deaths %':pct(k,d),Stalls:count(ends,stall),'Next fight':count(a,y=>y.x.fights.some(z=>z.r===r+1)),'Median entry HP':quant(a.map(y=>y.hp)),'Median combat sec':quant(a.map(y=>y.dt)),'Median death sec in fight':quant(a.filter(y=>y.death).map(y=>y.dt)),'Avg kills':mean(a,y=>y.dk),'Median entry scrap':quant(a.map(y=>y.scrap)),'Top final hit':groups(dead,x=>x.audit.killer).sort((a,b)=>b[1].length-a[1].length)[0]?.[0]||''}
})
table('Rounds','Death % is the share of entrants killed that round. The 95% Wilson range shows sampling uncertainty. Stalls count separately. Blank rates indicate no exposure.',roundData)
table('Death timing','Each row uses the combat timer. Intermissions and paused choices are excluded. Death % uses all runs still in combat at the start of that minute, including runs that subsequently stalled.',Array.from({length:Math.floor(Math.max(...rows.map(duration))/60)+1},(_,i)=>{
 const a=rows.filter(x=>duration(x)>=60*i),b=a.filter(x=>duration(x)<60*(i+1)),k=count(b,died)
 return {'Minute starting':i,Remaining:a.length,Deaths:k,'Death %':pct(k,a.length),Stalls:count(b,stall),Wins:count(b,won),'Share of deaths %':pct(k,d)}
}))
table('Character by round','Deaths and stalls by hero among runs that entered each fight.',groups(fights,y=>hero(y.x)).flatMap(([Character,a])=>groups(a,y=>y.r).map(([r,b])=>({Character,Round:+r,Entered:b.length,Deaths:count(b,y=>y.death),'Death %':pct(count(b,y=>y.death),b.length),Stalls:count(b,y=>stall(y.x)&&terminal(y.x)==y.r),'Avg entry HP':mean(b,y=>y.hp),'Median combat sec':quant(b.map(y=>y.dt)),'Avg kills':mean(b,y=>y.dk)}))))
// Permute progress within each hero/weapon stratum. Adjust across all starting items.
let seed=81
function random(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/2**32}
const tests=[]
for(const key of ['equipment','first_aug']){
 const data=groups(rows,x=>x[key]).map(([id,a])=>{
  const obj={[key==='equipment'?'Equipment':'Starting augment']:name(id),Runs:a.length,'Δ clears':0,'Adjusted p':null,'Cast runs':count(a,x=>x.audit.casts[id]>0),'Used %':pct(count(a,x=>x.audit.casts[id]>0),a.length),'Avg casts':metric(a,'casts',id)/a.length,...stats(a),'Item casts':metric(a,'casts',id),'Casts/start':metric(a,'casts',id)/a.length}
  tests.push({key,id,obj,num:0,hits:0})
  return obj
 })
}
const strata=groups(rows,gun).map(([,a])=>{
 const mid=mean(a,cleared)
 return {values:a.map(x=>cleared(x)-mid),pairs:a.map(x=>tests.filter(t=>x[t.key]===t.id))}
})
const B=9999
for(let i=0;i<=B;i++){
 for(const t of tests)t.num=0
 for(const {values:v,pairs} of strata){
  if(i)for(let j=v.length-1;j>0;j--){let k=Math.floor(random()*(j+1));[v[j],v[k]]=[v[k],v[j]]}
  for(let j=0;j<v.length;j++)for(const t of pairs[j])t.num+=v[j]
 }
 for(const t of tests){
  if(!i){t.actual=t.num;t.obj['Δ clears']=t.num/t.obj.Runs}
  if(Math.abs(t.num)>=Math.abs(t.actual)-1e-9)t.hits++
 }
}
tests.sort((a,b)=>a.hits-b.hits)
let adj=0
for(const [i,t] of tests.entries()){
 adj=Math.max(adj,Math.min(1,(tests.length-i)*t.hits/(B+1)))
 t.obj['Adjusted p']=adj.toFixed(4)
 t.obj['Raw p']=(t.hits/(B+1)).toFixed(4)
}
for(const key of ['equipment','first_aug'])table(key==='equipment'?'Equipment':'Starting augments','Δ clears is the average difference from the same hero and weapon baseline. Adjusted p uses 9,999 two-sided permutations within weapon and Holm correction across both item lists. Values below 0.05 flag outliers. Stalls limit progress. Used % counts at least one observed charge spend. Avg casts includes all abilities.',tests.filter(t=>t.key===key).map(t=>t.obj).sort(by('Δ clears')))

const enemyNames=uniq([...ids(rows,'foes'),...ids(rows,'kills'),...ids(rows,'sources'),...deaths.map(x=>x.audit.killer),'RGB-01'])
const enemyData=enemyNames.map(Enemy=>{
 const a=rows.filter(x=>x.audit.foes[Enemy]),b=deaths.filter(x=>x.audit.killer===Enemy),k=metric(rows,'kills',Enemy),s=metric(rows,'foes',Enemy),hp=metric(rows,'sources',Enemy),h=metric(rows,'hits',Enemy)
 return {Enemy,Spawns:s,'Runs present':a.length,Defeated:k,'Player credited':metric(rows,'credited',Enemy),'Player deaths':b.length,'Deaths/100 spawns':pct(b.length,s),'Defeated %':pct(k,s),'HP removed':hp,'HP/spawn':s?hp/s:null,'HP hits':h,'HP/hit':h?hp/h:null,'Median lethal round':quant(b.map(terminal)),'At stalls':sum(stalls,x=>count(x.stall_info,z=>z.enemy===Enemy))}
}).sort(by('Player deaths'))
for(const r of enemyData){
 const summon=['Turret','Hound','Crawler','Zapper','Bulwark','Prototype'].includes(r.Enemy)
 r.Type=summon?'Summon':r.Enemy==='Unknown'?'Unassigned':['Rampage','DJ Prism','RGB-01'].includes(r.Enemy)?'Boss':'Enemy'
 if(summon||r.Enemy==='Unknown')r.Defeated=r['Player credited']=r['Defeated %']=null
}
table('Enemies','Spawns count NPCs, including reinforcements. Defeated counts game kill events, including indirect eliminations. Player credited requires the player flag. Summons with no defeat event have blank defeat counts. Names shared by multiple variants are pooled. Unknown includes hazards, status ticks and hits lacking a live attacker.',enemyData)
table('Final hits','Only a named attacker on the fatal HP hit gets credit. Deaths from effects without a live source remain separate.',groups(deaths,x=>x.audit.killer+' • '+x.audit.cause).map(([Source,a])=>({Source,Deaths:a.length,'Share %':pct(a.length,d),'Median round':quant(a.map(terminal)),'Median combat sec':quant(a.map(duration)),...Object.fromEntries(groups(rows,hero).map(([k])=>[k,count(a,x=>hero(x)===k)]))})).sort(by('Deaths')))
table('Damage types','HP removed after defenses, excluding damage absorbed by shields. Death counts reflect the final hit.',ids(rows,'loss').map(Type=>({Type,'HP lost':metric(rows,'loss',Type),'HP share %':pct(metric(rows,'loss',Type),sum(rows,lost)),Deaths:count(deaths,x=>x.audit.cause===Type),'Runs hit':count(rows,x=>x.audit.loss[Type]>0)})).sort(by('HP lost')))
const stations={microchips:'Microchip vendor',generator:'Generator',tuner:'Light tuner',vault:'Vault',beacon:'Elite beacon',bounty:'Bounty board',fence:'Chip fence',rehab:'Augment rehab',workbench:'Equipment workbench',slots:'Slot machine'}
const acts=rows.flatMap(x=>x.audit.actions.map(([r,id,buttons,ok,cost])=>({Run:x.run,Round:r,Character:hero(x),Station:stations[id]||id,Action:buttons.join(' → '),Used:ok?'Yes':'No','Net cost':cost})))
const stationData=Object.entries(stations).map(([id,Station])=>{
 const a=acts.filter(y=>y.Station===Station),k=count(a,y=>y.Used==='Yes'),s=metric(rows,'seen',id)
 return {Station,Placed:s,Opened:a.length,Used:k,'Open %':pct(a.length,s),'Used/placed %':pct(k,s),'Used/opened %':pct(k,a.length),'Runs offered':count(rows,x=>x.audit.seen[id]),'Runs used':count(rows,x=>x.audit.used[id]),'Net scrap spent':sum(a,y=>y['Net cost']),'Median visit round':quant(a.map(y=>y.Round))}
}).sort(by('Used'))
table('Special terrain','Placed means a distinct registered machine at fight start. The bot visits in-range machines once and picks enabled options. Used means a purchase, swap, spin, setting, contract or challenge start. Starting a challenge does not guarantee its reward. Multiple workbench upgrades in one visit count once.',stationData)
table('Visits','Every menu opened. Negative costs mean the interaction paid out scrap.',acts)
const risk=Object.fromEntries(roundData.map(r=>[r.Round,r['Death %']/100]))
for(const key of ['augs','chips']){
 const label=key==='augs'?'Augment':'Chip'
 const data=uniq(fights.flatMap(y=>y[key])).map(id=>{
  const a=fights.filter(y=>y[key].includes(id)),b=uniq(a.map(y=>y.x))
  const mort=y=>y.death?1:0
  const baseline=mean(a,y=>risk[y.r])
  const item={[label]:key==='augs'?name(id):tidy(id),Runs:b.length,'Fight entries':a.length,Deaths:count(a,y=>y.death),'Death %':pct(count(a,y=>y.death),a.length),'Round baseline %':100*baseline,'Δ pp':100*(mean(a,mort)-baseline),'Median first round':quant(b.map(x=>x.fights.find(y=>y[key].includes(id)).r)),'Kills/min':60*sum(a,y=>y.dk)/sum(a,y=>y.dt)}
  if(key==='augs')Object.assign(item,{'Total casts':metric(rows,'casts',id),'Cast runs':count(rows,x=>x.audit.casts[id]>0)})
  return item
 }).sort(by('Fight entries'))
 table(key==='augs'?'All augments':'Chips','Each fight counts once per distinct item held on entry. Δ pp compares observed death percentage with the baseline for the same mix of rounds. Later items require surviving to receive them. Repeated observations, chip combinations and stalls confound these comparisons. Passive slots vary by character.',data)
}
table('Map choices','The piece added for each round, regardless of where combat occurs. Δ pp compares death frequency with the same round mix.',groups(fights,y=>y.x.pieces.find(p=>p.round===y.r)?.layout||'Arena or no new piece').map(([Layout,a])=>({Layout,Entries:a.length,Deaths:count(a,y=>y.death),'Death %':pct(count(a,y=>y.death),a.length),'Δ pp':100*mean(a,y=>Number(y.death)-risk[y.r]),Stalls:count(a,y=>stall(y.x)&&terminal(y.x)===y.r),'Median sec':quant(a.map(y=>y.dt))})).sort(by('Entries')))
const phases=['Setup','Fight','Chest','Choice','Victory']
table('Stalls','The simulator stops after 90 seconds without a net enemy HP decrease in a fight or 60 seconds between fights. A navigation path is a 2D check and may ignore height. No stall is treated as a death.',stalls.map(x=>({Run:x.run,Seed:x.seed,Character:hero(x),Round:terminal(x),Phase:phases[x.stall_phase],HP:x.health_end,'Combat sec':x.combat,Remaining:x.stall_info.length,'Nearest px':x.stall_info.length?Math.min(...x.stall_info.map(y=>y.dist)):null,'With path':count(x.stall_info,y=>y.path),Enemies:x.stall_info.map(y=>y.enemy).join(', '),Layout:x.pieces.at(-1)?.layout})))
table('Runs','One row per seed. Fire ticks count frames requesting fire. DPS uses the game’s outgoing damage callback and can include overkill. Full per-fight records and stall details are in the raw data.',rows.map(x=>({Run:x.run,Seed:x.seed,Character:hero(x),Weapon:gun(x),Equipment:name(x.equipment),'Starting augment':name(x.first_aug),Result:x.result,Round:terminal(x),Clears:cleared(x),Kills:x.kills,Killer:died(x)?x.audit.killer:'',Cause:died(x)?x.audit.cause:'','Combat sec':x.combat,'Game sec':x.game_seconds,'HP lost':lost(x),'End HP':x.health_end,'Max HP':x.max_health,'Damage dealt':x.audit.outgoing,DPS:x.audit.outgoing/x.combat,'Fire ticks':x.fire_ticks,Dashes:x.dashes,Casts:x.abilities_used,'Gear level':x.gear_level,'End scrap':x.scrap,Visits:x.audit.actions.length,Used:total([x],'used'),'Final augments':x.augments.map(name).join(', '),Chips:x.chips.map(tidy).join(', '),'Last cell':x.pieces.at(-1)?.cells.join(', ')})))
table('Fights','Values at the start of each fight. Durations count combat seconds until the next entry or run end.',fights.map(y=>({Run:y.x.run,Character:hero(y.x),Round:y.r,Result:y.death?'Death':y.pass?'Clear':y.x.result,'Start sec':y.t,'Combat sec':y.dt,'Entry HP':y.hp,Kills:y.dk,Scrap:y.scrap,Augments:y.augs.map(name).join(', '),Chips:y.chips.map(tidy).join(', ')})))
const field=a=>{
 const early=a.flatMap(x=>x.fights.filter(y=>y.r<=5))
 const starts=a.filter(x=>x.fights.some(y=>y.r===6))
 const dead=a.filter(x=>died(x)&&terminal(x)<=5)
 const interrupted=a.length-starts.length-dead.length
 return {Runs:a.length,'Early deaths':dead.length,'Reached R6':starts.length,'Unresolved early':interrupted,'Early death low %':pct(dead.length,a.length),'Early death high %':pct(dead.length+interrupted,a.length),'Kills per early fight':mean(early,y=>y.dk),'Early kills/min':60*sum(early,y=>y.dk)/sum(early,y=>y.dt),'Median R1 sec':quant(a.map(x=>x.fights[0]?.dt).filter(Number.isFinite)),'Kills median':quant(a.map(x=>x.kills)),'Max kills':Math.max(...a.map(x=>x.kills))}
}
table('Opening waves','Rounds 1–5 share a fixed opening roster. Early death bounds assume every unresolved start would respectively survive or die before reaching round 6. These are sensitivity bounds, not confidence intervals.',[...groups(rows,hero).map(([Character,a])=>({Group:'Character',Name:Character,...field(a)})),...['equipment','first_aug'].flatMap(k=>groups(rows,x=>x[k]).map(([id,a])=>({Group:k==='equipment'?'Equipment':'Augment',Name:name(id),...field(a)})))])
table('Hero builds','Small samples by hero. Use for follow-up tests. Check the full equipment and augment tables before drawing conclusions.',groups(rows,hero).flatMap(([Character,a])=>['equipment','first_aug'].flatMap(k=>groups(a,x=>x[k]).map(([id,b])=>({Character,Type:k==='equipment'?'Equipment':'Augment',Name:name(id),...stats(b)})))))
table('Time by character','Combat time at death uses the game difficulty clock. Quartiles and medians are calculated among deaths only.',groups(rows,hero).map(([Character,a])=>{
 const times=a.filter(died).map(duration),b=a.filter(died).map(terminal)
 return {Character,Starts:a.length,Deaths:b.length,'Q1 round':quant(b,.25),'Median round':quant(b),'Q3 round':quant(b,.75),'Q1 sec':quant(times,.25),'Median sec':quant(times),'Q3 sec':quant(times,.75),'Under 60s':count(times,t=>t<60),'60–119s':count(times,t=>t>=60&&t<120),'120–179s':count(times,t=>t>=120&&t<180),'180–299s':count(times,t=>t>=180&&t<300),'300s+':count(times,t=>t>=300)}
}))
table('Deaths by hero','Final blows by source. Each percentage is the share of that hero’s deaths.',enemyNames.map(Enemy=>({Enemy,...Object.fromEntries(groups(deaths,hero).flatMap(([k,a])=>{const b=count(a,x=>x.audit.killer===Enemy);return [[k,b],[k+' %',pct(b,a.length)]]}))})))
table('Health extremes','The 30 highest maximum HP values recorded at run end. Harvest grants permanent max HP for each elite elimination while held. Its previous gains can persist after a sale. Long runs also offer more chances to collect chips.',tables.Runs.data.slice().sort(by('Max HP')).slice(0,30).map(r=>({Run:r.Run,Character:r.Character,'Max HP':r['Max HP'],Round:r.Round,Result:r.Result,'Harvest held':r.Chips.split(', ').filter(s=>s==='Harvest').length,Kills:r.Kills,Equipment:r.Equipment,Augments:r['Final augments'],Chips:r.Chips})))
table('Build extremes','Examples at five points in each distribution. Use the seed to investigate individual runs. Max HP and inventory are end values. DPS includes stalls.',Object.entries({'Max HP':'Max HP','Damage/sec':'DPS','Combat seconds':'Combat sec','Total kills':'Kills','HP lost':'HP lost','Dash count':'Dashes','Scrap left':'End scrap','Charges spent':'Casts'}).flatMap(([metric,k])=>{
 const a=tables.Runs.data.slice().sort(by(k))
 return [a[0],a[Math.floor(a.length*.05)],a[Math.floor(a.length*.5)],a[Math.floor(a.length*.95)],a.at(-1)].map((r,i)=>({Metric:metric,Position:['Highest','P95','Median','P5','Lowest'][i],Value:r[k],Run:r.Run,Seed:r.Seed,Character:r.Character,Round:r.Round,Result:r.Result,Equipment:r.Equipment,Augment:r['Starting augment']}))
}))
table('Stall exposure','The map category describes the newly placed piece, which may differ from the player’s location. Δ pp compares stalls with other fights at the same round numbers. A stall alone does not prove a map defect.',groups(fights,y=>{
 const layout=y.x.pieces.find(p=>p.round===y.r)?.layout||''
 return layout.startsWith('Network')?'Network':layout.startsWith('District floor')?'Raised district':layout==='Street access'?layout:'Arena or other'
}).map(([Layout,a])=>{
 const failed=a.filter(y=>stall(y.x)&&terminal(y.x)===y.r)
 return {Layout,Entries:a.length,Stalls:failed.length,'Stall %':pct(failed.length,a.length),'Δ pp':100*(failed.length/a.length-mean(a,y=>roundData[y.r-1].Stalls/roundData[y.r-1].Entered)),Deaths:count(a,y=>y.death),'Death %':pct(count(a,y=>y.death),a.length),'Avg round':mean(a,y=>y.r),'Median enemies at stall':quant(failed.map(y=>y.x.stall_info.length))}
}))
const csv=v=>'"'+String(v??'').replaceAll('"','""')+'"'
const csvDir=path.join(dir,'tables')
fs.mkdirSync(csvDir,{recursive:true})
for(const [key,{data}] of Object.entries(tables)){
 if(data.length)fs.writeFileSync(path.join(csvDir,key+'.csv'),'\ufeff'+[Object.keys(data[0]),...data.map(o=>Object.values(o))].map(a=>a.map(csv).join(',')).join('\r\n')+'\r\n')
}
const summary={n,d,stalls:stalls.length,wins:count(rows,won),timeouts:count(rows,x=>x.result==='timeout'),kills:sum(rows,x=>x.kills),credited:total(rows,'credited'),spawns:total(rows,'foes'),casts:total(rows,'casts'),m:round(m),fights:fights.length,median:quant(deaths.map(terminal)),medtime:round(quant(deaths.map(duration))),visits:acts.length,used:total(rows,'used'),placed:total(rows,'seen'),visiting:count(rows,x=>x.audit.actions.length>0),using:count(rows,x=>total([x],'used')>0),unknown:count(deaths,x=>x.audit.killer==='Unknown'),best:Math.max(...rows.map(terminal)),lost:round(sum(rows,lost)),damage:round(sum(rows,x=>x.audit.outgoing)),dash:sum(rows,x=>x.dashes)}
const pack={summary,tables}
write('statistics.json',JSON.stringify(pack))
write('runs.jsonl',rows.map(({fights,names,...x})=>JSON.stringify(x)).join('\n')+'\n')
const html=fs.readFileSync(fileURLToPath(new URL('balance_template.html',import.meta.url)),'utf8')
write('Pink Neon Balance.html',html.replace('/*DATA*/',()=>JSON.stringify(pack).replaceAll('<','\\u003c')))
console.log(summary)
