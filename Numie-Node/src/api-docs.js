import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { join } from "node:path";

import { openApiDocument } from "./openapi.js";

const require = createRequire(import.meta.url);
const swaggerDistPath = require("swagger-ui-dist").absolutePath();

const assets = new Map([
  [
    "/docs/swagger-ui.css",
    {
      contentType: "text/css; charset=utf-8",
      content: readFile(join(swaggerDistPath, "swagger-ui.css")),
    },
  ],
  [
    "/docs/swagger-ui-bundle.js",
    {
      contentType: "text/javascript; charset=utf-8",
      content: readFile(join(swaggerDistPath, "swagger-ui-bundle.js")),
    },
  ],
  [
    "/docs/swagger-ui-standalone-preset.js",
    {
      contentType: "text/javascript; charset=utf-8",
      content: readFile(
        join(swaggerDistPath, "swagger-ui-standalone-preset.js"),
      ),
    },
  ],
]);

const docsHtml = `<!doctype html>
<html lang="zh-CN">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Node System API 文档</title>
    <link rel="stylesheet" href="/docs/swagger-ui.css">
  </head>
  <body>
    <div id="swagger-ui"></div>
    <script src="/docs/swagger-ui-bundle.js"></script>
    <script src="/docs/swagger-ui-standalone-preset.js"></script>
    <script>
      window.addEventListener("load", () => {
        SwaggerUIBundle({
          url: "/openapi.json",
          dom_id: "#swagger-ui",
          deepLinking: true,
          displayRequestDuration: true,
          presets: [SwaggerUIBundle.presets.apis, SwaggerUIStandalonePreset],
          layout: "StandaloneLayout"
        });
      });
    </script>
  </body>
</html>`;

function send(response, statusCode, contentType, body) {
  response.writeHead(statusCode, {
    "content-type": contentType,
    "cache-control": "no-store",
    "x-content-type-options": "nosniff",
  });
  response.end(body);
}

export async function handleApiDocs(pathname, response) {
  if (pathname === "/openapi.json") {
    send(
      response,
      200,
      "application/json; charset=utf-8",
      `${JSON.stringify(openApiDocument, null, 2)}\n`,
    );
    return true;
  }

  if (pathname === "/docs" || pathname === "/docs/") {
    send(response, 200, "text/html; charset=utf-8", docsHtml);
    return true;
  }

  const asset = assets.get(pathname);
  if (asset) {
    send(response, 200, asset.contentType, await asset.content);
    return true;
  }

  return false;
}
