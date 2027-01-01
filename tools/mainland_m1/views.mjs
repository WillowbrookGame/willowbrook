// Local M1 diagnostics only. Perspective projection of surveyed XZ contours at grade.
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {polygon} from '../island_i1/helm_world.mjs';
import assert from 'node:assert/strict';
const dest=process.argv[2];
const {source,rim,streets,beach,hike,lakes,rivers}=JSON.parse(readFileSync(join(dest,'geometry.json')));
const land=polygon(rim),sand=polygon(beach);
const ink='#183849',blue='#84c4d2',green='#8bb874',paper='#fbf8e9',orange='#cb5c33';
const rect=(x,z,w,h)=>[[x,z],[x+w,z],[x+w,z+h],[x,z+h]];
const cut=([x,z])=>land({x,z}).gap;
const boat=[-69.97,4.5,72];
assert(cut([boat[0],boat[2]]) < -5.45 && sand({x:boat[0],z:boat[2]}).gap < 0);
function project(name,eye,target,heading) {
  const [x,y,z]=eye;
  const yaw=Math.atan2(target[0]-x,z-target[1]);
  const pitch=Math.atan2(y,Math.hypot(x-target[0],z-target[1]));
  const [s,c,a,b]=[Math.sin(yaw),Math.cos(yaw),Math.sin(pitch),Math.cos(pitch)];
  const camera=([u,v])=>[(u-x)*c+(v-z)*s,(u-x)*s-(v-z)*c];
  function screen([u,d]){
    const f=590/(d*b+y*a);
    return [600+u*f,273+(y*b-d*a)*f].map(n=>n.toFixed(2)).join(',');
  }
  const edge=(p,q)=>[p[0]+(q[0]-p[0])*p[1]/(p[1]-q[1]),0];
  const horizon=273-590*a/b;
  let svg='<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="590" font-family="Segoe UI, sans-serif">'+
    '<path fill="#d9ede9" d="M0,0H1200V590H0Z"/><path fill="'+blue+'" d="M0,'+horizon+'H1200V590H0Z"/>';
  function draw(points,color,weight=0){
    const out=[];
    let prev=camera(points[weight?0:points.length-1]);
    for(const p of points.map(camera)){
      if(weight){
        if(prev[1]>=0||p[1]>=0)out.push('M'+screen(prev[1]<0?edge(prev,p):prev)+'L'+screen(p[1]<0?edge(p,prev):p));
      }else{
        if((prev[1]<0)!==(p[1]<0))out.push(screen(edge(prev,p)));
        if(p[1]>=0)out.push(screen(p));
      }
      prev=p;
    }
    if(weight){
      // Open strokes have no closing segment.

      svg+='<path fill="none" stroke="'+color+'" stroke-width="'+weight+'" d="'+out.join('')+'"/>';
    }else if(out.length)svg+='<polygon fill="'+color+'" points="'+out.join(' ')+'"/>';
  }
  draw(rim,green);draw(beach,'#f0d18e');
  for(const l of lakes)draw(l,blue);
  for(const l of rivers)draw(l,blue,2);
  draw([...rim,rim[0]],paper,2);
  for(const st of streets.slice(0,4))for(const p of [st.through,st.loop,st.spur])draw(p,ink,2);
  draw(hike,paper,1.5);
  const [l,t,r,bottom]=source.park.reserve;
  draw(rect(l,t,r-l,bottom-t),'#f1c674');
  draw(source.park.footprint.map(([u,v])=>[u+source.park.origin[0],v+source.park.origin[1]]),orange);
  draw(source.park.access,ink,2);
  draw(rect(-32.8,-167,12,72),ink);
  draw([[-26.8,-167],[-26.8,-95]],paper,1.6);
  draw([[0,58.88],[-5,104.85]],ink,2);
  draw(source.skyhill,'#806043',2);
  const labels=name==='boat'?[['Town shore',-63,59.8],['West shore',-83,60],['Turn',-70,64]]:[['Skate Park',-554,-195],['Runway',-26.8,-132],['Birch Crossing',-554,46],['Ferry',0,84]];
  for(const [key,u,v] of labels){
    const [sx,sy]=screen(camera([u,v])).split(',').map(Number);
    const dy=key==='Turn'||key==='Skate Park'?53:-49;
    if(sx<60||sx>1140||sy<70||sy>510)continue;
    svg+='<g transform="translate('+sx+' '+sy+')"><path d="M0 0V'+dy+'" stroke="'+ink+'"/><circle r="4" fill="'+ink+'"/><rect x="-69" y="'+(dy-14)+'" width="138" height="28" rx="5" fill="'+paper+'"/><text text-anchor="middle" y="'+(dy+5)+'" font-size="16" fill="'+ink+'">'+key+'</text></g>';
  }
  svg+='<path fill="'+ink+'" d="M0 0H1200V54H0Z M0 550H1200V590H0Z"/><text x="24" y="36" font-size="24" fill="'+paper+'">'+heading+'</text><text x="24" y="576" font-size="17" fill="'+paper+'">M1  /  Flat survey projection  ·  Eye '+eye.join(', ')+' m  ·  Ground elevations and scenery pending M2</text></svg>';
  writeFileSync(join(dest,name+'.svg'),svg);
}
project('flight',[-299,210,-523],[-290,-93],'Mainland from the north  /  Park, street connection and Airfield');
project('boat',boat,[-74,52],'Charter at channel reversal  /  Looking toward the western waterfront');
