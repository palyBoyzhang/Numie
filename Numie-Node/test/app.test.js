import assert from "node:assert/strict";
import { after, before, test } from "node:test";

import { createApp } from "../src/app.js";

const server = createApp({ databasePath: ":memory:" });
let baseUrl;

before(async () => {
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const address = server.address();
  baseUrl = `http://127.0.0.1:${address.port}`;
});

after(async () => {
  await new Promise((resolve, reject) => {
    server.close((error) => (error ? reject(error) : resolve()));
  });
});

test("GET / 返回系统信息", async () => {
  const response = await fetch(`${baseUrl}/`);
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.name, "node-system");
});

test("GET /health 返回健康状态", async () => {
  const response = await fetch(`${baseUrl}/health`);
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.status, "ok");
});

test("未知地址返回 404", async () => {
  const response = await fetch(`${baseUrl}/missing`);

  assert.equal(response.status, 404);
});

test("GET /openapi.json 返回 OpenAPI 3.1 文档", async () => {
  const response = await fetch(`${baseUrl}/openapi.json`);
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.openapi, "3.1.0");
  assert.ok(body.paths["/api/ai/chat"]);
  assert.equal(body.paths["/"], undefined);
  assert.equal(body.paths["/health"], undefined);
  assert.equal(body.components.securitySchemes.sessionBearer.scheme, "bearer");
});

test("GET /docs 返回 Swagger UI", async () => {
  const response = await fetch(`${baseUrl}/docs`);
  const body = await response.text();

  assert.equal(response.status, 200);
  assert.match(response.headers.get("content-type"), /^text\/html/);
  assert.match(body, /SwaggerUIBundle/);
});

test("GET /docs/swagger-ui.css 返回本地文档资源", async () => {
  const response = await fetch(`${baseUrl}/docs/swagger-ui.css`);

  assert.equal(response.status, 200);
  assert.match(response.headers.get("content-type"), /^text\/css/);
});

test("POST /api/ai/chat 返回 AI 文本", async () => {
  const calls = [];
  const app = createApp({
    databasePath: ":memory:",
    aiClient: {
      async chat(input) {
        calls.push(input);
        return { text: "你好，我是 AI。", model: "test-model", usage: null };
      },
    },
  });
  await new Promise((resolve) => app.listen(0, "127.0.0.1", resolve));
  const address = app.address();

  try {
    const response = await fetch(
      `http://127.0.0.1:${address.port}/api/ai/chat`,
      {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ message: "你好", systemPrompt: "简洁回答" }),
      },
    );
    const body = await response.json();

    assert.equal(response.status, 200);
    assert.equal(body.text, "你好，我是 AI。");
    assert.deepEqual(calls, [{ message: "你好", systemPrompt: "简洁回答" }]);
  } finally {
    await new Promise((resolve) => app.close(resolve));
  }
});

test("POST /api/ai/chat 校验空消息", async () => {
  const response = await fetch(`${baseUrl}/api/ai/chat`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ message: "" }),
  });
  const body = await response.json();

  assert.equal(response.status, 400);
  assert.equal(body.error, "message 不能为空");
});

test('retired H5 App routes no longer serve frontend assets', async () => {
  for (const path of ['/app/', '/app/index.html', '/app/assets/main.js']) {
    const response = await fetch(baseUrl + path);
    assert.equal(response.status, 404);
    assert.match(response.headers.get('content-type'), /application\/json/);
  }
});

// Admin's design-cover library remains available without reintroducing an H5 App.
test('design cover library serves image bytes only',async()=>{
 const r=await fetch(baseUrl+'/app/assets/numie/cover-01.webp');assert.equal(r.status,200);assert.match(r.headers.get('content-type'),/^image\/webp/);
 const denied=await fetch(baseUrl+'/app/assets/numie/nonexistent.webp');assert.equal(denied.status,404);
});
