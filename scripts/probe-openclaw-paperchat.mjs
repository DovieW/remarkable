// Read-only VM probe: imports the candidate, never registers its service,
// claims actions, calls a model, or writes transcript data. Output is counts only.
import fs from "node:fs";
import { registerHooks } from "node:module";
import { pathToFileURL } from "node:url";

const [candidate,hostPackage="/usr/lib/node_modules/openclaw/package.json"] = process.argv.slice(2);
if(!candidate)throw new Error("Usage: probe-openclaw-paperchat.mjs CANDIDATE [HOST_PACKAGE]");
registerHooks({resolve(specifier,context,nextResolve){
  if(specifier.startsWith("openclaw/"))return nextResolve(specifier,{...context,parentURL:pathToFileURL(hostPackage).href});
  return nextResolve(specifier,context);
}});
let stage="SDK import";
try {
  const {listSessionEntries}=await import("openclaw/plugin-sdk/session-store-runtime");
  stage="candidate import";
  const {__testing}=await import(pathToFileURL(candidate).href);
  const config=JSON.parse(fs.readFileSync(process.env.HOME+"/.openclaw/openclaw.json","utf8"));
  let active=0;
  const api={config,runtime:{agent:{session:{listSessionEntries(params){
    const rows=listSessionEntries({...params,readOnly:true});
    active+=rows.filter(r=>["running","working","streaming"].includes(r.entry.status)).length;
    return rows;
  }}}}};
  const statePath=process.env.HOME+"/.openclaw/paperchat-bridge-state.json";
  const owned=new Map(fs.existsSync(statePath)?Object.entries(JSON.parse(fs.readFileSync(statePath,"utf8")).owned_sessions||{}):[]);
  stage="inventory read";
  const result=await __testing.inventory(api,owned,"managed");
  const batches=[];await __testing.publishInventory(result,[],async p=>batches.push({messages:p.messages.length,bytes:Buffer.byteLength(JSON.stringify(p))}));
  console.log(JSON.stringify({agents:result.agents.length,sessions:result.sessions.length,messages:result.messages.length,
    activeSessions:active,batches,maxBatchBytes:Math.max(...batches.map(p=>p.bytes))}));
  stage="inventory validation";
  if(!result.sessions.length||!result.messages.length||batches.some(p=>p.messages>1000||p.bytes>12*1024*1024))throw new Error("Invalid candidate inventory");
  if(active)process.exitCode=2;
}catch(error){console.error("PaperChat candidate probe failed at "+stage+" ("+(error instanceof TypeError?"TypeError":error?.code&&/^ERR_[A-Z_]+$/.test(error.code)?error.code:"error")+"); details suppressed.");process.exitCode=1;}
