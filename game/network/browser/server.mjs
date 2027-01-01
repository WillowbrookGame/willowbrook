import {createBugs} from './bugs.mjs';
import {createCamping} from './camping.mjs';
import {createWheel,hasCompletedPaddleHunt} from './woods.mjs';
import {privateHttpsSite,requestMatchesSite} from './https_site_policy.mjs';
import {createHideSeekPrototype} from './hide_seek_prototype.mjs';
import {createPreviewYards} from './yard_progress_preview.mjs';
import {changeWardrobe,wardrobeSnapshot,wearing} from './wardrobe.mjs';
import {changeAvatarAtMayor} from './avatar_change.mjs';
import {atCityHallCounter} from './city_hall.mjs';
import {createHomeVisits} from './home_visits_preview.mjs';
import {townHomeAddress,openNeighborhoodCount,isOpenNeighborhood} from './housing_addresses.mjs';
import {createPreviewFurniture} from './furniture_progress_preview.mjs';
import {createPreviewNeighborQuests} from './neighbor_quest_preview.mjs';
import {cityHallCommand,cityHallPoseAllowed} from './city_hall.mjs';
import {createPreviewClasses} from './class_progress_preview.mjs';
import {createPreviewFishing} from './fishing_progress_preview.mjs';
import {surveyRequest,surveySnapshot} from './reef_survey.mjs';
import {createPreviewReefPhotos} from './reef_photos_preview.mjs';
import {createCafeProgress} from './cafe_progress.mjs';
import {createVetProgress} from './vet_progress.mjs';
import {createParkMowing,parkReward} from './park_mowing_progress.mjs';
import {createBankCoinProgress} from './bank_coin_progress.mjs';
import {createLibraryProgress} from './library_progress.mjs';
import {createSalonProgress} from './salon_progress.mjs';
import {createNurseryProgress} from './nursery_progress.mjs';
import {createStarlightProgress} from './starlight_progress.mjs';
import {activitySnapshot,saveActivity} from './activity_saves.mjs';
import {createSkateProgress} from './skate_progress.mjs';
import {normalizedHousePaint} from './standalone-runtime/public/house-paint.js';
import {createPreviewPets} from './pet_progress_preview.mjs';
import {createServer} from 'node:http';
import {pipeline} from 'node:stream/promises';
import {compressedFile} from './game_compression.mjs';
import {createGzip} from 'node:zlib';
import {createHash,randomBytes,timingSafeEqual} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {resolve,join,extname,sep} from 'node:path';
import {open,realpath,stat,readFile} from 'node:fs/promises';
import {createReadStream,readFileSync} from 'node:fs';
import {createHoopsScores} from './hoops_scores_preview.mjs';
import {connected,acrossLane,worldPoint,cedarLots,publicBlock,readyIndex,readyFrom,nearbyStreets} from './cedar_lane.mjs';
import {createVehicleWorld} from './vehicle_world_preview.mjs';
import {createPreviewFlightGear} from './flight_gear_preview.mjs';
import {createPreviewVehicles} from './vehicle_purchase_preview.mjs';
import {sessionAdmission} from './session_admission.mjs';
import {openPreviewAccounts,validatePreviewDirectory} from './preview_accounts.mjs';
import {createPreviewJobs} from './job_progress_preview.mjs';
import {createPreviewHunt} from './scavenger_preview.mjs';
import {createFamilyChat} from './family_chat_preview.mjs';
import {createFamilyVoice,voiceConfigFromEnv} from './family_voice.mjs';
import {requireDeskOptIn,createFamilyDesk,canManagedPlayerChat,globalFamilyChatAllowed} from './family_desk_preview.mjs';
import {createDeskHttp} from './family_desk_http.mjs';
import {standaloneRoot,selectRuntime,sourceArgument,projectRoot,pathsOverlap} from './runtime_source.mjs';

// Original Willowbrook v0.51 Town clock/weather schedule (UTC milliseconds).
export function environmentAt(now=Date.now()){
 return {phase:((now%1200000)+1200000)%1200000/1200000,weather:['sunny','cloudy','rain'][((Math.floor(now/300000)%3)+3)%3]};
}
import {startPaintballWorker} from './paintball_worker_preview.mjs';
import {createPrivatePaintballMatches} from './paintball_matches_preview.mjs';
import {createPaintballLobbies} from './paintball_lobby_preview.mjs';
import {createPaintballRewards} from './paintball_rewards_preview.mjs';
import {createMakerBarn} from './maker_barn.mjs';
import {createPlayground} from './playground_preview.mjs';
import {createBankElevator} from './bank_elevator.mjs';
import {createRapids} from './rapids.mjs';
import {createRally} from './snowbell.mjs';
import {createClimbRace} from './balloon_climb.mjs';
import {coralRescues,coralPrizes,finishCoralRescue,observeCoral} from './reef_kingdom.mjs';
import {diveStyle,observeDive,observeCoast,styleRequest} from './dive_styles.mjs';
import {createReefEvents,subLog,stormLog,gearLog} from './reef_events.mjs';
import {nightLog,moonStarts,trackMoonMission,observeBloom,lightBloom} from './reef_night.mjs';
import {deepLog,deepPrizes,visitDeep,trackThermal,reefMinimum} from './reef_deep.mjs';
import {nurseryLog,nurseryPrizes,visitNursery,canRideManta} from './reef_nursery.mjs';
import {cityLog,cityPrizes,turnSeal} from './reef_city.mjs';
import {prismLog,turnMirror} from './reef_prisms.mjs';
import {canyonLog,canyonPrizes,observeCanyon,visitCanyon} from './reef_canyon.mjs';
import {helpTurtle,turtleStep} from './reef_turtle.mjs';
import {createReefRace,raceRecord} from './reef_race.mjs';
import {createReefCargo} from './reef_cargo.mjs';
import {createMailDash} from './mail_dash.mjs';
import {createBalloonStars} from './balloon_stars.mjs';

// Only fixed, public game resources. Keep HTML, service workers, Parent Desk,
// API responses, account data, arbitrary files and failed requests uncached.
const shellAssets=new Set([
 '/index.js','/install.js','/balloon-takeoff.js','/loading.webp','/willowbrook-favicon.svg','/web-arcade/shell.js',
 '/welcome/signin.css','/welcome/pippin.webp','/welcome/town.webp','/welcome/fredoka-latin-wght-normal.woff2',
 '/index.audio.worklet.js','/index.audio.position.worklet.js',
 ...['family-voice','neighbor-quests','activity-launchers','hide-seek'].flatMap(name=>['/'+name+'.js','/'+name+'.css'])
]);
function publicShell(path){
 return shellAssets.has(path)||/^\/voice-sdk\/\d+\.\d+\.\d+\/livekit-client\.umd\.min\.js$/.test(path);
}
const publicZones=new Set(['town','beach','arcade','bank','vet','salon','store','cafe','library','city_hall','dive_shop','reef','skatepark','woods','museum','airfield','rapids','snowbell','skyhill','balloon_climb']);
const place=z=>({town:'In town',beach:'At the beach',arcade:'At the arcade',reef:'At the reef',woods:'In Firefly Woods',museum:'At the Bug Museum',skatepark:'At the skate park',airfield:'At the airfield',snowbell:'On Snowbell Island',rapids:'At Wildwater Rapids',skyhill:'At Skyhill Park',balloon_climb:'On Balloon Climb',neighborhood:'In the neighborhood',private:'In another activity'})[z]||'Indoors';
const send=(ws,m)=>{if(ws.readyState===1&&ws.bufferedAmount<32768)ws.send(JSON.stringify(m));};
function sameCode(a,b){return typeof a==='string'&&/^[0-9a-f]{12}$/i.test(a)&&timingSafeEqual(Buffer.from(a.toUpperCase()),Buffer.from(b));}
function cleanAlias(value){return (typeof value==='string'?value.slice(0,32).replace(/[^a-z0-9 _-]/gi,'').trim().slice(0,18):'')||'Player';}
// Cosmetic only: each peer sends its own board; there is no remote pickup action.
function cleanSkate(zone, value, linked=false){
 if((!['town','skatepark'].includes(zone)&&!(linked&&zone==='neighborhood'))||!value||typeof value!=='object'||Array.isArray(value))return null;
 const within=(v,min,max)=>Number.isFinite(v)&&v>=min&&v<=max;
 const vector=(v,min,max)=>Array.isArray(v)&&v.length===3&&v.every(x=>within(x,min,max));
 const rotation=v=>vector(v,-Math.PI-0.000001,Math.PI+0.000001);
 if(value.mode==='dropped'&&rotation(value.rot)){
  if(linked){
   if(!vector(value.at,-2080,720)||!within(value.at[1],-10,80)||!within(value.at[2],-1312,410))return null;
  }else if(!vector(value.at,-240,240)||!within(value.at[1],-10,25))return null;
  return {mode:'dropped',at:value.at,rot:value.rot};
 }
 if(value.mode==='riding'&&vector(value.at,-3,3)&&rotation(value.rot)&&rotation(value.deck)&&Number.isInteger(value.trick)&&within(value.trick,0,5)&&within(value.weight,0,1)&&within(value.invert,0,1)&&within(value.speed,0,40)&&within(value.steer,-1,1)&&within(value.balance,-1,1)&&['push','air','switched','grind'].every(k=>typeof value[k]==='boolean')){
  const {mode,at,rot,deck,trick,weight,invert,speed,steer,balance,push,air,switched,grind}=value;
  return {mode,at,rot,deck,trick,weight,invert,speed,steer,balance,push,air,switched,grind};
 }
 return null;
}
// Match the shared Town/Skyhill upper presence bound in the Godot clients.
const elevatedPresenceMaxY=88;
function cleanPose(m,homes=null,ocean=null,mainland=null){
 const offshore=ocean&&m.zone==="reef";
 const linked=mainland?.park===true&&m.mainland===true;
 if(offshore&&!ocean.pose(m))return null;
 if(m.zone==='neighborhood'){
  const block=m.housingBlock;
  const publicStreet=homes&&m.cedarLane===true&&m.mapleLane===true&&m.fourStreets===true&&
   (publicBlock(block)||m.growingLane===true&&isOpenNeighborhood(homes,block));
  if(!publicStreet&&!isOpenNeighborhood(homes,block))return null;
  if(![m.x,m.y,m.z,m.yaw].every(Number.isFinite)||Math.abs(m.x)>(publicStreet||m.cedarLane===true&&(block===0||block===1&&m.mapleLane===true)?66:44)||Math.abs(m.z)>30||m.y<-.8||m.y>12||Math.abs(m.yaw)>Math.PI*2)return null;
  return {zone:'neighborhood',housingBlock:block,x:m.x,y:m.y,z:m.z,yaw:m.yaw,grounded:m.grounded===true,moving:m.moving===true,rest:'',glide:null,skate:linked&&publicStreet?cleanSkate(m.zone,m.skate,true):null};
 }
 if(typeof m.zone!=='string'||!publicZones.has(m.zone)&&m.zone!=='private')return null;
 if(m.zone==='private')return {zone:'private',x:0,y:0,z:0,yaw:0,grounded:true,moving:false,rest:'',glide:null,skate:null};
 const skyhill=m.zone==='skyhill';
 if(m.zone==='balloon_climb'){
  if(![m.x,m.y,m.z,m.yaw].every(Number.isFinite)||Math.abs(m.x)>25||m.y< -8||m.y>920||m.z< -3210||m.z>12||Math.abs(m.yaw)>Math.PI*2)return null;
  return {zone:m.zone,x:m.x,y:m.y,z:m.z,yaw:m.yaw,moving:m.moving===true,grounded:m.grounded===true,rest:'',glide:null,skate:null};
 }
 // Only a descending pose inside the drop zone can exceed Town's flight ceiling.
 if(m.dive!==undefined){
  if(m.zone!=='town'||!['fall','chute'].includes(m.dive)||m.grounded!==false||m.glide||m.jetpack||m.skate||m.vehicleSeat||m.rest)return null;
  if(![m.x,m.y,m.z,m.yaw].every(Number.isFinite)||Math.abs(m.x)>40||m.z<0||m.z>48||m.y<0||m.y>(m.dive==='fall'?901:120)||Math.abs(m.yaw)>Math.PI*2)return null;
  return {zone:'town',x:m.x,y:m.y,z:m.z,yaw:m.yaw,moving:true,grounded:false,rest:'',dive:m.dive,glide:null,skate:null};
 }
 if(![m.x,m.y,m.z,m.yaw].every(Number.isFinite)||m.y<(skyhill?-4:offshore?-61:m.zone==='reef'?reefMinimum(m.x,m.z):-10)||m.y>((skyhill||m.zone==='town')?elevatedPresenceMaxY:25)||Math.abs(m.yaw)>Math.PI*2)return null;
 // Match the Godot flight presence contract; never forward glide in other zones.
 const glide=(skyhill||m.zone==='town'&&m.grounded===false)&&Array.isArray(m.glide)&&m.glide.length===2&&m.glide.every(Number.isFinite)&&Math.abs(m.glide[0])<=.7&&Math.abs(m.glide[1])<=1.6?m.glide:null;
 // Skyhill pilots can use the extra turnaround airspace, including cloud drift.
 const maxXZ=offshore?1200:skyhill&&glide?300:240;
 if((Math.abs(m.x)>maxXZ||Math.abs(m.z)>maxXZ||m.coastDepth!==undefined)&&!mainland?.accepts(m))return null;
 const maySit=skyhill?!glide&&m.grounded===true&&Math.abs(m.x)<=6.25&&m.y>=23&&m.y<=24.2&&m.z>=10.5&&m.z<=21.5:Math.abs(m.y)<1.5&&['bank','vet','salon','store','cafe','library'].includes(m.zone);
 return {zone:m.zone,x:m.x,y:m.y,z:m.z,yaw:m.yaw,moving:m.moving===true,grounded:m.grounded===true,rest:m.rest==='sit'&&m.moving!==true&&maySit?'sit':'',glide,skate:glide?null:cleanSkate(m.zone,m.skate,linked)};
}

export async function startLocalServer({source,mainland=null,reefRandom,port=24862,origins=[],webRoot=null,gameDigests=null,accountsDir=null,seedAccounts=[],islandTravel=null,worldClock=null,chatEnabled=false,enableWeather=false,enableHomeVisits=false,enableNeighborhoods=false,maxConnections=16,enableHideSeek=false,enablePaintballLobbyTransport=false,paintballWorker=null,parentDeskFile=null,deskClock=Date.now,privateHttpsOrigin=null,voiceConfig=null,updates=null,log=()=>{}}){
 const httpsSite=privateHttpsSite(privateHttpsOrigin);
 if(!Number.isSafeInteger(maxConnections)||maxConnections<1||maxConnections>64)throw Error('The connection limit must be a whole number from 1 to 64.');
 if(enableNeighborhoods&&(!accountsDir||!enableHomeVisits))throw Error('Neighborhoods require local accounts and Home Visits.');
 if(enableNeighborhoods&&httpsSite&&parentDeskFile==null)throw Error('Private HTTPS neighborhoods require Family Desk.');
 if(httpsSite&&(!accountsDir||!webRoot||origins.length))throw Error('Private HTTPS requires distinct accounts and Web directories, without the preview Origin override.');
 let releaseAccountWriter=()=>{};
 try{
 const runtime=await selectRuntime(source);
 const {WebSocketServer}=runtime.webSockets();
 const {load}=runtime;
 const [{createUpstreamHockey},{createHoopsService},{arcadeCabinet,arcadeExterior}]=await Promise.all([load('upstream-hockey-service.mjs'),load('hoops-service.mjs'),load('public/arcade-cabinets.js')]);
 let reefStarted=null;
 const reefEvents=createReefEvents(reefRandom);
 const invite=randomBytes(6).toString('hex').toUpperCase(), peers=new Map();
 let next=0;
 const gameTags=new Map();
 const site=webRoot?await realpath(webRoot):null;
 if(site&&(!(await stat(site)).isDirectory()||pathsOverlap(site,runtime.root)))throw new Error('Web root must be a separate static export directory.');
 // Only a staged account client opts in. Keep old exports, standalone fixtures
 // and explicitly injected test hosts independent of the island modules.
 if(site && accountsDir && !islandTravel){
  const index=join(site,'index.html');
  const file=await realpath(index).catch(e=>{if(e.code!=='ENOENT')throw e;});
  if(file && file===index && (await stat(file)).isFile()){
   const header=Buffer.alloc(1024);
   const handle=await open(file,'r');
   try{await handle.read(header,0,header.length,0);}finally{await handle.close();}
   const html=header.toString('utf8');
   if(html.includes('name="willowbrook-chart"')){
    const {chartId}=await import('../../../tools/island_i1/release_chart.mjs');
    if(!html.includes('<meta name="willowbrook-chart" content="'+chartId()+'">'))
      throw Error('Shared world chart mismatch. Use the Web export and server from the same release.');
    const host=await import('../../../tools/island_i1/connected_host.mjs');
    const clock=await import('../../../tools/island_i1/connected_clock.mjs');
    islandTravel=host.islandTravel(join(projectRoot,'tools/island_i1'),{oceanEntry:true,movingJumps:true,openOcean:true,compact:true});
    worldClock??=clock.worldClock();
    // Older shared-world exports have no mainland map. Never expand their pose bounds.
    if(html.includes('name="willowbrook-mainland"')){
      const {mainlandId,mainlandDir}=await import('../../../tools/mainland_m2/release.mjs');
      if(!html.includes('<meta name="willowbrook-mainland" content="'+mainlandId()+'">'))
        throw Error('Mainland map mismatch. Use the Web export and server from the same release.');
      const land=await import('../../../tools/mainland_m3a/land.mjs');
      mainland??=land.mainland(mainlandDir,{park:true});
      if(!mainland.park||!mainland.shelf)throw Error('Incomplete mainland survey.');
    }
   }
  }
 }
 if(chatEnabled===true&&!accountsDir)throw Error('Family chat requires preapproved preview accounts.');
 if(accountsDir&&port===24862)throw Error('Use a separate port for the account preview, e.g. 24863.');
 const dataPaths={accountsDir,source:runtime.root,projectRoot,site};
 if(parentDeskFile!==null){if(port===24864)throw Error('Family Desk cannot bind the active game port.');await validatePreviewDirectory(dataPaths);requireDeskOptIn(parentDeskFile,accountsDir);}
 const worldStore=accountsDir?await load('world-store.mjs'):null;
 const accounts=accountsDir?await openPreviewAccounts({...dataPaths,makeStore:file=>worldStore.makeStore(file,{enableNeighborhoods,retireNursery:true,retireStarlight:true,retireSalon:true,retireLibrary:true,retireBank:true,retirePark:true}),seeds:seedAccounts,seedLimit:Math.max(16,maxConnections),allowEmpty:parentDeskFile!==null,parentDeskEnabled:parentDeskFile!==null}):null;
 if(accounts)releaseAccountWriter=accounts.releaseWriter;
 const character=p=>worldStore?.characters.includes(p.character)?p.character:'male-a';
 const desk=parentDeskFile!==null?createFamilyDesk({accounts,accountFile:accounts.accountFile,makeStore:worldStore.makeStore,characters:worldStore.characters,clock:deskClock,chatEnabledAtLaunch:chatEnabled===true,onGlobalChatChanged:()=>chat.refresh(),onPlayerChanged:id=>{closeOrRefreshPlayer(id);voice.tick(peers.values(),true);},voiceView:(p,perm)=>voice.deskView(p,perm),onVoiceChanged:()=>voice.tick(peers.values(),true)}):null;
 const httpDesk=createDeskHttp({desk,address:()=>server.address(),clock:deskClock,httpsSite,updates});
 let jobs=null,hunt=null,neighborQuests=null,nursery=null,starlight=null;
 if(accounts){
  const [{businessDefinitions},{employerFor},jobTaskRules,starterRules]=await Promise.all([load('public/business-interiors.js'),load('public/employers.js'),load('public/job-tasks.js'),load('public/starter-quests.js')]);
  neighborQuests=createPreviewNeighborQuests({store:accounts,businessDefinitions,questDefinitions:worldStore.questDefinitions,workReward:worldStore.workReward});
  jobs=createPreviewJobs({store:accounts,businessDefinitions,employerFor,jobTaskRules,starterRules,retireNursery:!!jobTaskRules.nurseryPotting,retireStarlight:true,retireSalon:true,retireLibrary:true,retireBank:true,retirePark:true});
  const score=JSON.parse(await readFile(new URL("../../starlight/chart.json",import.meta.url),"utf8"));
  starlight=createStarlightProgress(accounts,score);
  if(jobTaskRules.nurseryPotting)nursery=createNurseryProgress(accounts,jobTaskRules.nurseryPotting);
  const [{scavengerHunt},spots]=await Promise.all([load('public/scavenger-hunt.js'),readFile(new URL('../../scavenger/spots.json',import.meta.url),'utf8').then(data=>JSON.parse(data.replace(/^\uFEFF/,'')))]);
  hunt=createPreviewHunt({store:accounts,catalog:scavengerHunt,spots});
 }
 const pets=accounts?createPreviewPets(accounts):null;
 const wardrobeRooms=accounts?(await load('public/housing.js')).interiorRoomAt:null;
 const furniture=accounts?createPreviewFurniture({store:accounts,housingRules:await load('public/housing.js'),catalogRules:await load('public/furniture-catalog.js')}):null;
 const fishing=accounts?createPreviewFishing(accounts):null;
 const reefPhotos=accounts?createPreviewReefPhotos(accounts):null;
 const skate=accounts?createSkateProgress(accounts):null;
 const cafe=accounts?createCafeProgress(accounts):null;
 const parkMowing=accounts?createParkMowing(accounts):null;
 const bankCoins=accounts?createBankCoinProgress(accounts,worldStore.workReward):null;
 const library=accounts?createLibraryProgress(accounts,worldStore.workReward):null;
 const salon=accounts?createSalonProgress(accounts):null;
 const vet=accounts?createVetProgress(accounts):null;
 const vehicles=accounts?createPreviewVehicles(accounts):null;
 const flightGear=accounts?createPreviewFlightGear(accounts):null;
 const vehicleRules=accounts?await load('public/car-economy.js'):null;
 const vehicleWorld=accounts?createVehicleWorld(accounts,()=>[...peers.values()].filter(admitted),p=>!!playground.own(p),vehicleRules.validCarSpot,enableNeighborhoods):null;
 const classes=accounts?createPreviewClasses(accounts,{...worldStore,workReward:(job,classes)=>job==="park"?parkReward(classes):worldStore.workReward(job,classes)}):null;
 const yards=accounts?createPreviewYards({store:accounts,rules:await load('public/yard-upgrades.js')}):null;
 const progress=(p,serverTime=Date.now())=>({parkMowingWork:parkMowing!==null,bankCoinWork:bankCoins!==null,libraryShelving:library!==null,salonStyling:salon!==null,starlightRhythm:starlight!==null,nurseryPotting:nursery!==null,...(enableNeighborhoods?{housingBlocks:openNeighborhoodCount(accounts.state.homes)}:{}),flightGear:flightGear.snapshot(p.profile),flightLicenses:flightGear.licenses(p.profile),vehicleOffer:vehicles.snapshot(p.profile),neighborQuests:neighborQuests.snapshot(p.profile,serverTime),classes:classes.snapshot(p.profile),fishing:fishing.snapshot(p),reefPhotos:reefPhotos.snapshot(p.profile),reefSurvey:surveySnapshot(p.profile),diveStyle:diveStyle(p.profile),...(travel?.oceanEntry||mainland?.shelf?{oceanEntry:true,openOcean:!!travel?.chart,wearingDiveGear:!!(p.profile.diveIntroduction&&p.profile.platformGear)}:{}),reefRace:raceRecord(p.profile),canyonLog:canyonLog(p.profile),prismLog:prismLog(p.profile),cityLog:cityLog(p.profile),nurseryLog:nurseryLog(p.profile),deepLog:deepLog(p.profile),gearLog:gearLog(p.profile),stormLog:stormLog(p.profile),subLog:subLog(p.profile),nightLog:nightLog(p.profile),...(worldClock?{moonStarts:moonStarts(p.profile)}:{}),turtleStep:turtleStep(p.profile),coralRescues:coralRescues(p.profile),coralPrizes:coralPrizes(p),airMail:p.profile.airMail??0,activitySaves:activitySnapshot(p.profile),skateQuest:skate.snapshot(p.profile),...pets.snapshot(p.profile,p.housePaint),wardrobe:wardrobeSnapshot(p.profile),furniture:furniture.snapshot(p.profile),yard:yards.snapshot(p.profile),stars:p.profile.stars,gardenLastTendedAt:p.profile.gardenLastTendedAt,serverTime,jobs:jobs.snapshot(p.profile,serverTime),scavenger:hunt.snapshot(p.profile),scavengerLeaderboard:hunt.leaderboard()});
 function jobReply(p,operation,result,now){
  send(p.ws,{type:'progress',action:'jobs',operation,ok:!result.error,text:result.error??result.text,...progress(p,now),...(result.error?{error:result.error}:{})});
 }
 let failedAuth=[],pendingAuth=0;

 const MIME={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.mjs':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.wasm':'application/wasm','.pck':'application/octet-stream','.png':'image/png','.svg':'image/svg+xml','.ico':'image/x-icon','.json':'application/json','.jpg':'image/jpeg','.webp':'image/webp','.ogg':'audio/ogg','.mp4':'video/mp4','.mp3':'audio/mpeg','.wav':'audio/wav','.woff2':'font/woff2'};
 const server=createServer(async(req,res)=>{
  if(httpsSite&&!requestMatchesSite(req,httpsSite)){
   res.writeHead(403,{'cache-control':'no-store'});res.end();return;
  }
  // Check static files and signed-out Desk status through the real proxy.
  // No account actions or authenticated requests until the switch commits.
  const signedOut=req.method==='GET'&&req.url==='/api/family-desk/state'&&!req.headers.cookie;
  if(updates?.maintenance&&req.url.startsWith('/api/')&&!signedOut){res.writeHead(503,{'Retry-After':'3','cache-control':'no-store'}).end();return;}
  if(await httpDesk(req,res))return;
  const fail=()=>{res.writeHead(404,{"cache-control":"no-store"});res.end();};
  if(!['GET','HEAD'].includes(req.method)){fail();return;}
  if(req.url==='/health'){res.writeHead(200,{'content-type':'application/json'});res.end('{"ok":true,"scope":"loopback"}');return;}
  if(updates&&req.url==='/ready'){res.writeHead(updates.maintenance?503:200,{'cache-control':'no-store'});res.end(updates.maintenance?'Starting':'Willowbrook ready');return;}
  if(!site){fail();return;}
  try{
   const path=decodeURIComponent(req.url.split('?')[0]);
   if(!path.startsWith('/')||path.includes('\\')||path.split('/').some(p=>p.startsWith('.'))){fail();return;}
   const filename=await realpath(join(site,path==='/'?'index.html':path.slice(1)));
   if(!filename.startsWith(site+sep)){fail();return;}
   if(path==='/index.wasm'||path==='/index.pck'){
    const file=await open(filename,'r');
    try{
     const info=await file.stat({bigint:true});
     if(!info.isFile()){fail();return;}
     const hash=await gameHash(file,path,info,gameDigests?.get(path),gameTags);
     await serveGameFile(req,res,filename,file,info,MIME[extname(path)],hash);
    }finally{await file.close();}
    return;
   }
   const info=await stat(filename);
   if(!info.isFile()){fail();return;}
   if(req.url===path&&publicShell(path)&&filename===join(site,path)){
    // Hash the exact small response body, including same-length replacements
    // within one filesystem clock tick.
    const body=await readFile(filename);
    const etag='"'+createHash('sha256').update(body).digest('hex')+'"';
    const headers={'cache-control':'private, no-cache',etag,'x-content-type-options':'nosniff'};
    if(req.headers['if-none-match']?.split(',').some(t=>t.trim()===etag)){
     res.writeHead(304,headers).end();return;
    }
    res.writeHead(200,{...headers,'content-type':MIME[extname(filename)]||'application/octet-stream','content-length':body.length});
    res.end(req.method==='HEAD'?undefined:body);return;
   }
   res.writeHead(200,{'content-type':MIME[extname(filename).toLowerCase()]||'application/octet-stream','content-length':info.size,'x-content-type-options':'nosniff','cache-control':'no-store'});
   if(req.method==='HEAD'){res.end();return;}
   createReadStream(filename).on('error',()=>res.destroy()).pipe(res);
  }catch{if(!res.headersSent)fail();else res.destroy();}
 });
 server.once('close',releaseAccountWriter);
 const wss=new WebSocketServer({noServer:true,maxPayload:2048,perMessageDeflate:false});
 const sessionValid=accounts&&sessionAdmission(accounts,runtime.root===await realpath(standaloneRoot));
 const admitted=p=>!!p?.profile&&peers.has(p.ws)&&(!accounts||sessionValid(p));
 const voice=createFamilyVoice({config:accounts?voiceConfig:null,admitted,deskState:desk?()=>accounts.state:null,send:(p,m)=>send(p.ws,m)});
 const hideAreas=enableHideSeek===true&&accounts?
   JSON.parse(await readFile(new URL('./hide_seek_geometry.json',import.meta.url),'utf8')):null;
 const HIDE_DOOR_HANDOFF_MS=3_000;
 const nearHideDoor=(pose,at,range)=>at&&Math.hypot(pose.x-at.x,pose.z-at.z)<=range;
 const hideDoorRoutes=hideAreas?Object.entries(hideAreas).filter(([,area])=>area.door&&area.spawn&&area.exit&&area.return):[];
 const hideSeek=hideAreas?createHideSeekPrototype({areas:hideAreas,admitted,resolveScene:(p,t)=>{
   if(p.hideSeekInvalidDoor===true||playground.own(p))return false;
   if(p.zone==='private')return p.hideSeekDoor?.expires>t&&!p.petHome?.inRoom?null:false;
   if(!Object.hasOwn(hideAreas,p.zone))return false;
   return {id:p.zone,pose:p};
 }}):null;
 function trackHideDoor(p,to,t){
   if(!hideSeek)return;
   if(!hideSeek.enrolled(p)){
    p.hideSeekInvalidDoor=false;
    p.hideSeekDoor=null;
    return;
   }
   if(p.zone===to.zone)return;
   // An invalid exit is sticky until the round has withdrawn this player.
   if(p.hideSeekInvalidDoor)return;
   if(p.hideSeekDoor){
    const {routes,expires}=p.hideSeekDoor;
    p.hideSeekDoor=null;
    if(t>=expires||!routes.some(([zone,landing])=>to.zone===zone&&nearHideDoor(to,landing,4.25)))
     p.hideSeekInvalidDoor=true;
    return;
   }
   const from=Object.hasOwn(hideAreas,p.zone)?hideAreas[p.zone]:null;
   if(to.zone==='private'){
    // The browser reports private with no pose while loading. Keep the
    // departure only at a fresh, grounded public doorway. Repeated private
    // poses cannot extend the timer, and arrival is verified separately.
    const fresh=p.updated>0&&t-p.updated>=0&&t-p.updated<=1800;
    if(from&&fresh&&p.grounded&&Math.abs(p.y)<1.25&&!p.vehicleSeat&&!p.activity&&p.rest!=='sit'&&!playground.own(p)){
     const routes=p.zone==='town'
      ?hideDoorRoutes.filter(([,area])=>nearHideDoor(p,area.door,4.25)).map(([zone,area])=>[zone,area.spawn])
      :nearHideDoor(p,from.exit,3.75)&&from.return?[['town',from.return]]:[];
     if(routes.length){p.hideSeekDoor={routes,expires:t+HIDE_DOOR_HANDOFF_MS};return;}
    }
    p.hideSeekInvalidDoor=true;
    return;
   }
   const nextArea=Object.hasOwn(hideAreas,to.zone)?hideAreas[to.zone]:null;
   const legal=from&&nextArea&&t-p.updated<=12_000&&(
     p.zone==='town'&&nearHideDoor(p,nextArea.door,4.25)&&nearHideDoor(to,nextArea.spawn,4.25)||
     to.zone==='town'&&nearHideDoor(p,from.exit,3.75)&&nearHideDoor(to,from.return,4.25));
   if(!legal)p.hideSeekInvalidDoor=true;
 }

 const makerBarn=createMakerBarn();
 const playground=createPlayground({admitted});
 const bankElevator=createBankElevator();
 const climbRace=createClimbRace();
 const reefCargo=createReefCargo();
 const reefRace=createReefRace(accounts,p=>send(p.ws,{type:'progress',action:'reefRace',ok:true,...progress(p)}));
 const mailDash=accounts?createMailDash(accounts):null;
 const balloonStars=accounts?createBalloonStars(accounts):null;
 const rapids=createRapids({store:accounts,send,present:admitted,
  describe:p=>({alias:p.profile.username,character:accounts?character(p.profile):'male-a',...(accounts?wearing(p.profile):{})})
 });
 const rally=createRally({
  send, present:p=>peers.has(p.ws)&&!!p.profile,
  describe:p=>({alias:p.profile.username,character:accounts?character(p.profile):'male-a',...(accounts?wearing(p.profile):{})})
 });
 // This optional adapter is injected only by the isolated island host.
 const travel=accounts && islandTravel ? islandTravel({accounts,pets,character,admitted,send,fishing,rally,progress,
  logDive(p){
   if(p.zone!=='reef'||!p.diveTrip||p.diveTrip.logged)return;
   const now=Date.now();
   const result=styleRequest(accounts,p,{type:'progress',action:'diveStyle',operation:'return'},now);
   if(p.ws.readyState===1)send(p.ws,{type:'progress',action:'diveStyle',operation:'return',...result,...progress(p,now)});
  }}) : null;
 const paintballRewards=accounts?createPaintballRewards(accounts):null;
 const homeVisits=accounts&&enableHomeVisits===true?createHomeVisits({store:accounts,admitted,send:(p,m)=>send(p.ws,m),furnitureCatalog:(await load('public/furniture-catalog.js')).furnitureCatalog,character,homePetSpecies:p=>p?pets.homePetSpecies(p):[]}):null;
 // Explicit local-only opt-in. An absent or unhealthy worker keeps the arena on its solo route.
 let worker=null,matches=null;
 if(accounts&&enablePaintballLobbyTransport===true&&paintballWorker){
  try{
   worker=startPaintballWorker({...paintballWorker,onLost:()=>matches?.unavailable()});
   matches=createPrivatePaintballMatches({worker,admitted,character,rewards:paintballRewards,onStarsUpdated:p=>send(p.ws,{type:'progress',action:'paintball',operation:'onlineReward',ok:true,...progress(p)}),send:(p,m)=>send(p.ws,m),hideFromWorld:p=>{
    homeVisits?.release(p);playground.release(p);clearArcade(p);clearVehicle(p);fishing?.close(p);
    Object.assign(p,{zone:'private',x:0,y:0,z:0,yaw:0,moving:false,grounded:true,rest:'',interiorBusiness:null});
    chat.update(p);
   }});
  }catch{worker?.close();worker=null;matches=null;}
 }
 const paintball=enablePaintballLobbyTransport===true&&accounts?createPaintballLobbies({
  admitted,send:(p,m)=>send(p.ws,m),authority:matches,
  nearDoor:(p,now)=>p.zone==='town'&&p.grounded&&!p.rest&&!p.vehicleSeat&&!playground.own(p)&&Math.abs(p.y)<1&&p.updated>0&&now-p.updated<=2000&&Math.hypot(p.x-36,p.z+46)<=2.35
 }):null;
 const chat=createFamilyChat({enabled:chatEnabled===true&&!!accounts,policy:()=>globalFamilyChatAllowed(accounts?.state),authorized:p=>!!accounts&&admitted(p)&&canManagedPlayerChat(accounts.state,p.profile),send:(p,m)=>send(p.ws,m),peers:()=>peers.values()});
 const wheel=createWheel(accounts);
 const camping=createCamping();
 const bugs=createBugs(accounts);
 const hoops=createHoopsService();
 const hoopsScores=createHoopsScores(accounts);
 const hockey=createUpstreamHockey({isAuthorized:admitted,send:(p,m)=>send(p.ws,m)});
 const clearArcade=p=>{hockey.leave(p);hoops.leave(p);hoopsScores.leave(p);};
 const clearVehicle=p=>{if(p.vehicleSeat)vehicleWorld?.release(p,true);};
 function closeOrRefreshPlayer(id){for(const p of peers.values())if(p.profile?.id===id){if(!admitted(p)){voice.leave(p);clearArcade(p);clearVehicle(p);fishing?.close(p);homeVisits?.release(p);paintball?.disconnect(p,Date.now(),{revoke:true});matches?.disconnect(p,Date.now(),{revoke:true});rapids.leave(p);mailDash?.leave(p);p.profile=null;p.session=null;p.ws.close(1008,'Play session ended');}else chat.update(p);}}
 function world(){
  const all=[...peers.values()].filter(admitted),now=Date.now();
  climbRace.advance(all,now);
  reefStarted=all.some(p=>p.zone==='reef')?(reefStarted??now):null;
  reefEvents.visit(reefStarted,now);
  reefCargo.advance(all,now);
  reefRace.advance(all,now);
  camping.tick(all,now);
  bugs.tick(all,now);
  homeVisits?.trim(now);
  const fishPopulation=fishing&&all.some(p=>p.zone==='beach')?fishing.population(now):null;
  const baselinePresence=all.map(p=>({alias:p.profile.username,place:place(p.zone)}));
  hideSeek?.tick();
  const environment=enableWeather===true&&accounts?environmentAt(now):null;
  const homeExteriors=accounts?accounts.state.homes
   .filter(h=>townHomeAddress(h.id)&&h.owner!=null)
   .map(h=>({plot:h.id,variant:h.variant,paint:normalizedHousePaint(h.paint)})):null;
  const legacyExteriors=homeExteriors?.filter(h=>h.variant!=='starter').map(({plot,variant})=>({plot,variant}));
  const townRides=all.some(p=>p.zone==='town')?playground.active(now):null;
  // Cache only subject data, for this synchronous snapshot. Visibility is
  // still decided separately for each viewer before any row is included.
  const publicRows=new Map(),vehicleRows=new Map();
  const townYards=yards&&all.some(p=>p.zone==='town')?yards.town():null;
  function publicPlayer(p){
   if(!publicRows.has(p))publicRows.set(p,{id:p.profile.id,alias:p.profile.username,...(accounts?{character:character(p.profile),...wearing(p.profile),companionSpecies:pets.companion(p.profile)}:{}),...(p.zone==='woods'&&wheel.hasPaddle(p)?{woodsPaddle:true}:{}),...(fishing&&p.zone==='beach'?{fishingEquipped:fishing.visual(p).equipped,fishingCast:fishing.visual(p).cast}:{}),zone:p.zone,x:p.x,y:p.y,z:p.z,yaw:p.yaw,moving:p.moving,grounded:p.grounded,...(p.vehicleSeat?{vehicleSeat:p.vehicleSeat}:{}),...(p.dive&&p.zone==='town'&&!p.grounded&&!p.vehicleSeat?{dive:p.dive}:{}),...(travel?.chart&&travel.diving(p)&&p.zone==='reef'?{openOcean:true}:{}),...((travel?.chart||mainland?.shelf&&p.mainland) && p.zone!=='reef' && p.profile.diveIntroduction && p.profile.platformGear && diveStyle(p.profile)?{wornSuit:p.profile.diveStyle?.look??'00000'}:{}),...(accounts&&p.zone==='reef'?{diveLook:diveStyle(p.profile)?.look??'00000'}:{}),...(p.seaScooter&&p.zone==='reef'?{seaScooter:p.seaScooter}:{}),...(p.jetpack&&p.zone==='town'&&!p.vehicleSeat?{jetpack:p.jetpack}:{}),...(p.glide&&!p.vehicleSeat&&(p.zone==='skyhill'||p.zone==='town')?{glide:p.glide}:{}),...(p.skate&&!p.vehicleSeat&&!(p.mainland&&mainland?.park)?{skate:p.skate}:{}),rest:p.rest??''});
   return publicRows.get(p);
  }
  for(const q of all){
   if(hideSeek&&q.ws.readyState===1&&q.ws.bufferedAmount<32768){
    if(q.hideSeekOpenInvite&&q.hideSeekOpenInvite!==hideSeek.openInviteId()){
     send(q.ws,{type:'hideSeekInviteClosed',id:q.hideSeekOpenInvite});
     q.hideSeekOpenInvite=null;
    }
    const invite=hideSeek.invitationFor(q);
    if(invite){q.hideSeekOpenInvite=invite.id;send(q.ws,invite);}
   }
   let presence=hideSeek?.enrolled(q)?baselinePresence.map((p,i)=>({...p,place:hideSeek.presencePlace(q,all[i],p.place)})):baselinePresence;
   // Visitors see trophy unlocks only at the Dive Shop. Times and balances stay private.
   if(accounts&&q.zone==='dive_shop')presence=presence.map((row,i)=>all[i]===q?row:
    {...row,reefWins:all[i].profile.coralWins??[0,0,0,0],raceCups:raceRecord(all[i].profile)?.cups??0,canyonPrizes:canyonPrizes(all[i].profile),cityPrizes:cityPrizes(all[i].profile),nurseryPrizes:nurseryPrizes(all[i].profile),deepPrizes:deepPrizes(all[i].profile),gearPrizes:gearLog(all[i].profile),stormPrizes:stormLog(all[i].profile),subPrizes:subLog(all[i].profile),nightPrizes:nightLog(all[i].profile),prismPrizes:[0,1,3,15][prismLog(all[i].profile)>>9]});
   // Supplement the normal beach roster only for opt-in viewers. The
   // receiver is still in Town's scene while its server zone changes.
   let shorePlayers;
   const eye=q.sharedReef && (travel?.shoreEye ?? travel?.shorePoint)?.(q,now);
   if(eye){
    shorePlayers=[];
    for(const p of all){
     if(p===q || (hideSeek&&!hideSeek.visible(q,p)))continue;
     const at=travel.shorePoint(p,now);
     if(!at || (!eye.wet&&!at.wet) || Math.hypot(at.x-eye.x,at.z-eye.z)>48)continue;
     if(at.deck){
      // The shared scene draws the public deck walker in beach coordinates.
      shorePlayers.push({...publicPlayer(p),zone:'beach',x:-5-at.x,y:at.tender ? .29 : (at.deck.height ?? .36),z:144-at.z,...(at.tender?{tender:true}:{}),
       yaw:Math.atan2(-Math.sin(at.deck.yaw),-Math.cos(at.deck.yaw)),moving:at.deck.moving,grounded:true});
     }else if(at.surface){
      // Only public avatar data and the server's paddle pose leave this private zone.
      shorePlayers.push({id:p.profile.id,alias:p.profile.username,character:character(p.profile),
       ...wearing(p.profile),zone:'reef',openOcean:true,grounded:false,...at.surface,
       ...(at.suit?{diveLook:at.suit}:{surfaceSwim:true})});
     }else shorePlayers.push(publicPlayer(p));
    }
   }
   const lane=connected(q);
   const focus=mainland&&q.mainland&&lane&&q.growingLane&&q.zone==='town'?mainland.focus(q,accounts.state.homes):0;
   const outdoor=mainland&&q.mainland&&['town','neighborhood','woods','airfield','skyhill'].includes(q.zone);
   const players=outdoor?all.flatMap(p=>{
    if(p===q||!bugs.sameRoom(p,q)||(hideSeek&&!hideSeek.visible(q,p)))return [];
    if(!p.mainland && (p.zone!==q.zone||p.zone==='neighborhood'&&!connected(p)))return [];
    const row=mainland.nearby(q,p,publicPlayer(p));
    return row?[row]:[];
   }):q.zone==='private'?[]:all.filter(p=>p!==q&&
    !(p.mainland&&p.zone==='town'&&(Math.abs(p.x)>240||Math.abs(p.z)>240))&&
    ((p.zone===q.zone&&bugs.sameRoom(p,q)&&(q.zone!=='neighborhood'||p.housingBlock===q.housingBlock))||
     (acrossLane(q,p)&&!p.glide&&!p.dive&&!p.skate&&!p.jetpack))&&
    (!hideSeek||hideSeek.visible(q,p))).map(p=>lane?{...worldPoint(p,publicPlayer(p)),zone:q.zone}:publicPlayer(p));
   const homeScene=homeVisits&&q.zone==='private'?homeVisits.snapshot(q,now):null;
   const neighborhoodLots=q.zone==='neighborhood'?accounts.state.homes.filter(h=>h.address?.block===q.housingBlock)
    .map(h=>({lot:h.address.lot,variant:h.variant,...(q.housePaint?{paint:normalizedHousePaint(h.paint)}:{}),fence:h.yardUpgrades?.fence===true,trees:h.yardUpgrades?.trees===true,decor:h.yardUpgrades?.decor===true})):null;
   const bench=makerBarn.view(q,now,players);
   send(q.ws,{type:'world',zone:q.zone,...(shorePlayers?{shorePlayers}:{}),...(lane?{cedarLots:cedarLots(accounts.state.homes)}:{}),
    ...(lane&&q.fourStreets?{fourStreets:true,
     ...(q.growingLane?{nearbyStreets:nearbyStreets(accounts.state.homes,focus?{zone:'neighborhood',housingBlock:focus}:q),...(focus?{landFocus:focus}:{})}:{}),
     ...(isOpenNeighborhood(accounts.state.homes,2)?{fernLots:cedarLots(accounts.state.homes,2)}:{}),
     ...(isOpenNeighborhood(accounts.state.homes,3)?{birchLots:cedarLots(accounts.state.homes,3)}:{})}:{}),
    ...(lane&&q.mapleLane&&isOpenNeighborhood(accounts.state.homes,1)?{mapleLots:cedarLots(accounts.state.homes,1)}:{}),...(q.zone==='reef'?{reefRace:reefRace.view(q,now),reefCargo:reefCargo.view(q),reefEvent:reefEvents.view(),reefElapsedMs:Math.max(0,now-reefStarted),reefMeters:Math.floor(q.diveTrip?.meters??0)}:{}),...(q.zone==='balloon_climb'?{climbRace:climbRace.view(q,now)}:{}),...(q.zone==='woods'?{wheel:wheel.view(q),camp:camping.view(q,now)}:{}),...(['woods','museum'].includes(q.zone)?{bugs:bugs.view(q,now)}:{}),...(hasCompletedPaddleHunt(q.profile)?{woodsComplete:true}:{}),...(bench?{makerBarn:bench}:{}),...(enableNeighborhoods?{housingBlocks:openNeighborhoodCount(accounts.state.homes)}:{}),...(q.zone==='neighborhood'?{housingBlock:q.housingBlock,neighborhoodLots}:{}),presence,players,...(hideSeek?{hideSeek:hideSeek.view(q)}:{}),...(homeScene?{homeScene}:{}),...(homeExteriors&&q.zone==='town'?{homeExteriors:q.housePaint?homeExteriors:legacyExteriors}:{}),...(townRides&&q.zone==='town'?{playground:{active:townRides,self:playground.own(q)}}:{}),...(q.zone==='town'?{bankElevator:bankElevator.snapshot(q,now)}:{}),...(fishPopulation&&q.zone==='beach'?{serverTime:now,fishPopulation,fishingVisual:fishing.visual(q)}:{}),...(townYards&&q.zone==='town'?{yards:townYards}:{}),chatEnabled:chat.available(q),...(environment&&q.zone==='town'?{environment}:{}),...(vehicleWorld&&['town','neighborhood'].includes(q.zone)?{vehicles:vehicleWorld.view(q,vehicleRows)}:{})});
  }
 }
 server.on('upgrade',(req,socket,head)=>{
  const origin=req.headers.origin;
  const local=['http://127.0.0.1:'+server.address().port,'http://localhost:'+server.address().port];
  const permitted=httpsSite?requestMatchesSite(req,httpsSite,true):(accounts?local.includes(origin):(!origin||[...origins,...(site?local:[])].includes(origin)));
  if(req.url!=='/play'||!permitted){socket.write('HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n');socket.destroy();return;}
  // A short-lived check goes through normal upgrade and sign-in on a separate
  // instance with disposable players. It never opens access to this world.
  if(updates?.routeCheck?.(req,socket,head))return;
  if(updates?.maintenance||peers.size>=maxConnections){socket.write('HTTP/1.1 503 Service Unavailable\r\nConnection: close\r\nRetry-After: 5\r\nCache-Control: no-store\r\nContent-Length: 0\r\n\r\n');socket.destroy();return;}
  wss.handleUpgrade(req,socket,head,ws=>wss.emit('connection',ws));
 });
 function handleArcade(p,m,now){
  const {type,action}=m;
  if(p.zone!=='arcade'){
   send(p.ws,{type:type==='airHockey'?'airHockeyError':type,error:'Visit the arcade first'});
   return;
  }
  if(type==='airHockey'){
   let error;
   if(action!=='leave'&&hoops.has(p))error='Finish basketball first';
   else{const roomZ=p.z;try{p.z+=arcadeExterior.z;error=hockey.handle(p,m,now);}finally{p.z=roomZ;}}
   if(error)send(p.ws,{type:'airHockeyError',error});
   return;
  }
  const reply=(extra={})=>send(p.ws,{type,action,serverTime:now,best:hoopsScores.best(p),rows:hoopsScores.rows(),...extra});
  if(action==='leave'){hoops.leave(p);hoopsScores.leave(p);reply({run:null});return;}
  if(action==='leaderboard'){reply();return;}
  if(hockey.side(p)>=0){reply({error:'Leave air hockey first'});return;}
  if(action==='start'){
   const c=arcadeCabinet('basketball');if(Math.hypot(p.x-c.talkX,p.z+arcadeExterior.z-c.talkZ)>c.radius){reply({error:'Walk closer to the basketball cabinet'});return;}
   reply(hoops.start(p,m.requestId,now));return;
  }
  if(action==='input'){const error=hoops.input(p,m,now);if(error)reply({error});return;}
  if(action==='finish'){
   const result=hoops.finish(p,m,now);
   if(!result.error){
    try{hoopsScores.record(p,result.run);}catch{reply({error:'Could not save this score. Your previous best has not been replaced.'});return;}
   }
   reply(result);return;
  }
  reply({error:'Unsupported basketball action'});
 }
 wss.on('connection',ws=>{
  const p={ws,profile:null,zone:'private',x:0,y:0,z:0,yaw:0,moving:false,grounded:true,seen:Date.now(),updated:0,window:Date.now(),messages:0,alive:true,interiorBusiness:null,interiorHome:null,carId:null};peers.set(ws,p);
  ws.on('error',()=>{});
  ws.on('pong',()=>p.alive=true);
  ws.on('close',()=>{if(!p.replaced)mainland?.pause(p);travel?.leave(p);rapids.leave(p);mailDash?.leave(p);camping.leave(p,Date.now());voice.leave(p);bankElevator.release(p);homeVisits?.release(p);playground.release(p);clearArcade(p);clearVehicle(p);fishing?.close(p);paintball?.disconnect(p,Date.now());matches?.disconnect(p,Date.now());peers.delete(ws);world();});
  ws.on('message',data=>{
   const now=Date.now();
   if(now-p.window>=1000){p.window=now;p.messages=0;}
   if(++p.messages>90){ws.close(1008,'Too many messages');return;}
   let m;try{m=JSON.parse(data.toString());}catch{return;}
   if(!m||typeof m!=='object'||Array.isArray(m))return;
   if(p.signingIn){
    // Keep the throttle reservation until scrypt completes, even after
    // cancellation. The callback must never commit a session for this socket.
    if(m.type==='logout'){
     p.signingIn.cancelled=true;
     ws.close(1000,'Signed out');
    }
    return;
   }
   if(!admitted(p)){
    if(accounts){
     const deny=error=>{send(ws,{type:'denied',error});ws.close(1008,'Sign-in required');};
     if(!['login','resume'].includes(m.type)){deny('Sign in to play online.');return;}
     failedAuth=failedAuth.filter(t=>now-t<60000);
     if(failedAuth.length+pendingAuth>=20){deny('Too many sign-in attempts. Try again in a minute.');return;}
     const unavailable=()=>deny('The local account store is temporarily unavailable.');
     if(m.type==='login'&&accounts.loginAsync){
      // Reserve a throttle slot even if the connection disappears mid-check.
      pendingAuth++;
      const attempt={cancelled:false};
      p.signingIn=attempt;
      const connected=()=>!attempt.cancelled&&ws.readyState===1&&peers.has(ws)&&!updates?.maintenance;
      accounts.loginAsync(m,connected).then(result=>{
       if(connected())complete(result,Date.now());
       else if(result.error)failedAuth.push(Date.now());
      }).catch(unavailable).finally(()=>{pendingAuth--;p.signingIn=null;});
      return;
     }
     let result;
     try{result=accounts.auth(m);}catch{unavailable();return;}
     complete(result,now);
     function complete(result,now){
      if(result.error||result.profile.disabled||result.profile.mustChangePassword){
       failedAuth.push(Date.now());
       deny(m.type==='resume'?'Please sign in again.':'Username or password is incorrect.');
       return;
      }
      // One visible avatar per account. A stale tab must not stay visible after a reload.
      for(const previous of peers.values())if(previous!==p&&previous.profile?.id===result.profile.id){
       if(mainland?.shelf){mainland.pause(previous);previous.replaced=true;}
       travel?.leave(previous);voice.leave(previous);camping.leave(previous,now);clearArcade(previous);clearVehicle(previous);fishing?.close(previous);homeVisits?.release(previous);paintball?.disconnect(previous,now,{revoke:m.type==='login'});matches?.disconnect(previous,now,{revoke:m.type==='login'}); rapids.leave(previous);mailDash?.leave(previous);previous.profile=null;
       send(previous.ws,{type:'denied',error:'This account joined from another window.'});
       previous.ws.close(1008,'Session replaced');
      }
      try{hunt.reconcile(result.profile);}catch{} // Keep prior earned reward pending if storage temporarily fails.
      try{jobs.creditGarden(result.profile);}
      catch{deny('The local account store could not recover your progress.');return;}
      p.profile=result.profile;p.session=result.session;p.housePaint=m.housePaint===true&&typeof accounts.setHomePaint==='function';vehicleWorld.sync(p);p.chatAvailable=chat.available(p);p.voiceAvailable=voice.available(p);
      if(mainland?.shelf)mainland.resume(p,m.type==='resume'?m.session:null);
      send(ws,{type:'welcome',id:p.profile.id,alias:p.profile.username,character:character(p.profile),session:p.session,
       ...(worldClock?{worldClock:worldClock()}:{}),
       ...(travel?{islandTravel:true,islandResume:travel.recovery(p)}:{}),climbStart:p.profile.climbStart,progress:progress(p,now),chatEnabled:p.chatAvailable,...(p.voiceAvailable?{voiceEnabled:true}:{}),...(hideSeek?{hideSeekEnabled:true}:{}),...(homeVisits?{homeVisits:true}:{}),...(enableNeighborhoods?{neighborhoodsEnabled:true}:{})});
      if(m.type==='resume'){paintball?.resume(p,now);void matches?.resume(p,now);}
      else{paintball?.forgetAccount(p.profile.id);matches?.forgetAccount(p.profile.id);}
      world();
     }
     return;
    }
    if(m.type!=='join')return;
    if(!sameCode(m.code,invite)){send(ws,{type:'denied',error:'Invite code did not match.'});ws.close(1008,'Invite denied');return;}
    const names=new Set([...peers.values()].filter(admitted).map(q=>q.profile.username.toLowerCase()));
    const base=cleanAlias(m.alias);let alias=base,i=2;
    while(names.has(alias.toLowerCase()))alias=base.slice(0,15)+' '+i++;
    p.profile={id:++next,username:alias};
    send(ws,{type:'welcome',id:p.profile.id,alias,chatEnabled:false,campKey:camping.guest(p,m.campKey)});world();return;
   }
   if(m.type==='worldClock'){
    if(accounts && worldClock && Number.isSafeInteger(m.seq) && m.seq>0 && m.seq<=2147483647 && now>=(p.clockAfter??0)){
     p.clockAfter=now+250;
     send(ws,{type:'worldClock',seq:m.seq,worldClock:worldClock()});
    }
    return;
   }
   if(accounts&&m.type==='voice'){voice.handle(p,m);return;}
   if(accounts&&m.type==='logout'){
    travel?.leave(p);
    voice.leave(p);
    try{accounts.logout(p.session);}catch{send(ws,{type:'denied',error:'The local account store could not save the sign-out.'});}
    clearArcade(p);clearVehicle(p);fishing?.close(p);homeVisits?.release(p);paintball?.disconnect(p,now,{revoke:true});matches?.disconnect(p,now,{revoke:true});rapids.leave(p);mailDash?.leave(p);p.profile=null;p.session=null;ws.close(1000,'Signed out');world();return;
   }
   if(matches?.active(p)&&!['paintballLobby','paintballMatch','chat','hideSeek'].includes(m.type))return;
   if(p.coastDepth!=null&&!['move','chat'].includes(m.type))return;
   const swimming=travel?.diving?.(p);
   if(swimming && m.type==='islandTravel' && ['surface','recoverDiver'].includes(m.op)){
    if(!travel.surface(p,m))return;
    // Run the usual zone departure cleanup, including cargo, race and events.
    m={type:'move',zone:'private',x:0,y:0,z:0,yaw:0,moving:false,grounded:true};
   }else if(travel && m.type==='islandTravel'){travel.handle(p,m);return;}
   else if(swimming){
    if(m.type==='move' ? m.zone!=='reef' :
       m.type==='progress' ? !['nursery','coralRescue','subVisit','moonBloom','deepVisit','mantaRescue',
          'turnSeal','turnMirror','canyonVisit','turtleRescue','reefSurvey','reefPhotos'].includes(m.action) :
       !['chat','reefCargo','reefRace','liftBag','gearPlay'].includes(m.type))return;
   }
   // An active traveler cannot also walk, fish or claim work at the old terminal.
   else if(travel?.active(p) && !['rally','chat'].includes(m.type) &&
      !(m.type==='progress' && m.action==='activitySave'))return;
   if(m.type==='hideSeek'&&hideSeek){
    const action=['join','start','tag','leave','state','accept','decline'].includes(m.action)?m.action:'invalid';
    const result=action==='state'&&Object.keys(m).length===2?{ok:true}:hideSeek.handle(p,m);
    if(action==='start'&&result.ok)p.moving=false;
    const inviteReply=['accept','decline'].includes(action)&&typeof m.inviteId==='string'&&/^[a-f0-9]{16}$/.test(m.inviteId);
    if(inviteReply&&result.ok)p.hideSeekOpenInvite=null;
    send(ws,{type:'hideSeek',action,...(inviteReply?{inviteId:m.inviteId}:{}),...result,state:hideSeek.view(p)});
    if(result.ok&&action!=='state')world();
    return;
   }
   if(m.type==='chat'){if(accounts)chat.handle(p,m,now);return;}
   if(hideSeek?.frozen(p))return; // Preserve the authoritative countdown pose and block other interactions.
   if(m.type==='mailDash'&&mailDash){
    const reply=mailDash.handle(p,m,now);
    if(reply)send(ws,{type:'mailDash',...reply});
    return;
   }
   if(m.type==='balloonStars'&&balloonStars){
    const earned=balloonStars.collect(p,m,now);
    if(m.kind!=='restart')send(ws,{type:'balloonStars',ok:earned!==null,earned:earned??0,stars:p.profile.stars});
    return;
   }
   if(m.type==='climbRace'){
    if(p.zone==='balloon_climb')climbRace.request(p,m.action,now);
    return;
   }
   if(m.type==='reefRace'){
    reefRace.request(p,m.action,now);
    return;
   }
   if(accounts&&(m.type==='liftBag'||m.type==='gearPlay')){
    const action=m.type,play=action==='gearPlay'?reefEvents.playGear:reefEvents.pump;
    const result=play(accounts,p,m,reefStarted,now);
    if(result?.failed)send(ws,{type:'progress',action,ok:false,...progress(p,now)});
    if(result?.crew)for(const peer of peers.values()){
     if(admitted(peer)&&result.crew.get(peer.profile.username)===peer.profile.id)
      send(peer.ws,{type:'progress',action,ok:true,[action==='liftBag'?'liftStars':'gearStars']:result.stars,prize:result.prize,...progress(peer,now)});
    }
    return;
   }
   if(m.type==='reefCargo'){
    reefCargo.request(p,m.action,m.round,now);
    return;
   }
   if(m.type==='homeVisit'&&homeVisits){
    // Match a delayed reply to one doorway attempt without changing legacy packets.
    const requestId=m.action==='enter'&&typeof m.requestId==='string'&&/^[A-Za-z0-9_-]{8,64}$/.test(m.requestId)?m.requestId:null;
    const visit=requestId?{...m}:m;
    if(requestId)delete visit.requestId;
    const r=homeVisits.request(p,visit,now,{busy:!!playground.own(p)});
    if(r.silent)return;
    send(ws,{type:'homeVisit',action:['enter','leave','lock'].includes(m.action)?m.action:'invalid',ok:!r.error,...(requestId?{requestId}:{}),...r});
    if(!r.error)world();
    return;
   }
   if(homeVisits?.guest(p)&&['progress','vehicleInput','vehicleAction','paintballLobby','paintballMatch'].includes(m.type)){
    send(ws,{type:'homeVisit',action:'readOnly',text:'Only the homeowner can make changes here.'});
    return;
   }
   if(m.type==='paintballLobby'){void paintball?.handle(p,m,now);return;}
   if(m.type==='paintballMatch'){void matches?.handle(p,m,now);return;}
   if(vehicleWorld&&m.type==='vehicleInput'){vehicleWorld.input(p,m,now);return;}
   if(vehicleWorld&&m.type==='vehicleAction'){
    const result=vehicleWorld.call(p,m,now);
    if(result.travel){
     for(const rider of result.riders){
      chat.update(rider);
      // A travel acknowledgment changes the client's scene and has no retry.
      // Do not discard it at the soft backpressure limit used for world snapshots.
      if(rider.ws.readyState===1)rider.ws.send(JSON.stringify({type:'vehicleEvent',ok:true,text:result.text,travel:result.travel}));
     }
    }else{
     send(ws,{type:'vehicleEvent',ok:!result.error,text:result.error??result.text,...(result.exit?{exit:connected(p)?worldPoint(p,result.exit):result.exit}:{})});
    }
    world();return;
   }
   if(accounts&&m.type==='progress'){
    if(m.action==='activitySave'){
     if(typeof m.requestId!=='string'||!/^[A-Za-z0-9_-]{8,64}$/.test(m.requestId))return;
     const result=saveActivity(accounts,p.profile,m);
     send(ws,{type:'progress',action:'activitySave',requestId:m.requestId,...result,...progress(p,now)});
     return;
    }
    if(m.action==='flightLicense'){
     // A final lesson and graduation can arrive together. Sync only writes advances.
     const result=flightGear.sync(p,m);
     send(ws,{type:'progress',action:'flightLicense',ok:!result.error,text:result.error??'',...progress(p,now)});
     return;
    }
    if(m.action==='housing'&&m.operation==='paint'){
     const requestId=typeof m.requestId==='string'&&/^[A-Za-z0-9_-]{8,64}$/.test(m.requestId)?m.requestId:null;
     let result;
     try{result=p.vehicleSeat?{error:'Get out of the vehicle before painting your home.'}:pets.apply(p,m,now);}
     catch{result={error:'Could not save the paint update.'};}
     send(ws,{type:'progress',action:'housing',operation:'paint',...(requestId?{requestId}:{}),ok:!result.error,
      text:result.error??result.text,...progress(p,now),...(result.error?{error:result.error}:{})});
     if(!result.error)world();
     return;
    }
    if(p.vehicleSeat){send(ws,{type:'progress',action:'tendGarden',ok:false,error:'Get out of the vehicle first.',...progress(p,now)});return;}
    if(m.action==='cityHall'){
     const result=cityHallCommand(p,m,now);
     send(ws,{type:'progress',action:'cityHall',operation:m.operation==='leave'?'leave':'enter',ok:!result.error,text:result.error??result.text,...progress(p,now)});
     return;
    }
    if(m.action==='yard'){
     let result;try{result=yards.apply(p,m,now);}catch{result={error:'The local account store could not save the yard improvement.'};}
     send(ws,{type:'progress',action:'yard',operation:'buy',...(typeof m.requestId==='string'?{requestId:m.requestId.slice(0,64)}:{}),ok:!result.error,text:result.error??result.text,...progress(p,now),...(result.error?{error:result.error}:{})});
     return;
    }
    if(m.action==='neighborQuest'){
     let r;try{r=neighborQuests.apply({...p,playground:playground.own(p)},m,now);}catch{r={error:'Neighbor quests are temporarily unavailable.'};}
     const requestId=typeof m.requestId==='string'&&/^[A-Za-z0-9_-]{8,64}$/.test(m.requestId)?m.requestId:null;
     send(ws,{type:'progress',action:'neighborQuest',operation:['start','step','cancel'].includes(m.operation)?m.operation:'invalid',requestId,ok:!r.error,text:r.error??r.text,...progress(p,now),...(r.error?{error:r.error}:{earned:r.earned,replay:r.replay})});
     return;
    }
    if(m.action==='characterChange'){
     const r=changeAvatarAtMayor(accounts,p,m,now,atCityHallCounter);
     send(ws,{type:'progress',action:'characterChange',ok:!r.error,requestId:typeof m.requestId==='string'?m.requestId.slice(0,64):'',
      text:r.error??r.text,characterChoice:r.choice,...progress(p,now)});
     if(!r.error&&m.operation==='confirm')world();
     return;
    }
    if(m.action==='wardrobe'){
     let r;try{r=changeWardrobe(accounts,p,m,now,wardrobeRooms);}catch{r={error:'Could not save your wardrobe.'};}
     send(ws,{type:'progress',action:'wardrobe',ok:!r.error,requestId:typeof m.requestId==='string'?m.requestId.slice(0,64):'',
      text:r.error??r.text,...progress(p,now)});
     if(!r.error)world();
     return;
    }
    if(m.action==='furniture'){
     let result;
     try{result=furniture.apply(p,m,now);}
     catch{result={error:'The local account store could not save the furniture update.'};}
     if(result.silent)return;
     send(ws,{type:'progress',action:'furniture',operation:typeof m.operation==='string'?m.operation.slice(0,48):'unknown',
      ...(typeof m.requestId==='string'?{requestId:m.requestId.slice(0,64)}:{}),
      ok:!result.error,text:result.error??result.text,...progress(p,now),...(result.error?{error:result.error}:{})});
     return;
    }
    if(m.action==='flightGear'){
     const result=flightGear.purchase(p,m,now);
     send(ws,{type:'progress',action:'flightGear',ok:!result.error,text:result.error??result.text,...progress(p,now)});
     return;
    }
    if(m.action==='vehicles'){
     const result=!vehicleWorld.canPurchase(p)?{error:'Everyone must leave the car before purchasing.'}:m.operation==='buy'&&!p.profile.ownedCar&&!vehicleWorld.parkingAvailable()?{error:'No parking places are available.'}:vehicles.apply(p,m,now);
     if(!result.error)vehicleWorld.sync(p);
     const requestId=typeof m.requestId==='string'&&/^[A-Za-z0-9_-]{8,64}$/.test(m.requestId)?m.requestId:null;
     const operation=['buy','upgrade'].includes(m.operation)?m.operation:'unknown';
     send(ws,{type:'progress',action:'vehicles',operation,requestId,ok:!result.error,text:result.error??result.text,...progress(p,now),...(result.error?{error:result.error}:{})});
     return;
    }
    if(m.action==='classes'){
     const result=classes.apply(p,m,now);
     const requestId=typeof m.requestId==='string'&&/^[A-Za-z0-9_-]{8,64}$/.test(m.requestId)?m.requestId:null;
     send(ws,{type:'progress',action:'classes',operation:'pay',requestId,ok:!result.error,text:result.error??result.text,...progress(p,now),...(result.error?{error:result.error}:{})});
     return;
    }
    if(m.action==='fishing'){
     let result;try{result=fishing.apply(p,m,now);}catch{result={ok:false,text:'Fishing progress is unavailable.'};}
     const {ok,text,...payload}=result;
     send(ws,{type:'progress',action:'fishing',operation:typeof m.operation==='string'?m.operation.slice(0,48):'unknown',
      ...(typeof m.requestId==='string'?{requestId:m.requestId.slice(0,64)}:{}),
      ok,text,...progress(p,now),...payload,...(!ok?{error:text}:{})});
     return;
    }
    if(m.action==='starlight'){
     let r;try{r=starlight.apply(p,m,now);}catch{r={error:'The stage is temporarily unavailable.',retry:true};}
     if(!r.silent)send(ws,{type:'progress',action:'starlight',
      operation:['start','note','finish','end'].includes(m.operation)?m.operation:'invalid',
      request:typeof m.request==='string'?m.request.slice(0,24):'',
      run:typeof m.run==='string'?m.run.slice(0,24):'',ok:!r.error,...progress(p,now),...r});
     return;
    }
    if(m.action==='parkMowing'){
     let r;try{r=parkMowing.apply(p,m,now);}catch{r={error:'The mower is temporarily unavailable.',retry:true};}
     if(!r.silent)send(ws,{type:'progress',action:'parkMowing',operation:['start','cut','finish','end'].includes(m.operation)?m.operation:'invalid',
      request:typeof m.request==='string'?m.request.slice(0,24):'',ok:!r.error,...progress(p,now),...r});
     return;
    }
    if(m.action==='bankCoins'){
     let r;try{r=bankCoins.apply(p,m,now);}catch{r={error:'The coin counter is temporarily unavailable.'};}
     send(ws,{type:'progress',action:'bankCoins',operation:m.operation==='finish'?'finish':'invalid',
      request:typeof m.request==='string'?m.request.slice(0,24):'',ok:!r.error,...progress(p,now),...r});
     return;
    }
    if(m.action==='libraryShelf'){
     let r;try{r=library.apply(p,m,now);}catch{r={error:'The return cart is temporarily unavailable.'};}
     send(ws,{type:'progress',action:'libraryShelf',
      operation:['pick','shelve'].includes(m.operation)?m.operation:'invalid',
      request:typeof m.request==='string'?m.request.slice(0,24):'',index:Number.isInteger(m.index)?m.index:-1,
      ok:!r.error,...progress(p,now),...r});
     return;
    }
    if(m.action==='salon'){
     let r;try{r=salon.apply(p,m,now);}catch{r={error:'Salon progress is temporarily unavailable.',retry:true};}
     send(ws,{type:'progress',action:'salon',
      operation:['start','step','finish'].includes(m.operation)?m.operation:'invalid',
      request:typeof m.request==='string'?m.request.slice(0,24):'',ok:!r.error,...progress(p,now),...r});
     return;
    }
    if(m.action==='nursery'){
     let r;try{r=nursery?.apply(p,m,now)??{error:"Potting is unavailable on this server."};}catch{r={error:'Potting is temporarily unavailable.',retry:true};}
     if(!r.silent)send(ws,{type:'progress',action:'nursery',
      operation:['start','step','serve','end'].includes(m.operation)?m.operation:'invalid',
      request:typeof m.request==='string'?m.request.slice(0,24):'',
      order:typeof m.order==='string'?m.order.slice(0,24):'',ok:!r.error,...progress(p,now),...r});
     return;
    }
    if(m.action==='vetCare'){
     let r;try{r=vet.apply(p,m,now);}catch{r={error:'Clinic progress is temporarily unavailable.',retry:true};}
     if(!r.silent)send(ws,{type:'progress',action:'vetCare',
      operation:['start','stroke','finish','end'].includes(m.operation)?m.operation:'invalid',
      request:typeof m.request==='string'?m.request.slice(0,24):'',
      visit:typeof m.visit==='string'?m.visit.slice(0,24):'',ok:!r.error,...progress(p,now),...r});
     return;
    }
    if(m.action==='cafe'){
     let r;try{r=cafe.apply(p,m,now);}catch{r={error:'Cafe orders are temporarily unavailable.',retry:true};}
     if(!r.silent)send(ws,{type:'progress',action:'cafe',
      operation:['start','pause','order','prep','serve','end'].includes(m.operation)?m.operation:'invalid',
      shift:typeof m.shift==='string'?m.shift.slice(0,24):'',
      ticket:typeof m.ticket==='string'?m.ticket.slice(0,24):'',
      dish:[1,2,4].includes(m.dish)?m.dish:0,ok:!r.error,...progress(p,now),...r});
     return;
    }
    if(m.action==='coralRescue'){
     const ok=finishCoralRescue(accounts,p,m,now);
     send(ws,{type:'progress',action:'coralRescue',ok,...progress(p,now)});
     return;
    }
    if(m.action==='diveStyle'){
     const result=travel?.oceanEntry && m.operation==='equip'
       ? {ok:false,text:'Change gear at the platform locker.'} : styleRequest(accounts,p,m,now);
     send(ws,{type:'progress',action:'diveStyle',operation:m.operation==='equip'?'equip':'return',...result,...progress(p,now)});
     return;
    }
    if(m.action==='subVisit'){
     const ok=reefEvents.act(accounts,p,m,reefStarted,now);
     send(ws,{type:'progress',action:'subVisit',ok,...progress(p,now)});
     return;
    }
    if(m.action==='moonBloom'){
     const ok=lightBloom(accounts,p,m,now,!!worldClock);
     send(ws,{type:'progress',action:'moonBloom',ok,...progress(p,now)});
     return;
    }
    if(m.action==='deepVisit'){
     const ok=visitDeep(accounts,p,m,now);
     send(ws,{type:'progress',action:'deepVisit',ok,...progress(p,now)});
     return;
    }
    if(m.action==='mantaRescue'){
     const ok=visitNursery(accounts,p,m,now);
     send(ws,{type:'progress',action:'mantaRescue',ok,...progress(p,now)});
     return;
    }
    if(m.action==='turnSeal'){
     const ok=turnSeal(accounts,p,m,now);
     send(ws,{type:'progress',action:'turnSeal',ok,...progress(p,now)});
     return;
    }
    if(m.action==='turnMirror'){
     const ok=turnMirror(accounts,p,m,now);
     send(ws,{type:'progress',action:'turnMirror',ok,...progress(p,now)});
     return;
    }
    if(m.action==='canyonVisit'){
     const ok=visitCanyon(accounts,p,m.site,now);
     send(ws,{type:'progress',action:'canyonVisit',ok,...progress(p,now)});
     return;
    }
    if(m.action==='turtleRescue'){
     const ok=helpTurtle(accounts,p,m.step,now);
     send(ws,{type:'progress',action:'turtleRescue',ok,...progress(p,now)});
     return;
    }
    if(m.action==='airMail'){
     // Flight physics are local. Persist only the signed-in pilot's next
     // course, once. Old packets and practice flights cannot advance it.
     const previous=p.profile.airMail;
     const passed=previous??0;
     const valid=p.zone==='airfield'&&Number.isInteger(m.route)&&m.route>=0&&m.route<3&&m.route<=passed;
     let ok=valid;
     if(valid&&m.route===passed){
      p.profile.airMail=passed+1;
      try{accounts.save();}
      catch{
       // The profile can be committed before the daily backup fails.
       ok=false;
       try{
        ok=JSON.parse(readFileSync(accounts.accountFile,'utf8')).profiles[p.profile.username]?.airMail===passed+1;
       }catch{}
       if(!ok){
        if(previous===undefined)delete p.profile.airMail;
        else p.profile.airMail=previous;
       }
      }
     }
     send(ws,{type:'progress',action:'airMail',ok,...progress(p,now)});
     return;
    }
    if(m.action==='skateQuest'){
     const result=skate.apply(p.profile,m);
     const packet={type:'progress',action:'skateQuest',operation:'sync',...result,...progress(p,now)};
     send(ws,packet);
     return;
    }
    if(m.action==='reefSurvey'){
     if(typeof m.requestId!=='string'||!/^[A-Za-z0-9_-]{8,64}$/.test(m.requestId))return;
     const result=surveyRequest(accounts,reefPhotos,p,m,now);
     send(ws,{type:'progress',action:'reefSurvey',requestId:m.requestId,...result,...progress(p,now)});
     return;
    }
    if(m.action==='reefPhotos'){
     let result;try{
      result=travel?.chart&&(!swimming||p.zone!=='reef'||now-p.updated>2500)
       ? {ok:false,text:'Enter the water to photograph wildlife.'} : reefPhotos.apply(p,m);
     }catch{result={ok:false,text:'Reef photos are unavailable.'};}
     const {ok,text,...payload}=result;
     send(ws,{type:'progress',action:'reefPhotos',operation:typeof m.operation==='string'?m.operation.slice(0,48):'unknown',
      ...(typeof m.requestId==='string'?{requestId:m.requestId.slice(0,64)}:{}),
      ok,text,...progress(p,now),...payload,...(!ok?{error:text}:{})});
     return;
    }
    if(m.action==='pets'||m.action==='housing'){
     let result;try{result=pets.apply(p,m,now);}catch{result={error:'Could not save that update.'};}
     const operation=typeof m.operation==='string'?m.operation.slice(0,48):'unknown';
     const requestId=m.action==='housing'&&['enter','claimNeighborhood','repay','upgrade'].includes(operation)&&typeof m.requestId==='string'&&/^[A-Za-z0-9_-]{8,64}$/.test(m.requestId)?m.requestId:null;
     send(ws,{type:'progress',action:m.action,operation,...(requestId?{requestId}:{}),ok:!result.error,text:result.error??result.text,...progress(p,now),...(result.error?{error:result.error}:{})});
     // The Bank has finished its synchronous commit. Send exterior state to
     // spectators now, keeping the loan and address receipt private.
     if(!result.error&&m.action==='housing'&&operation==='claimNeighborhood')world();
     return;
    }
    if(m.action==='scavenger'){
     let result;
     try{result=hunt.apply(p,m,now);}
     catch{result={error:'The local account store could not save this hunt update.'};}
     send(ws,{type:'progress',action:'scavenger',operation:m.operation,ok:!result.error,text:result.error??result.text,...progress(p,now),...(result.error?{error:result.error}:{})});
     if(result.completed){
      const rows=hunt.leaderboard();
      for(const q of peers.values())if(admitted(q))send(q.ws,{type:'scavengerLeaderboard',rows});
     }
     return;
    }
    if(m.action==='jobs'){
     let result;
     try{result=jobs.apply(p,m,now);}
     catch{result={error:'The local account store could not save that update.'};}
     jobReply(p,m.operation,result,now);
     return;
    }
    const action='tendGarden';
    let error;
    if(m.action!==action||Object.keys(m).some(k=>!['type','action'].includes(k)))error='Choose a supported account activity.';
    else if(p.zone!=='town'||!p.grounded||Math.abs(p.y)>1)error='Walk to the community garden in town first.';
    else{
     try{error=accounts.tendGarden(p.profile,p,now);if(!error)jobs.creditGarden(p.profile);}
     catch{error='The local account store could not save that update.';}
    }
    send(ws,{type:'progress',action,ok:!error,...progress(p,now),...(error?{error}:{})});
    return;
   }
   if(m.type==='rapids'){rapids.handle(p,m);return;}
   if(m.type==='rally'){
    rally.handle(p,m);
    return;
   }
   if(m.type==='bugs'){
    bugs.handle(p,m,now);
    return;
   }
   if(p.gallery&&(m.type==='woods'||m.type==='camp'))return;
   if(m.type==='woods'){
    wheel.interact(p,m.index,now);
    return;
   }
   if(m.type==='camp'){
    const error=camping.handle(p,m,now);
    if(error)send(ws,{type:'campError',error});
    return;
   }
   if(m.type==='makerBarn'){
    const error=playground.own(p)?'Leave the playground first':makerBarn.handle(p,m,now);
    if(error)send(ws,{type:'makerBarnError',error});
    return; // The next regular world tick publishes the authoritative revision.
   }
   if(m.type==='bankElevator'){
    const ok=!playground.own(p)&&bankElevator.request(p,m.floor,m.board,now);
    send(ws,{type:'bankElevator',ok});
    if(ok)world();
    return;
   }
   if(m.type==='playground'){
    const result=p.vehicleSeat&&m.action==='board'?{error:'Get off the vehicle before using playground equipment.'}:playground.handle(p,m,now);
    send(ws,{type:'playground',ok:!result.error,...(result.error?{error:result.error}:{})});
    if(!result.error)world();
    return;
   }
   if(m.type==='move'){
    // Occupied seats cannot move themselves, but can acknowledge streamed ground.
    if(p.vehicleSeat){
     if(p.mapleLane)p.mapleReady=m.mapleReady===true;
     if(p.fourStreets)p.readyStreet=readyIndex(m);
     if(p.growingLane)p.firstStreet=readyFrom(m);
     return;
    }
    if(now-p.updated<30&&p.zone===m.zone)return;
    const pose=cleanPose(m,enableNeighborhoods?accounts.state.homes:null,swimming?travel.chart:null,mainland);if(!pose)return;
    pose.mainland=!!mainland&&m.mainland===true&&['town','neighborhood','woods','airfield','skyhill'].includes(pose.zone);
    if(m.coastDepth!==undefined||p.coastDepth!=null){
     const anchor=p.coastResume;
     const from=anchor?{...anchor,zone:'town',mainland:true,profile:p.profile}:p;
     if(!accounts||!mainland?.shelf||!mainland.transition(from,m,now))return;
     pose.coastDepth=m.coastDepth;
     pose.stroke=pose.moving&&m.stroke===true;
    }
    if(travel?.chart&&pose.zone==='reef'){
     if(!swimming||!travel.accepts(p,pose,now))return;
     pose.stroke=m.stroke===true;
    }
    // Cosmetic only. Clear previous gear even when an older client omits it.
    if(pose.zone==='beach')p.sharedReef=!!travel?.chart&&m.sharedReef===true;
    else if(!travel?.active(p))p.sharedReef=false;
    pose.cedarLane=enableNeighborhoods&&m.cedarLane===true;
    pose.mapleLane=pose.cedarLane&&m.mapleLane===true;
    pose.mapleReady=pose.mapleLane&&m.mapleReady===true;
    pose.fourStreets=pose.mapleLane&&m.fourStreets===true;
    pose.growingLane=pose.fourStreets&&m.growingLane===true;
    pose.firstStreet=pose.growingLane?readyFrom(m):0;
    pose.readyStreet=pose.fourStreets?readyIndex(m):0;
    // Clear on every transition. Standalone streets retain their original frame.
    pose.residential=pose.zone==='neighborhood'&&connected(pose)?m.residential===true:undefined;
    pose.riverValley=pose.zone==='woods'&&m.riverValley===true;
    pose.seaScooter=pose.zone==='reef'&&['ride','boost'].includes(m.seaScooter)?m.seaScooter:null;
    if(accounts&&pose.zone==='reef'&&m.seaScooter==='echo'&&canyonPrizes(p.profile))pose.seaScooter='echo';
    if(accounts&&pose.zone==='reef'&&m.seaScooter==='manta'&&canRideManta(p.profile))pose.seaScooter='manta';
    pose.jetpack=null;
    pose.dive??=null;
    if(pose.zone==='town'&&!pose.glide&&!pose.skate&&!p.vehicleSeat&&
       (m.jetpack==='worn'||m.grounded===false&&['boost','coast'].includes(m.jetpack))&&
       flightGear?.snapshot(p.profile).includes('jetpack'))pose.jetpack=m.jetpack;
    if(!cityHallPoseAllowed(p,pose,now,!!accounts))return;
    camping.move(p,pose,now);
    bugs.approach(p,pose,now);
    if(p.zone==='woods'&&pose.zone!=='woods')wheel.leave(p);
    if(p.zone==='reef'&&pose.zone!=='reef')reefCargo.release(p);
    if((p.zone==='rapids'||p.riverValley)&&(p.zone!==pose.zone||p.riverValley&&!pose.riverValley))rapids.leave(p);
    if(p.zone==='snowbell'&&pose.zone!=='snowbell')rally.leave(p);
    if(p.zone==='arcade'&&pose.zone!=='arcade')clearArcade(p);
    trackHideDoor(p,pose,now);
    homeVisits?.moved(p,pose,now);
    playground.moved(p,pose);
    paintball?.moved(p,pose);
    if(pets)pets.moved(p,pose,now);
    if(fishing)fishing.moved(p,pose);
    parkMowing?.moved(p,pose);
    if(pose.zone!=='private')mailDash?.leave(p);
    balloonStars?.observe(p,pose,now);
    if(accounts)observeCoral(p,pose);
    if(accounts&&(pose.zone==='reef'||p.diveTrip))observeDive(p,pose,now,travel?.chart?travel.diveTicket(p):null);
    if(mainland?.shelf&&accounts){
     if(pose.coastDepth!=null||p.coastDepth!=null){
      // Validate the first position against the previous socket but
      // never credit distance covered while disconnected.
      const result=observeCoast(accounts,p,pose,now);
      if(p.coastResume){
       p.lastBank=p.coastResume.lastBank;
       if(p.coastTrip&&p.coastResume.coastTrip)p.coastTrip=p.coastResume.coastTrip;
      }
      if(result)send(ws,{type:'progress',action:'diveStyle',operation:'return',...result,...progress(p,now)});
     }else if(!pose.mainland||pose.zone!=='town')delete p.lastBank;
     else if(mainland.bank(pose))p.lastBank={x:pose.x,z:pose.z};
     delete p.coastResume;
    }
    Object.assign(p,pose,{updated:now,interiorBusiness:pose.zone==='arcade'?'arcade':null});
    if(accounts&&(p.zone==='reef'||p.updraft))trackThermal(p);
    if(accounts&&(p.zone==='reef'||p.service||p.aboard))reefEvents.observe(p,reefEvents.visit(reefStarted,now));
    if(accounts&&worldClock){
     if((p.zone==='reef'||p.nightDive||p.orbit)&&trackMoonMission(accounts,p,now,worldClock))
      send(ws,{type:'progress',action:'moonStart',ok:true,...progress(p,now)});
    }else{
     p.nightDive=p.zone==='reef'&&m.nightDive===true;
     if(accounts&&(p.nightDive||p.orbit))observeBloom(p,now);
    }
    if(accounts)observeCanyon(p,now);
    reefRace.observe(p,now);
    if(accounts)chat.update(p);return;
   }
   if(m.type==='airHockey'||m.type==='hoops88')handleArcade(p,m,now);
  });
 });
 const snapshots=setInterval(()=>{
  paintball?.tick(Date.now());matches?.tick(Date.now());
  if(paintball){
   const available=matches?.ready()===true;
   for(const p of peers.values())if(admitted(p)&&p.paintballAvailable!==available){
    p.paintballAvailable=available;
    send(p.ws,{type:'paintballCapability',available});
   }
  }
  if(jobs){
   const now=Date.now();
   for(const p of peers.values())if(admitted(p)){
    fishing?.update(p,now);
    let result;
    try{result=jobs.tick(p,now);}
    catch{result={error:'The local account store could not save that job step.'};}
    if(result)jobReply(p,'finish',result,now);
   }
  }
  world();
 },90);
 const rallyTick=setInterval(()=>{rally.tick(Date.now());rapids.tick();},50);
 const vehicleTick=vehicleWorld?setInterval(()=>vehicleWorld.tick(Date.now(),0.05),50):null;
 const voiceTick=voiceConfig&&accounts?setInterval(()=>voice.tick(peers.values()),1000):null;
 const heartbeat=setInterval(()=>{for(const p of peers.values()){if(!p.alive||!admitted(p)&&Date.now()-p.seen>7000){p.ws.terminate();continue;}p.alive=false;p.ws.ping();}},4000);
 async function close(){
  travel?.close();
  clearInterval(rallyTick);
  clearInterval(snapshots);clearInterval(heartbeat);clearInterval(vehicleTick);clearInterval(voiceTick);
  hockey.close();worker?.close();
  for(const p of peers.values()){voice.leave(p);clearVehicle(p);p.ws.terminate();}
  wss.close();
  await new Promise(resolve=>server.close(resolve));
 }
 try{
  await new Promise((ok,fail)=>{server.once('error',fail);server.listen(port,'127.0.0.1',ok);});
  const address=server.address();
  log(accounts?{mode:'accounts',url:'ws://127.0.0.1:'+address.port+'/play'}:{invite,url:'ws://127.0.0.1:'+address.port+'/play',origins});
  return {invite,address,connections:()=>peers.size,paintballWorkerPid:worker?.pid,disableFamilyChat:()=>chat.disable(),close,
   acceptCheck:(req,socket,head)=>server.emit('upgrade',req,socket,head)};
 }catch(error){
  // Even a failed startup callback can leave a live listener with a stale store.
  await close();
  throw error;
 }
 }catch(e){releaseAccountWriter();throw e;}
}

if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const option=key=>process.argv.flatMap((item,i)=>item===key?[process.argv[i+1]]:[]);
 const source=sourceArgument(process.argv.slice(2));
 const httpsOrigins=option('--private-https-origin');
 if(httpsOrigins.length>1||httpsOrigins.length===1&&!httpsOrigins[0])throw Error('Pass at most one explicit private HTTPS origin.');
 const port=Number(option('--port')[0]??24862);
 if(!Number.isInteger(port)||port<1024||port>65535)throw new Error('Port must be 1024â€“65535.');
 const accountsDir=option('--accounts-dir')[0]??null;
 const maxConnections=Number(option('--max-connections')[0]??16);
 let seedAccounts=[];
 if(accountsDir&&process.env.WILLOWBROOK_PREVIEW_ACCOUNTS){
  try{seedAccounts=JSON.parse(process.env.WILLOWBROOK_PREVIEW_ACCOUNTS);}
  catch{throw Error('WILLOWBROOK_PREVIEW_ACCOUNTS must be a JSON array of disposable accounts.');}
  finally{delete process.env.WILLOWBROOK_PREVIEW_ACCOUNTS;}
 }
 const enablePaintballLobbyTransport=process.argv.includes('--enable-paintball-lobby');
 const exe=option('--paintball-worker-exe')[0],project=option('--paintball-worker-project')[0];
 const paintballWorker=enablePaintballLobbyTransport&&exe&&project?{exe,project}:null;
 const voiceFile=option('--voice-policy')[0];
 const voiceConfig=voiceConfigFromEnv(voiceFile);
 const local=await startLocalServer({voiceConfig,source,port,maxConnections,enablePaintballLobbyTransport,paintballWorker,privateHttpsOrigin:httpsOrigins[0]??null,origins:option('--origin'),webRoot:option('--web-root')[0],accountsDir,seedAccounts,chatEnabled:process.argv.includes('--enable-family-chat'),enableWeather:process.argv.includes('--enable-town-weather'),enableHomeVisits:process.argv.includes('--enable-home-visits'),enableNeighborhoods:process.argv.includes('--enable-neighborhoods'),parentDeskFile:option('--parent-desk-file')[0]??null,log:data=>console.log(JSON.stringify(data))});
 process.on('SIGINT',async()=>{await local.close();process.exit();});
}

// Only public Godot binaries can be reused. Do not reopen a pathname
// between selecting the validator and streaming its representation.
function revision(info){
 return [info.dev,info.ino,info.size,info.mtimeNs,info.ctimeNs].join('/');
}
async function gameDigest(file){
 const hash=createHash('sha256');
 for await(const chunk of file.createReadStream({autoClose:false,start:0}))hash.update(chunk);
 return hash.digest('hex');
}
async function gameHash(file,path,info,verified,cache){
 const key=revision(info);
 if(verified?.info&&revision(verified.info)===key)return verified.hash;
 let entry=cache.get(path);
 if(entry?.key!==key){
  entry={key,promise:gameDigest(file)};
  cache.set(path,entry);
 }
 try{
  const hash=await entry.promise;
  if(revision(await file.stat({bigint:true}))!==key)throw Error('Game changed while hashing');
  return hash;
 }catch(error){
  if(cache.get(path)===entry)cache.delete(path);
  throw error;
 }
}

// A rename leaves the open file intact. For in-place edits, withhold the
// final chunk until we have checked that the transfer can finish safely.
async function* gameBytes(file,info){
 let last,bytes=0n;
 for await(const chunk of file.createReadStream({autoClose:false,start:0})){
  bytes+=BigInt(chunk.length);
  if(last)yield last;
  last=chunk;
 }
 const end=await file.stat({bigint:true});
 if(bytes!==info.size||end.size!==info.size||end.mtimeNs!==info.mtimeNs)
  throw Error('Game changed during transfer');
 if(last)yield last;
}
async function serveGameFile(req,res,filename,file,info,type,hash){
 const tag='W/"sha256-'+hash+'"';
 const headers={'cache-control':'private, no-cache',etag:tag,vary:'Accept-Encoding'};
 if(req.headers['if-none-match']?.split(',').some(value=>value.trim()===tag)){
  res.writeHead(304,headers).end();
  return;
 }
 const gzip=req.headers['accept-encoding']?.split(',').some(value=>{
  const match=/^gzip(?:\s*;\s*q=([01](?:\.\d{0,3})?))?$/i.exec(value.trim());
  return match&&Number(match[1]??1)>0;
 });
 headers['content-type']=type;
 headers['x-content-type-options']='nosniff';
 const compressed=gzip?await compressedFile(filename,hash):null;
 try{
  if(compressed)headers['content-length']=String(compressed.info.size);
  if(gzip)headers['content-encoding']='gzip';
  else headers['content-length']=String(info.size);
  res.writeHead(200,headers);
  if(req.method==='HEAD'){res.end();return;}
  if(compressed)await pipeline(gameBytes(compressed.file,compressed.info),res);
  else if(gzip)await pipeline(gameBytes(file,info),createGzip({level:3}),res);
  else await pipeline(gameBytes(file,info),res);
 }finally{await compressed?.file.close();}
}
