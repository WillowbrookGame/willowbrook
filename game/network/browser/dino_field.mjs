// Mirrors game/dino/field.gd. Only input commands cross the wire.
import {Drive} from './dino_run.mjs';
export const DIG=4,TOW=5;
const {abs,min,max,trunc,sqrt,floor}=Math;
export const MAX_COMMAND=(201<<5)|31;
const SITES=[
	[0,-390,[[0,20,120]],[[350,-81],[427,235]],[]],
	[-242,-403,[[-153,-98,106],[238,86,101]],[[-495,-162],[-403,314]],[]],
	[336,-395,[[266,-149,100],[-142,98,123],[487,239,112]],[[38,-299],[-459,222]],[]],
	[-352,-401,[[-293,-115,104],[178,202,116]],[[-506,-280],[-465,303]],[]],
	[103,-405,[[76,-155,103],[-329,46,106],[488,78,124],[12,229,76]],[[339,-205],[274,302]],[]],
	[-382,-392,[[-293,-114,100],[224,164,111]],[[-543,-186],[-520,273]],[[-553,32],[-246,358],[295,-157]]],
	[12,-430,[[5,-191,87],[309,-18,104],[-470,74,126],[4,206,79]],[[-246,-225],[-205,295]],[[-255,-60],[-127,327],[414,256]]]
];
export class Field extends Drive {
  constructor(level,mode,seed,count=1){
    super(level,mode,seed,count);
    this.marks=[];
    if(mode===DIG){
      this.side=level<3?4:5;
      this.goal=this.side**2;
      this.soil=Array(this.goal).fill(1);
      for(let i=0;i<2+level*2;i++){
        let cell=this.roll(i+4)%this.goal;
        while(this.marks.includes(cell))cell=(cell+1)%this.goal;
        this.marks.push(cell);
        for(const j of this.crossAt(cell))this.soil[j]++;
      }
      this.moves=this.goal+this.marks.length+Math.max(1,6-level);
      this.tick=0;
    }else{
      const [startX,z,rocks,crates,vents]=SITES[level],side=seed%2?-1:1;
      Object.assign(this,{goal:2,tick:0,timeLeft:(64-[0,3,6,8,10,12,14][level])*20,force:0,anchor:0,
        x:startX*side,z,dz:0,strain:0,targetX:0,wedged:false,operator:-1,fixed:0,cargo:0,cooldown:0,drop:0,recovered:0,
        started:false,originSide:side});
      this.rocks=rocks.map(([x,y,r],i)=>[x*side+this.roll(i+2)%35-17,y,r]);
      this.crates=crates.map(([x,y])=>[x*side,y]);
      this.vents=vents.map(([x,y])=>[x*side,y]);
    }
  }
  crossAt(cell){
    const indices=[cell],n=this.side;
    if(cell%n)indices.push(cell-1);
    if(cell%n<n-1)indices.push(cell+1);
    if(cell>=n)indices.push(cell-n);
    if(cell+n<this.goal)indices.push(cell+n);
    return indices;
  }
  step(inputs){
    if(this.done||++this.tick<=0)return;
    if(this.hit)this.hit--;
    if(this.mode===DIG){
      for(let i=0;i<this.count&&!this.done;i++)if(inputs[i]>0)this.dig(i,inputs[i]);
    }else this.recover(inputs);
  }
  dig(seat,cmd){
    const cell=(cmd-1)%32;
    if(cell>=this.goal||cmd>32+this.goal||!this.soil[cell])return;
    const pick=cmd>32;
    let damaged=false;
    for(const tile of pick?this.crossAt(cell):[cell]){
      if(!this.soil[tile])continue;
      if(pick&&this.soil[tile]===1)damaged=true;
      if(!--this.soil[tile])this.points++;
    }
    if(damaged){this.hp--;this.hit=10;}
    else this.credit[seat]++;
    this.moves--;
    this.tag=damaged?-this.tick:this.tick;
    this.win=this.points===this.goal&&this.hp>0;
    this.done=this.win||this.hp<=0||this.moves<=0;
    if(this.win){
      this.bones=1<<this.tier;
      this.amber=18+10*this.tier+this.hp*3+this.moves*3;
    }
  }
  recover(inputs){
    if(this.recovered){
      if(!--this.recovered)this.win=this.done=true;
      return;
    }
    if(this.cooldown)this.cooldown--;
    if(this.drop)this.drop--;
    const reelers=[];
    let braking=false;
    for(let i=0;i<this.count;i++){
      const cmd=inputs[i];
      if(cmd<=0)continue;
      let next=this.targetX;
      if(cmd>>5)next=((cmd>>5)-101)*10;
      else if(cmd&4)next=0;
      else if(cmd&3)next+=cmd&1?-60:60;
      next=max(-1000,min(1000,next));
      if(next!==this.targetX){
        this.targetX=next;
        if(this.operator!==i)this.fixed=0;
        this.operator=i;
      }
      if(cmd&8)reelers.push(i);
      if(cmd&16)braking=true;
    }
    this.anchor+=max(-110,min(110,this.targetX-this.anchor));
    const pulling=reelers.length>0&&!braking&&!this.cooldown;
    if(!this.started&&!pulling)return;
    this.started=true;
    this.timeLeft--;
    const {x,z,anchor,tier}=this,ax=anchor-x,az=625-z;
    const length=max(1,floor(sqrt(ax*ax+az*az)));
    this.force=max(0,min(100,this.force+(pulling?5:braking?-16:-6)));
    const muddy=([0,1,4].includes(tier)&&z< -290)||(tier===4&&abs(z)<121);
    const drag=muddy?66:80,power=muddy?4:3;
    const flow=[3,6].includes(tier)&&abs(z)<=182?this.originSide*((this.tick+this.seed)%160<80?1:-1):0;
    this.dx=trunc((this.dx*drag+trunc(ax*this.force*power/length)+flow*78)/100);
    this.dz=trunc((this.dz*drag+trunc(az*this.force*power/length))/100);
    if(braking)this.dx=this.dz=0;
    this.x=max(-665,min(665,x+this.dx));
    this.z=max(-453,min(461,z+this.dz));
    let jam=false;
    for(const [bx,bz,r] of this.rocks){
      const rx=this.x-bx,rz=this.z-bz,radius=r+80,dist=max(1,floor(sqrt(rx*rx+rz*rz)));
      if(dist>=radius)continue;
      this.x=bx+trunc(rx*(radius+1)/dist);
      this.z=bz+trunc(rz*(radius+1)/dist);
      const into=min(0,this.dx*rx+this.dz*rz);
      this.dx-=trunc(rx*into/(dist*dist));
      this.dz-=trunc(rz*into/(dist*dist));
      if(into<0&&(rx*ax+rz*az)*10< -8*dist*length){
        this.wedged=this.done=true;
        this.x=x;this.z=z;this.dx=this.dz=0;
        return;
      }
    }
    const moved=abs(this.x-x)+abs(this.z-z);
    if(pulling&&this.force>40&&moved<3)jam=true;
    if(pulling&&this.force>=75)this.strain+=jam?5:2;
    else this.strain=max(0,this.strain-(braking?9:4));
    if(this.strain>=100){
      this.hp--;this.strain=0;this.force=0;this.hit=14;
      this.cooldown=20;this.tag=-this.tick;
    }
    for(const [i,[vx,vz]] of this.vents.entries()){
      if(this.drop||(this.tick+i*43+this.seed)%132<96)continue;
      if((this.x-vx)**2+(this.z-vz)**2<149**2){
        this.hp--;this.hit=14;this.drop=36;this.tag=-this.tick;
      }
    }
    if(pulling&&moved>=3){
      for(const i of reelers)this.credit[i]++;
      if(this.operator>=0&&inputs[this.operator]>=0){
        this.fixed+=moved;
        if(this.fixed>=95){
          this.credit[this.operator]++;this.fixed=0;this.operator=-1;
        }
      }
    }
    for(const [i,[cx,cz]] of this.crates.entries()){
      if(!(this.cargo&(1<<i))&&(this.x-cx)**2+(this.z-cz)**2<=147**2){
        this.cargo|=1<<i;
        this.points++;
        this.tag=this.tick;
        this.amber+=25;
      }
    }
    if(this.hp<=0||this.timeLeft<=0)this.done=true;
    else if(abs(this.x)<=118&&this.z>=388){
      this.recovered=22;
      this.force=this.strain=this.dx=this.dz=0;
      this.tag=this.tick;
      this.amber+=28+tier*18+this.hp*4+floor(this.timeLeft/40);
    }
  }
}
