// Run node tools/entrance_art.js and import the sheet in Godot.
// First two rows are clues, last two rows show the unlocked passages.
const fs = require('node:fs')
const drawProp = require('./station_art')
const colors = {den:'#ffab47',arcade:'#ac8aff',clinic:'#54ffc2',server:'#54dbff',
 armory:'#ff716a',market:'#d19bff',roof:'#ff73bc',cache:'#ffdb60'}
let svg = '<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="2560" viewBox="0 0 1024 1280" stroke-linejoin="round" stroke-linecap="round">'
for(const open of [false,true])Object.entries(colors).forEach(([id,c],i)=>{
 svg+='<g transform="translate('+i%4*256+' '+(Math.floor(i/4)+(open?2:0))*320+')">'
 svg+=drawProp(156,84,252,c,({path,line,tube,rect,dot,group,face,side,roof,box,vent,ink,steel,dark,top,edge,pink,blue})=>{
  const light = open ? c : top
  const white = '#e1edf9'
  box(4,2,0,148,80,9,dark,ink,steel)
  roof(4,2,9,()=>{
   line('M4 4V76H144',c,3)
   for(let x of [10,117])vent(x,50,20,3)
   if(open)tube('M58 65l16 -11 16 11',c,4)
  })
  function passage(){
   face(36,38,128,()=>{
    rect(0,0,84,119,ink)
    path('M0 0l15 15v89L0 119Z',steel)
    path('M0 119l15 -17h69v17Z',dark)
    for(let i=0;i<3;i++)line('M'+(i*5)+' '+(117-i*6)+'H83',c,2,.8-i*.22)
    tube('M7 110V7H77V110',c,4)
    line('M19 90V23H66',c,2,.34)
   })
  }
  function shutter(){
   face(36,38,128,()=>{
    rect(0,0,84,119,dark)
    for(let y=2;y<118;y+=13){
     rect(0,y,84,11,steel,ink,2)
     line('M3 '+(y+1)+'h78',top)
    }
   })
  }
  function frame(f=steel,t=top){
   box(10,5,9,136,33,147,f,dark,t)
   side(10,5,156,()=>{
    vent(6,15,20,5);vent(6,101,20,4)
    line('M6 83V58',c,5)
   })
   for(let x of [120,10]){
    box(x,34,9,26,14,123,f,dark,t)
    face(x,48,132,()=>{
     rect(6,12,14,65,ink)
     tube('M13 20v49',light,4)
     vent(6,91,14,3)
    })
   }
   if(open || id==='clinic')passage()
   else shutter()
  }
  switch(id){
   case 'den':
    frame()
    box(5,3,139,146,46,15,top,dark,steel)
    face(5,49,154,()=>{
     for(let x=8;x<135;x+=21)path('M'+x+' 13l8 -11h10l-8 11Z',c,ink,1)
    })
    face(36,43,129,()=>{
     for(let p of ['M0 0H34L51 32 32 48 53 69 27 88 37 120H0Z','M84 0H40L58 33 41 48 61 69 35 90 44 120H84Z']){
      if(!open)path(p,top)
     }
     if(!open){
      line('M3 32H22L38 44M55 70L72 84H82M31 90L12 101',ink,5)
      tube('M37 0L55 32 37 48 57 69 31 89 41 119',c,5)
     }else path('M0 119V90l15 16 11 -7 9 20Z',top)
    })
    break
   case 'arcade':
    box(24,5,9,108,37,148,'#49326d','#261e45','#8459ae')
    side(24,5,157,()=>{tube('M9 17v40l18 18v46',pink,4);vent(6,126,20,3)})
    box(18,4,142,120,52,31,'#562988',steel,'#9067ca')
    face(18,56,173,()=>{
     rect(5,4,110,23,ink)
     for(let x of [16,49,82])tube('M'+x+' 21l9 -12 9 12',x==49?pink:c,4)
    })
    if(open)passage()
    else{
     face(34,42,137,()=>{
      rect(0,0,88,65,ink,c,3,8)
      ;['010000010','001000100','011111110','110111011','111111111','101111101','100000001','011000110'].forEach((row,y)=>
       [...row].forEach((v,x)=>{if(v=='1')rect(17+x*6,9+y*6,6,6,y>5?pink:blue,ink,0)}))
      tube('M31 90h26',pink)
      rect(34,102,20,19,ink,top,2)
     })
     box(21,40,59,114,32,14,'#6d488e',steel,'#997cc8')
     roof(21,40,73,()=>{for(let x of [68,85,102])dot(x,17,6,x==85?blue:pink)})
     face(44,59,92,()=>{line('M0 0v19',white,5);dot(0,0,9,pink)})
    }
    break
   case 'clinic':
    frame('#b8cadc',white)
    box(45,12,123,66,45,58,white,steel,white)
    face(45,57,181,()=>{
     rect(4,4,58,50,'#09333e',ink,3,8)
     tube('M17 29h32M33 13v32',open?c:'#267673',11)
    })
    break
   case 'server':
    frame()
    for(let x of [113,5]){
     // The inner side of the far rack is behind the recessed door.
     if(x===113){
      side(x,38,169,()=>rect(0,0,19,160,steel))
      roof(x,4,169,()=>rect(0,0,38,53,edge))
      face(x,57,169,()=>rect(0,0,38,160,dark))
     }else box(x,4,9,38,53,160,dark,steel,edge)
     face(x,57,169,()=>{
      for(let y=8;y<110;y+=14){
       rect(4,y,30,12,steel,ink,2)
       line('M9 '+(y+5)+'h10',c,3)
       dot(27,y+6,2,y%4?pink:c,ink,0)
      }
      dot(19,134,14,ink,top);dot(19,134,8,dark,c,3)
     })
    }
    face(37,28,161,()=>{
     for(let i=0;i<3;i++){
      let d='M0 '+i*8+'q41 -38 82 0'
      line(d,ink,8);line(d,i==1?c:top,3)
     }
    })
    if(!open)face(51,41,96,()=>{
     rect(0,0,54,46,ink,top,3,6)
     tube('M10 10h14v25H10ZM35 15l6 -5v25',c,4)
    })
    break
   case 'armory':
    frame('#633845')
    box(5,2,132,146,51,32,'#85313f',dark,'#af5261')
    face(5,53,164,()=>{
     for(let x of [12,104])tube('M'+x+' 16h30',c,5)
     path('M55 3h36v17L73 31 55 20Z',ink)
     line('M64 12l9 6 9 -6',c,5)
    })
    if(!open)face(36,42,129,()=>{
     for(let i of [0,42]){
      rect(i,0,42,120,steel,ink,4,5)
      for(let y of [10,80])rect(i+7,y,28,29,dark,ink,2,5)
     }
     tube('M41 6v108',c,3)
     rect(15,39,54,39,ink,top,3,5)
     rect(25,48,34,20,c,ink,1,2)
     line('M26 54h32',ink,5)
    })
    break
   case 'market':
    frame('#462653')
    for(let x=132;x>=6;x-=18){
     side(x,18,162,()=>path('M0 0L55 23v14L0 14Z',dark))
     face(x,73,139,()=>path('M0 0h18v12q-9 13 -18 0Z',x%36==6?c:'#641780'))
     group('matrix(1 -.5 1 '+(.5+23/55)+' '+(26+x)+' '+(117-x/2)+')',()=>rect(0,0,18,55,x%36==6?c:'#853cd1',ink,1.5))
    }
    face(17,67,120,()=>{
     line('M0 0v22',ink,5)
     rect(-13,20,26,40,open?pink:'#713a68',ink,3,7)
     tube('M0 29v21',open?c:top,4)
    })
    if(!open)face(36,41,83,()=>{rect(13,0,58,32,ink,top,3);line('M25 16h34',c,5)})
    break
   case 'roof':
    for(let i=0;i<3;i++)box(27,6,9+i*9,102,70-i*16,9,steel,dark,edge)
    for(let x of [119,19]){
     box(x,19,9,18,22,136,'#ba3764','#702645',pink)
     box(x-4,15,9,26,30,33)
    }
    box(9,14,121,138,31,10,'#cd3974',dark,pink)
    box(2,8,144,152,44,16,'#9c3465',dark,top)
    face(2,52,160,()=>{
     path('M-2 -16Q76 0 154 -16L148 1Q76 15 4 1Z',dark)
     tube('M6 9H146',c,4)
     for(let x of [26,125]){
      line('M'+x+' 17v32',ink,4)
      rect(x-10,47,20,30,c,ink,3,7)
      line('M'+x+' 53v17',white,4)
     }
     path('M76 9l16 17 -16 17 -16 -17Z',ink,c)
     dot(76,26,6,white)
    })
    face(11,67,97,()=>{
     line('M20 85L0 43 12 15M0 43L33 31 46 8',ink,7)
     for(let [x,y] of [[8,21],[34,32],[49,10],[0,43],[20,65]]){
      for(let a=0;a<5;a++)dot(x+Math.cos(a*1.257)*7,y+Math.sin(a*1.257)*7,6,a%2?pink:c,ink,0)
      dot(x,y,3,white,ink,0)
     }
    })
    break
   case 'cache':
    frame('#725237','#f8c959')
    box(6,6,133,144,44,28,'#bc792b',dark,c)
    face(6,50,161,()=>{
     rect(19,3,106,22,ink)
     for(let x of [42,72,102])path('M'+x+' 6l9 8 -9 8 -9 -8Z',open?white:c)
    })
    if(!open)face(78,53,69,()=>{
     dot(0,0,55,'#965418',ink,5);dot(0,0,48,dark,c,5)
     for(let i=0;i<8;i++)group('rotate('+i*45+')',()=>rect(-6,-41,12,22,'#ecaa34'))
     dot(0,0,25,steel,ink,4)
     tube('M0 -17l14 16 -14 17 -14 -17Z',c,4)
    })
  }
 })
 svg+='</g>\n'
})
fs.writeFileSync('art/terrain/secret_entrances.svg',svg+'</svg>\n')
