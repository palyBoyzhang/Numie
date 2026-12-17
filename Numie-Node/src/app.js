import {createLiveMedia} from './numie/live-media.js';
import { createServer } from "node:http";

import {
  AiClient,
  AiConfigurationError,
  AiProviderError,
} from "./ai-client.js";
import { handleApiDocs } from "./api-docs.js";
import { createAdminApi } from "./numie/admin.js";
import { createNumieApi } from "./numie/api.js";
import { readFile } from "node:fs/promises";
import { resolve, extname } from "node:path";
import { fileURLToPath } from "node:url";

const MAX_BODY_BYTES = 64 * 1024;

class HttpError extends Error {
  constructor(statusCode, message) {
    super(message);
    this.statusCode = statusCode;
  }
}

function sendJson(response, statusCode, body) {
  response.writeHead(statusCode, {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store",
  });
  response.end(`${JSON.stringify(body)}\n`);
}

async function readJson(request) {
  let size = 0;
  const chunks = [];

  for await (const chunk of request) {
    size += chunk.length;
    if (size > MAX_BODY_BYTES) {
      throw new HttpError(413, "请求内容过大");
    }
    chunks.push(chunk);
  }

  try {
    return JSON.parse(Buffer.concat(chunks).toString("utf8"));
  } catch {
    throw new HttpError(400, "请求内容必须是有效 JSON");
  }
}

function requireText(value, field, maxLength) {
  if (typeof value !== "string" || !value.trim()) {
    throw new HttpError(400, `${field} 不能为空`);
  }
  if (value.length > maxLength) {
    throw new HttpError(400, `${field} 最多允许 ${maxLength} 个字符`);
  }
  return value.trim();
}

export function createApp({
  aiClient = new AiClient(),
  databasePath,
  seed,
  appleProvider,
  purchaseProvider,uploadDirectory,exportDirectory,securityEnvironment,
} = {}) {
  const numieReady = createNumieApi({ databasePath, seed, appleProvider, purchaseProvider, uploadDirectory, exportDirectory, securityEnvironment });
  const liveMediaReady=numieReady.then(n=>createLiveMedia(n.db,{directory:uploadDirectory}));
  const adminReady = numieReady.then(n => createAdminApi(n.db,n.media,n.appleSecurity,n.appleLifecycle));
  const server = createServer(async (request, response) => {
    const url = new URL(request.url ?? "/", "http://localhost");

    try {
      if (await (await liveMediaReady)(request,response,url)) return;
      if (await (await numieReady).media.serve(request,response,url)) return;
      if (await (await adminReady).handle(request, response, url)) return;
      // Public design-library images used by the admin cover selector, not an H5 application.
      const designImage=/^\/app\/assets\/(numie|meetup)\/([a-zA-Z0-9_-]+\.webp)$/.exec(url.pathname);
      if(designImage&&['GET','HEAD'].includes(request.method)){
        const roots=[process.env.NUMIE_DESIGN_ASSETS_DIR,fileURLToPath(new URL('../../app-assets/',import.meta.url)),fileURLToPath(new URL('../../Numie-App/Numie/NativeResources/Media/',import.meta.url))].filter(Boolean);
        for(const root of roots){try{const bytes=await readFile(resolve(root,designImage[1],designImage[2]));response.writeHead(200,{'content-type':'image/webp','content-length':bytes.length,'cache-control':'public, max-age=86400','x-content-type-options':'nosniff'});response.end(request.method==='HEAD'?undefined:bytes);return;}catch(error){if(error.code!=='ENOENT')throw error;}}
        sendJson(response,404,{error:'Image not found'});return;
      }
      if (request.method === "GET" && (url.pathname === "/admin" || url.pathname.startsWith("/admin/"))) {
        const root=resolve(process.env.NUMIE_ADMIN_WEB_DIR || fileURLToPath(new URL("../../Numie-Admin/dist",import.meta.url)));
        const path=resolve(root,decodeURIComponent(url.pathname.replace(/^\/admin\/?/, "") || "index.html"));
        if(!path.startsWith(root+"/")){sendJson(response,403,{error:"Forbidden"});return;}
        try {
          const file=await readFile(path);
          response.writeHead(200,{"content-type":({".html":"text/html; charset=utf-8",".js":"text/javascript",".css":"text/css",".svg":"image/svg+xml"}[extname(path)]||"application/octet-stream"),"cache-control":"no-store","x-content-type-options":"nosniff","x-frame-options":"DENY","referrer-policy":"same-origin","content-security-policy":"default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'"});
          response.end(file);
        } catch {sendJson(response,404,{error:"Admin console not built. Build the admin project first."});}
        return;
      }
      if (await (await numieReady).handle(request, response, url)) return;
      if (
        request.method === "GET" &&
        (await handleApiDocs(url.pathname, response))
      ) {
        return;
      }

      if (request.method === "GET" && url.pathname === "/") {
        sendJson(response, 200, {
          name: "node-system",
          message: "系统已启动，等待添加业务功能。",
        });
        return;
      }

      if (request.method === "GET" && url.pathname === "/health") {
        sendJson(response, 200, {
          status: "ok",
          uptime: Math.floor(process.uptime()),
          timestamp: new Date().toISOString(),
        });
        return;
      }

      if (request.method === "POST" && url.pathname === "/api/ai/chat") {
        if(process.env.NODE_ENV === "production"){sendJson(response,503,{error:"AI service is not enabled for public access"});return;}
        const body = await readJson(request);
        const message = requireText(body?.message, "message", 20_000);
        const systemPrompt =
          body?.systemPrompt == null
            ? undefined
            : requireText(body.systemPrompt, "systemPrompt", 5_000);
        const result = await aiClient.chat({ message, systemPrompt });
        sendJson(response, 200, result);
        return;
      }

      sendJson(response, 404, { error: "Not Found" });
    } catch (error) {
      if (error instanceof HttpError) {
        sendJson(response, error.statusCode, { error: error.message });
        return;
      }
      if (error instanceof AiConfigurationError) {
        sendJson(response, 503, { error: "AI 服务尚未配置" });
        return;
      }
      if (error instanceof AiProviderError) {
        sendJson(response, 502, { error: error.message });
        return;
      }

      console.error(error);
      sendJson(response, 500, { error: "Internal Server Error" });
    }
  });
  server.on("close", () => { void numieReady.then(n=>n.close()); });
  server.ready = numieReady;
  return server;
}
