// Offline companion to the matched CSVs. Keep observations tied to the data.
module.exports = function render(t) {
 const esc=v=>String(v??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
 const trials=t.Trials
 const n=f=>trials.filter(f).length
 const grid=(rows,fields=Object.keys(rows[0]))=>`<div class="scroll"><table><thead><tr>${fields.map(k=>'<th>'+esc(k)+'</th>').join('')}</tr></thead><tbody>${rows.map(r=>'<tr>'+fields.map(k=>'<td>'+esc(r[k])+'</td>').join('')+'</tr>').join('')}</tbody></table></div>`
 const basic=['N','Clears','Deaths','Stalls','Median clear s','Median DPS','Mean start HP','Mean HP lost','Mean shield spent']
 const detail=(k,fields)=>t[k]?`<details><summary>${esc(k)} · ${t[k].length} rows</summary>${grid(t[k],fields)}</details>`:''
 const boss=t.Bosses.toSorted((a,b)=>a.Group.localeCompare(b.Group))
 const arms=t.Chips
 const path=name=>t.Prestiges.find(x=>x.Group.endsWith('/ '+name))
 const pair=(left,right)=>t['Paired differences'].find(x=>x.Left===left&&x.Right===right)
 const b=path('Bulletstorm'),j=path('Juggernaut'),sf=pair('System Failure','Neither')
 const lead=t.Damage[0]
 require('node:fs').writeFileSync('Balance.html',`<!doctype html><html lang="en"><meta charset="utf-8">
 <meta name="viewport" content="width=device-width,initial-scale=1"><title>Pink Neon • Matched balance trials</title>
 <style>
 *{box-sizing:border-box}body{margin:auto;max-width:1180px;padding:4vw 3vw 8vw;background:#10101c;color:#eeefff;font:16px/1.55 system-ui}h1,h2{line-height:1.13;letter-spacing:-.035em}h1{font-size:clamp(36px,6vw,66px);margin:16px 0}h2{font-size:30px;margin:12px 0}p{max-width:88ch;color:#cbccdf}a,summary{color:#72e4d7;cursor:pointer}nav{display:flex;gap:20px;flex-wrap:wrap}section{margin-top:42px;border-top:1px solid #42425b;padding-top:22px}small{font:bold 13px monospace;color:#ff78bc;letter-spacing:.12em}b{color:#fff}.scroll{max-height:65vh;overflow:auto;margin:18px 0}table{border-spacing:0;font-size:14px;font-variant-numeric:tabular-nums;width:100%;text-align:right}th,td{padding:10px;border-bottom:1px solid #34344b}td{white-space:nowrap}th{background:#29293e;position:sticky;top:0;color:#b6bbdf;line-height:1.2}td:first-child,th:first-child{text-align:left}tr:nth-child(even){background:#1b1b30}tr:hover{background:#30314c}summary{padding:9px 0}.bar{display:grid;grid-template-columns:minmax(150px,29%) 1fr 60px;gap:10px;align-items:center;font-size:14px;margin:8px 0}.bar i{height:10px;border-radius:2px;background:#72e4d7}.bar:nth-child(-n+3) i{background:#ff78bc}@media print{body,p,b,small,summary{color:#121222;background:white}.scroll{max-height:none;overflow:visible}table{font-size:10px}td,th{padding:4px;color:black;background:white}nav,details{display:none}}
 </style><header><small>PINK NEON &nbsp; / &nbsp; BALANCE LAB</small><h1>Matched combat trials</h1>
 <p>${trials.length} isolated encounters · ${new Set(trials.map(x=>x.Seed)).size} matched groups · 60 FPS headless simulation</p>
 <nav><a href="#boss">Bosses</a><a href="#chip">Chips</a><a href="#path">Prestiges</a><a href="#damage">Damage</a><a href="#data">Methods & data</a></nav></header>
 <section id="boss"><small>01 &nbsp; / &nbsp; OPTIMIZED BUILDS</small><h2>${n(x=>x.Test==='boss'&&x.Result==='cleared')} of 108 bosses defeated</h2>
 <p>Median clear times in seconds. The first two conditions use the combat clock. The third adds 50% boss HP at the 12-minute mark in the test only.</p>
 <div>${boss.map(r=>`<div class="bar"><span>${r.Group}</span><i style="width:${100*r['Median clear s']/Math.max(...boss.map(v=>v['Median clear s']))}%"></i><b>${r['Median clear s']} s</b></div>`).join('')}</div>
 ${grid(boss,['Group','N','Median boss HP','Under 10s','No attack observed','Ultimate seen','No HP lost'])}
 <p>Attack and ultimate counts measure observed actions, including windups. Shield absorption can prevent HP loss. Test earlier opening attacks and more reachable phase transitions before increasing HP across the board.</p>
 ${detail('Boss builds',['Group',...basic,'Ultimate seen'])}</section>
 <section id="chip"><small>02 &nbsp; / &nbsp; ROUND 11</small><h2>Shield protection and speed</h2>
 ${grid(arms,['Build',...basic,'Runs blocking spill','Blocks','Damage blocked'])}
 <p>System Failure changed clear time by <b>${sf['Median paired time change %']}%</b> across the ${sf['Both cleared']} shared clears against neither chip. It removes base shield. Other effects can still absorb damage. Circuit Breaker stopped overflow in ${arms[1]['Runs blocking spill']} solo trials and ${arms[3]['Runs blocking spill']} with both chips. Consider a loadout warning when the shield-break effect is unavailable.</p>
 ${detail('Chips by hero',['Group',...basic])}</section>
 <section id="path"><small>03 &nbsp; / &nbsp; ROUND 11</small><h2>Prestige survivability</h2>
 ${grid(t.Prestiges,['Group',...basic,'Median HP left %'])}
 <p><b>Bulletstorm</b> cleared ${b.Clears}/24 with ${n(x=>x.Test==='path'&&x.Prestige==='Bulletstorm'&&x.Result==='died'&&x.Skill==='Beginner')} beginner deaths. Its bonuses increase attack speed and capacity. Test sustained attrition across several waves before adding defense.</p>
 <p><b>Juggernaut</b> started with ${j['Mean start HP']} HP on average. Its +30% health and 20 armor increase durability against bullets, explosives and melee. Relative to Meltdown, the median change in time across shared clears was ${pair('Juggernaut','Meltdown')['Median paired time change %']}%. Against Tesla it was ${pair('Juggernaut','Tesla')['Median paired time change %']}%.</p>
 <p>In the earlier mixed benchmark, Bulletstorm died in 15 of 20 runs that started on round 11, including seven deaths on that first wave. Juggernaut died in only three of 20. Those runs had different kits, longer exposure, frequent stalls and earlier game code. These matched waves isolate the early fight.</p>
 ${detail('Prestige skill',['Group',...basic])}</section>
 <section id="damage"><small>04 &nbsp; / &nbsp; ATTRIBUTION</small><h2>Where HP went</h2>
 <p>${esc(lead.Source)} led total HP damage from a single source and type with ${lead.HP} HP from ${esc(lead.Type)} damage. Incidents count encounters with that source and type. Exposure varies by enemy. Deaths count the final damage event.</p>
 ${grid(t.Damage.slice(0,8))}${detail('Damage')}${detail('Tracking checks')}</section>
 <section id="data"><small>05 &nbsp; / &nbsp; DESIGN</small><h2>How to read the results</h2>
 <p>Each group shares a seed, map, hero, skill, gear, augments and starting enemy count. Boss tests reuse the highest recorded DPS winner per hero from the earlier round 11 starts, with endgame chips and gold, fresh health and default equipment progression. Each boss faces six kits at three skill levels. DJ Prism therefore faces unusually strong round 20 opponents.</p>
 <p>Wave tests start at four minutes with 12 common chips per group, no corrupted chips in the baseline and no gold. Chip arms add the named chips, allowing synergy changes. Each hero has eight groups. Prestige tests rotate paths for 24 kits per hero. Each wave test includes four equally represented skill settings. Bot results cannot establish human difficulty or full-run win rates.</p>
 <p>Clear times use victories. DPS includes all outcomes. HP lost is cumulative, and HP left is relative to starting health, so healing or growth can exceed 100%. Stalls stay in raw totals. Paired comparisons omit stalled pairs and subtract right from left. Time differences use shared clears. Clear p-values are exploratory two-sided exact McNemar tests without multiple-testing correction.</p>
 <p>Tracking checks compare label-only replays with the originals. Only matching metrics qualify for source updates. Replays do not add trials.</p>
 ${detail('Paired differences')}${detail('Trials')}</section></html>`)
}
