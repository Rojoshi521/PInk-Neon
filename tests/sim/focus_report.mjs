// node tests/sim/focus_report.mjs [focus directory] [original runs.jsonl]
import fs from 'node:fs'
import path from 'node:path'
import assert from 'node:assert/strict'
const dir = process.argv[2] || 'tests/results/focus'
const read = p => fs.readFileSync(p,'utf8').trim().split(/\r?\n/).filter(Boolean).map(JSON.parse)
const old = read(process.argv[3] || 'tests/results/patrol500/runs.jsonl')
const bySeed = new Map(old.map(r=>[r.seed,r]))
const files = fs.readdirSync(dir).filter(f=>/^(dj|plus|retry|early|event|smart|fixed).*\.jsonl$/.test(f))
const all = files.flatMap(f=>read(path.join(dir,f)))
const group = prefix => all.filter(x=>x.tag.startsWith(prefix))
const sum = xs => xs.reduce((a,b)=>a+b,0)
const mean = xs => (sum(xs)/xs.length).toFixed(2)
const count = (xs,cond) => xs.filter(cond).length
const cleared = x=>x.result==='cleared'
const output = []
const line = s=>output.push(s)
function table(head,rows) {
  line('| '+head.join(' | ')+' |')
  line('| '+head.map(()=>'---').join(' | ')+' |')
  for(const row of rows) line('| '+row.join(' | ')+' |')
  line('')
}
const retry = group('retry')
const stalled = old.filter(x=>x.result==='stalled' && x.round_reached<=6)
assert.deepEqual(retry.map(x=>x.seed).sort(),stalled.map(x=>x.seed).sort())
for(const x of retry) {
  const a = bySeed.get(x.seed)
  for(const key of ['character','weapon','equipment','first_aug']) assert.equal(x[key],a[key])
  assert.equal(x.stop_after,a.round_reached)
}
line('# Pink Neon | Focused balance checks')
line('')
line(all.length+' simulations at 60 Hz. The early trials reuse six seeds per configuration. Treat them as diagnostic examples. The previous 500 runs provide the broader context.')
line('')
line('## Previous stalls through round six')
line('')
line('Every previously stalled start in this range was replayed through its original stopping round. The starting character, weapon, equipment and augment match. Later maps, encounters and loot can diverge. Deaths are separate outcomes. This selected sample cannot estimate the overall stall rate.')
line('')
table(['Previous stall','Starts','Advanced','Died earlier','Died that round','Stalled again'],[1,2].map(p=>{
  const a=retry.filter(x=>bySeed.get(x.seed).stall_phase===p)
  return [p===1?'Combat':'Chest',a.length,count(a,cleared),count(a,x=>x.result==='died'&&x.round_reached<x.stop_after),count(a,x=>x.result==='died'&&x.round_reached===x.stop_after),count(a,x=>x.result==='stalled')]
}))
const traces=['trace7','trace5','check380'].map(tag=>path.join(dir,tag+'.jsonl'))
if(traces.every(f=>fs.existsSync(f))){
  const [control,wait,full]=traces.map(f=>read(f)[0])
  assert.deepEqual(control.audit.rounds.slice(0,5),wait.audit.rounds.slice(0,5))
  assert.equal(control.result,'stalled')
  assert.ok(cleared(wait)&&cleared(full))
  line('Three additional diagnostic runs isolate seed 73480. Its original round-six combat stall became a round-five chest stall during the recheck. The bot started directly under the falling chest at elevation 108. After 1.52 seconds it had walked to elevation zero. Keeping the same first four rounds and waiting when already in reach cleared round six. Enabling that correction from the start also cleared round six. These follow-ups are separate from the 26 starts above.')
  line('')
}
line('## Ronin and Harvest')
line('')
table(['Previous patrol batch','Starts','Deaths by R6','R4 deaths / entries','R5 deaths / entries','R6 deaths / entries'],[['volt','Ronin'],['photographer','Snapshot'],['protagonist','Gunslinger']].map(([id,title])=>{
  const a=old.filter(x=>x.character===id)
  return [title,a.length,count(a,x=>x.result==='died'&&x.round_reached<=6),...[4,5,6].map(i=>count(a,x=>x.result==='died'&&x.round_reached===i)+' / '+count(a,x=>x.audit.rounds.length>=i))]
}))
line('Ronin averaged 148 HP entering round four and 104 HP entering round six among those who reached each fight. Billionaire and Henchman accounted for 22 early deaths. The bot aims at the closest visible target and normally opens fire within 80% of weapon range, only 720 pixels for Ronin. These trials do not establish a human difficulty gap.')
line('')
line('45 of 46 previous runs ending above 300 max HP held Harvest. The new cap is +100 at one copy and +20 more per extra copy through +180. Stacking still speeds up gains. Tests cover partial gains and run resets. Late-game survival after the cap remains unmeasured.')
line('')
line('## First six rounds')
line('')
line('The reference uses Ronin, Repulsion and Seeker Drone. Each row changes the listed choice. Full range changes only bot firing distance. Close-range Blink retreats 320 pixels, Slam waits for a target within 380 pixels and Thruster Pack waits for a threat within 280 pixels. Initial trials preceded the Blink correction. Later builds may diverge after the first fight.')
line('')
const names = {earlybase:'Reference',earlyphotographer:'Snapshot',earlyprotagonist:'Gunslinger rifle',earlylong:'Ronin full range',earlyricochet_array:'Ricochet Array',earlyblink:'Blink original',fixedblink:'Blink corrected',smartblink:'Blink retreat',earlykinetic_slam:'Kinetic Slam',smartkinetic_slam:'Slam close range',earlythruster_pack:'Thruster Pack',smartthruster_pack:'Thrusters close range'}
table(['Test','Cleared R6','Died','Stalled','Mean rounds cleared','Mean kills','First augment casts','Equipment casts'],Object.entries(names).map(([tag,name])=>{
  const a=group(tag)
  assert.equal(new Set(a.map(x=>x.seed)).size,6)
  assert.equal(a.length,6)
  return [name,count(a,cleared)+'/6',count(a,x=>x.result==='died'),count(a,x=>x.result==='stalled'),mean(a.map(x=>x.rounds_cleared)),mean(a.map(x=>x.kills)),sum(a.map(x=>x.audit.casts[x.first_aug]||0)),sum(a.map(x=>x.audit.casts[x.equipment]||0))]
}))
line('Stationary targets took 120 total Ricochet damage alone and 366.09 across five nearby targets. Kinetic Slam hit five clustered targets for 50 each. Blink kept its charge against a blocked landing and moved across a level-four platform. Thruster Pack increased speed from 150 to 225 for five seconds and passed cover and landing checks.')
line('')
line('## DJ Prism')
line('')
line('Both tests use the 49 recorded round-20 builds with their combat clocks, chips, loadouts and entry HP clamped to reconstructed maximums. Temporary effects, prior Harvest gains, equipment upgrades and earlier combat state are not recreated. The second test changes only boss HP in the simulator. Health loss excludes shield absorption.')
line('')
const dj=group('dj'),plus=group('plus')
assert.equal(new Set(dj.map(x=>x.source)).size,49)
assert.deepEqual(dj.map(x=>x.source).sort(),plus.map(x=>x.source).sort())
table(['Boss HP','Player clears','Mean seconds','Mean HP loss','No HP loss','Laser casts¹','Spotlight¹','Mirror¹'],[dj,plus].map((a,i)=>[i?'150%':'100%',count(a,cleared)+'/'+a.length,mean(a.map(x=>x.game_seconds)),mean(a.map(x=>sum(Object.values(x.audit.loss)))),count(a,x=>!Object.keys(x.audit.loss).length),...['lasers','spotlight','mirror'].map(m=>count(a,x=>x.moves[m]))]))
line('¹ Fights where the move started at least once. Mirror is sixth in the rotation. Test an earlier Spotlight or Mirror before adding health to the live boss.')
line('')
line('## Station encounters')
line('')
line('Six Vault and six Beacon encounters started at the first chest, using the drop as the station anchor. The separate station regression checks actual menu activation. The timed encounters below used real combat, ring hold time and reward collection.')
line('')
table(['Type','Both rewards','Average encounter seconds','Farthest guard at spawn (px)'],['vault','beacon'].map((kind,i)=>{
  const a=group('event').filter(x=>x.run%2===i)
  assert.equal(a.length,6)
  return [kind,count(a,x=>cleared(x)&&x.chips.length>=2)+'/6',mean(a.flatMap(x=>x.audit.events.filter(e=>e[1]===kind).map(e=>e[2]))),Math.round(Math.max(...a.flatMap(x=>x.guard_distances)))]
}))
line('## Individual stall rechecks')
line('')
table(['Seed','Old phase','Old round','New outcome','Rounds cleared'],retry.sort((a,b)=>a.seed-b.seed).map(x=>[x.seed,bySeed.get(x.seed).stall_phase===2?'Chest':'Combat',x.stop_after,x.result,x.rounds_cleared]))
fs.writeFileSync(path.join(dir,'Findings.md'),output.join('\n'))

