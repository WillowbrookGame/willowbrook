// Integer centimetres at 20 Hz. Keep in sync with game/dino/run.gd.
// Only the host assigns seeds, starts new stages and settles rewards.
export const prizes=[2,4,6,8,12,15,20];
export const mult=[2,3,4,6,10]; // halves
const {abs,min,max,floor}=Math;
const clamp=(x,a,b)=>max(a,min(x,b));
const missions=['photo','cache','gate'];
export class Drive {
  constructor(level,mode,seed,count=1){
    this.tier=min(level,6);
    this.hard=min(12,level);
    this.goal=[2,4,5,6,7,8,10][this.tier]+floor((this.hard-this.tier)/2);
    this.spacing=max(3100,4000-this.hard*130);
    this.length=12+2*min(level,9);
    this.event=level===0?0:1+(seed+level)%6;
    Object.assign(this,{level,mode,seed,count,tick:-50,s:0,x:0,v:0,dx:0,air:0,hp:4,
      spotted:0,combo:0,amber:0,bones:0,shots:0,eggs:0,points:0,boost:0,slow:0,
      danger:0,slide:0,hit:0,saves:0,done:false,win:false,index:1,tag:0,
      retryAt:[0,0,0,0],prev:[0,0,0,0],credit:[0,0,0,0],code:0});
    this.rows=[null];
    if(mode>=4)return;
    for(let n=1;n<=this.length;n++)this.rows.push(this.marker(n));
  }
  roll(i){
    const k=(this.seed+2371*i+317*i*i)%2147483647;
    return ((k*48271)%2147483647*48271)%2147483647;
  }
  marker(n){
    const t=this.tier, r=this.roll(n);
    const which=this.mode===3?this.level%3:this.mode;
    // Every four encounters include the featured activity and a second job.
    let kind=missions[which];
    if(n%4===3)kind=missions[(which+1+(floor(n/4)+this.seed)%2)%3];
    if(n%4===2){
      kind=['branch','rock','spring','herd','mud','raptor','meteor'][r%(t+1)];
      if(this.event===1&&n>3)kind='mud';
      if(this.event===2)kind='meteor';
      if(this.event===3)kind='herd';
      if(this.event===6&&n>3)kind='gate';
    }
    if(n%4===0)kind=n===4?'fork':n===8?'jump':n===12?'repair':
      ['raptor','rock','herd','mud','meteor','jump'][r%6];
    if(n===this.length)kind='nest';
    if(n===this.length-2)kind=t===0?'spring':t===1?'raptor':t===2?'rock':t===3?'mud':t===4?'herd':t===5?'meteor':'raptor';
    if(n===6&&t>0)kind=['branch','raptor','rock','mud','herd','meteor','raptor'][t];
    const lane=n===1&&t===0?0:((floor(r/89)%3)-1)*415;
    return {kind,lane,at:n*this.spacing,id:t*2+(this.event===5?1:floor(this.roll(n+52)/231)%2)};
  }
  target(row){
    if(row.kind==='herd'||row.kind==='rock')return 490-abs((this.tick*(row.kind==='herd'?14:9)+this.roll(this.index))%1960-980);
    return row.lane;
  }
  step(inputs){
    if(this.done||++this.tick<=0)return;
    const row=this.rows[this.index], k=row.kind;
    const aim=this.target(row);
    let driver=-1,workers=[];
    const work=missions.includes(k)||k==='nest'||k==='mud'||k==='raptor';
    for(let i=0;i<this.count;i++){
      const c=inputs[i]??-1;
      if(c<0)continue;
      if(driver<0)driver=i;
      const edge=c&~this.prev[i];
      if((edge&8)&&this.tick>=this.retryAt[i]&&work){workers.push(i);this.retryAt[i]=this.tick+6;}
      if(edge&16&&row.at-this.s>=1900&&row.at-this.s<=3000&&!this.spotted){
        this.spotted=this.index;
        this.credit[i]++;
      }
      this.prev[i]=c;
    }
    for(const field of ['air','boost','slow','hit'])if(this[field])--this[field];
    const wheel=driver<0?0:inputs[driver], dir=Number(!!(wheel&2))-(wheel&1);
    const drifting=!!(wheel&4)&&!this.air;
    if(drifting&&dir)this.slide=min(16,this.slide+1);
    if(!drifting){
      if(this.slide>=6)this.boost=max(16,this.boost);
      this.slide=0;
    }
    const maxTurn=drifting?13:8;
    this.dx+=clamp(dir*(drifting?46:34)-this.dx,-maxTurn,maxTurn);
    this.x=clamp(this.x+this.dx,-620,620);
    const pace=65+min(66,this.hard*8)+(this.boost?26:0)-(this.slow?31:0)-(drifting?18:0);
    this.v+=clamp(pace-this.v,-8,6);
    this.s+=this.v;
    const d=row.at-this.s;
    const gap=abs(this.x-aim), ok=gap<=max(242,315-this.hard*8)+(this.spotted?75:0);
    const hazard=['branch','rock','herd','meteor'].includes(k);
    const job=k==='gate'||k==='raptor'||k==='nest';
    let success=false;
    if(workers.length){
      if(d<=max(1000,1580-this.hard*50)&&d>=-130&&(ok||k==='raptor')){
        success=true;
        if(k==='photo')this.shots|=1<<row.id;
        if(job)this.saves++;
        if(k==='nest')this.eggs|=1<<row.id;
      }else this.code=1;
    }
    // A cleared target is retired immediately, including at low speed.
    if(!success&&d>(hazard?272:0))return;
    const precise=success&&d>=0&&d<=720&&gap<=120;
    let hurt=false;
    if(hazard){
      hurt=gap<270&&!this.air;
      success=!hurt;
    }else if(k==='fork'){
      if(this.x< -190){this.boost=35;this.amber+=4+this.tier;success=true;}
      else if(this.x>190){this.hp=min(4,this.hp+1);success=true;}
    }else if(k==='jump'||k==='spring'){
      if(ok){this.air=27;this.boost=25;success=true;}
      else hurt=k==='jump'&&this.tier>=2;
    }else if(k==='repair'){
      if(ok){this.hp=min(4,this.hp+1);success=true;}
    }else if(k==='raptor'&&!success&&ok&&drifting){
      success=true;
      this.saves++;
      if(driver>=0)workers.push(driver);
    }else if(!success&&(job||k==='mud'))hurt=true;
    if(success){
      if(work){
        if(precise)this.amber+=5;
        for(const i of workers)this.credit[i]++;
        if(driver>=0&&!workers.includes(driver)&&k!=='raptor'&&abs(aim)>0)this.credit[driver]++;
        if(k!=='mud')this.points++;
        this.combo++;
        this.amber+=2+min(5,this.combo)+(k===missions[this.mode]?3:0);
        this.danger=max(0,this.danger-1);
      }else if(driver>=0&&dir&&hazard)this.credit[driver]++;
      if(this.spotted)this.amber++;
      this.code=2;
    }else{
      this.combo=0;
      this.code=3;
      if(hurt){
        this.hp--;this.hit=13;this.slow=26;this.danger++;
        this.boost=0;this.code=4;
      }
    }
    this.spotted=0;
    this.tag=success?this.index:-this.index;
    this.index++;
    this.done=this.hp<=0||this.index>this.length;
    if(this.done)this.win=this.hp>0&&this.points>=this.goal;
  }
}
