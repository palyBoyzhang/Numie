import { numiePaths } from "./numie/openapi.js";
export const openApiDocument = {
  openapi: "3.1.0",
  info: {
    title: "Node System API",
    version: "0.1.0",
    description: "Node System 的 HTTP 接口文档。",
  },
  servers: [{ url: "/", description: "当前服务" }],
  tags: [
    { name: "AI", description: "AI 能力接口" },
    { name: "Numie", description: "App account and activity API" },
  ],
  components: {
    securitySchemes: {
      sessionBearer: { type: "http", scheme: "bearer" },
      sessionCookie: { type: "apiKey", in: "cookie", name: "numie_session" },
    },
  },
  paths: {
    ...numiePaths,
    "/api/ai/chat": {
      post: {
        tags: ["AI"],
        summary: "发送 AI 文本对话",
        description:
          "将用户消息发送到服务端配置的 AI 模型。AI 密钥不会暴露给调用方。",
        operationId: "createAiChat",
        requestBody: {
          required: true,
          content: {
            "application/json": {
              schema: {
                type: "object",
                additionalProperties: false,
                required: ["message"],
                properties: {
                  message: {
                    type: "string",
                    minLength: 1,
                    maxLength: 20000,
                    description: "用户消息",
                  },
                  systemPrompt: {
                    type: "string",
                    minLength: 1,
                    maxLength: 5000,
                    description: "可选的系统提示词",
                  },
                },
              },
              examples: {
                default: {
                  summary: "中文对话",
                  value: {
                    message: "你好，请介绍一下自己",
                    systemPrompt: "请用简洁的中文回答",
                  },
                },
              },
            },
          },
        },
        responses: {
          200: {
            description: "AI 回复成功",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  required: ["text", "model", "usage"],
                  properties: {
                    text: { type: "string", description: "AI 返回文本" },
                    model: { type: "string", example: "gpt-5.4-mini" },
                    usage: {
                      oneOf: [
                        { type: "object", additionalProperties: true },
                        { type: "null" },
                      ],
                      description: "上游返回的用量信息；不可用时为 null",
                    },
                  },
                },
              },
            },
          },
          400: {
            description: "请求参数错误",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  required: ["error"],
                  properties: { error: { type: "string" } },
                },
              },
            },
          },
          413: {
            description: "请求体超过 64 KiB",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  required: ["error"],
                  properties: { error: { type: "string" } },
                },
              },
            },
          },
          502: {
            description: "AI 上游服务异常",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  required: ["error"],
                  properties: { error: { type: "string" } },
                },
              },
            },
          },
          503: {
            description: "AI 服务尚未配置",
            content: {
              "application/json": {
                schema: {
                  type: "object",
                  required: ["error"],
                  properties: { error: { type: "string" } },
                },
              },
            },
          },
        },
      },
    },
  },
};
