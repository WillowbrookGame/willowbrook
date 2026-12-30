// The preview and its host read the same baked survey. All public positions
// here are Town metres except for dive poses and the floor array (Reef local).
import {readFileSync} from 'node:fs';
import {inflateSync} from 'node:zlib';
import {join} from 'node:path';
const distance=(p,q)=>Math.hypot(p.x-q.x,p.z-q.z);
const names={home:'Beach pier',snow:'Snowbell',lantern:'Lantern Key',reef:'Reef Platform'};
export class OceanChart {
  constructor(stage,sea){
    const grid=JSON.parse(readFileSync(join(stage,'ocean_grid.json')));
    if(JSON.stringify(grid.reef)!==JSON.stringify(sea.chart.reef)||JSON.stringify(grid.snow)!==JSON.stringify(sea.chart.snow))
      throw Error('Ocean survey does not match island transforms');
    Object.assign(this,grid);
    for(const k of ['mask','bed','original'])this[k]=inflateSync(Buffer.from(grid[k],'base64'));
    this.c=Math.cos(this.reef[2]*Math.PI/180);
    this.s=Math.sin(this.reef[2]*Math.PI/180);
    this.deck=sea.ports.get('reef');
    this.coast=JSON.parse(readFileSync(join(stage,'coast.json')));
  }
  water(x,z){
    const i=Math.round(x)-this.nx,j=Math.round(z)-this.nz;
    return i>=0&&i<this.nw&&j>=0&&j<this.nh?this.mask[j*this.nw+i]:0;
  }
  allowed(x,z,before){
    if(!this.water(this.deck.x+x,this.deck.z+z))return false;
    if(before&&!this.water(this.deck.x+(x+before.x)/2,this.deck.z+(z+before.z)/2))return false;
    return true;
  }
  town(x,z){return {x:this.reef[0]+this.c*x-this.s*z,z:this.reef[1]+this.s*x+this.c*z};}
  floor(x,z){
    const u=(x-this.hx)/2,v=(z-this.hz)/2,i=Math.floor(u),j=Math.floor(v);
    if(!(i>=0&&i<this.hw-1&&j>=0&&j<this.hh-1))return Infinity;
    const a=u-i,b=v-j,k=i+j*this.hw,at=t=>this.bed.readInt16LE(2*t)/100;
    return at(k)*(1-Math.max(a,b))+at(k+this.hw+1)*Math.min(a,b)+at(k+(a>b?1:this.hw))*Math.abs(a-b);
  }
  pose(m){
    const {x,z}=this.town(m.x,m.z);
    if(![x,z,m.y].every(Number.isFinite))return false;
    // Match ocean_field.limit in Reef height coordinates. Leave the surface
    // mask closed to paddlers, pickups and launches above the diver.
    const [lx,lz]=this.ladders.reef;
    const under=m.y<=-1.39 && Math.hypot(x-lx,z-lz+8)<8.51;
    return (this.water(x,z)||under)&&m.y>=Math.min(-.55,this.floor(m.x,m.z)-.15)&&m.y<=1.5;
  }
  // Point to a real part of the sand rim. Choose a dry point just inland
  // along the same normal so exiting cannot throw the walker back in.
  beach(x,z){
    if(Math.abs(x)>66||z>151||z<95)return;
    let best=Infinity,foot;
    this.coast.forEach(([a,b],i)=>{
      const [u,v]=this.coast[(i+1)%this.coast.length],dx=u-a,dz=v-b;
      const t=Math.min(1,Math.max(0,((x-a)*dx+(z-b)*dz)/(dx*dx+dz*dz)||0));
      const d=Math.hypot(x-a-dx*t,z-b-dz*t);
      if(d<best){
        const n=Math.hypot(dx,dz);
        best=d;
        foot={x:a+dx*t,z:b+dz*t,nx:dz/n,nz:-dx/n};
      }
    });
    if(!foot||best>4.8)return;
    const {x:a,z:b,nx,nz}=foot;
    // Keep landings and the short camera arm clear of the Dive Shop,
    // slide, ferry, stalls and the fishing and charter piers.
    const lx=-5-a+nx*2.6,lz=144-b+nz*2.6;
    if((lz<16&&lx< -16)||(lz>24&&lx> -28&&lx< -9)||
       (lz>27&&Math.abs(lx)<7)||Math.abs(lx)>54)return;
    const out={x:a+nx*2.1,z:b+nz*2.1};
    if(this.water(out.x,out.z)!==3)return;
    return {out,walk:[-5-a+nx*2.6,144-b+nz*2.6]};
  }
  fromSand(p){
    const x=-5-p.x,z=144-p.z,site=this.beach(x,z);
    return site&&distance(site.out,{x,z})<4.5?site.out:null;
  }
  point(port){
    const [x,z]=this.ladders[port];
    return {x,z};
  }
  exit(pos){
    if(!pos)return;
    if(this.water(pos.x,pos.z)===3){
      const site=this.beach(pos.x,pos.z);
      if(site)return {port:'home',label:'Walk onto beach',walk:site.walk};
    }
    for(const port of ['snow','lantern','home']){
      if(distance(pos,this.point(port))<3.1)return {port,label:'Climb to '+names[port]};
    }
  }
  launch(q){
    if(!['snow','lantern'].includes(q.port))return;
    const pier=q.port==='snow'?{x:-39.4,z:-145}:{x:0,z:6};
    if(distance(q.foot,pier)<3.4)return this.point(q.port);
  }
  landing(q,dest,rescue){
    rescue.land(q,dest.port);
    if(dest.walk)q.walkOut=dest.walk;
  }
}
