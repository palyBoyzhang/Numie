# Apple 账号安全核验与授权撤销

2026-12-08。原生 UIKit / Repository / ViewModel 复用现有账号安全与个人数据导出页面，无 H5、无新的业务路由、无 App 定时刷新。

## 本人核验

`POST /api/v1/me/security/apple/challenge` 接收 `purpose: delete | export`。仅当前已关联 Apple 的登录账号可申请，每分钟最多 5 次，5 分钟有效。challenge 绑定账号、Apple subject 哈希、会话哈希、当前密码凭据版本和用途，单次领取后不可重放。

原生 `NMAppleSignIn` 复用 AuthenticationServices 发起核验，不重新索取姓名或邮箱。授权码、identityToken 与 challengeId 仅通过内存传给相应业务接口，不写 AppStore、日志或本地偏好，不签发新的 Numie 登录会话。

业务请求增加 `apple: { challengeId, code, identityToken }`：

- `DELETE /api/v1/me/account`，同时仍需 `confirmation: DELETE`。
- `POST /api/v1/me/exports`，同时仍需独立的 `clientId`。
- `POST /api/v1/me/exports/{id}/access`，重新核验以换取短期下载许可。

服务端验证 Apple 签名、issuer、客户端 audience、nonce、兑换后的 subject 一致性；确认与当前账号关联一致，再在事务内重新检查账号、当前会话和凭据版本。导出 proof 不可用于注销。核验失败、过期或重放返回 403，不注销有效的 Numie 会话；无有效会话仍返回 401。

Apple 不提供邮箱、用户使用隐藏邮箱、未设置邮箱密码时均可走 Apple 核验。既有 18+ 受限会话也可访问自己的账号安全、注销和导出流程。普通账号的密码、邮箱验证码核验保留。

## 注销与撤销队列

schema 17 新增 `apple_security_challenges` 与 `apple_revocations`，不回填或清空业务表。

Apple 注销核验获得的刷新令牌（或访问令牌）经 AES-256-GCM 加密，任务 ID 作为附加认证数据。加密任务与本地账号注销在同一事务提交。提交后才请求 Apple `/auth/revoke`；网络故障不会恢复已注销账号，也不会丢弃待撤销任务。

队列由启动、注销结果及管理员明确点击重试触发，单次最多处理 50 条，不设置定时器。任务使用 60 秒处理租约保护并发实例。进程在处理中断后，可在租约到期后通过后续触发恢复。Apple 返回成功后清空密文，仅保留必要的状态和尝试次数。

兼容接口：已关联 Apple 的旧客户端若仅以密码或邮箱验证码注销，本地注销仍执行，但由于没有新的 Apple 令牌，会记录 `authorization_required`，不伪报已撤销。用户可在 Apple 账户设置中移除授权，后台提示需协助处理；点击重试不能凭空生成令牌。新版原生 Apple 关联账号优先使用 Apple 核验注销。

中文管理系统：用户详情 → Apple 授权撤销。显示待重试、处理中、已撤销或缺少授权令牌，支持明确重试并记入操作日志；页面和管理 API 不返回令牌、密文、私钥或 Apple subject。

## 配置与部署

- `APPLE_SIGNIN_CLIENT_ID`：与实际 iOS Bundle ID 完全一致，未设置时沿用旧默认 `com.numieapps.cn`。本地正常配置已对齐现有工程 `com.zww.app.cn.com`；本批不修改工程 Bundle ID、内购商品 ID 或内购 Bundle 配置。
- Apple Team ID、Key ID 与 .p8 仍需开发者账号提供。没有配置时明确返回不可用，不伪造 Apple 身份。
- `NUMIE_APPLE_TOKEN_KEY_FILE`：指向持久化的 32 字节二进制 AES 密钥文件。未设置时，第一次实际 Apple 注销在受 Git 忽略的 `private/apple-token-<database>.key` 以 0600 权限创建。临时内存测试使用隔离密钥。
- 生产应将密钥放在发布目录外，并与 MySQL 备份配套保存。已有密文时若密钥丢失，不自动生成新密钥覆盖。轮换前须处理完旧密文或迁移加密数据。
- 使用独立迁移账号执行 `npm run db:migrate`，运行账号继续保持现有业务权限。schema 17 不要求清空已有账号、活动或财务记录。
- 未新增 SMTP；验证码交付仍沿用用户已选的本地隔离模式，生产模式禁止回传本地验证码。

## 验证记录

- 后端：41 项通过，19 项默认跳过；Apple 签名和自定义客户端 audience、跨用途／会话／身份、过期、重放、并发注销、无邮箱导出、加密持久化和服务重启恢复均有隔离测试。
- 真实 MySQL：`npm run test:apple-security:mysql` 通过，仅连接 numie_test。
- 中文管理系统：构建及浏览器 smoke 通过，覆盖撤销状态与明确重试、敏感数据不显示。
- 原生：Apple 关联账号入口、普通账号邮箱验证／修改密码／注销、数据导出 ZIP 分享和撤销，3 项 UI 用例通过。
- 原生最终包：45 条原生路由、36 张原始素材，无网页资源；无新增定时数据刷新。
- Apple 系统授权成功与线上令牌撤销仍需正式开发者配置后真机联调，测试替身仅注入隔离后端测试，不进入 App 或生产身份提供方。

官方依据：[Apple TN3194](https://developer.apple.com/documentation/technotes/tn3194-handling-account-deletions-and-revoking-tokens-for-sign-in-with-apple)、[Apple token revocation](https://developer.apple.com/documentation/signinwithapplerestapi/revoke-tokens)。

正常本地 API、管理系统、bootstrap 均返回 200；schema 17 迁移完成，正常模拟器已安装最终包并保留原会话。界面截图保存在 `docs/previews/apple-account-safety-2026-12-08/`。
