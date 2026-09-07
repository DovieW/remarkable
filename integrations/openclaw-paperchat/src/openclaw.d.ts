declare module "openclaw/plugin-sdk" {}
declare module "openclaw/plugin-sdk/session-transcript-runtime" {
  export function readVisibleSessionTranscriptMessageEntries(identity:{agentId:string;sessionKey:string;sessionId:string;config?:any}):Promise<any[]>;
}
