const DEFAULT_BASE_URL = "https://aihubmix.com/v1";
const DEFAULT_MODEL = "gpt-5.4-mini";
const DEFAULT_TIMEOUT_MS = 60_000;

export class AiConfigurationError extends Error {}
export class AiProviderError extends Error {}

export class AiClient {
  constructor({
    apiKey = process.env.AIHUBMIX_API_KEY,
    baseUrl = process.env.AI_BASE_URL ?? DEFAULT_BASE_URL,
    model = process.env.AI_MODEL ?? DEFAULT_MODEL,
    timeoutMs = Number.parseInt(
      process.env.AI_TIMEOUT_MS ?? `${DEFAULT_TIMEOUT_MS}`,
      10,
    ),
    fetchImpl = globalThis.fetch,
  } = {}) {
    this.apiKey = apiKey?.trim();
    this.baseUrl = baseUrl.replace(/\/+$/, "");
    this.model = model;
    this.timeoutMs = timeoutMs;
    this.fetch = fetchImpl;
  }

  async chat({ message, systemPrompt }) {
    if (!this.apiKey) {
      throw new AiConfigurationError("AIHUBMIX_API_KEY 未配置");
    }

    const messages = [];
    if (systemPrompt) {
      messages.push({ role: "system", content: systemPrompt });
    }
    messages.push({ role: "user", content: message });

    let response;
    try {
      response = await this.fetch(`${this.baseUrl}/chat/completions`, {
        method: "POST",
        headers: {
          authorization: `Bearer ${this.apiKey}`,
          "content-type": "application/json",
        },
        body: JSON.stringify({
          model: this.model,
          messages,
          stream: false,
        }),
        signal: AbortSignal.timeout(this.timeoutMs),
      });
    } catch (error) {
      throw new AiProviderError(
        error?.name === "TimeoutError" ? "AI 服务响应超时" : "无法连接 AI 服务",
      );
    }

    if (!response.ok) {
      throw new AiProviderError(`AI 服务返回 HTTP ${response.status}`);
    }

    let body;
    try {
      body = await response.json();
    } catch {
      throw new AiProviderError("AI 服务返回了无效数据");
    }

    const text = body?.choices?.[0]?.message?.content;
    if (typeof text !== "string" || !text.trim()) {
      throw new AiProviderError("AI 服务没有返回文本内容");
    }

    return {
      text,
      model: body.model ?? this.model,
      usage: body.usage ?? null,
    };
  }
}
