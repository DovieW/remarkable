import { createHash } from "node:crypto";
import { lookup } from "node:dns/promises";
import { isIP } from "node:net";
import { request as httpsRequest } from "node:https";
import { request as httpRequest } from "node:http";
import sharp from "sharp";

export const MAX_INPUT_BYTES = 12 * 1024 * 1024;
export const SCREEN_WIDTH = 1872;
export const SCREEN_HEIGHT = 1404;
const MAX_PIXELS = 40_000_000;

function privateIpv4(address: string): boolean {
  const octets = address.split(".").map(Number);
  const [a, b] = octets;
  if (a === undefined || b === undefined || octets.length !== 4 || octets.some((octet) => !Number.isInteger(octet) || octet < 0 || octet > 255)) return true;
  return a === 10 || a === 127 || a === 0 || (a === 169 && b === 254) ||
    (a === 172 && b !== undefined && b >= 16 && b <= 31) || (a === 192 && b === 168) ||
    (a === 100 && b !== undefined && b >= 64 && b <= 127) ||
    (a === 192 && (b === 0 || b === 2)) || (a === 198 && (b === 18 || b === 19 || b === 51)) ||
    (a === 203 && b === 0) || a >= 224;
}

function privateIpv6(address: string): boolean {
  let normalized = address.toLowerCase();
  const dotted = /(\d+\.\d+\.\d+\.\d+)$/.exec(normalized)?.[1];
  if (dotted) {
    const o = dotted.split(".").map(Number);
    normalized = normalized.slice(0, -dotted.length) + ((o[0]! << 8) | o[1]!).toString(16) + ":" + ((o[2]! << 8) | o[3]!).toString(16);
  }
  const halves = normalized.split("::");
  const left = halves[0] ? halves[0].split(":") : [];
  const right = halves[1] ? halves[1].split(":") : [];
  const groups = [...left, ...Array(Math.max(0, 8 - left.length - right.length)).fill("0"), ...right].map((g) => Number.parseInt(g, 16));
  if (groups.slice(0, 5).every((g) => g === 0) && groups[5] === 0xffff) {
    return privateIpv4([groups[6]! >> 8, groups[6]! & 255, groups[7]! >> 8, groups[7]! & 255].join("."));
  }
  // Fail closed outside global unicast, including mapped/transition/documentation space.
  const first = groups[0]!, second = groups[1]!;
  return first < 0x2000 || first > 0x3fff || first === 0x2002 ||
    (first === 0x2001 && (second < 0x200 || second === 0xdb8));
}

export function isPrivateAddress(address: string): boolean {
  const family = isIP(address);
  return family === 4 ? privateIpv4(address) : family === 6 ? privateIpv6(address) : true;
}

export async function validateUpstreamUrl(raw: string, allowPrivateHttp = false): Promise<URL> {
  const url = new URL(raw);
  if (url.username || url.password) throw new Error("upstream URL must not contain user info");
  if (url.protocol !== "https:" && !(allowPrivateHttp && url.protocol === "http:")) {
    throw new Error("upstream URL must use HTTPS");
  }
  if (allowPrivateHttp) return url;
  const records = await lookup(url.hostname, { all: true, verbatim: true });
  if (records.length === 0 || records.some((record) => isPrivateAddress(record.address))) {
    throw new Error("upstream URL resolves to a private, loopback, or link-local address");
  }
  return url;
}

export async function readLimited(response: Response): Promise<Buffer> {
  if (!response.ok) throw new Error(`upstream returned HTTP ${response.status}`);
  const type = response.headers.get("content-type")?.split(";", 1)[0]?.trim().toLowerCase();
  if (!type || !["image/png", "image/jpeg", "image/bmp", "application/octet-stream"].includes(type)) {
    throw new Error(`unsupported upstream content type: ${type ?? "missing"}`);
  }
  const length = Number(response.headers.get("content-length") ?? 0);
  if (length > MAX_INPUT_BYTES) throw new Error("upstream image exceeds 12 MiB");
  if (!response.body) throw new Error("upstream response has no body");
  const reader = response.body.getReader();
  const chunks: Uint8Array[] = [];
  let received = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    received += value.byteLength;
    if (received > MAX_INPUT_BYTES) {
      await reader.cancel();
      throw new Error("upstream image exceeds 12 MiB");
    }
    chunks.push(value);
  }
  return Buffer.concat(chunks, received);
}

export async function normalizeImage(input: Buffer): Promise<{ png: Buffer; sha256: string }> {
  if (input.length === 0 || input.length > MAX_INPUT_BYTES) throw new Error("image must be between 1 byte and 12 MiB");
  const decoder = sharp(input, { failOn: "warning", limitInputPixels: MAX_PIXELS, sequentialRead: true });
  const metadata = await decoder.metadata();
  if (!metadata.width || !metadata.height || !["png", "jpeg", "bmp"].includes(metadata.format ?? "")) {
    throw new Error("only decodable PNG, JPEG, and BMP images are accepted");
  }
  const png = await decoder
    .rotate()
    .flatten({ background: "#ffffff" })
    .resize(SCREEN_WIDTH, SCREEN_HEIGHT, { fit: "contain", background: "#ffffff", withoutEnlargement: false })
    .grayscale()
    .png({ compressionLevel: 9, colours: 256, dither: 0.8 })
    .toBuffer();
  return { png, sha256: createHash("sha256").update(png).digest("hex") };
}

/** Resolve once, validate every answer, and connect only to that pinned address.
 * TLS certificate/SNI and Host remain bound to the original URL. No redirects.
 * Buffering is bounded and the deadline includes both headers and body.
 */
export async function pinnedFetch(raw: string, options: RequestInit = {}, allowPrivateHttp = false, resolve = lookup): Promise<Response> {
  const url = new URL(raw);
  if (url.username || url.password) throw new Error("upstream URL must not contain user info");
  if (url.protocol !== "https:" && !(allowPrivateHttp && url.protocol === "http:")) throw new Error("upstream URL must use HTTPS");
  const hostname = url.hostname.replace(/^\[|\]$/g, "");
  const records = isIP(hostname) ? [{ address: hostname, family: isIP(hostname) }] : await resolve(hostname, { all: true, verbatim: true });
  if (!records.length || (!allowPrivateHttp && records.some((r) => isPrivateAddress(r.address)))) throw new Error("upstream URL resolves to a private, loopback, or link-local address");
  const selected = records[0]!;
  if (options.method && options.method !== "GET") throw new Error("upstream fetch is read-only");
  return new Promise<Response>((resolveResponse, reject) => {
    const headers = Object.fromEntries(new Headers(options.headers).entries());
    const pending = (url.protocol === "https:" ? httpsRequest : httpRequest)(url, {
      method: "GET", headers, signal: options.signal ?? undefined,
      ...(url.protocol === "https:" && !isIP(hostname) ? { servername: hostname } : {}),
      lookup: (_hostname, lookupOptions, callback) => {
        if (lookupOptions.all) callback(null, [{ address: selected.address, family: selected.family }]);
        else callback(null, selected.address, selected.family);
      },
    }, (response) => {
      const status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) { response.resume(); pending.destroy(new Error("upstream returned HTTP " + status)); return; }
      if (Number(response.headers["content-length"] ?? 0) > MAX_INPUT_BYTES) { pending.destroy(new Error("upstream response exceeds 12 MiB")); return; }
      let size = 0; const chunks: Buffer[] = [];
      response.on("data", (chunk: Buffer) => {
        size += chunk.length;
        if (size > MAX_INPUT_BYTES) { pending.destroy(new Error("upstream response exceeds 12 MiB")); return; }
        chunks.push(Buffer.from(chunk));
      });
      response.on("error", reject);
      response.on("end", () => {
        const resultHeaders = new Headers();
        for (const [name, value] of Object.entries(response.headers)) if (value !== undefined) resultHeaders.set(name, Array.isArray(value) ? value.join(", ") : value);
        resolveResponse(new Response(new Uint8Array(Buffer.concat(chunks)), { status, headers: resultHeaders }));
      });
    });
    const deadline = setTimeout(() => pending.destroy(new Error("upstream request timed out")), 15_000);
    pending.on("close", () => clearTimeout(deadline));
    pending.on("error", reject); pending.end();
  });
}
export async function fetchImage(url: string, token?: string, allowPrivateHttp = false): Promise<Buffer> {
  return readLimited(await pinnedFetch(url, {
    headers: { accept: "image/png,image/jpeg,image/bmp", ...(token ? { authorization: "Bearer " + token } : {}) },
  }, allowPrivateHttp));
}
