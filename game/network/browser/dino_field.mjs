// Mirrors game/dino/field.gd. Only input commands cross the wire.
import {Drive} from './dino_run.mjs';
export const DIG=4,TOW=5;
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
      Object.assign(this,{goal:3+level,timeLeft:(34+5*level)*20,force:0,anchor:0,advance:0,strain:0,aligned:0});
      for(let i=0;i<this.goal;i++){
        let lane=!i&&!level?0:this.roll(i+7)%3-1;
        if(i&&lane===this.marks.at(-1))lane=(lane+2)%3-1;
        this.marks.push(lane);
      }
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
    let reel=false,guide=-1,winding=-1;
    for(let i=0;i<this.count;i++){
      const cmd=inputs[i];
      if(cmd<0)continue;
      if(cmd&8){reel=true;winding=i;}
      if(cmd&7){
        this.anchor=cmd&1?-1:cmd&2?1:0;
        guide=i;
      }
    }
    if(guide>=0)this.aligned=this.anchor===this.marks[this.points]?guide+1:0;
    this.timeLeft--;
    this.force=Math.max(0,Math.min(100,this.force+(reel?3:-2)));
    if(this.force>=12)this.x+=Math.max(-5,Math.min(5,this.anchor*100-this.x));
    const desired=40+this.roll(this.points+31)%26,tolerance=19-this.tier*2;
    const high=desired+tolerance,low=desired-tolerance;
    if(this.force>high)this.strain+=this.force<=high+15?1:2;
    else this.strain=Math.max(0,this.strain-2);
    if(this.strain>=19-this.tier){
      this.force=this.strain=0;
      this.hp--;this.hit=12;
      this.advance=Math.max(0,this.advance-35);
      this.tag=-this.tick;
    }else if(this.force>=low&&this.force<=high){
      this.advance+=3;
      if(winding>=0)this.credit[winding]++;
    }else if(this.force<12)this.advance=Math.max(0,this.advance-1);
    if(this.advance>=140){
      if(Math.abs(this.x-this.marks[this.points]*100)>53-this.tier*3){
        this.hp--;this.hit=12;
        this.advance=40;
        this.tag=-this.tick;
      }else{
        if(this.aligned&&this.anchor===this.marks[this.points])this.credit[this.aligned-1]++;
        this.aligned=0;
        this.points++;this.advance=0;this.strain=0;
        this.tag=this.tick;
        this.amber+=12+this.tier*2;
      }
    }
    this.win=this.points===this.goal&&this.hp>0;
    this.done=this.win||this.hp<=0||this.timeLeft<=0;
    if(this.win)this.amber+=this.hp*4+Math.floor(this.timeLeft/20);
  }
}
