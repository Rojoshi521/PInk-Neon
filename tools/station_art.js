// Run node tools/station_art.js, then reimport in Godot.
// Cabinet axes follow CellGrid.project. Local panel coordinates point down.
const fs = require('node:fs')
const ink='#09091e', steel='#343452', dark='#19192f', top='#575678', edge='#989ec0'
const pink='#ff249a', blue='#20dafa', gold='#ffac21', mint='#51fa91', violet='#a14bff'
const spectrum=[pink,'#ff4331',gold,violet,blue,mint]
let svg,H,W,D,A,origin
function path(d,fill=ink,stroke=ink,width=3,opacity=1){
 svg+=`<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${width}" opacity="${opacity}"/>`
}
function line(d,c,w=2,o=1){path(d,'none',c,w,o)}
function tube(d,c,w=5){
 line(d,c,w+13,.13); line(d,c,w+6,.28); line(d,c,w); line(d,'#fff8ec',w*.34,.88)
}
function rect(x,y,w,h,f,s=ink,b=3,r=0){
 path(`M${x+r} ${y}h${w-r*2}l${r} ${r}v${h-r*2}l-${r} ${r}h-${w-r*2}l-${r} -${r}v-${h-r*2}Z`,f,s,b)
}
function dot(x,y,r,f,s=ink,b=2){
 svg+=`<circle cx="${x}" cy="${y}" r="${r}" fill="${f}" stroke="${s}" stroke-width="${b}"/>`
}
function group(t,fn){svg+='<g transform="'+t+'">';fn();svg+='</g>'}
function plane(x,y,z,s,fn){
 group(`matrix(1 ${s} 0 1 ${8+x+y} ${origin+(y-x)/2-z})`,fn)
}
function face(x,y,z,fn){plane(x,y,z,-.5,fn)}
function side(x,y,z,fn){plane(x,y,z,.5,fn)}
function roof(x,y,z,fn){group(`matrix(1 -.5 1 .5 ${8+x+y} ${origin+(y-x)/2-z})`,fn)}
function rivet(x,y){
 dot(x,y,2.6,ink,ink,1)
 dot(x,y-.8,1.6,edge,edge,0)
}
function bevel(w,h){
 line(`M3 ${h-3}h${w-6}v-${h-6}`,ink,3,.46)
 line(`M3 ${h-6}V3h${w-8}`,edge,1.6,.65)
 if(w>25 && h>22)for(let x of [6,w-6])for(let y of [6,h-6])rivet(x,y)
}
function box(x,y,z,w,d,h,f=steel,l=dark,t=top){
 side(x,y,z+h,()=>{rect(0,0,d,h,l);bevel(d,h)})
 face(x,y+d,z+h,()=>{rect(0,0,w,h,f);bevel(w,h)})
 roof(x,y,z+h,()=>{rect(0,0,w,d,t);bevel(w,d);line(`M2 2v${d-4}h${w-4}`,edge)})
}
function vent(x,y,w,n,c=ink){
 for(let i=0;i<n;i++){
  line(`M${x} ${y+i*7+2}h${w}`,top,4)
  line(`M${x} ${y+i*7}h${w}`,c,4)
 }
}
function rainbow(x,y,w,h){
 spectrum.forEach((c,i)=>rect(x+i*w/6,y,w/6-1,h,c,ink,1))
}
function chip(x,y,c,r=1){
 group(`translate(${x} ${y}) scale(${r})`,()=>{
  for(let i=-6;i<=6;i+=6)line(`M-15 ${i}h30M${i} -15v30`,c,3)
  rect(-10,-10,20,20,ink,c,2)
  rect(-5,-5,10,10,c,'white',1)
 })
}
function deck(){
 box(0,0,0,W,D,13,dark,steel)
 face(0,D,13,()=>{
  for(let x of [8,W-32])tube('M'+x+' 7h24',A,3)
  vent(W/2-14,6,28,1)
 })
 side(0,0,13,()=>tube('M10 7h24',A,3))
 roof(0,0,13,()=>{
  for(let i=0;i<4;i++)line('M'+(W/2-17+10*i)+' '+(D-8)+'l-5 6',gold,4)
 })
}
function shell(h,d=D-22,w=W-20,x=10){
 box(x,8,13,w,d,h)
 side(x,8,h+13,()=>{
  rect(5,7,d-10,h-14,'#25203d',ink,2,4)
  vent(11,h-35,d-22,4)
  tube('M11 17v'+(h*.34),A,4)
  for(let i=0;i<3;i++)line(`M${d-19} ${h-48-i*7}l6 -4`,gold,3)
 })
 roof(x,8,h+13,()=>{vent(9,8,w*.38,3);rect(w-37,5,31,d-10,steel,ink,2,3)})
}
function cap(z,d=D-16){
 box(6,5,z,W-12,d,17,steel,'#392542','#635878')
 face(6,d+5,z+17,()=>{rainbow(13,5,W-38,7)})
 roof(6,5,z+17,()=>{
  rect(9,6,W-30,d-12,steel,ink,2,4)
  vent(16,13,W*.35,Math.floor((d-19)/7))
  rect(W-65,10,42,d-20,top,ink,2,3)
  rivet(W-59,16);rivet(W-29,d-16)
  for(let i=0;i<3;i++)line('M'+(W-53+i*8)+' '+(d/2+5)+'l5 -10',A,4)
 })
}
function banner(z,c,icon){
 side(4,14,z,()=>{
  path('M0 0h39v61L20 51 0 61Z','#481439',c,2)
  line('M-4 0h48',ink,7);line('M-4 -1h48',edge,2)
  group('translate(20 28)',icon)
 })
}
function vending(rare){
 shell(158);cap(171)
 face(10,D-14,171,()=>{
  rect(5,6,126,34,rare?'#542506':'#4d0e40',A,2,6)
  if(rare) tube('M42 13l12 9 14 -12 14 12 12 -9 -5 19H47Z',gold,4)
  else {chip(68,23,pink,.85);tube('M16 22h28M92 22h28',A,3)}
  rect(6,47,90,74,ink,top,3,4)
  spectrum.forEach((c,i)=>{
   let x=22+(i%3)*29,y=i<3?66:102
   if(rare)c=gold
   dot(x,y,14,dark,c,1)
   chip(x,y,c,.71)
  })
  rect(101,49,28,68,dark,ink,3,4)
  tube('M108 60h14v10h-14Z',rare?gold:blue,3)
  vent(108,81,14,3,rare?gold:blue)
  rect(10,128,85,23,ink,top,3,3)
  tube('M19 133h65',A,3);vent(104,131,23,3,gold)
 })
 banner(156,A,()=>chip(0,0,A))
 if(rare){
  for(let x of [10,136])box(x,10,187,10,59,6,'#9b4a13','#703008',gold)
  roof(0,0,188,()=>chip(78,37,gold,1.5))
 }
}
function generator(){
 shell(119,55,108,37);cap(132,62)
 for(let x of [50,105]){
  box(x,15,149,30,30,17)
  roof(x,15,166,()=>{dot(15,15,11,ink);dot(15,15,7,dark,gold,3)})
 }
 face(37,63,132,()=>{
  rect(7,6,94,83,ink,top,3,7)
  dot(54,47,34,'#3b1036',pink,3)
  path('M57 16L33 52H51L46 78 76 40H58L66 16Z',gold,'#fff4c1',2)
  vent(15,97,76,3)
 })
 for(let x of [8,128]){
  box(x,47,13,23,30,75)
  face(x,77,88,()=>{tube('M11 9v36',pink);vent(5,54,13,3,gold)})
 }
 side(8,0,156,()=>{
  for(let i of [0,17]){
   const d=`M${i+34} 7Q${i+7} -8 ${i+7} 26V51L${i+20} 68V101H49`
   line(d,ink,13);line(d,top,8);line(d,'#e387ba',2)
  }
 })
 box(54,64,13,48,16,31)
 face(54,80,44,()=>tube('M19 7a9 9 0 1 0 10 0M24 4v9',pink,3))
}
function tuner(){
 shell(121);cap(134)
 box(55,18,151,44,42,13)
 roof(55,18,164,()=>dot(22,21,14,ink,pink,4))
 group('translate(124 42)',()=>{
  path('M0 -30L25 0 0 30 -25 0Z','#811457',pink,4)
  tube('M0 -26L11 0 0 26 -11 0Z',pink,3)
 })
 face(10,70,134,()=>{
  rect(8,7,120,75,ink,top,3,7)
  path('M56 26H80L100 73H36Z','#891863','none',0)
  tube('M57 25h22M29 35l-9 10 9 10M107 35l9 10 -9 10',pink,5)
  tube('M48 66h40',pink,3)
 })
 box(14,66,21,128,15,28)
 roof(14,66,49,()=>rainbow(4,2,120,11))
 face(14,81,49,()=>tube('M12 15h104',pink,3))
}
function skull(){
 path('M-21 -15L-12 -23H12L21 -15V4L10 12V21H-10V12L-21 4Z','#ff95d9',pink,4)
 path('M-17 -9L-3 -3V4H-11L-17 0ZM17 -9L3 -3V4H11L17 0Z')
 line('M-4 14v7M4 14v7',ink,3)
}
function vault(){
 shell(143);cap(156)
 face(10,70,156,()=>{
  rect(5,6,126,131,dark,ink,4,15)
  dot(68,71,56,top)
  dot(68,71,49,ink)
  spectrum.forEach((c,i)=>group(`translate(68 71) rotate(${60*i})`,()=>line('M-18 -38Q0 -47 18 -38',c,8)))
  dot(68,71,33,steel,ink,5)
  dot(68,71,28,'#450e37',pink,2)
  tube('M59 68v-8a9 9 0 0 1 18 0v8',pink,5)
  rect(53,67,30,21,'#ff81ce',pink,3,3)
  line('M68 73v8',ink,5)
 })
 for(let x of [5,134]){
  for(let z of [13,101])box(x,56,z,17,22,49)
  face(x,78,150,()=>tube('M8 9v29M8 97v29',pink,4))
 }
}
function corporate(){
 const brass='#bc762a', ivory='#ede6ca', slate='#202137'
 box(8,6,13,140,62,155,slate,dark,steel)
 side(8,6,168,()=>{
  rect(6,8,50,139,slate,brass,2,6)
  vent(13,119,36,4)
  for(let i=0;i<3;i++)tube('M'+(18+i*13)+' 25v'+(i===1?69:50),gold,5)
 })
 face(8,68,168,()=>{
  rect(6,6,128,143,ink,brass,4,13)
  for(let x of [12,72]){
   rect(x,12,56,131,steel,ink,3,9)
   rect(x+6,20,44,115,slate,brass,2,6)
  }
  tube('M70 12v131',gold,3)
  for(let y of [24,117])for(let x of [6,109])rect(x,y,25,14,ivory,ink,3,3)
  path('M70 25L119 76 70 127 21 76Z',ink,gold,4)
  path('M70 36L108 76 70 116 32 76Z','#572e17',ivory,2)
  tube('M52 85V68M70 95V54M88 85V68',gold,8)
 })
 for(let x of [4,132]){
  box(x,66,13,20,10,158,ivory,steel,edge)
  face(x,76,171,()=>{
   rect(3,15,14,128,dark,ink,2,4)
   tube('M10 23v79',gold,4)
   vent(7,115,6,3,pink)
  })
 }
 box(4,6,171,148,70,14,brass,slate,ivory)
 roof(4,6,185,()=>{
  rect(7,7,134,56,slate,ink,2,6)
  for(let x of [15,104])vent(x,16,27,6,brass)
  chip(74,35,gold,1.5)
 })
 face(4,76,185,()=>tube('M20 7h108',gold,3))
}
function beacon(){
 for(let i=0;i<3;i++){
  let k=10+i*12
  box(k,k,13+i*30,W-k*2,D-k*2,30)
  face(k,D-k,43+i*30,()=>{
   tube('M10 14h'+(W-k*2-20),pink,5)
  })
  side(k,k,43+i*30,()=>vent(9,8,D-k*2-18,3,i==1?gold:top))
 }
 roof(60,60,104,()=>dot(0,0,21,'#ffe3fa',pink,7))
 group(`translate(128 ${origin-104})`,()=>{
  path('M-14 0L-59 -117H59L14 0Z',pink,'none',0,.22)
  for(let i=0;i<8;i++)line(`M${-13-i*3} ${-7-i*6}h${26+i*6}`,pink,2,.55)
  group('translate(0 -100) scale(2)',()=>{
   tube('M-32 -13v-11h12M32 -13v-11H20M-32 11v12h12M32 11v12H20',pink,3)
   skull()
  })
 })
}
function bounty(){
 for(let x of [17,117]){
  box(x,12,13,22,58,37);box(x,23,50,22,23,132)
  face(x,70,50,()=>vent(4,9,14,3,gold))
 }
 box(6,17,55,144,33,111)
 cap(166,47)
 face(6,50,166,()=>{
  rect(4,4,136,103,dark,ink,3,5)
  for(let i=0;i<3;i++)group(`translate(${10+i*43} 25) rotate(${[3,-4,1][i]})`,()=>{
   rect(0,0,37,67,'#f59784',ink,2)
   rect(4,6,29,35,'#5c2a47',ink,1)
   dot(18,20,8,ink);path('M6 40V33L18 27 31 33V40Z')
   line('M13 20h10',pink,3);vent(5,48,26,2)
   rect(12,-3,12,7,top)
  })
  tube('M13 12h118M13 100h118',pink,4)
 })
 banner(155,pink,()=>{dot(0,0,12,ink,pink,3);tube('M-17 0h34M0 -17v34',pink,2)})
}
function fence(){
 shell(136,32);cap(149,46)
 face(10,40,149,()=>{
  rect(5,6,126,92,ink,top,2)
  path('M32 93L37 76 53 70 46 55 57 33 82 29 95 54 87 74 105 82 108 94Z','#532258',pink,2)
  path('M56 52L80 42 88 56 76 74H62Z')
  tube('M62 56l6 2M76 57l5 -4',gold,4);line('M51 81l10 -6 7 9 11 -9 9 5',gold,3)
  tube('M16 36v42M119 36v42',pink)
 })
 box(6,39,127,144,28,13)
 roof(6,39,140,()=>{for(let i=0;i<8;i++)rect(i*18,0,18,28,i%2?pink:'#711047',ink,1)})
 face(6,67,140,()=>tube('M8 8h128',pink,4))
 box(10,38,13,136,40,44)
 roof(10,38,57,()=>spectrum.forEach((c,i)=>chip(14+i*22,27,c,.56)))
 face(10,78,57,()=>{tube('M30 13h76M30 30h76',pink,3);vent(6,12,16,4);vent(114,12,16,4)})
 banner(134,gold,()=>chip(0,0,gold))
}
function rehab(){
 shell(134);cap(147)
 face(10,70,147,()=>{
  for(let x of [7,70]){
   rect(x,8,59,120,'#084460',ink,4,7)
   line(`M${x+5} 80l49 -49M${x+5} 102l49 -49`,'#19879f',9)
   tube(`M${x+5} 26v84`,blue,3)
  }
 })
 box(38,52,93,80,27,67,dark)
 face(38,79,160,()=>{
  rect(3,3,74,61,'#321032',blue,2,9)
  tube('M31 12h18v13h14v17H49v14H31V42H17V25H31Z',pink,5)
 })
 for(let x of [6,127]){
  box(x,50,13,23,30,76)
  face(x,80,89,()=>{tube('M11 8v37',pink);vent(5,55,13,3,gold)})
 }
 side(10,8,147,()=>{rect(6,19,49,73,'#063650');tube('M9 56h10l6 -18 9 36 6 -18h11',blue,4)})
}
function bench(){
 shell(123,24);cap(136,32)
 face(10,32,136,()=>{
  rect(10,7,116,66,'#062b46',ink,4,6)
  for(let i=0;i<8;i++)group(`translate(68 40) rotate(${45*i})`,()=>line('M0 -26v9',blue,8))
  dot(68,40,17,dark,blue,5);dot(68,40,7,blue)
  tube('M3 16v36M133 16v36',pink)
 })
 box(11,25,13,134,50,46)
 face(11,75,59,()=>{
  for(let x of [5,49,93])rect(x,5,36,36,dark,ink,2,3)
  tube('M14 14l18 18M32 14L14 32',pink,4)
  tube('M111 12v22M100 23h22',mint,4)
  vent(55,14,24,3)
 })
 box(5,27,59,146,53,9)
 roof(5,27,68,()=>{
  rect(32,7,85,40,dark,blue,2)
  line('M54 27h39M55 18l8 9 -8 9M94 18l-8 9 8 9',edge,6)
  vent(123,9,16,5,gold)
 })
 box(11,42,68,20,26,16)
}
function slots(){
 shell(157,72,96,10)
 box(5,29,170,106,53,26)
 face(5,82,196,()=>rainbow(5,9,96,10))
 face(58,82,196,()=>{
  dot(0,-9,31,'#411043',pink,4)
  path('M9 -29A21 21 0 1 0 21 0A20 20 0 0 1 9 -29Z','#ff9edc',pink,2)
 })
 face(10,80,170,()=>{
  rect(3,6,90,64,ink,blue,3,3)
  for(let i=0;i<3;i++){
   let x=i*28+8
   rect(x,11,24,53,dark,top,1)
   tube(`M${x+5} 23h14l-11 29`,[pink,gold,mint][i],5)
  }
  tube('M9 104v40M87 104v40',blue)
  dot(48,125,17,blue);dot(55,120,14,steel,steel)
 })
 box(7,77,76,102,20,25)
 roof(7,77,101,()=>[pink,gold,mint].forEach((c,i)=>rect(9+30*i,3,23,14,c)))
 face(7,97,101,()=>tube('M16 12h70',pink,4))
 let d=`M197 ${origin-88}l41 -83`
 line(d,ink,14);line(d,edge,7)
 dot(230,origin-171,16,'#ff1538',ink,4);dot(226,origin-176,5,'#fff')
 side(10,8,170,()=>{for(let i=0;i<8;i++)line('M'+(7+8*i)+' 96v-'+[12,35,25,55,72,45,20,31][i],violet,5)})
}
// Entrances use the same projection, steelwork and neon strokes as stations.
module.exports = function drawProp(width,depth,ground,accent,draw){
 W=width; D=depth; origin=ground+(W-D)/4; A=accent
 svg=''
 draw({path,line,tube,rect,dot,group,face,side,roof,rivet,box,vent,chip,
  ink,steel,dark,top,edge,pink,blue,gold,mint,violet})
 return svg
}
if(require.main===module)for(const [name,draw] of Object.entries({
 microchips:()=>vending(false),exchange:()=>vending(true),generator,tuner,vault,
 beacon,bounty,fence,rehab,workbench:bench,slots,corporate
})){
 if(process.argv[2] && process.argv[2]!==name)continue
 H=name==='beacon'?352:name==='slots'?320:308
 W=name==='beacon'?120:name==='slots'?132:156
 D=240-W
 origin=H-66+(W-D)/4
 A=['exchange','corporate'].includes(name)?gold:['workbench','rehab'].includes(name)?blue:pink
 svg=`<svg xmlns="http://www.w3.org/2000/svg" width="512" height="${H*2}" viewBox="0 0 256 ${H}" stroke-linejoin="round" stroke-linecap="round">`
 deck();draw()
 fs.writeFileSync('art/terrain/special/'+name+'.svg',svg+'</svg>\n')
}
