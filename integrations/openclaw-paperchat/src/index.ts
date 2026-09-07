import { createHash, randomUUID } from "node:crypto";
import { homedir } from "node:os";
import { dirname, join } from "node:path";
import { mkdir, readFile, rename, writeFile } from "node:fs/promises";

type Action = { id:string; kind:string; session_key:string; agent_id?:string; title?:string; message_id?:string; text?:string; value?:boolean };
type Receipt = { id:string; status:"completed"|"failed"; detail:string };
type Logger = { info:(message:string)=>void; warn:(message:string)=>void; error:(message:string)=>void };
type Api = { config:any; runtime:any; registerService:(service:any)=>void; logger:Logger };
type BridgeState = { version:1; owned_sessions:Record<string,string> };
type ImportMode = "managed"|"all";

let controller:AbortController|undefined;
const activeRuns=new Map<string,AbortController>();
const jobs=new Map<string,Promise<void>>();
const receipts=new Map<string,Receipt>();
const historyVersions=new Map<string,string>();
const derivedTitles=new Map<string,string>();
const ownedSessions=new Map<string,string>();
const workerId=`paperchat-${randomUUID()}`;
const leaseSeconds=45;
const sleep=(ms:number,signal:AbortSignal)=>new Promise<void>((resolve)=>{const timer=setTimeout(resolve,ms);signal.addEventListener("abort",()=>{clearTimeout(timer);resolve();},{once:true});});
const stableId=(...parts:string[])=>createHash("sha256").update(parts.join("\0")).digest("hex").slice(0,40);

function configuration(){
  const relay=process.env.PAPERCHAT_RELAY_URL?.replace(/\/+$/,"");
  const device=process.env.PAPERCHAT_DEVICE_ID;
  const token=process.env.PAPERCHAT_RELAY_TOKEN;
  const statePath=process.env.PAPERCHAT_STATE_PATH||join(homedir(),".openclaw","paperchat-bridge-state.json");
  if(!relay?.startsWith("https://")||!device||!token)throw new Error("PaperChat bridge environment is incomplete");
  return{relay,device,token,statePath};
}

function paperChatImportMode():ImportMode{
  const value=String(process.env.PAPERCHAT_IMPORT_MODE||"managed").trim().toLowerCase();
  if(value!=="managed"&&value!=="all")throw new Error("PAPERCHAT_IMPORT_MODE must be managed or all");
  return value;
}

async function relay(path:string,init:RequestInit={}){
  const cfg=configuration();
  const response=await fetch(`${cfg.relay}${path}`,{...init,headers:{authorization:`Bearer ${cfg.token}`,"content-type":"application/json",...(init.headers||{})},signal:init.signal});
  if(!response.ok)throw new Error(`relay ${response.status}`);
  return response.status===204?{}:response.json();
}

async function loadState(){
  const {statePath}=configuration();
  ownedSessions.clear();
  try{
    const parsed=JSON.parse(await readFile(statePath,"utf8")) as BridgeState;
    for(const [key,since] of Object.entries(parsed.owned_sessions||{}))ownedSessions.set(key,since);
  }catch(error:any){if(error?.code!=="ENOENT")throw error;}
}

async function saveState(){
  const {statePath}=configuration();
  await mkdir(dirname(statePath),{recursive:true,mode:0o700});
  const temporary=`${statePath}.tmp.${process.pid}`;
  await writeFile(temporary,JSON.stringify({version:1,owned_sessions:Object.fromEntries(ownedSessions)},null,2)+"\n",{mode:0o600});
  await rename(temporary,statePath);
}

async function ownSession(key:string){
  if(ownedSessions.has(key))return;
  ownedSessions.set(key,new Date().toISOString());
  await saveState();
}

function textContent(content:unknown){
  if(Array.isArray(content))return content.map((part)=>part&&typeof part==="object"&&"text" in part?String((part as any).text):"").filter(Boolean).join("\n");
  return typeof content==="string"?content:"";
}

type TranscriptReader = (identity:{agentId:string;sessionKey:string;sessionId:string;config?:any})=>Promise<any[]>;
const readTranscript:TranscriptReader=async(identity)=>{
  const sdk=await import("openclaw/plugin-sdk/session-transcript-runtime");
  return sdk.readVisibleSessionTranscriptMessageEntries(identity);
};
async function history(sessionKey:string,entry:any,agentId?:string,reader:TranscriptReader=readTranscript,config?:any){
    let rows:any[];
    if(agentId&&entry?.sessionId){
      // SQLite identities are not file paths. Use the host's active-branch,
      // visibility-aware reader, preserving ownership and the exact session ID.
      rows=await reader({agentId,sessionKey,sessionId:entry.sessionId,config});
    }else if(entry?.sessionFile&&!String(entry.sessionFile).startsWith("sqlite:")){
      rows=(await readFile(entry.sessionFile,"utf8")).split("\n").filter(line=>line.trim()).map(line=>JSON.parse(line));
    }else return [];
    const messages:any[]=[];
    for(const row of rows){
      const message=row.message??(row.type==="message"?row:undefined);
      if(!message||!["user","assistant"].includes(message.role))continue;
      const rawBody=textContent(message.content??message.text);if(!rawBody)continue;
      const body=rawBody.length>128*1024?rawBody.slice(0,128*1024-40)+"\n[Message truncated for tablet display]":rawBody;
      const created=new Date(message.timestamp??row.createdAt??row.timestamp??entry.updatedAt??0).toISOString();
      const previous=messages.at(-1);
      if(message.role==="assistant"&&previous?.role==="assistant"&&previous.body===body)continue;
      messages.push({id:String(row.entryId??message.id??row.id??stableId(sessionKey,message.role,created,body)),session_key:sessionKey,role:message.role,status:"complete",body,asset_id:null,run_id:null,created_at:created});
    }
    let bytes=0;
    return messages.slice(-500).reverse().filter(message=>{
      bytes+=Buffer.byteLength(JSON.stringify(message));return bytes<=8*1024*1024;
    }).reverse();
}

function derivedTitle(messages:any[],channel:string,updatedAt:unknown){
  const firstUser=messages.find((message)=>message.role==="user")?.body;
  if(firstUser){
    const compact=String(firstUser).replace(/[`*_>#\[\]()]/g," ").replace(/\s+/g," ").trim();
    if(compact.length)return compact.length<=72?compact:`${compact.slice(0,69).trimEnd()}…`;
  }
  const name=(channel||"web").replace(/[-_]+/g," ").replace(/\b\w/g,(value)=>value.toUpperCase());
  const date=new Date(Number(updatedAt)||Date.now()).toISOString().slice(0,10);
  return `${name} chat · ${date}`;
}

function agentRows(api:Api){
  const entries=api.config?.agents?.entries;
  if(entries&&typeof entries==="object"&&!Array.isArray(entries))return Object.entries(entries).map(([id,value])=>({...value as object,id}));
  return Array.isArray(api.config?.agents?.list)?api.config.agents.list:[];
}
function agentIds(api:Api){
  const rows=agentRows(api);
  return[...new Set(["main",...rows.map((row:any)=>String(row.id||"")).filter(Boolean)])];
}

function agentNames(api:Api){
  const rows=agentRows(api);
  const names=new Map<string,string>([["main","Main"]]);
  for(const row of rows){
    const id=String(row?.id||"").trim();
    if(!id)continue;
    names.set(id,String(row?.name||row?.displayName||id).trim()||id);
  }
  return names;
}

function paperChatMarker(entry:any){
  const raw=String(entry?.label||entry?.displayName||"").trim();
  const match=raw.match(/^(?:\[paperchat\]|paperchat\s*:)\s*(.*)$/i);
  return match?{title:match[1].trim(),raw}:null;
}

function isPaperChatKey(key:string){
  return key.startsWith("paperchat:")||key.includes(":paperchat:");
}

function directSessionIdentity(key:string){
  const match=key.match(/^agent:[^:]+:([^:]+):direct:(.+)$/);
  return match?{channel:match[1],identity:match[2]}:null;
}

function directSessionTitle(key:string,channel:string){
  const direct=directSessionIdentity(key);
  if(!direct)return"";
  const rawChannel=channel||direct.channel;
  const normalizedChannel=rawChannel.toLowerCase();
  const name=normalizedChannel==="sms"?"SMS":rawChannel.replace(/[-_]+/g," ").replace(/\b\w/g,(value)=>value.toUpperCase());
  let identity=direct.identity;
  try{identity=decodeURIComponent(identity);}catch{}
  return `${name} - ${identity}`;
}

function shouldImportSession(key:string,entry:any,owned:Map<string,string>,mode:ImportMode){
  if([":global:",":unknown:",":system:",":explicit:"].some((part)=>key.includes(part)))return false;
  if(mode==="all")return true;
  return owned.has(key)||isPaperChatKey(key)||directSessionIdentity(key)!==null||paperChatMarker(entry)!==null;
}

function entries(api:Api){
  const seen=new Map<string,{agentId:string;entry:any}>();
  for(const agentId of agentIds(api))for(const row of api.runtime.agent.session.listSessionEntries({agentId,readOnly:true})??[]){
    if(row?.sessionKey&&!seen.has(row.sessionKey))seen.set(row.sessionKey,{agentId,entry:row.entry});
  }
  return seen;
}

function channelFor(key:string,entry:any){
  const delivery=entry.delivery?.kind==="external"?entry.delivery:undefined;
  return String(delivery?.context?.channel||delivery?.origin?.surface||delivery?.origin?.provider||entry.lastChannel||entry.origin?.surface||entry.origin?.provider||directSessionIdentity(key)?.channel||"web");
}
async function inventory(api:Api,owned:Map<string,string>=ownedSessions,mode:ImportMode=paperChatImportMode(),reader:TranscriptReader=readTranscript){
  const selected=[...entries(api)].filter(([key,{entry}])=>shouldImportSession(key,entry,owned,mode))
    .sort((left,right)=>Number(right[1].entry?.updatedAt||0)-Number(left[1].entry?.updatedAt||0)).slice(0,100);
  const messages:any[]=[];
  const replaceSessionMessages:string[]=[];
  const versions=new Map<string,string>();
  const titles=new Map<string,string>();
  for(const [key,{agentId,entry}] of selected){
    if(isPaperChatKey(key)&&owned.has(key))continue;
    const version=JSON.stringify([entry.sessionId,entry.updatedAt,entry.lifecycleRevision]);if(historyVersions.get(key)===version)continue;
    const imported=await history(key,entry,agentId,reader,api.config);
    messages.push(...imported);replaceSessionMessages.push(key);versions.set(key,version);
    titles.set(key,derivedTitle(imported,channelFor(key,entry),entry.updatedAt));
  }
  const sessions=selected.map(([key,{agentId,entry}])=>{
    const channel=channelFor(key,entry);
    const marker=paperChatMarker(entry);
    const explicit=String(marker?.title||entry.label||entry.displayName||"").trim();
    const usefulExplicit=explicit&&explicit.toLowerCase()!=="conversation";
    const source=isPaperChatKey(key)?"paperchat":"openclaw";
    const preserveTitle=source==="paperchat"&&!usefulExplicit;
    const title=usefulExplicit?explicit:directSessionTitle(key,channel)||titles.get(key)||derivedTitles.get(key)||derivedTitle([],channel,entry.updatedAt);
    return{session_key:key,agent_id:agentId,channel,title,source,preserve_title:preserveTitle,updated_at:new Date(entry.updatedAt||Date.now()).toISOString(),archived:Boolean(entry.archivedAt),run_status:activeRuns.has(key)?"working":"idle",run_id:null};
  });
  const names=agentNames(api);
  const payload={inventory_complete:true,inventory_generation:new Date().toISOString(),agents:agentIds(api).map((id)=>({id,name:names.get(id)||id})),sessions,messages,replace_session_messages:replaceSessionMessages};
  // Only a successful relay acknowledgement commits the import watermark.
  pendingInventories.set(payload,{versions,titles});
  return payload;
}
const pendingInventories=new WeakMap<object,{versions:Map<string,string>;titles:Map<string,string>}>();
function commitInventory(payload:object){
  const pending=pendingInventories.get(payload);if(!pending)return;
  for(const [key,value] of pending.versions)historyVersions.set(key,value);
  for(const [key,value] of pending.titles)derivedTitles.set(key,value);
  pendingInventories.delete(payload);
}

async function sync(payload:Record<string,unknown>,signal?:AbortSignal){
  const cfg=configuration();
  await relay(`/v2/integrations/openclaw/${encodeURIComponent(cfg.device)}/chat/sync`,{method:"POST",body:JSON.stringify(payload),signal});
}

async function renewLease(actionId:string){
  const cfg=configuration();
  await relay(`/v2/integrations/openclaw/${encodeURIComponent(cfg.device)}/chat/actions/${encodeURIComponent(actionId)}/lease`,{method:"POST",body:JSON.stringify({worker_id:workerId,lease_seconds:leaseSeconds}),signal:controller?.signal});
}

async function claimAction():Promise<Action|null>{
  const cfg=configuration();
  const response=await relay(`/v2/integrations/openclaw/${encodeURIComponent(cfg.device)}/chat/actions/claim`,{method:"POST",body:JSON.stringify({worker_id:workerId,lease_seconds:leaseSeconds}),signal:controller?.signal}) as any;
  return response?.action??null;
}

async function executeSend(api:Api,action:Action,logger:Logger,run:AbortController):Promise<Receipt>{
  try{
    const known=entries(api).get(action.session_key),agentId=action.agent_id||known?.agentId||"main",sessionId=known?.entry?.sessionId||action.session_key.replace(/^paperchat:/,"")||randomUUID();
    let partial="",lastText="",lastStatus="";
    const created=new Date().toISOString(),messageId=stableId(action.session_key,"assistant",action.id);
    const workspaceDir=api.runtime.agent.resolveAgentWorkspaceDir(api.config,agentId);
    const publish=async(text:string,status:"streaming"|"complete")=>{
      if(!text||(text===lastText&&status===lastStatus))return;
      lastText=text;lastStatus=status;
      await sync({messages:[{id:messageId,session_key:action.session_key,role:"assistant",status,body:text,asset_id:null,run_id:action.id,created_at:created}]},controller?.signal)
        .catch((error)=>logger.warn(`paperchat stream sync: ${error instanceof Error?error.message:"failed"}`));
    };
    const result=await api.runtime.agent.runEmbeddedAgent({sessionId,sessionKey:action.session_key,agentId,workspaceDir,config:api.config,prompt:action.text||"",trigger:"user",messageChannel:"paperchat",messageProvider:"paperchat",chatType:"direct",senderIsOwner:true,disableMessageTool:true,timeoutMs:300_000,runId:action.id,abortSignal:run.signal,onPartialReply:async(payload:any)=>{const next=String(payload?.text||"");partial=next.length>=partial.length?next:partial+next;if(partial.endsWith("\n\n")||partial.length-lastText.length>=700)await publish(partial,"streaming");}});
    const final=(result?.payloads??[]).map((item:any)=>String(item?.text||"")).filter(Boolean).join("\n\n")||partial;
    await publish(final,"complete");
    return{id:action.id,status:"completed",detail:""};
  }catch(error){return{id:action.id,status:"failed",detail:run.signal.aborted?"Stopped by user.":error instanceof Error?error.message.slice(0,300):"run failed"};}
  finally{activeRuns.delete(action.session_key);}
}

async function immediateAction(api:Api,action:Action):Promise<Receipt>{
  try{
    const known=entries(api).get(action.session_key),agentId=action.agent_id||known?.agentId||"main";
    if(action.kind==="abort")activeRuns.get(action.session_key)?.abort();
    else if(action.kind==="rename")await api.runtime.agent.session.patchSessionEntry({sessionKey:action.session_key,agentId,update:()=>({label:action.title})});
    else if(action.kind==="archive")await api.runtime.agent.session.patchSessionEntry({sessionKey:action.session_key,agentId,update:()=>({archivedAt:action.value===false?undefined:Date.now()})});
    return{id:action.id,status:"completed",detail:""};
  }catch(error){return{id:action.id,status:"failed",detail:error instanceof Error?error.message.slice(0,300):"action failed"};}
}

function startAction(api:Api,action:Action,logger:Logger){
  if(jobs.has(action.id))return;
  const job=(async()=>{
    if(["create","send","retry","regenerate"].includes(action.kind))await ownSession(action.session_key);
    let leaseLost=false;
    const leaseTimer=setInterval(()=>{void renewLease(action.id).catch((error)=>{leaseLost=true;activeRuns.get(action.session_key)?.abort();logger.warn(`paperchat lease: ${error instanceof Error?error.message:"lost"}`);});},10_000);
    try{
      let receipt:Receipt;
      if(["send","retry","regenerate"].includes(action.kind)){const run=new AbortController();activeRuns.set(action.session_key,run);receipt=await executeSend(api,action,logger,run);}
      else receipt=await immediateAction(api,action);
      if(leaseLost)receipt={id:action.id,status:"failed",detail:"Bridge lost ownership of this action."};
      receipts.set(receipt.id,receipt);
    }finally{clearInterval(leaseTimer);}
  })().catch((error)=>{receipts.set(action.id,{id:action.id,status:"failed",detail:error instanceof Error?error.message.slice(0,300):"bridge failed"});}).finally(()=>jobs.delete(action.id));
  jobs.set(action.id,job);
}

async function flushSync(api:Api,inventoryDue:boolean,signal:AbortSignal){
  const base=inventoryDue?await inventory(api):{inventory_complete:false,inventory_generation:null,agents:[],sessions:[],messages:[],replace_session_messages:[]};
  const done=[...receipts.values()];
  if(!inventoryDue&&!done.length)return;
  await publishInventory(base,done,(payload)=>sync(payload,signal));
  commitInventory(base);
  for(const receipt of done)receipts.delete(receipt.id);
}
async function publishInventory(base:any,done:Receipt[],send:(payload:Record<string,unknown>)=>Promise<unknown>){
  // Each transcript replacement is atomic and fits the relay's 1000-message /
  // 12 MiB request limits. Reconcile the full inventory only after all succeed.
  for(const key of base.replace_session_messages){
    await send({inventory_complete:false,agents:base.agents,sessions:base.sessions.filter((s:any)=>s.session_key===key),
      messages:base.messages.filter((m:any)=>m.session_key===key),replace_session_messages:[key],receipts:[],error:null});
  }
  await send({...base,messages:[],replace_session_messages:[],receipts:done,error:null});
}

async function run(api:Api,logger:Logger,signal:AbortSignal){
  let nextInventory=0;
  while(!signal.aborted){
    try{
      while(jobs.size<4){const action=await claimAction();if(!action)break;startAction(api,action,logger);}
      const inventoryDue=Date.now()>=nextInventory;
      await flushSync(api,inventoryDue,signal);
      if(inventoryDue)nextInventory=Date.now()+15_000;
    }catch(error){if(!signal.aborted)logger.warn(`paperchat bridge: ${error instanceof Error?error.message:"poll failed"}`);}
    await sleep(1500,signal);
  }
}

export const __testing={inventory,textContent,stableId,derivedTitle,history,shouldImportSession,paperChatMarker,directSessionIdentity,directSessionTitle,commitInventory,publishInventory};
export default{id:"paperchat",name:"Paperboard Chat",description:"Private Paper Pure chat bridge",register(api:Api){api.registerService({id:"paperchat-bridge",start:async()=>{controller=new AbortController();await loadState();api.logger.info("paperchat bridge starting");void run(api,api.logger,controller.signal);},stop:async()=>{controller?.abort();for(const run of activeRuns.values())run.abort();await Promise.allSettled(jobs.values());controller=undefined;}});}};
