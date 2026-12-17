// Rebuild the top-down sprite atlas with node tools/surface_art.js.
// Each 224-unit cell includes a gutter around a 216-unit tile.
const fs = require('node:fs')
let out = '<svg xmlns="http://www.w3.org/2000/svg" width="1792" height="1344" viewBox="0 0 896 672" stroke-linejoin="round" stroke-linecap="round">\n'
const ink='#080d22', steel='#354461', lip='#879ab8', white='#e4ffff'
const aqua='#23e6ff', gold='#ffbf26', mint='#47ffcf', violet='#ad52ff'
function grad(id,...colors){
 out+='<linearGradient id="'+id+'" x2=".3" y2="1">'+colors.map((c,i)=>'<stop offset="'+i/(colors.length-1)+'" stop-color="'+c+'"/>').join('')+'</linearGradient>\n'
}
out+='<defs>\n'
grad('rim','#b2c4e3','#516485','#242b48','#617296')
grad('lake','#10427d','#13a3d7','#124889','#1dd7f0')
grad('slick','#090916','#34185a','#0a0922','#1e1544')
grad('film','#6c63ff','#ff55be','#ffa758','#a7ff71','#35ecff','#5742cd')
grad('frost','#d6ffff','#52c6fc','#4f83e2','#84faff')
grad('acid','#236b46','#7ec51c','#2e7727','#bcfd2c')
grad('well','#0e0831','#2a1061','#6c1ebc')
grad('copper','#ff9863','#9c3c3c','#562337')
out+='</defs>\n'
function group(t,fn){
 out+='<g transform="'+t+'">\n';fn();out+='</g>\n'
}
function turn(a,fn){group('rotate('+a+')',fn)}
function tile(i,fn){group('translate('+(112+i%4*224)+' '+(112+Math.floor(i/4)*224)+')',fn)}
function path(d,f,s='none',w=1,o=1){
 out+=`<path d="${d}" fill="${f}" stroke="${s}" stroke-width="${w}" opacity="${o}"/>\n`
}
function line(d,s,w=2,o=1){path(d,'none',s,w,o)}
function dot(x,y,r,f,s='none',w=1){
 out+=`<circle cx="${x}" cy="${y}" r="${r}" fill="${f}" stroke="${s}" stroke-width="${w}"/>\n`
}
function panel(x,y,w,h,f,s=ink,b=3,r=0){
 path(`M${x+r} ${y}h${w-2*r}l${r} ${r}v${h-2*r}l-${r} ${r}h-${w-2*r}l-${r} -${r}v-${h-2*r}Z`,f,s,b)
}
function bolt(x,y){dot(x,y,5,ink);dot(x,y-1,3,lip);line('M'+(x-2)+' '+y+'l4 -2',steel,1.4)}
function frame(c){
 panel(-106,-106,212,212,'url(#rim)',ink,4,17)
 panel(-94,-94,188,188,ink,steel,3,23)
 for(let a=0;a<360;a+=90)turn(a,()=>{
  bolt(-88,-88)
  line('M-63 -99h126',ink,9)
  line('M-57 -99h26M31 -99h26',c,5)
  for(let j=-2;j<=2;j++)line('M'+(j*9-2)+' -96l4 -6',lip,3)
  path('M-88 -75V-56L-56 -88H-75Z',steel,ink,2)
  line('M-81 -68l13 -13',c,3)
 })
}
function pool(fill,c,d){
 path(d,'url(#'+fill+')',ink,7)
 line(d,c,3)
}
tile(0,()=>{
 pool('lake','#67ebff','M-102 -84Q-95 -105 -59 -96T10 -98Q38 -107 64 -94T102 -71L98 -4Q87 34 101 61Q106 96 68 97Q42 83 9 98T-49 93Q-98 107 -99 74L-94 8Z')
 for(let i=0;i<4;i++)turn(i*90,()=>{
  path('M-91 -77Q-67 -98 -27 -84Q-53 -83 -68 -67Q-89 -46 -90 -16Z','#2dbdee')
  line('M-86 -74q15 -12 34 -9M-43 -82l10 2M-81 -53l-3 14',white,3)
  line('M-68 -65Q-58 -33 -31 -34Q-48 -10 -35 13M-31 -34Q-12 -44 -11 -67','#72eaff',2,.6)
  dot(-90,24,4,white);dot(-83,34,2,white)
 })
})
tile(1,()=>{
 pool('slick','#9062cc','M-95 -64Q-87 -102 -43 -92Q-8 -72 25 -95Q79 -114 93 -68C102 -45 69 -16 95 13Q116 55 75 81Q60 107 18 92Q-24 78 -47 97Q-93 102 -96 60Q-74 12 -92 -16Z')
 path('M-82 -59C-39 -122 8 -15 63 -80C42 -9 -43 -54 -47 21Q-66 57 -85 28C-47 25 -29 -59 -82 -59Z','url(#film)')
 path('M-60 74C-11 55 -7 -38 71 -36C7 -16 59 54 80 12Q69 76 16 56Q-10 46 -60 74Z','url(#film)')
 line('M-82 -38Q-59 -35 -71 -5M11 74Q53 96 74 54M30 -84Q53 -94 67 -85','#c8acff',4)
 for(let [x,y,r] of [[-72,55,9],[26,12,11],[48,31,5],[-6,-65,6],[66,-10,8]]){
  dot(x,y,r,ink,'#9572df',2);dot(x-2,y-2,2,white)
 }
})
tile(2,()=>{
 panel(-105,-105,210,210,'url(#frost)','#227bad',4,12)
 for(let i=0;i<4;i++)turn(i*90,()=>{
  path('M-99 -94L-41 -65 -63 -30 -96 3Z','#8feaff')
  path('M-99 -94L6 -101 -41 -65Z','#c6ffff')
  path('M-96 3L-63 -30 -74 47Z','#398bca')
  line('M-99 -94L-41 -65 -63 -30 -96 3M-41 -65L-7 -43 -20 -22M-7 -43L16 -39M-63 -30L-74 47',white,2.6)
  line('M-84 -100h78',white,4)
 })
 for(let a=0;a<360;a+=60)turn(a,()=>{
  line('M0 0V-51M-16 -44L0 -29 16 -44','#226ab5',9)
  line('M0 0V-51M-16 -44L0 -29 16 -44',white,5)
 })
})
tile(3,()=>{
 frame(gold)
 for(let i=-3;i<=3;i++){
  let w=Math.abs(i)==3?69:86
  panel(-w,24*i-10,2*w,20,steel,ink,2,4)
  line('M'+(5-w)+' '+(24*i-4)+'h'+(2*w-10),lip,3)
  for(let x of [-1,1])dot(x*(w-9),i*24,4,gold)
 }
 turn(-45,()=>{
  dot(0,0,63,ink,gold,4)
  path('M8 -54L-35 7H-7L-18 54 36 -9H6L23 -54Z',gold,'#fff4a2',3)
 })
})
tile(4,()=>{
 frame(violet)
 dot(0,0,90,'url(#well)',ink,4)
 for(let a=0;a<360;a+=60)turn(a,()=>{
  path('M-6 -89H6L12 -75 0 -64 -12 -75Z',steel,ink,3)
  line('M-6 -78L0 -72 6 -78','#db94ff',3)
  path('M10 -68Q76 -32 29 27Q55 -28 10 -68Z','#9146e1')
 })
 dot(0,0,34,'#070219','#e277ff',5)
 dot(0,0,25,'#060317','#5720a2',2)
})
tile(5,()=>{
 panel(-108,-105,216,210,ink,ink,1)
 for(let a of [0,180])turn(a,()=>{
  panel(-108,-105,216,32,'url(#rim)',ink,3,4)
  for(let i=-90;i<=90;i+=36){
   panel(i-13,-101,26,24,steel,ink,2,4)
   line('M'+(i-8)+' -82l10 -14',gold,6)
  }
  line('M-106 -69h212',lip,4)
 })
})
tile(6,()=>{
 pool('acid','#bcff49','M-86 -78C-57 -114 -34 -66 -13 -85Q11 -112 45 -87C83 -99 112 -42 86 -11C63 19 114 18 90 65Q80 102 42 88Q31 81 9 96Q-23 109 -47 78Q-96 97 -95 45C-77 -4 -113 -27 -86 -78Z')
 for(let [x,y,r] of [[-54,-49,31],[10,-60,22],[53,-37,28],[-54,35,25],[25,38,41],[69,54,14],[-21,55,11]]){
  dot(x,y,r,'#41862a','#96db1b',3)
  dot(x+3,y+3,r*.7,'#55ab1c')
  dot(x-r*.42,y-r*.45,r*.19,'#e7ff97')
 }
 line('M-89 51q1 29 31 24M39 -81q28 -10 42 15M-16 78q13 18 32 6','#edff94',4)
})
tile(7,()=>{
 frame('#ff6032')
 for(let i=-3;i<=3;i++){
  let w=Math.abs(i)==3?66:86
  panel(-w,24*i-10,2*w,20,'url(#copper)',ink,2,5)
  for(let x of [-1,1])bolt(x*(w-9),24*i)
 }
 turn(-45,()=>{
  dot(0,0,50,ink,'#ed6145',3)
  for(let x of [-22,0,22])line('M'+x+' 27c-21 -19 20 -32 0 -54','#ff7545',6)
 })
})
tile(8,()=>{
 frame('#ff6dd1')
 for(let a=0;a<360;a+=60)turn(a,()=>{
  path('M-36 -69L0 -88 36 -69 23 -45H-23Z','#4b265b',ink,4)
  line('M-26 -68L0 -81 26 -68','#f27add',5)
  line('M-17 -58L0 -67 17 -58','#ab7efe',3)
 })
 path('M0 -37L36 0 0 37 -36 0Z','#55247b','#ff97ee',4)
 path('M0 -22L22 0 0 22 -22 0Z','#ffd1ff')
})
tile(9,()=>{
 frame(mint)
 dot(0,0,90,'url(#rim)',ink,3)
 dot(0,0,76,'#0e3b4b',ink,5)
 for(let i=0;i<24;i++)turn(i*15,()=>line('M0 -81v-6',ink,3))
 turn(-45,()=>path('M-17 -54H17V-17H54V17H17V54H-17V17H-54V-17H-17Z',mint,white,4))
})
tile(10,()=>{
 frame('#60ff91')
 dot(0,0,90,'#102539','#439681',3)
 for(let i=0;i<12;i++)turn(i*30,()=>{
  const h=i%2?83:69
  path('M0 -8Q-43 -37 0 -'+h+'Q34 -48 0 -8Z',i%2?'#28da76':'#0a995f','#053830',3)
  path('M0 -12Q-27 -38 0 -'+(h-6)+'Q-7 -42 0 -12Z',i%2?'#a4f95e':'#55ee86')
  line('M0 -13Q-6 -39 0 -'+(h-10),'#acff99',2)
 })
 for(let i=0;i<6;i++)turn(i*60,()=>path('M0 0Q-26 -17 0 -41Q26 -17 0 0Z','#ccfff3','#329878',2))
 dot(0,0,13,gold,'#fff9ae',4)
})
// One repeating section of the moving tread.
tile(11,()=>{
 for(let i=-108;i<108;i+=36){
  panel(i+1,-65,34,130,steel,ink,2,4)
  line('M'+(i+6)+' -59v118',lip,3)
  for(let y of [-53,53])dot(i+20,y,4,ink)
 }
 for(let x=-72;x<=72;x+=72){
  const d='M'+(x-16)+' -38l32 38 -32 38'
  line(d,ink,21);line(d,gold,13);line(d,'#fff190',4)
 }
})
fs.writeFileSync('art/terrain/surfaces.svg',out+'</svg>\n')
