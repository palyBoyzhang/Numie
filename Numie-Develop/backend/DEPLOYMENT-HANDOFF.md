# Node System 项目交接文档

更新日期：2026-10-27（Asia/Shanghai）

## 1. 项目概览

这是一个基于 Node.js 原生 HTTP 服务的 AI 接口项目，目前提供 AI 文本对话和 Swagger/OpenAPI 接口文档。

| 项目 | 内容 |
| --- | --- |
| 生产域名 | `https://ai.saloeverde.store` |
| Swagger UI | `https://ai.saloeverde.store/docs` |
| OpenAPI | `https://ai.saloeverde.store/openapi.json` |
| 健康检查 | `https://ai.saloeverde.store/health` |
| AI 接口 | `POST /api/ai/chat` |
| Node.js | `22.23.2` |
| npm | `10.9.8` |
| OpenAPI | `3.1.0` |
| 进程管理 | systemd |
| 反向代理 | Nginx |
| HTTPS | Let's Encrypt + acme.sh 自动续期 |

Swagger 只公开 AI 接口；`/` 和 `/health` 实际可用，但不展示在接口文档中。

## 2. 服务器信息

| 项目 | 内容 |
| --- | --- |
| 公网 IP | `43.159.196.246` |
| SSH 用户 | `root`（建议改为个人 SSH 密钥和 sudo 账号） |
| 操作系统 | CentOS 7 |
| 项目根目录 | `/srv/node-system` |
| 当前版本软链接 | `/srv/node-system/current` |
| 发布版本目录 | `/srv/node-system/releases` |
| 共享配置目录 | `/srv/node-system/shared` |
| 环境变量文件 | `/srv/node-system/shared/node-system.env` |
| TLS 证书目录 | `/srv/node-system/shared/tls` |
| systemd 服务 | `node-system.service` |
| 应用监听 | `127.0.0.1:3400` |
| Nginx 配置 | `/usr/local/nginx/conf/gather/ai.saloeverde.store.conf` |
| ACME 验证目录 | `/var/www/node-system-acme` |

完整私密交接信息保存在本地项目的 `PRIVATE-HANDOFF.md` 和 `.env` 中，两者均已加入 Git 忽略。普通源码包不包含它们；完整私密交接包会包含它们。不要将私密文件或生产密钥提交到 Git。

## 3. 代码结构

```text
node-system/
├── src/
│   ├── server.js       # 服务启动及优雅退出
│   ├── app.js          # HTTP 路由、请求校验、错误处理
│   ├── ai-client.js    # AIHubMix/OpenAI 兼容客户端
│   ├── api-docs.js     # Swagger UI 静态资源与文档路由
│   └── openapi.js      # OpenAPI 3.1 接口定义
├── test/
│   └── app.test.js     # 自动测试
├── .env.example        # 环境变量模板
├── package.json
├── package-lock.json
└── README.md
```

## 4. 本地开发

```bash
npm install
npm run dev
```

默认监听 `127.0.0.1:3000`。提交或发布前运行：

```bash
npm run check
npm test
npm audit --omit=dev
```

## 5. 环境变量

```dotenv
AIHUBMIX_API_KEY=通过安全渠道获取
AI_BASE_URL=https://aihubmix.com/v1
AI_MODEL=gpt-5.4-mini
AI_TIMEOUT_MS=60000
```

生产环境的 `HOST=127.0.0.1`、`PORT=3400`、`NODE_ENV=production` 已在 systemd 单元中设置。

修改生产环境变量后需要重启服务：

```bash
systemctl restart node-system.service
```

## 6. 服务管理和日志

```bash
# 查看状态
systemctl status node-system.service --no-pager

# 重启服务
systemctl restart node-system.service

# 查看最近日志
journalctl -u node-system.service -n 100 --no-pager

# 实时查看日志
journalctl -u node-system.service -f

# 检查本机应用
curl http://127.0.0.1:3400/health

# 检查公网服务
curl https://ai.saloeverde.store/health
```

## 7. 推荐更新发布流程

在本地项目目录运行测试，然后生成不包含密钥和依赖目录的发布包：

```bash
npm run check
npm test
tar --exclude='./node_modules' --exclude='./.env' -czf node-system-release.tar.gz .
scp node-system-release.tar.gz root@43.159.196.246:/tmp/
```

登录服务器后创建一个新的不可变发布目录：

```bash
release="/srv/node-system/releases/$(date -u +%Y%m%dT%H%M%SZ)"
install -d -o node-system -g node-system -m 750 "$release"
tar -xzf /tmp/node-system-release.tar.gz -C "$release"
chown -R node-system:node-system "$release"
cd "$release"
su -s /bin/bash node-system -c '/opt/node22/bin/npm ci --omit=dev --ignore-scripts'
ln -sfn "$release" /srv/node-system/current
systemctl restart node-system.service
```

发布后检查：

```bash
systemctl is-active node-system.service
curl http://127.0.0.1:3400/health
curl https://ai.saloeverde.store/health
curl https://ai.saloeverde.store/openapi.json
```

只要端口和域名不变，更新业务接口不需要修改 Nginx。新增接口时同步更新 `src/openapi.js` 和自动测试。

## 8. 回滚

发布前记录当前版本：

```bash
readlink -f /srv/node-system/current
```

如果新版本异常，将软链接切回上一个发布目录并重启：

```bash
ln -sfn /srv/node-system/releases/上一个版本 /srv/node-system/current
systemctl restart node-system.service
curl http://127.0.0.1:3400/health
```

不要直接覆盖或删除旧发布目录，确认新版本稳定后再安排清理。

## 9. Nginx 与证书

修改 Nginx 配置前必须检查语法：

```bash
/usr/local/nginx/sbin/nginx -t
/usr/local/nginx/sbin/nginx -s reload
```

证书由 `/root/.acme.sh/acme.sh` 管理，服务器 root crontab 已配置自动续期。不要手工替换 `/srv/node-system/shared/tls` 中的证书文件，除非同步更新 acme.sh 的安装目标。

## 10. 安全注意事项

- 不要把生产 `.env`、API Key、SSH 密码打包或提交 Git。
- 当前 AI 密钥与已有生产项目共享，建议尽快为本项目创建独立密钥。
- 不建议多人共享 root 密码；应为维护人员创建个人 SSH 密钥账号并授予必要的 sudo 权限。
- AI 接口上线给外部用户前，应补充业务鉴权、速率限制、调用额度控制和审计日志。
- Swagger 的 “Try it out” 会调用真实 AI 服务并产生额度消耗。
