// Read-only probe for future host position checks. Never change live permissions.
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';

export function survey(dir) {
  const info=JSON.parse(readFileSync(join(dir,'index.json')));
  const bytes=readFileSync(join(dir,'ground.bin'));
  const arr=new Float32Array(bytes.buffer,bytes.byteOffset,bytes.byteLength/4);
  assert.equal(arr.length,info.triangles*18);
  const cells=new Map();
  const key=(x,z)=>Math.floor(z/12)*1024+Math.floor(x/12);
  for(let i=0;i<arr.length;i+=18) {
    const [a,,b,c,,d,e,,f]=arr.subarray(i,i+9);
    let k=key((a+c+e)/3,(b+d+f)/3);
    if(!cells.has(k)) cells.set(k,[]);
    cells.get(k).push(i);
  }
  function at(x,z) {
    for(let k of cells.get(key(x,z))??[]) {
      const [a,h,b,c,g,d,e,t,f]=arr.subarray(k,k+9);
      const det=(c-a)*(f-b)-(d-b)*(e-a);
      const u=((x-a)*(f-b)-(z-b)*(e-a))/det, v=((z-b)*(c-a)-(x-a)*(d-b))/det;
      if(u>=-1e-6 && v>=-1e-6 && u+v<=1.000001) {
        const y=h+(g-h)*u+(t-h)*v;
        return {y,depth:Math.max(0,info.water_y-y),shelf:k>=info.shelf_start*18};
      }
    }
    return null; // Town or the open sea owns the point.
  }
  return {at,info};
}

if(process.argv[1] && pathToFileURL(process.argv[1]).href===import.meta.url) {
  const {at,info}=survey(process.argv[2]);
  let checks=0;
  const paths=[];
  for(const path of info.paths) {
    let prev, grade=0, height=0, low=100, maxAt;
    for(let j=1;j<path.length;j++) {
      const [a,b]=path[j-1], [c,d]=path[j];
      const n=Math.ceil(Math.hypot(c-a,d-b)*2);
      for(let i=0;i<n;i++) {
        const x=a+(c-a)*i/n, z=b+(d-b)*i/n, p=at(x,z);
        assert(p && !p.depth, 'wet or missing route at '+[x,z]);
        if(prev) {
          const slope=Math.abs(p.y-prev.y)/Math.hypot(x-prev.x,z-prev.z);
          if(slope>grade) {grade=slope;maxAt=[x,z];}
        }
        low=Math.min(low,p.y);height=Math.max(height,p.y);prev={x,z,y:p.y};checks++;
      }
    }
    paths.push({grade,height,low,maxAt});
  }
  for(let x=-1830;x<-151;x+=5) for(let z=-110;z<(x < -250 ? 85 : 55);z+=5) {
    assert.equal(at(x,z)?.y,0, 'road reserve '+[x,z]); checks++;
  }
  for(let x=-660;x<=-450;x+=5) for(let z=-265;z<=-125;z+=5) {
    assert.equal(at(x,z)?.y,0,'park reserve '+[x,z]); checks++;
  }
  for(const {pad} of info.lots) {
    for(const x of [pad[0],pad[2]]) for(const z of [pad[1],pad[3]]) {
      if(x>=-150 && z<59.8) continue; // Town owns the seam.
      assert.equal(at(x,z)?.y,0,'pad '+[x,z]);checks++;
    }
  }
  assert(!at(0,59.4) && !at(0,0) && !at(-300,500));
  assert(at(-777,-235).depth>1);
  const rays=[];
  const rim=info.rim;
  let inlets=0;
  for(let i=0;i<rim.length;i++) {
    const [a,b]=rim[i], [c,d]=rim[(i+1)%rim.length];
    const dx=c-a,dz=d-b,len=Math.hypot(dx,dz);
    if(len<.01) continue;
    for(let j=.5;j<Math.ceil(len/4);j++) {
      const f=j/Math.ceil(len/4);
      for(const offset of [6,-4]) {
        const x=a+dx*f+dz*offset/len, z=b+dz*f-dx*offset/len;
        if(Math.abs(x)<151 && z<61) continue;
        const probe=at(x,z);
        assert(probe,'missing shelf at '+[x,z]);
        if(offset>0 && probe.depth>0) inlets++;
        rays.push([x,z,probe.y]);
      }
    }
  }
  if(process.argv[3]) writeFileSync(process.argv[3],JSON.stringify(rays));
  console.log(JSON.stringify({checks,paths,shoreRays:rays.length,inlets},null,2));
  assert(paths.every(p=>p.grade<.8));
}
