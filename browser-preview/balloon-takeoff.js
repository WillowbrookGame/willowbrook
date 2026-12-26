// Runs in the browser compositor while a single-threaded Web build is busy
// creating the course. Animate only transforms and opacity on static artwork.
(() => {
 const css = `
 #wb-flight{position:fixed;inset:0;z-index:90;overflow:hidden;isolation:isolate;user-select:none;touch-action:none;color:#fff6da;text-align:center;
 font:500 clamp(14px,2.9vmin,23px)/1.2 Fredoka,system-ui,sans-serif;background:radial-gradient(ellipse at 77% 69%,#fffbc5 0%,#ffdd96 14%,transparent 36%),linear-gradient(#1b4489,#368aca 31%,#9edde0 52%,#ffc99c 73%,#fe9291);animation:wb-cover .17s both}
 #wb-flight svg{display:block;overflow:visible}
 #wb-flight .view{position:absolute;width:100%;height:100%;inset:0}
 #wb-flight .drift{animation:wb-drift 6.2s ease-in-out infinite alternate}
 #wb-flight .near{animation:wb-rise 2.9s ease-out both}
 #wb-flight .lift{position:absolute;top:5.5%;left:50%;height:54%;aspect-ratio:1/1;margin-left:-27vh;animation:wb-launch 1.55s cubic-bezier(.18,.8,.22,1) both}
 #wb-flight .ship{height:100%;width:100%;animation:wb-sway 3.15s ease-in-out infinite alternate;transform-origin:50% 50%}
 #wb-flight .caption{position:absolute;inset:auto 0 8%;display:flex;align-items:center;flex-direction:column;text-shadow:0 2px 4px #1a2b65}
 #wb-flight .title{font-size:clamp(29px,min(8.6vh,12vw),88px);font-weight:650;letter-spacing:-.035em;line-height:1.05;color:#fff9db;text-shadow:0 .06em #224373,0 .11em .22em #162655}
 #wb-flight .note{margin:1.8vh 0 2.8vh;letter-spacing:.01em}
 #wb-flight .trail{height:clamp(7px,1.15vh,12px);width:min(50vh,63vw);border:3px solid #19375c;background:#112d58;border-radius:20px;box-shadow:0 1px #ffffff70}
 #wb-flight .meter{width:100%;height:100%;background:linear-gradient(90deg,#ff9466,#ffd156 60%,#fff6b3);border-radius:20px;transform:scaleX(.08);transform-origin:left;transition:transform .19s ease-out}
 #wb-flight .meter:after{content:'';position:absolute;right:-.34em;top:50%;width:.8em;height:.8em;border-radius:50%;background:#fff9bf;box-shadow:0 0 .46em #ffd157;transform:translateY(-50%)}
 #wb-flight.leaving{animation:wb-away .28s ease-in both}
 #wb-flight.halo{background:radial-gradient(ellipse 96% 70% at 30% 134%,#1644a4 78%,#52eeff 91%,#fff8dd 92%,#2583df85 94%,transparent 99%),linear-gradient(150deg,#101a4b 10%,#634795 38%,#292462 54%,#091331)}
 #wb-flight.halo .meter{background:linear-gradient(90deg,#19a5da,#3ffdd5 60%,#fffad0)}
 #wb-flight.halo.boarding.playing video{animation:wb-orbit 8s ease-in-out infinite alternate}
 #wb-flight .preflight{position:absolute;left:50%;top:50%;transform:translate3d(-50%,-50%,0);width:max(100vw,213.33334vh);height:max(100vh,46.875vw);pointer-events:none}
 #wb-flight .preflight img{display:block;max-width:none}
 #wb-flight .bay{width:100%;height:100%}
 #wb-flight .porthole{position:absolute;left:33.59375%;top:15%;width:32.8125%;height:70%;overflow:hidden}
 #wb-flight .wave{width:800%;height:600%;will-change:transform;animation:wb-wave 2.4s steps(1,end) infinite}
 #wb-flight.waving video{visibility:hidden}
 #wb-flight.waving .view,#wb-flight.waving .lift{display:none}
 @keyframes wb-wave{${Array.from({length:48},(_,i)=>
  (100*i/48)+'%{transform:translate3d('+(-100*(i%8)/8)+'%,'+(-100*Math.floor(i/8)/6)+'%,0)}'
 ).join('')}100%{transform:translate3d(0,0,0)}}
 @media(max-aspect-ratio:6/5){#wb-flight .preflight{width:100vw;height:46.875vw}}
 @media(prefers-reduced-motion:reduce){#wb-flight .preflight{display:none}}
 @keyframes wb-orbit{from{transform:scale(1.22) rotate(-4deg) translateX(-2%)}to{transform:scale(1.07) rotate(2deg) translateX(1%)}}
 #wb-flight .systems{display:none;pointer-events:none}
 #wb-flight.halo.boarding.playing .systems{display:block;position:absolute;inset:0;overflow:hidden}
 #wb-flight .systems svg{position:absolute;width:110vh;height:110vh;left:calc(50% - 55vh);top:-5vh;animation:wb-sweep 13s linear infinite}
 #wb-flight .systems svg+svg{animation:wb-sweep 19s linear infinite reverse}
 @keyframes wb-sweep{to{transform:rotate(1turn)}}
 #wb-flight.halo.boarding.playing .note{visibility:hidden}
 #wb-flight.halo.boarding.playing .systems span{position:absolute;opacity:0;right:4vw;bottom:6.7vh;animation:wb-check 16s ease-in-out infinite;text-shadow:0 2px 4px #10234a,0 0 10px #132552;font-weight:600;z-index:1}
 @keyframes wb-check{0%,20%{opacity:1;transform:translateY(0)}24%,99%{opacity:0;transform:translateY(-10%)}}
 @media(max-aspect-ratio:6/5){#wb-flight.halo.boarding.playing .systems span{left:4vw;bottom:9vh}}
 @media(prefers-reduced-motion:reduce){#wb-flight.halo.boarding.playing .systems{display:none}}
 @keyframes wb-launch{from{transform:translate3d(0,45%,0) scale(.65)}}
 @keyframes wb-sway{from{transform:translate3d(-2%,-2%,0) rotate(-4deg)}to{transform:translate3d(2%,3%,0) rotate(4deg)}}
 @keyframes wb-rise{from{transform:translate3d(0,-12%,0)}}
 @keyframes wb-drift{from{transform:translate3d(-2%,-7%,0)}to{transform:translate3d(3%,6%,0)}}
 @keyframes wb-cover{from{opacity:0}to{opacity:1}}
 @keyframes wb-away{from{opacity:1}to{opacity:0}}
 @media(max-aspect-ratio:3/4){#wb-flight .lift{top:11%;width:92vw;height:auto;left:4%;margin:0}#wb-flight .caption{bottom:14%}}
 #wb-flight video{position:absolute;inset:0;width:100%;height:100%;display:block;object-fit:cover;pointer-events:none;opacity:0}
 #wb-flight.playing{background:#193560}
 #wb-flight.playing video{opacity:1}
 #wb-flight.playing .view,#wb-flight.playing .lift{display:none}
 #wb-flight.playing .caption{inset:auto 0 0;flex-direction:row;justify-content:space-between;padding:11vh 4vw 5.8vh;background:linear-gradient(transparent,#102347b8);font-weight:550}
 #wb-flight.playing .title{font-size:clamp(22px,5.8vmin,58px)}
 #wb-flight.playing .note{font-size:clamp(14px,3.3vmin,28px);margin:0;color:white}
 #wb-flight.playing .trail{position:absolute;bottom:2.5vh;width:92%;height:clamp(4px,.85vh,10px);border:0;background:#f7fff959}
 #wb-flight.playing .meter:after{width:.62em;height:.62em}
 @media(max-aspect-ratio:6/5){
  #wb-flight.playing{background:linear-gradient(#215692,#80e5f5 47%,#fdce95 54%,#744076 68%,#16294e 92%)}
  #wb-flight.playing video{object-fit:contain}
  #wb-flight.playing .caption{flex-direction:column;gap:2vh;padding-bottom:9vh}
  #wb-flight.playing .title{font-size:9vmin}
  #wb-flight.playing .trail{width:72%;bottom:5vh}
 }
 #wb-flight.boarding.playing video{animation:wb-pullback 7s cubic-bezier(.25,.47,.46,1) both}
 @keyframes wb-pullback{from{transform:scale(1.2) translate3d(-3%,-1%,0)}to{transform:scale(1.015)}}
 #wb-flight.playing video{transition:transform .45s ease-out}
 #wb-flight .go{display:none}
 #wb-flight.ready .note,#wb-flight.ready .trail,#wb-flight.ready .systems span{display:none}
 #wb-flight.playing.ready .caption{padding-bottom:max(4vh,env(safe-area-inset-bottom))}
 #wb-flight.playing.ready .go{display:flex;align-items:center;gap:.45em;min-height:48px;color:#133659;background:linear-gradient(#fff39a,#ffc249);box-shadow:0 .18em #ba592e,0 .32em .7em #15224f88;font:600 clamp(17px,3.8vmin,34px)/1 Fredoka,system-ui,sans-serif;border:.11em solid #fff6cd;border-radius:90px;padding:.58em 1em;cursor:pointer;touch-action:manipulation}
 #wb-flight.has-pad .go::before{content:"A";display:grid;place-items:center;width:1.35em;height:1.35em;margin:-.18em 0 -.18em -.36em;border-radius:50%;background:#156248;color:white;box-shadow:0 .08em #113b39,inset 0 .08em #ffffff47;font-weight:650}
 #wb-flight .go::after{content:"";width:.35em;height:.35em;border:solid currentColor;border-width:.15em .15em 0 0;transform:rotate(45deg)}
 #wb-flight .go:active{transform:translateY(.12em)}
 #wb-flight .go:focus-visible{outline:3px solid white;outline-offset:5px}
 #wb-flight .pass{display:none}
 #wb-flight.playing.boarding .pass{display:flex;position:absolute;left:4vw;top:6vh;align-items:center;gap:.58em;letter-spacing:.04em;color:#fff4cd;background:#14345be8;border:2px solid #fff7d3;border-radius:90px;padding:.45em 1.05em .45em .8em;box-shadow:0 .22em .58em #23205940;font-weight:600;font-size:clamp(14px,3vmin,28px)}
 #wb-flight .pass svg{width:1.6em;height:1.6em}
 #wb-flight .pass i{width:2.4em;height:0;border-top:2px dashed #fff5ce8c}
 @media(max-aspect-ratio:6/5){#wb-flight.playing.ready .caption{padding-bottom:9vh} #wb-flight.playing.boarding .pass{left:50%;transform:translateX(-50%)}}
 @media(prefers-reduced-motion:reduce){#wb-flight,#wb-flight *{animation:none!important;transition:none!important}#wb-flight.leaving{opacity:0}}
 `;
 const svg = (view,contents,cls='view') => '<svg aria-hidden="true" class="'+cls+'" viewBox="'+view+'" preserveAspectRatio="xMidYMid slice" xmlns="http://www.w3.org/2000/svg">'+contents+'</svg>';
 const sun = svg('0 0 1600 900',`
  <circle cx="1220" cy="498" r="142" fill="#fff7bf" opacity=".35"/><circle cx="1220" cy="498" r="117" fill="#fff9be"/>
  <path fill="#c0839a" opacity=".54" d="M0 564l170-158 75 85 63-37 120 96 69-15 100 97 210-45 153 27 94-90 68 46 144-119 102 42 176-132 100 114v527H0Z"/>
  <path fill="#764e86" opacity=".58" d="M0 481l113 114 128-60 136 91 116-27 145 45 378 38 171-105 39 19 155-76 104 30 115-55v487H0Z"/>
  <g fill="none" stroke="#354875" stroke-width="5" stroke-linecap="round"><path d="M1044 357q20-7 31 9 13-23 35-22M1117 286q12-7 23 8 10-13 24-12M492 446q14-10 29 6 10-17 28-14"/></g>`);
 const cloud = (x,y,s) => '<g transform="translate('+x+' '+y+') scale('+s+')"><path fill="#ffdfd2" d="M0 54Q3 17 46 27C54-7 121-16 138 26Q171 12 184 49Q224 50 227 71H12Z"/><path fill="#fff7de" d="M-13 54Q1 24 40 31C40 5 67-11 88-11Q122-13 134 22Q161 10 180 46Q208 43 227 56Z"/></g>';
 const star = (x,y,s) => '<path transform="translate('+x+' '+y+') scale('+s+')" fill="#fff3ab" d="M0-13Q1-1 10 0Q1 1 0 13Q-2 1-10 0Q-2-1 0-13"/>';
 const sky = svg('0 0 1600 900',
  [[-116,275,1.7],[256,190,.81],[356,401,1.3],[942,474,1.28],[1251,295,1.93],[1105,173,.62],[1420,143,.73],[-57,493,1.37]].map(p=>cloud(...p)).join('')+
  Array.from({length:46},(_,i)=>star((i*453+106)%1700,(i*123+79)%463,.21+(i%6)*.09)).join(''),'view drift');
 const hill = svg('0 0 1600 900',`<defs><linearGradient id="wb-hills" x2="0" y2="1"><stop stop-color="#236082"/><stop offset="1" stop-color="#152a55"/></linearGradient></defs>
  <path fill="#437da2" d="M-10 487Q90 363 280 525T702 617Q1014 660 1298 534T1650 456V990H-10Z"/>
  <path fill="url(#wb-hills)" d="M-10 444Q176 428 472 547Q707 493 1008 556Q1158 574 1366 517Q1480 453 1650 526V1040H-10Z"/>
  ${[0,1].map(side=>'<g transform="translate('+(side?1600:0)+' 0) scale('+(side?-1:1)+' 1)">'+Array.from({length:11},(_,i)=>{
    const x=i*55,y=482+i*13+17*Math.sin(i*7.2+side);
    return '<g transform="translate('+x+' '+y+') scale('+(1-.05*i)+')">'+(i%3===1||i===5?
    '<path fill="#203a67" d="M0 93V0l37-40L74 0v94Z"/><path fill="#ac5c6e" d="M-8 4l45-51L84 4H71L37-32 4 4Z"/><path fill="#ffd67f" d="M33-15h9V0h-9ZM13 17h12v18H13Zm32 0h12v18H45Z"/>':
    '<path fill="#183c60" d="M6 120V78h-39L-10 44H-28L-7 13H-20L0 -50 24 13H12L34 44H19L42 78H15v42Z"/>')+'</g>'}).join('')+'</g>').join('')}
  <path fill="#172d56" d="M-10 550Q224 493 465 696T989 740Q1384 531 1610 584V1200H-10Z"/>
  ${Array.from({length:35},(_,i)=>'<circle fill="#ffd181" cx="'+((91*i)%1660)+'" cy="'+(704+(i*67)%174)+'" r="'+(1+i%3)+'"/>').join('')}`,'view near');
 const balloon = svg('0 0 400 400',`
 <defs>
  <radialGradient id="wb-silk" cx=".32" cy=".2" r=".81"><stop stop-color="#ff9072"/><stop offset=".48" stop-color="#ff5337"/><stop offset="1" stop-color="#be2749"/></radialGradient>
  <linearGradient id="wb-cream" x2=".3" y2="1"><stop stop-color="#fffde3"/><stop offset=".62" stop-color="#ffedaf"/><stop offset="1" stop-color="#f99d49"/></linearGradient>
  <path id="wb-gold" d="M0-20 6-7 20-6 10 5 13 19 0 12-13 19-10 5-20-6-6-7Z" fill="#ffcd36" stroke="#fff0a6" stroke-width="3" stroke-linejoin="round"/>
 </defs>
 <path fill="#2e365e" d="M147 255H253L231 298H169Z"/>
 <g fill="none" stroke="#743d42" stroke-width="5"><path d="M155 281L170 352M245 281L230 352M180 280L190 354M220 280L210 354"/></g>
 <path fill="#ffa51f" d="M183 266Q178 288 200 309Q222 288 217 266Z"/>
 <path fill="#fffeb5" d="M191 271Q185 286 200 300Q215 285 209 271Z"/>
 <rect x="175" y="20" width="50" height="30" rx="14" fill="#8b3157"/>
 <path fill="url(#wb-silk)" d="M200 25C111 25 56 82 56 148C56 211 129 258 157 282H243C271 258 344 211 344 148C344 82 289 25 200 25Z"/>
 ${[0,1].map(i=>'<g transform="translate('+(i?400:0)+' 0) scale('+(i?-1:1)+' 1)"><path fill="url(#wb-cream)" d="M191 25C119 36 83 105 94 170Q100 223 168 279L184 279C131 188 133 58 191 25Z"/><path fill="#ffe9a2" d="M144 35Q54 94 73 176Q79 208 129 256Q48 197 57 137Q61 69 144 35Z" opacity=".72"/></g>').join('')}
 <path d="M64 179Q177 224 336 179" stroke="#ae2e41" stroke-width="13" fill="none" opacity=".5"/>
 <path d="M58 131Q200 166 342 131L334 193Q193 236 66 193Z" fill="#1c547b"/>
 <path d="M58 131Q200 166 342 131M66 193Q193 236 334 193" stroke="#ffcf4b" stroke-width="7" fill="none"/>
 <path d="M68 163Q112 219 141 175Q195 235 258 175Q303 213 332 163" stroke="#8cd6ca" stroke-width="4" fill="none"/>
 <circle cx="200" cy="181" r="45" fill="#923754"/><circle cx="200" cy="177" r="45" fill="#ffbd38"/><circle cx="200" cy="177" r="37" fill="#257389" stroke="#fff7ce" stroke-width="4"/>
 <use href="#wb-gold" transform="translate(200 176) scale(1.33)"/><use href="#wb-gold" transform="translate(113 165) scale(.59)"/><use href="#wb-gold" transform="translate(287 165) scale(.59)"/>
 <path d="M95 99Q114 63 139 56" fill="none" stroke="#fff9d8" stroke-linecap="round" stroke-width="12" opacity=".53"/>
 <rect x="150" y="271" width="100" height="14" rx="6" fill="#ffcd4e" stroke="#af5141" stroke-width="3"/>
 <g fill="#ad5a35" stroke="#79384a" stroke-width="3"><circle cx="176" cy="315" r="12"/><circle cx="223" cy="315" r="12"/><ellipse cx="200" cy="335" rx="30" ry="27"/></g>
 <ellipse cx="200" cy="339" rx="16" ry="10" fill="#ffd291"/>
 <g fill="#301e40"><circle cx="186" cy="330" r="4"/><circle cx="214" cy="330" r="4"/><ellipse cx="200" cy="336" rx="5" ry="4"/></g>
 <path d="M159 350H241L233 388H167Z" fill="#c56630" stroke="#763348" stroke-width="4"/>
 <path d="M176 353L180 386M224 353L220 386M166 368H234M168 379H232" stroke="#faaf51" stroke-width="4" fill="none"/>
 <rect x="152" y="344" width="96" height="12" rx="5" fill="#ffbd50" stroke="#96413f" stroke-width="3"/>
 <g fill="#d98948" stroke="#874145" stroke-width="3"><ellipse cx="178" cy="345" rx="10" ry="8"/><ellipse cx="221" cy="345" rx="10" ry="8"/></g>
 <use href="#wb-gold" transform="translate(200 369) scale(.55)"/>
 ${star(71,65,1.5)+star(341,237,1.7)+star(370,213,.7)+star(44,223,.8)+star(94,252,1.1)}
 `,'ship');

 const chute = svg('0 0 400 400',`
 <g stroke="#9bfff7" fill="none"><circle cx="200" cy="193" r="177" stroke-width="4" stroke-dasharray="17 12"/><circle cx="200" cy="193" r="163" stroke-width="2"/></g>
 <path d="M68 160L200 300L332 160M135 149L200 300L265 149" fill="none" stroke="#fff6ca" stroke-width="4"/>
 <path fill="#fa5740" d="M61 166C61 15 339 15 339 166Q302 128 265 158Q200 115 135 158Q98 128 61 166Z"/>
 <path fill="#ffcf58" d="M94 151Q108 55 198 53Q144 58 135 158ZM306 151Q292 55 202 53Q256 58 265 158Z"/>
 <path fill="#fff8d1" d="M170 142Q177 53 200 53Q223 53 230 142Q200 131 170 142Z"/>
 <circle cx="200" cy="294" r="38" fill="#1a3564" stroke="#ffcb62" stroke-width="7"/><path fill="#ffca27" d="M200 267l8 17 19 3-14 13 3 19-16-9-16 9 3-19-14-13 19-3Z"/>
 `,'ship');
 const stars = svg('0 0 1600 900',Array.from({length:128},(_,i)=>star((i*433+118)%1600,(i*123+73)%900,.14+(i%7)*.09)).join(''),'view drift');
 const systems='<div class="systems" aria-hidden="true">'+[0,1].map(i=>
  svg('0 0 600 600','<circle cx="300" cy="300" r="'+(209+i*66)+'" stroke="'+(i?'#ffe985':'#8effff')+'" stroke-width="1.4" stroke-dasharray="1 5 24 122" opacity=".84" fill="none"/>'+
   Array.from({length:14},(_,j)=>'<g transform="rotate('+(j*137)+' 300 300)">'+star(300,91-i*66,(j%4+1)*.21)+'</g>').join(''),'orbit')
 ).join('')+['Checking the parachute…','Find the turquoise rings','Gold rings earn 10 stars','Aim for the bullseye'].map((v,i)=>'<span style="animation-delay:'+i*4+'s">'+v+'</span>').join('')+'</div>';
 let diving=false, generation=0, plates, turn;
 let root, expiry, flight, loading, fromTown, launched, skipped;
 const reduced = matchMedia('(prefers-reduced-motion:reduce)');
 function prepare(dive=false){
  if(diving!==dive){
   if(root && !root.classList.contains('leaving'))return;
   if(root)cancel();
   release();
   diving=dive;
  }
  if(reduced.matches || flight || loading) return;
  loading=true;
  const ticket=++generation;
  if(dive)preflight(ticket);
  // Make one bounded request at the basket or summit. A local blob avoids range
  // requests while the game thread is unavailable during the map switch.
  fetch(dive?'./halo-flight.mp4':'./balloon-flight.mp4').then(r=>{
   if(!r.ok)throw Error();
   return r.arrayBuffer();
  }).then(bytes=>{
   if(ticket!==generation)return;
   flight=document.createElement('video');
   flight.muted=true;
   flight.playsInline=true;
   flight.loop=true;
   flight.preload='auto';
   flight.disablePictureInPicture=true;
   flight.disableRemotePlayback=true;
   flight.setAttribute('aria-hidden','true');
   flight.src=URL.createObjectURL(new Blob([bytes],{type:'video/mp4'}));
   flight.load();
   if(root)mount(root);
  }).catch(()=>{if(ticket===generation)loading=false;});
 }
 function mount(overlay){
  if(!flight || reduced.matches || overlay.classList.contains('leaving'))return;
  const video=flight;
  overlay.insertBefore(video,overlay.querySelector('.systems,.pass'));
  video.loop=!fromTown;
  const show=()=>{if(root===overlay && video===flight)overlay.classList.add('playing')};
  if(video.readyState>=2)show();
  else video.addEventListener('loadeddata',show,{once:true});
  if(!fromTown || (launched && turn==null))play();
 }
 function play(){
  if(!flight || reduced.matches || !root || flight.error)return;
  const video=flight;
  video.play().catch(()=>{
   if(video!==flight)return;
   root?.classList.remove('playing');
   skipped=true;
  });
 }
 // The web build blocks the main thread while creating Town. Only a
 // compositor transform advances this alpha sheet against the static bay.
 function preflight(ticket){
  const images=['bay','wave'].map(name=>{
   const image=new Image();
   image.className=name;
   image.alt='';
   image.src='./halo-'+name+'.webp';
   return image;
  });
  Promise.all(images.map(i=>i.decode())).then(()=>{
   if(ticket!==generation)return;
   plates=images;
   mountLoop();
  }).catch(()=>{}); // The video poster and SVG fallback remain available.
 }
 function mountLoop(){
  if(!plates || !root || launched || reduced.matches || !diving || !fromTown ||
     root.classList.contains('leaving') || root.classList.contains('waving'))return;
  const scene=document.createElement('div');
  scene.className='preflight';
  const windowBox=document.createElement('div');
  windowBox.className='porthole';
  windowBox.append(plates[1]);
  scene.append(plates[0],windowBox);
  root.insertBefore(scene,root.querySelector('.systems'));
  root.classList.add('waving');
 }
 function fly(){
  clearTimeout(turn);
  turn=null;
  if(!root || root.classList.contains('leaving'))return;
  root.querySelector('.preflight')?.remove();
  plates=null;
  root.classList.remove('boarding','waving');
  play();
 }
 function launch(){
  if(launched || !root)return;
  launched=true;
  const actor=root.querySelector('.wave');
  const cycle=actor?.getAnimations()[0];
  if(cycle && flight && !flight.error && !reduced.matches){
   // Finish this wave at the exact pose used for the film's first frame.
   // The button can already be used while the bear lowers its paw.
   const phase=cycle.effect.getComputedTiming().progress||0;
   if(phase>.034 && phase<.967){
    const overlay=root;
    const finishWave=()=>{if(root===overlay && turn!=null)fly()};
    actor.addEventListener('animationiteration',finishWave,{once:true});
    turn=setTimeout(finishWave,2600);
    return;
   }
  }
  fly();
 }
 function waiting(hasPad){
  if(root && typeof hasPad==='boolean')root.classList.toggle('has-pad',hasPad);
  return !!(root && !skipped && flight && !flight.ended && !flight.error && !reduced.matches && root.classList.contains('ready'));
 }
 function skip(){
  skipped=true;
 }
 function shortcut(e){
  if(!waiting() || e.repeat || e.altKey || e.ctrlKey || e.metaKey || !['Space','Enter','KeyE'].includes(e.code))return;
  e.preventDefault();
  e.stopPropagation();
  skip();
 }
 function ready(){
  if(!root || !fromTown || !launched || !flight || flight.readyState<2 || (flight.paused && turn==null) || flight.error || skipped || reduced.matches)return false;
  root.classList.add('ready');
  root.querySelector('.go').addEventListener('click',skip);
  window.addEventListener('keydown',shortcut,true);
  clearTimeout(expiry);
  expiry=setTimeout(cancel,diving?12000:10000);
  return true;
 }
 function release(){
  generation++;
  clearTimeout(turn);
  turn=null;
  plates=null;
  loading=false;
  if(!flight)return;
  flight.pause();
  URL.revokeObjectURL(flight.src);
  flight.removeAttribute('src');
  flight.load();
  flight=null;
 }
 function focusGame(){
  if(root && (root.contains(document.activeElement) || document.activeElement===document.body))
   document.getElementById('canvas')?.focus({preventScroll:true});
 }
 function cancel(){
  focusGame();
  window.removeEventListener('keydown',shortcut,true);
  clearTimeout(expiry);
  if(root)release();
  root?.remove();
  root=null;
 }
 function begin(town=false,dive=false){
  cancel();
  prepare(dive);
  fromTown=town;
  launched=false;
  skipped=false;
  root=document.createElement('div');
  root.id='wb-flight';
  if(dive)root.classList.add('halo');
  if(fromTown)root.classList.add('boarding');
  root.setAttribute('role','status');
  root.innerHTML='<style>'+css+'</style>'+ (dive?stars:sun+sky+hill)+'<div class="lift">'+(dive?chute:balloon)+'</div>'+
   '<div class="pass"><svg viewBox="0 0 36 36" aria-hidden="true"><path fill="#ffcd53" d="M18 1l5.1 10.8L35 14l-8.6 8.5L28 34l-10-5.6L7.5 34l1.7-11.5L1 14l12-2.2z"/></svg> Willowbrook <i></i> Orbit</div>'+
   '<div class="caption"><div class="title">Balloon Climb</div><span class="note">Leaving Willowbrook…</span><button type="button" class="go">Start climbing</button><div class="trail"><div class="meter"></div></div></div>';
  if(dive){
   root.querySelector('.pass').insertAdjacentHTML('beforebegin',systems);
   root.querySelector('.pass').innerHTML='Orbit <i></i> Willowbrook';
   root.querySelector('.title').textContent='Skydive home';
   root.querySelector('.note').textContent='Suiting up…';
   root.querySelector('.go').textContent='To the launch deck';
  }
  document.body.append(root);
  mountLoop();
  if(flight)mount(root);
  // A failed navigation must never leave a cover above the account screen.
  expiry=setTimeout(cancel,dive?75000:20000);
 }
 function stage(label,part){
  if(!root)return;
  if(diving && !launched){
   clearTimeout(expiry);
   expiry=setTimeout(cancel,75000);
  }
  root.querySelector('.note').textContent=label;
  root.querySelector('.meter').style.transform='scaleX('+part+')';
 }
 function finish(){
  if(!root)return;
  window.removeEventListener('keydown',shortcut,true);
  focusGame();
  clearTimeout(turn);
  turn=null;
  root.classList.add('leaving');
  clearTimeout(expiry);
  expiry=setTimeout(cancel,300);
 }
 window.WillowbrookTakeoff={cinematic:true,get diving(){return diving},prepare,begin,stage,launch,ready,waiting,finish,cancel,active:()=>!!root&&!root.classList.contains('leaving')};
})();
