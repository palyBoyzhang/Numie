# Node System

已在原有 Node.js 骨架上加入 Numie 业务 API。App 与 H5 的启动、会话、数据库、接口和测试请先阅读 [Numie 前后端联调说明](NUMIE-BACKEND.md)。

以下保留 AI 服务的使用说明。

## 环境

- Node.js 24.19.0（另支持 22.13 以上的 22 系列）
- npm 10 以上

## 启动

```bash
npm install
npm run dev
```

默认监听 `127.0.0.1:3401`。

- `GET /`：系统信息
- `GET /health`：健康检查
- `POST /api/ai/chat`：AI 文本对话
- `GET /docs`：Swagger UI 可视化接口文档
- `GET /openapi.json`：OpenAPI 3.1 原始规范

启动服务后，在浏览器打开：

```text
http://127.0.0.1:3401/docs
```

AI 接口请求示例：

```bash
curl http://127.0.0.1:3401/api/ai/chat \
  -H 'Content-Type: application/json' \
  -d '{"message":"你好，请介绍一下自己","systemPrompt":"请用简洁的中文回答"}'
```

成功响应：

```json
{
  "text": "AI 返回的文本",
  "model": "gpt-5.4-mini",
  "usage": null
}
```

AI 服务密钥只应配置在服务端 `.env` 中，不要提交到 Git 或发送到浏览器/App：

```dotenv
AIHUBMIX_API_KEY=your-key
AI_BASE_URL=https://aihubmix.com/v1
AI_MODEL=gpt-5.4-mini
AI_TIMEOUT_MS=60000
```

生产方式启动：

```bash
npm start
```

运行检查和测试：

```bash
npm run check
npm test
```
