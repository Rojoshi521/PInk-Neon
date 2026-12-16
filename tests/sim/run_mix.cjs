// From the project root, run node tests/sim/run_mix.cjs <Godot console executable>.
// Resume with the same command after stopping. Use one scheduler at a time.
const fs = require('node:fs')
const os = require('node:os')
const cp = require('node:child_process')
const path = require('node:path')
const exe = process.argv[2] || 'godot'
const dir = 'tests/results/mix500/'
fs.mkdirSync(dir,{recursive:true})
const limit = dir+'limit.txt'
if (!fs.existsSync(limit)) fs.writeFileSync(limit,'4')
function complete(i) {
  const file = dir+i+'.jsonl'
  if (!fs.existsSync(file) || !fs.statSync(file).size) return false
  const r = JSON.parse(fs.readFileSync(file,'utf8'))
  if (r.run!==i || !r.initial || r.seed!==85200+i) throw Error('Check '+file)
  return true
}
const queue = Array.from({length:500},(_,i)=>(i*137+320)%500).filter(i=>!complete(i))
let live=0, failures=0
function start(i) {
  live++
  const stem=dir+i, stream=fs.openSync(stem+'.txt','w')
  const env=Object.fromEntries(Object.entries(process.env).filter(([k])=>!k.startsWith('SIM_')))
  const child=cp.spawn(exe,['--headless','--audio-driver','Dummy','--path','.','--fixed-fps','60',
    '--disable-render-loop','--log-file',path.resolve(stem+'.log'),'--script','res://tests/sim/sim_runs.gd'],
    {windowsHide:true,env:{...env,SIM_BALANCE:'1',SIM_FOCUS:'mix',SIM_RUNS:'1',SIM_START:String(i),
      SIM_TAG:'mix500',SIM_SEED:'85200',SIM_OUT:'res://'+stem+'.jsonl'},stdio:['ignore',stream,stream]})
  fs.closeSync(stream)
  const timer=setTimeout(()=>child.kill(),1800000)
  child.on('error',err=>{console.error(err);failures=5})
  child.on('close',code=>{
    clearTimeout(timer)
    live--
    let message
    if (code===0 && complete(i)) {
      const r=JSON.parse(fs.readFileSync(stem+'.jsonl','utf8'))
      message=[i,r.result,r.rounds_cleared,r.wall_seconds].join(' ')
    } else {
      failures++
      message='FAILED '+i+' '+code
    }
    fs.appendFileSync(dir+'progress.txt',new Date().toISOString()+' '+message+'\n')
    pump()
  })
}
function pump() {
  const cap=failures>=5 ? 0 : Number(fs.readFileSync(limit,'utf8').trim())
  if (queue.length && live<cap && (os.freemem()>1200e6 || live<1)) start(queue.shift())
  if (!live && (!queue.length || !cap)) {
    clearInterval(loop)
    if (queue.length || failures) process.exitCode=1
    else cp.execFileSync(process.execPath,['tests/sim/mix_report.mjs',dir],{stdio:'inherit'})
  }
}
const loop=setInterval(pump,1800)
pump()
