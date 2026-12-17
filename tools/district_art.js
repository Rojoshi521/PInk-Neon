// node tools/district_art.js, then import in Godot. Two banks of 4x2 frames.
// Local ground center is (128,284). All hard surfaces use the cell projection.
const fs = require('node:fs')
const drawProp = require('./station_art')
const colors = {sakura:'#ff70c8',meat:'#ff4759',net:'#47caff',club:'#c073ff',
 growth:'#64ff95',sky:'#ffab52',zero:'#e8f6ff',tree:'#ff70c8'}
let svg = '<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="2816" viewBox="0 0 1024 1408" stroke-linejoin="round" stroke-linecap="round">'
for(const lit of [false,true])Object.entries(colors).forEach(([id,c],i)=>{
 svg+='<g transform="translate('+i%4*256+' '+(Math.floor(i/4)+2*Number(lit))*352+')">'
 svg+=drawProp(156,84,284,c,({path,line,tube,rect,dot,group,face,side,roof,box,vent,ink,steel,dark,top,edge,pink,blue,gold})=>{
  const white='#fff5ed', wine='#822345', jade='#126554'
  function flower(x,y,r,tone){
   group('translate('+x+' '+y+') scale('+r/10+')',()=>{
    for(let a=0;a<360;a+=72)group('rotate('+a+')',()=>path('M0 0Q-9 -5 -3 -11L0 -9 3 -11Q9 -5 0 0',tone,wine,.6))
    dot(0,0,2.5,white,ink,0)
   })
  }
  function blossoms(x,y,scale){
   group('translate('+x+' '+y+') scale('+scale+')',()=>{
    path('M-42 6Q-50 -7 -31 -15Q-27 -31 -8 -25Q7 -41 19 -20Q38 -24 38 -7Q54 4 35 14Q22 32 7 21Q-11 34 -19 20Q-42 25 -42 6Z',lit?'#f52b88':'#98215f')
    for(let [u,v,r,j] of [[-31,0,13,1],[-18,-11,15,0],[-14,10,10,2],[6,5,16,1],[26,5,11,2],[18,-10,11,0],[1,-19,13,0]]){
     flower(u,v,r,(lit?['#fff0ef','#ff9dde','#ff50bc']:['#ff91c1','#ff438a','#c32078'])[j])
    }
   })
  }
  if(id==='tree'){
   box(32,1,0,92,82,15)
   box(38,7,15,80,70,24,wine,dark,steel)
   box(31,0,39,94,84,9)
   roof(42,9,49,()=>rect(0,0,72,66,ink,lit?c:wine,4,10))
   face(38,77,39,()=>tube('M12 12h56',lit?white:pink,4))
   const trunk='M125 236Q144 213 113 181T127 117L118 68M120 189L167 161 187 116M165 163L205 155 218 128M111 170L67 151 43 103M72 153L51 168 29 156M111 135L81 102 85 71M126 119L154 92 171 65'
   line(trunk,ink,19);line(trunk,'#582948',12);line(trunk,lit?c:'#b44971',3)
   path('M83 241Q124 222 105 186L125 195Q131 225 165 231L137 234 125 252 117 236Z','#572840')
   for(let b of [[113,51,1],[161,66,.93],[74,85,.94],[203,112,.89],[45,121,.82],[134,103,1.12],[178,141,.82],[79,147,.8]])blossoms(...b)
   if(lit)tube('M103 212l43 -16M110 225l34 -12',pink,4)
   flower(155,264,lit?16:10,lit?white:c)
   return
  }
  box(3,2,0,150,80,10,dark,ink,steel)
  roof(3,2,10,()=>{
   line('M3 6V77H146',c,3)
   for(let x of [10,118])vent(x,50,20,3)
   if(lit)tube('M56 68l19 -13 19 13',c,5)
  })
  function door(y,h){
   face(28,y,h,()=>{
    rect(0,0,100,h-10,ink)
    if(lit){
     for(let i=0;i<4;i++)line('M'+(i*4)+' '+(h-12-i*5)+'H99',c,3,1-i*.22)
     line('M18 '+(h-37)+'V22H84',c,3,.38)
     tube('M6 '+(h-17)+'V7H94V'+(h-17),c,4)
    }else{
     for(let x of [0,51]){
      rect(x,1,49,h-12,dark,ink,2,4)
      rect(x+5,8,39,h-27,steel,ink,2,5)
      vent(x+12,h-45,24,3)
     }
     line('M50 3V'+(h-13),c,3)
    }
   })
  }
  function pillar(x,f,cap,h=158){
   box(x,6,10,23,44,h,f,dark,cap)
   face(x,50,10+h,()=>{tube('M11 16v'+(h-65),c,4);vent(5,h-29,13,3)})
   side(x,6,h+10,()=>{vent(9,12,26,4);vent(9,h-38,26,4);line('M9 51v38',c,3)})
  }
  function stairs(){
   for(let j=0;j<4;j++)box(26,5,10+j*8,104,74-j*12,8,steel,dark,edge)
  }
  function vines(x,y,n){
   for(let j=0;j<n;j++){
    let a=x+Math.sin(j*1.2)*6, b=y+j*12
    line('M'+a+' '+b+'l'+(Math.sin((j+1)*1.2)*6-a+x)+' 12',jade,6)
    group('translate('+a+' '+b+') scale('+(j%2?-1:1)+' 1)',()=>{
     path('M0 0Q-19 -11 -21 14Q-3 16 0 0Z',j%3?jade:'#2ab963',ink,2)
     line('M-3 3l-13 7',c,2)
    })
   }
  }
  switch(id){
   case 'sakura':
    stairs()
    face(31,31,165,()=>{
     rect(0,0,94,123,'#280f2b',wine,4)
     if(lit){
      for(let i=0;i<4;i++)line('M'+(6+i*7)+' 120V'+(6+i*8)+'H'+(88-i*7)+'V120',c,4,1-i*.25)
     }else{
      for(let x=9;x<94;x+=13)line('M'+x+' 0v122',wine,5)
      for(let y of [10,62,110])line('M0 '+y+'h94',wine,6)
      dot(47,58,28,ink,c,3);flower(47,58,20,c)
     }
    })
    for(let x of [120,16]){
     box(x,12,10,20,29,171,'#c13154',wine,pink)
     box(x-4,8,10,28,37,29)
     face(x,41,177,()=>tube('M10 29v93',c,3))
    }
    box(8,10,144,140,38,12,wine,dark,pink)
    box(0,3,174,156,52,17,wine,dark,top)
    face(0,55,191,()=>{
     path('M-12 -25Q78 1 168 -25L154 -2Q78 17 2 -2Z',dark)
     tube('M1 -10Q78 9 155 -10',c,4)
     for(let x of [54,78,102])flower(x,21,9,lit?white:c)
    })
    blossoms(54,105,.9);blossoms(88,99,.64);blossoms(196,62,.56)
    break
   case 'meat':
    pillar(125,'#892e40',top);pillar(8,'#892e40',top)
    door(43,157)
    if(!lit)face(28,44,157,()=>{
     for(let i=0;i<4;i++){
      const d='M'+i*25+' 1l25 145M'+(i+1)*25+' 1l-25 145'
      line(d,ink,6);line(d,edge,2)
     }
    })
    box(4,3,154,148,50,31,'#842338',dark,'#bd4c53')
    face(4,53,185,()=>{
     rect(6,5,136,21,ink)
     for(let j=9;j<130;j+=19)path('M'+j+' 23l7 -15h10l-7 15Z',gold)
     rect(45,-4,58,41,dark)
     tube('M57 8l17 14 17 -14',c,6)
    })
    for(let x of [14,113])box(x,9,185,26,28,14,c,wine,'#ffb68b')
    side(8,6,165,()=>{for(let x of [12,30]){line('M'+x+' 0v144',ink,12);line('M'+x+' 0v144',top,6)}})
    break
   case 'net':
    for(let x of [122,5]){
     box(x,7,10,29,39,175,dark,steel,edge)
     face(x,46,185,()=>{for(let y=12;y<170;y+=13){line('M6 '+y+'h17',ink,8);line('M8 '+y+'h8',y%2?blue:c,3)}})
    }
    face(77,48,99,()=>{
     for(let i=0;i<4;i++){
      let r=63-14*i,h=r*1.32
      let d='M0 -'+h+'L'+r+' -'+h*.48+'V'+h*.48+'L0 '+h+' -'+r+' '+h*.48+'V-'+h*.48+'Z'
      path(d,ink,steel,10);line(d,c,3,lit?1-i*.17:.62)
     }
     if(!lit)tube('M-19 -10l-11 10 11 10M19 -10l11 10 -11 10M6 -19L-6 19',blue,4)
    })
    break
   case 'club':
    pillar(125,'#592f80',pink);pillar(8,'#592f80',pink)
    door(47,150)
    box(4,3,143,148,56,39,'#432462',dark,'#764fb2')
    face(4,59,182,()=>{
     rect(4,4,140,31,ink)
     for(let i=0;i<15;i++){
      let h=5+16*Math.abs(Math.sin(i*.8))
      line('M'+(11+i*9)+' '+(20-h/2)+'v'+h,i%3?pink:c,5)
     }
     dot(74,12,33,dark,ink,4);dot(74,12,26,ink,c,4);tube('M84 -4L64 28',pink,5)
    })
    for(let x of [29,127])face(x,72,63,()=>{line('M0 0v50',ink,10);line('M0 0v50',gold,5);dot(0,0,7,gold)})
    if(!lit)face(29,72,63,()=>{line('M0 0Q49 51 98 0',ink,11);line('M0 0Q49 51 98 0',pink,6)})
    break
   case 'growth':
    box(10,6,10,136,40,128,jade,dark,steel)
    face(78,46,74,()=>{
     dot(0,0,65,steel,ink,4);dot(0,0,56,ink,c,4)
     for(let i=0;i<8;i++)group('rotate('+45*i+')',()=>dot(0,60,3,edge))
     for(let i=0;i<4;i++)line('M-'+(25+i*5)+' '+(44-i*7)+'h'+(50+i*10),c,3,1-i*.22)
     path('M-13 9Q-43 -24 25 -33Q31 16 -13 9',jade,c,2)
     line('M-18 14L13 -21',c,4)
    })
    box(5,1,138,146,51,14,jade,steel,top)
    for(let x of [20,64,107])box(x,8,152,25,30,x==64?41:20,steel,dark,jade)
    for(let x of [33,65,100])vines(x,142-x*.45,4)
    vines(185,92,7);vines(222,184,4);vines(83,234,4)
    break
   case 'sky':
    stairs()
    for(let x of [125,11])box(x,9,10,20,38,161,edge,steel,white)
    face(34,25,144,()=>{
     for(let j=0;j<3;j++)line('M8 '+(23+j*23)+'l34 -17 34 17',c,6,.25+j*.26)
    })
    box(4,6,148,148,50,35,'#c56923',steel,white)
    face(4,56,183,()=>{
     rect(6,4,136,27,ink)
     for(let x of [19,58,97])tube('M'+x+' 24l14 -13 14 13',c,5)
    })
    for(let x of [116,9]){
     box(x,24,10,31,54,72,steel,dark,edge)
     face(x,78,82,()=>{rect(4,6,23,30,ink);tube('M8 24l8 -9 8 9',c,4);vent(6,48,19,3)})
     roof(x,24,83,()=>rect(6,9,19,35,c))
    }
    break
   case 'zero':
    box(7,3,10,142,37,156,'#141424',ink,steel)
    door(40,153)
    box(2,2,152,152,54,41,ink,dark,steel)
    face(2,56,193,()=>{
     rect(5,4,142,33,ink,edge,2)
     tube('M18 29V12l12 12 12 -12v17M62 30L74 10M92 11h13v19H92ZM117 11h13v19h-13Z',c,4)
    })
    for(let x of [124,9]){
     box(x,36,10,23,44,68,dark,ink,steel)
     face(x,80,78,()=>{tube('M5 12h13',c,4);vent(5,39,13,3)})
    }
    break
  }
 })
 svg+='</g>\n'
})
fs.writeFileSync('art/terrain/district_gates.svg',svg+'</svg>\n')
