// Rebuild the shared, dyeable fixture sheet with node tools/pattern_lights.js.
// Magenta is the emission mask. Tinted cores retain their white highlights.
const fs=require('fs')
const tau=Math.PI*2,{sin,cos}=Math
const ink='#08081a',steel='#41435e',dark='#1e2039',silver='#969ebc',white='#ffafff',C='#ff00ff'
let svg='<svg xmlns="http://www.w3.org/2000/svg" width="2592" height="3960" viewBox="0 0 864 1320" stroke-linejoin="round" stroke-linecap="round">\n'
const n=x=>Number(x.toFixed(2))
function at(x,y,fn,a=0,s=1){
 svg+='<g transform="translate('+n(x)+' '+n(y)+') rotate('+n(a*180/Math.PI)+') scale('+s+')">\n'
 fn()
 svg+='</g>\n'
}
function style(f,c,w){return ' fill="'+(f||'none')+'" stroke="'+(c||'none')+'" stroke-width="'+w+'"/>\n'}
function poly(pts,f,c=ink,w=2.4,close=true){
 svg+='<'+(close?'polygon':'polyline')+' points="'+pts.map(([x,y])=>n(x)+','+n(y)).join(' ')+'"'+style(f,c,w)
}
function oval(x,y,rx,ry,f,c=ink,w=2.3){
 svg+='<ellipse cx="'+n(x)+'" cy="'+n(y)+'" rx="'+n(rx)+'" ry="'+n(ry)+'"'+style(f,c,w)
}
function line(pts,c,w=2){poly(pts,null,c,w,false)}
function neon(pts,w=4,c=C){line(pts,c,w+2);line(pts,white,w*.43)}
function pipe(p,w=10){line(p,ink,w+4);line(p,steel,w);line(p.map(([x,y])=>[x-1.5,y-1.5]),silver,1.7)}
function box(x,y,w,d,h,top='#595f7c',side=steel,front=dark){
 let a=[x-w,y],b=[x,y+w/2],c=[x+d,y+(w-d)/2],e=[x+d-w,y-d/2],up=([x,y])=>[x,y-h]
 poly([a,b,up(b),up(a)],side);poly([b,c,up(c),up(b)],front);poly([up(a),up(b),up(c),up(e)],top)
 line([up(a),up(b),up(c)],'#979fb9',1.2)
}
function base(x=0,y=0,s=1){at(x,y,()=>{
 oval(1,0,34,14,'#141326',null);box(0,1,24,24,8);box(0,-8,19,19,10)
 for(let k=0;k<3;k++)line([[-16+k*5,-12+k*2.5],[-13+k*5,-15+k*2.5]],'#ffb436',2.8)
 neon([[4,-5],[15,-10.5]],2);box(0,-18,12,12,9)
},0,s)}
function mast(h=126,x=0,y=0){at(x,y,()=>{base();box(0,-22,8,8,h-22);neon([[4,-36],[4,-h+12]],1.8)
 for(let i of [-31,-42,-h+6])box(0,i,11,11,5)
 for(let i=0;i<3;i++)line([[-6,-49-i*4],[-2,-47-i*4]],'#a5a8c8',1.4)})}
function lamp(x,y,r=13,a=0){at(x,y,()=>{oval(0,-3,r+2,r*.9,steel);oval(0,0,r,r*.79,ink,silver,1.5);oval(0,1,r*.78,r*.59,C,null);oval(-1,1,r*.5,r*.35,white,null)},a)}

function coord(u,v){return [(u-v)*35,(u+v)*17.5]}
function xy(a,r){return coord(r*cos(a),r*sin(a))}

function fixture(i,t=0){
 switch(i){
 case 0:{
 mast(124);oval(0,-124,54,21,dark);oval(0,-131,54,21,steel);oval(0,-131,41,15,ink,silver,1.6)
 for(let k=0;k<12;k++){
 let a=tau*k/12;let pt=(r,f)=>[r*cos(f),-130+r*.39*sin(f)]
 poly([pt(31,a-.22),pt(60,a-.18),pt(60,a+.18),pt(31,a+.22)],sin(a)>0?'#975027':'#69462d',ink,2)
 neon([pt(35,a),pt(54,a)],3)
 }
 oval(0,-137,25,22,C,ink,3);oval(0,-138,18,16,white,null)
 for(let j=0;j<3;j++)line([[-23,-141+j*6],[0,-136+j*6],[23,-141+j*6]],'#62381c',1.5)
 break}

 case 1:{
 mast(108);box(0,-106,17,17,10);pipe([[0,-109],[0,-142],[34,-134]],13)
 break}
 case 2:{
 let buds=[]
 for(let k=0;k<5;k++){let a=k*tau/5+.36,[x,y]=xy(a,.98+.12*sin(t*1.6));buds.push([x,y])}
 buds.sort((a,b)=>a[1]-b[1])
 mast(116)
 for(let [x,y] of buds){
 pipe([[0,-89],[x*.54,-105+y*.5],[x,-144+y]],7)
 at(x,-140+y,()=>{poly([[0,-16],[15,-6],[12,13],[0,22],[-12,13],[-15,-6]],'#633666')
 neon([[0,-10],[7,-4],[4,9],[0,15],[-4,9],[-7,-4],[0,-10]],4)
 neon([[0,-9],[0,10]],2);line([[-8,18],[7,18]],ink,4)})
 }
 lamp(0,-114,12)

 break}
 case 3:{
 for(let k of [-1,1]){let [x,y]=coord(0,1.22*k);mast(127,x,y);box(x,-117+y,16,16,11)}
 at(0,-126,()=>{
 svg+='<g transform="scale(-1 1)">' ;box(48,-24,112,16,22,'#636e88',steel,dark)
 poly([[-64,-46],[48,10],[48,32],[-64,-24]],steel)
 for(let j=-3;j<=3;j++)neon([[j*14-8,j*7-13],[j*14+1,j*7-8.5]],4)
 neon([[-60,-24],[45,28.5]],3)
 for(let j=-1;j<=1;j++)line([[j*18-7,j*9+0],[j*18,j*9+3.5],[j*18-2,j*9-2]],white,2)
 svg+='</g>'
 })
 break}

 case 4:{
 base();pipe([[0,-21],[-15,-46],[-16,-74],[0,-95]],14)
 neon([[3,-24],[-11,-49],[-11,-74]],2)
 at(0,-124,()=>{
 let pts=[];for(let k=0;k<=28;k++){let a=-.9+k*.167;pts.push([cos(a)*43,sin(a)*43])}
 line(pts,ink,21);line(pts,steel,16);line(pts,silver,10);neon(pts,5)
 oval(0,0,24,24,dark,C,3);oval(3,-2,19,19,ink,null)
 lamp(0,45,10)
 })
 break}

 case 5:{
 mast(126)
 for(let k of [2,3,0,1]){
 let [x,y]=xy(tau*k/4,1.45)
 pipe([[0,-117],[x,-117+y]],13)
 at(x,-117+y,()=>{
 poly([[-23,-12],[0,-12],[0,-20],[24,0],[0,20],[0,12],[-23,12]],steel)
 neon([[-15,0],[11,0]],4);neon([[1,-10],[13,0],[1,10]],4)
 },Math.atan2(y,x))
 }
 box(0,-119,18,18,18);lamp(0,-139,12)
 break}

 case 6:
 base();box(0,-21,15,15,40);box(0,-62,22,22,9);neon([[-12,-41],[-1,-35],[11,-41]],3)
 break
 case 7:
 mast(126);box(0,-111,16,16,13)
 break
 case 8:{
 base();box(0,-24,11,11,40)
 for(let j=0;j<3;j++)oval(0,-65-j*7,16-j*3,5-j,dark,C,2)

 break}
 case 9:{
 base();box(0,-25,12,12,41)
 for(let j=0;j<5;j++){let yy=-65-j*14,r=17+j*3+sin(t*2+j)*3;oval(0,yy,r,9,steel);oval(0,yy-3,r-1,8,dark,C,3);oval(0,yy-4,r*.58,4,white,null)}
 pipe([[0,-130],[0,-146]],5);lamp(0,-145,6)
 for(let k=0;k<3;k++){let d=14+k*10;let p=[];for(let j=0;j<=10;j++){let a=1.9+j*.125;p.push([cos(a)*d-9,sin(a)*d-111])}neon(p,2)}

 break}
 case 10:{
 poly([[-41,-14],[-27,-22],[9,-19],[18,-26],[23,-22],[21,22],[-25,19],[-41,9]],steel)
 for(let j=0;j<4;j++)line([[-34+j*6,-8],[-34+j*6,9]],ink,3)
 poly([[-6,-15],[12,-25],[12,23],[-6,14]],dark)
 for(let j=0;j<3;j++)line([[j*5,-13],[j*5+5,-5]],'#ffb239',3)
 oval(16,0,12,24,ink,silver,2);oval(17,0,9,20,C,null);oval(18,0,5,15,white,null)
 neon([[-28,-15],[-7,-15]],2)

 break}
 case 11:{
 pipe([[-27,-8],[0,2],[27,-8]],5)
 for(let s of [-1,1]){oval(s*21,-10,13,6,steel);oval(s*21,-11,9,3,ink,C,1.6)}
 box(0,0,14,14,12);lamp(0,5,9);neon([[-7,-13],[0,-10],[7,-13]],1.5)
 break}
 case 12:{
 poly([[0,-10],[29,-11],[49,-27],[53,23],[27,11],[0,10]],steel)
 line([[18,-10],[18,10]],ink,4);line([[25,-8],[25,8]],gold(),4)
 oval(51,-2,10,26,dark,silver,2)
 for(let j=-2;j<=2;j++)neon([[47,j*7-2],[55,j*7-2]],2.6)


 break}
 case 13:{
box(0,-3,40,40,41);poly([[0,-24],[-40,-44],[0,-64],[40,-44]],steel,silver,1.4);neon([[-21,-44],[0,-54],[21,-44],[0,-34],[-21,-44]],2)
 for(let s of [-1,1])for(let j=0;j<4;j++)for(let k=0;k<4;k++){
 let x=k*10+2,y=-26-k*5+j*10
 poly([[s*x,y],[s*(x+8),y-4],[s*(x+8),y+4],[s*x,y+8]],(j+k+Math.floor(t/2))%2?C:'#592666',ink,1)}
 neon([[-36,-47],[0,-29],[36,-47]],2)

 break}
 }
}
function gold(){return '#ffab4c'}
function pt(u,v,h=0){let [x,y]=coord(u,v);return [x,y-h]}
function slab(u,v,w,d,z,h,f='#363a56',l='#292d45',r='#1a1c32'){
 let a=pt(u,v,z),b=pt(u+w,v,z),c=pt(u+w,v+d,z),e=pt(u,v+d,z)
 let down=([x,y])=>[x,y+h]
 if(h){poly([b,c,down(c),down(b)],r);poly([e,c,down(c),down(e)],l)}
 poly([a,b,c,e],f,ink,1.8);line([e,c,b],'#8a91b5',1.05)
}

function nightwall(z,rot=false,finish=2.62){
 let q=(v,h,u=-2.48)=>rot?pt(v,u,h):pt(u,v,h)
 let block=(u,v,w,d,z,h,f)=>rot?slab(v,u,d,w,z,h,f):slab(u,v,w,d,z,h,f)
 block(-2.92,-2.65,.44,finish+2.65,z,z,'#505675')
 for(let k=-2.5;k<finish-.2;k+=.65){
 let b=Math.min(finish,k+.6)
 poly([q(k,z-8),q(b,z-8),q(b,8),q(k,8)],(k+2.5)%1.3<.5?'#373954':'#2b2d49',ink,1.5)
 for(let v of [k+.095,b-.095])for(let h of [13,z-13])oval(...q(v,h),1.25,1.25,silver,null)
 for(let j=0;j<3;j++)line([q(k+.11,17+j*4),q(b-.11,17+j*4)],ink,2)
 }
 block(-2.98,-2.7,.55,finish+2.78,z+5,9,'#606381')
 for(let v of [-2.58,finish-.22]){
 block(-2.99,v,.66,.31,z+8,z+8,'#6a718c')
 block(-2.99,v-.04,.79,.39,16,16,'#444967')
 for(let h of [z-14,z-20])line([q(v+.02,h,-2.32),q(v+.27,h,-2.32)],'#ffaa35',2.8)
 }
 return q
}
function wall(i,t){
 if(i==0){
 let q=nightwall(100)
 for(let v of [-1.95,-.65,.65,1.95]){
 line([q(v,89),q(v,8)],ink,18);line([q(v,88),q(v,10)],silver,13);neon([q(v,84),q(v,13)],7)
 }
 }
 if(i==1){
 let q=nightwall(83,true)
 for(let z of [56,42]){line([q(-2.24,z),q(2.28,z)],ink,13);neon([q(-2.19,z),q(2.23,z)],5)}
 for(let v of [-2,-.6,.8,2])slab(v,-2.91,.23,.34,96,9)
 }
 if(i==2){
 let q=nightwall(106)
 for(let k=0;k<6;k++){
 let v=k*.8-2
 for(let m=0;m<9;m++){
 let a=q(v-.25,22+m*8),b=q(v+.25,22+m*8)
 line([a,b],ink,7)
 }
 }
 }
 if(i==3){
 for(let rot of [false,true]){
 let q=nightwall(70,rot)
 for(let h of [29,48]){line([q(-2.48,h),q(2.38,h)],ink,12);neon([q(-2.48,h),q(2.38,h)],4)}
 }
 slab(-2.8,-2.8,.62,.62,89,89)
 for(let v of [-2.66,-2.46])neon([pt(v,-2.18,75),pt(v,-2.18,10)],2)
 }
}

function modulePlate(i){
 box(0,0,23,23,10)
 box(0,-11,19,19,7)
 neon([[-16,-18],[0,-10],[16,-18]],2)
 at(0,-19,()=>{
  if(i==0)for(let x of [-5,5])for(let y of [-5,5])oval(x+y,(x-y)/2,4,2,C,null)
  if(i==1)for(let k=-1;k<=1;k++)neon([[-9+k*4,k*3-2],[1+k*4,k*3+3]],1.5)
  if(i==2){oval(0,0,12,6,ink,C,2);lamp(0,0,5)}
  if(i==3)for(let x of [-6,6])neon([[x-7,-4],[x+7,3]],2)
  if(i==4)for(let x of [-8,8])lamp(x,0,6)
  if(i==5)for(let x of [-8,0,8])neon([[x-4,-4],[x+2,0],[x-4,4]],1.6)
 })
}
for(let i=0;i<15;i++){
 let k=Math.min(13,i)
 at(108+216*(i%4),220*Math.floor(i/4)+(i<10?180:118),()=>fixture(k,i==14?2:0),0,i==3?.9:1)
}
for(let i=0;i<4;i++)at(216+(i%2)*432,880+Math.floor(i/2)*184+162,()=>at(0,0,()=>wall(i,0),0,.73))
for(let i=0;i<6;i++)at(72+i*144,1294,()=>modulePlate(i))
fs.writeFileSync('art/props/pattern_lights.svg',svg+'</svg>\n')
