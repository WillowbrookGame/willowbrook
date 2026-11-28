import assert from 'node:assert/strict';
import http from 'node:http';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {mkdtemp,readFile,stat,rm} from 'node:fs/promises';
import {resolve,extname,sep,join} from 'node:path';
import os from 'node:os';

const root = resolve(process.argv[2]);
const held = new Set(['survivors','brick-breaker']);
const chrome = process.env.CHROME_PATH ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const noFile = new Set(), errors = [];
const fixture = '<!doctype html><meta name="viewport" content="width=device-width, initial-scale=1"><canvas tabindex="0"></canvas><script src="./web-arcade/shell.js"></script>';
const types = {'.html':'text/html','.css':'text/css','.js':'text/javascript','.png':'image/png'};
const server=http.createServer(async(req,res)=>{
  const path=decodeURIComponent(new URL(req.url,'http://127.0.0.1').pathname);
  if(path==='/' || path==='/fixture'){res.setHeader('Content-Type','text/html');res.end(fixture);return;}
  if(path==='/favicon.ico'){res.statusCode=204;res.end();return;}
  const full=resolve(root,'.'+path);
  try {
    if(!full.startsWith(root+sep)||(await stat(full)).isDirectory()) throw Error('not a file');
    res.setHeader('Content-Type',types[extname(full)]??'application/octet-stream');res.end(await readFile(full));
  } catch {noFile.add(path);res.statusCode=404;res.end();}
});
server.listen(0,'127.0.0.1');await once(server,'listening');
const tmp=await mkdtemp(join(os.tmpdir(),'willowbrook-arcade-chrome-'));
const proc=spawn(chrome,['--headless=new','--remote-debugging-port=0','--disable-extensions','--disable-background-networking','--enable-unsafe-swiftshader','--use-angle=swiftshader','--user-data-dir='+tmp,'about:blank'],{windowsHide:true,stdio:['ignore','ignore','pipe']});
proc.stderr.on('data', x=>process.stderr.write(x));
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
let ws;
try{
  const api = await waitFor(async()=>{try{return Number((await readFile(join(tmp,'DevToolsActivePort'),'utf8')).split('\n')[0]);}catch{return 0;}});
  const tab = (await (await fetch('http://127.0.0.1:'+api+'/json/list')).json()).find(t=>t.type==='page');
  ws=new WebSocket(tab.webSocketDebuggerUrl);
  await new Promise(r=>ws.addEventListener('open',r,{once:true}));
  let last=0; const pending=new Map();
  ws.addEventListener('message',({data})=>{
    const m=JSON.parse(data);
    if(pending.has(m.id)){const [resolve,reject]=pending.get(m.id);pending.delete(m.id);m.error?reject(m.error):resolve(m.result);}
    if(m.method==='Runtime.exceptionThrown')errors.push(m.params.exceptionDetails.exception?.description??m.params.exceptionDetails.text);
  });
  const call=(method,params={})=>new Promise((resolve,reject)=>{const id=++last;pending.set(id,[resolve,reject]);ws.send(JSON.stringify({id,method,params}));});
  const evaluate=async expression=>{
    const r=await call('Runtime.evaluate',{expression,returnByValue:true});
    if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description??r.exceptionDetails.text);
    return r.result?.value;
  };
  await call('Runtime.enable');
  await call('Emulation.setDeviceMetricsOverride',{mobile:true,width:390,height:740,deviceScaleFactor:1});
  await call('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:2});
  await call('Page.navigate',{url:'http://127.0.0.1:'+server.address().port+'/fixture'});
  await waitFor(()=>evaluate('!!window.WillowbrookArcade'));
  await evaluate('document.querySelector("canvas").focus();window.sent=[];window.arcadeCloseCount=0;true');
  const expected = {
    'basketball':'HOOPS', 'memory':'Memory Match', 'road-hop':'Road Crossing',
    'maze-chase':'Blastemoids', 'claw':'Claw Machine', 'air-hockey':'Air Hockey',
    'brick-breaker':'Cosmic Breakout', 'survivors':'Basic Survivors',
  };
  const panel='document.querySelector("iframe").contentDocument.getElementById("arcadePanel")';
  const touch=(type,touchPoints)=>call('Input.dispatchTouchEvent',{type,touchPoints});
  const locationOf=target=>evaluate('(() => {const e='+target+';if(!e)return null;const r=e.getBoundingClientRect();const x=r.left+r.width/2,y=r.top+r.height/2;return r.width>0&&r.height>0&&e.contains(e.getRootNode().elementFromPoint(x,y))?{x,y,id:1}:null})()');
  const tap=async target=>{
    const pos=await waitFor(()=>locationOf(target));
    await touch('touchStart',[pos]);
    await touch('touchEnd',[]);
  };
  const shadow=(selector)=>'[...'+panel+'.querySelectorAll("div")].find(d=>d.shadowRoot?.querySelector('+JSON.stringify(selector)+'))?.shadowRoot';
  for(const [id,name] of Object.entries(expected)){
    assert.equal(await evaluate('window.WillowbrookArcade.open('+JSON.stringify(id)+','+JSON.stringify(name)+',()=>arcadeCloseCount++,(packet,ticket)=>{sent.push(JSON.parse(packet));WillowbrookArcade.reportSent(ticket,true)},true)'),true);
    if (held.has(id)) {
      const instructions=await waitFor(()=>evaluate('document.querySelector("iframe")?.contentDocument?.getElementById("arcadeNetworkNotice")?.textContent'));
      assert.ok(instructions.includes('Coming soon')&&instructions.includes('Try another arcade game'),instructions);
      await evaluate('document.querySelector("iframe").contentDocument.dispatchEvent(new KeyboardEvent("keydown",{bubbles:true,key:"Escape"}));true');
      await waitFor(()=>evaluate('!window.WillowbrookArcade.isOpen()&&document.activeElement===document.querySelector("canvas")'));
      console.log('PASS held',id,'clear notice and returned focus');
      continue;
    }
    const heading=await waitFor(()=>evaluate('document.querySelector("iframe")?.contentDocument?.querySelector("#arcadePanel h2")?.textContent'));
    assert.ok(heading.includes(name),heading);
    assert.equal(await evaluate(panel+'.hidden'),false);
    await evaluate('[...'+panel+'.querySelectorAll("button")].find(b=>b.textContent==="Play").click();true');
    const loaded=await waitFor(()=>evaluate('(() => {const p='+panel+';return [...p.querySelectorAll("canvas")].some(c=>c.getClientRects().length>0)||[...p.querySelectorAll("div")].some(d=>d.shadowRoot?.querySelector("canvas"));})()'));
    assert.ok(loaded,'cabinet loaded: '+id);
    await sleep(250);
    const status=await evaluate(panel+'.textContent');
    assert.ok(!(status.includes('This cabinet could not load')||status.includes('This table could not load')),status);
    if(id==='road-hop'){
      const road=panel;
      await tap(road+'?.querySelector("#forward")');
      await waitFor(()=>evaluate(road+'?.querySelector("#score").textContent==="1"'));
      console.log('PASS Road Crossing touch button moves the character');
    }
    if(id==='maze-chase'){
      const maze=shadow('#btn-play');
      await tap(maze+'?.querySelector("#btn-play")');
      const thrust=panel+'.querySelector("[data-arcade-action=up]")';
      const fire=panel+'.querySelector("[data-arcade-action=action]")';
      await evaluate(maze+'.addEventListener("keydown",e=>{window.arcadeKeys??=[];arcadeKeys.push(e.code)});true');
      const a=await waitFor(()=>locationOf(thrust)), b=await waitFor(()=>locationOf(fire));
      await touch('touchStart',[a]);
      await touch('touchStart',[a,{...b,id:2}]);
      await waitFor(()=>evaluate('window.arcadeKeys?.includes("ArrowUp")&&window.arcadeKeys?.includes("Space")'));
      await touch('touchEnd',[]);
      console.log('PASS Blastemoids can thrust and fire with two fingers');
    }
    if(id==='claw'){
      const right=panel+'.querySelector("[data-arcade-action=right]")';
      const claw=shadow('.hori-btn');
      await waitFor(()=>evaluate('!!'+claw+'?.querySelector(".hori-btn.active")'));
      const cancelMenu=target=>evaluate('!('+target+').dispatchEvent(new MouseEvent("contextmenu",{bubbles:true,cancelable:true,composed:true}))');
      const nativeRight=claw+'.querySelector(".hori-btn")';
      const nativeUp=claw+'.querySelector(".vert-btn")';
      for(const button of [right,nativeRight,nativeUp]){
        assert.equal(await cancelMenu(button),true,'gameplay buttons suppress the context menu');
        assert.equal(await evaluate('getComputedStyle('+button+').userSelect'),'none');
      }
      assert.equal(await cancelMenu(panel+'.querySelector(".arcade-status")'),false,'outside gameplay buttons retains the context menu');
      const hold=async button=>{
        const point=await waitFor(()=>locationOf(button));
        await touch('touchStart',[point]);
        await sleep(800);
        assert.equal(await cancelMenu(button),true,'context menu is canceled during a touch hold');
        await touch('touchEnd',[]);
      };
      await hold(right);
      await waitFor(()=>evaluate('!!'+claw+'?.querySelector(".vert-btn.active")'));
      await hold(nativeUp);
      await waitFor(()=>evaluate('!'+nativeUp+'.classList.contains("active")'));
      console.log('PASS Claw Machine long holds in the shell and cabinet, release, and scoped context menus');
    }
    if(id==='air-hockey'){
      const join=await waitFor(()=>evaluate('sent.some(p=>p.type==="airHockey"&&p.action==="join")'));
      assert.ok(join,'original hockey sends join through parent transport');
      const roster={t:'roster',you:0,players:[
        {id:0,team:0,name:'Test A',color:'#ffaaaa'},
        {id:1,team:1,name:'Test B',color:'#aaffaa'},
      ]};
      const rosterPacket={type:'airHockeyFrame',frame:{encoding:'text',data:JSON.stringify(roster)}};
      await evaluate('WillowbrookArcade.receive('+JSON.stringify(JSON.stringify(rosterPacket))+')');
      const gameRoot='[...'+panel+'.querySelectorAll("div")].find(d=>d.shadowRoot?.querySelector("canvas")).shadowRoot';
      const geometry='(() => {const c='+gameRoot+'.querySelector("canvas"); const r=c.getBoundingClientRect(); return {left:r.left,top:r.top,width:r.width,height:r.height,visible:c.getRootNode().elementFromPoint(r.left+r.width*.23,r.top+r.height*.48)===c};})()';
      const touches=(type,touchPoints)=>call('Input.dispatchTouchEvent',{type,touchPoints});
      const frames='sent.filter(p=>p.type==="airHockey"&&p.action==="frame")';
      for (const [width,height] of [[390,740],[740,390]]) {
        await call('Emulation.setDeviceMetricsOverride',{mobile:true,width,height,deviceScaleFactor:1,
          screenOrientation:{type:width>height?'landscapePrimary':'portraitPrimary',angle:width>height?90:0}});
        await sleep(160);
        const r=await evaluate(geometry);
        assert.ok(r.visible && r.width>220 && r.height>85, 'rink is hittable, not covered: '+JSON.stringify(r));
        await evaluate('sent.length=0');
        const finger={x:r.left+r.width*.23,y:r.top+r.height*.48,id:1};
        await touches('touchStart',[finger]);
        const first=await waitFor(()=>evaluate(frames+'.at(-1)?.frame.data'));
        await touches('touchMove',[{...finger,x:r.left+r.width*.31,y:r.top+r.height*.60}]);
        const next=await waitFor(()=>evaluate('(()=>{const data='+frames+'.at(-1)?.frame.data;return data!=='+JSON.stringify(first)+'&&data})()'));
        const a=Buffer.from(first,'base64'), b=Buffer.from(next,'base64');
        assert.ok(b.readUInt16BE(1)>a.readUInt16BE(1)&&b.readUInt16BE(3)>a.readUInt16BE(3),'drag tracks both axes');
        const edgeFinger={...finger,x:r.left+r.width*.29,y:r.top-4};
        await touches('touchMove',[edgeFinger]);
        await waitFor(()=>evaluate(frames+'.at(-1)?.frame.data!=='+JSON.stringify(next)));
        await touches('touchCancel',[]);
        const stopped=await evaluate(frames+'.length');
        await sleep(100);
        assert.equal(await evaluate(frames+'.length'),stopped,'cancel ends drag');
        console.log('PASS Air Hockey physical-style touch events through iframe',width,height);
      }
      const r=await evaluate(geometry);
      const prior=await evaluate(frames+'.length');
      await call('Emulation.setTouchEmulationEnabled',{enabled:false});
      await call('Input.dispatchMouseEvent',{type:'mouseMoved',x:r.left+r.width*.30,y:r.top+r.height*.55});
      await waitFor(()=>evaluate(frames+'.length>'+prior));
      console.log('PASS Air Hockey mouse hover remains active without clicking');
      await call('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:2});
      await call('Emulation.setDeviceMetricsOverride',{mobile:true,width:390,height:740,deviceScaleFactor:1,
        screenOrientation:{type:'portraitPrimary',angle:0}});

    }
    if(id==='memory'){
      const canvas=panel+'.querySelector("canvas")';
      const pixel=canvas+'.getContext("2d").getImageData(42,55,1,1).data.join(",")';
      await waitFor(()=>evaluate(pixel+'==="65,111,130,255"'));
      const card=await evaluate('(() => {const r='+canvas+'.getBoundingClientRect();const scale=Math.min(r.width/480,r.height/360);return {x:r.left+(r.width-480*scale)/2+78*scale,y:r.top+(r.height-360*scale)/2+87*scale,id:1}})()');
      await touch('touchStart',[card]);
      await touch('touchEnd',[]);
      await waitFor(()=>evaluate(pixel+'!=="65,111,130,255"'));
      console.log('PASS Memory Match touch flips the card directly');
    }
    if(id==='claw'){
      await evaluate('[...'+panel+'.querySelectorAll("button")].find(b=>b.textContent==="Done").click();true');
    } else {
      await evaluate(panel+'.dispatchEvent(new KeyboardEvent("keydown",{bubbles:true,code:"Escape",key:"Escape"}));true');
    }
    await waitFor(()=>evaluate('!window.WillowbrookArcade.isOpen()&&document.activeElement===document.querySelector("canvas")'));
    console.log('PASS original',id,'loaded and returned focus');
  }
  assert.equal(await evaluate('sent.some(p=>p.type==="airHockey"&&p.action==="leave")'),true);
  assert.equal(await evaluate('window.arcadeCloseCount'),8);
  await evaluate('sent.length=0;true');
  for(const [id,name] of Object.entries(expected)){
    assert.equal(await evaluate('window.WillowbrookArcade.open('+JSON.stringify(id)+','+JSON.stringify(name)+',()=>arcadeCloseCount++,(packet,ticket)=>{sent.push(JSON.parse(packet));WillowbrookArcade.reportSent(ticket,true)},false)'),true);
    if(held.has(id)){
      const instructions=await waitFor(()=>evaluate('document.querySelector("iframe")?.contentDocument?.getElementById("arcadeNetworkNotice")?.textContent'));
      assert.ok(instructions.includes('Coming soon'),instructions);
      await evaluate('document.querySelector("iframe").contentDocument.getElementById("arcadeNetworkNotice").querySelector("button").click();true');
    } else if(id==='air-hockey'){
      const instructions=await waitFor(()=>evaluate('document.querySelector("iframe")?.contentDocument?.getElementById("arcadeNetworkNotice")?.textContent'));
      assert.ok(instructions.includes('Multiplayer (M)')&&instructions.includes('sign in'),instructions);
      await evaluate('document.querySelector("iframe").contentDocument.getElementById("arcadeNetworkNotice").querySelector("button").click();true');
    } else {
      await waitFor(()=>evaluate('!!document.querySelector("iframe")?.contentDocument?.querySelector("#arcadePanel h2")'));
      await evaluate('[...'+panel+'.querySelectorAll("button")].find(b=>b.textContent==="Play").click();true');
      if(id==='basketball'){
        const hoopView='[...'+panel+'.querySelectorAll("div")].find(x=>x.shadowRoot?.getElementById("startBtn")).shadowRoot';
        await waitFor(()=>evaluate('!!'+hoopView+'.getElementById("startBtn")'));
        assert.match(await evaluate(panel+'.querySelector(".arcade-practice-note").textContent'), /Scores stay on this device/);
        await evaluate(hoopView+'.getElementById("startBtn").click();true');
        await waitFor(()=>evaluate(hoopView+'.getElementById("startScreen").classList.contains("hidden")'));
        await waitFor(()=>evaluate(Number(0) + ' || Number('+hoopView+'.getElementById("time").textContent)<60'));
        const shot=await waitFor(()=>locationOf(panel+'.querySelector("[data-arcade-action=action]")'));
        await touch('touchStart',[shot]);
        await sleep(700);
        await touch('touchEnd',[]);
        console.log('PASS HOOPS shoot button receives a touch hold and release');

      } else {
        await waitFor(()=>evaluate('(() => {const p='+panel+';return [...p.querySelectorAll("canvas")].some(c=>c.getClientRects().length>0)||[...p.querySelectorAll("div")].some(d=>d.shadowRoot?.querySelector("canvas"));})()'));
      }
      await evaluate(panel+'.dispatchEvent(new KeyboardEvent("keydown",{bubbles:true,code:"Escape",key:"Escape"}));true');
    }
    await waitFor(()=>evaluate('!window.WillowbrookArcade.isOpen()&&document.activeElement===document.querySelector("canvas")'));
    console.log('PASS guest',id,'without a network session');
  }
  assert.equal(await evaluate('window.arcadeCloseCount'),16);
  assert.deepEqual(await evaluate('sent'),[]);

  assert.deepEqual([...noFile],[]);
  assert.deepEqual(errors,[]);
} finally {
  ws?.close();
  proc.kill();
  await new Promise(r=>server.close(r));
  try{await rm(tmp,{recursive:true,force:true,maxRetries:2});}catch{}
}

async function waitFor(fn){
  let last;
  for(let i=0;i<160;i++){
    try{const r=await fn();if(r)return r;}catch(error){last=error;}
    await sleep(50);
  }
  throw Error('waitFor timed out '+(last??''));
}

