# Apple 授权状态与 Numie 会话同步

2026-12-08，schema 18。新增原生 `NMAppleCredentialMonitor`、后台 `apple-lifecycle.js`，不增加 H5、轮询或定时业务刷新。

## 原生行为

启动进入已登录流程、回到前台、收到 AuthenticationServices 的授权撤销通知时，检查服务端标记为 Apple 登录的当前会话。使用服务端确认的 Apple user ID 调用 `getCredentialStateForUserID:completion:`；密码登录不因账号“关联过 Apple”而发起该检查。

- 已授权：保持登录。
- 已撤销、找不到凭据或凭据已转移：清除本机会话与用户内存状态，向后台注销当前会话，返回原生登录页并提示重新登录。
- 临时错误或未知未来状态：不把错误当作撤销，不误清理有效登录。
- 同时进入的检查合并；收到撤销事件时若检查仍在进行，最多追加一次检查。
- 结果绑定当前 token、Apple user ID 与检查代次。切换账号或退出后，旧回调不影响新会话。

原生只在内存快照中持有该元数据；bearer token 仍只存 Keychain。后台是会话来源的依据，不接受客户端自报登录方式。

## 后台通知

开发者后台配置 HTTPS 地址：`https://<API 域名>/api/v1/auth/apple/notifications`。请求为 `POST {"payload":"<Apple signed JWT>"}`。

通过 Apple 官方 JWKS 验证 RS256 签名、issuer、配置的客户端 audience、jti 和事件结构及时间格式。无需用户登录会话，信任依据是签名；不以浏览器 Origin 作为回调认证。完整 JWT、邮件地址及明文 Apple subject 不写通知日志或管理接口。

- `consent-revoked`：失效该 Apple 身份在事件发生前签发的 Apple 会话。
- `account-deleted`：同样失效相关 Apple 会话，并关闭相应邮件转发可用状态。
- `email-disabled` / `email-enabled`：按事件时间更新邮件转发状态，不直接修改 Numie 邮箱或个人资料，不退出密码登录。
- 重复 jti 幂等处理；同 jti 的冲突内容拒绝。较旧事件不覆盖较新的转发或重新授权状态。
- 新的有效 Apple 授权必须晚于已记录的撤销时间。旧授权不能通过申请新 challenge 继续签发会话。
- Apple 重新核验可更新授权状态，但不会把当前密码会话改成 Apple 会话。

处理通知不删除 Numie 用户、群组、聊天或财务数据。Numie 注销仍走独立的本人确认流程。

## 会话与历史数据

schema 18 新增 `session_auth`、`apple_identity_states`、`apple_identity_events`。新会话记录认证来源和认证时间；会话删除时来源记录通过外键一起删除。

本人登录响应、bootstrap 和 /me 返回 `authentication`。Apple 会话包含其本人 Apple user ID，密码会话不含该值；公开用户详情不返回认证元数据。

既有会话没有来源记录时标记 `legacy`，不猜测其来源、不批量强制退出。收到已验证的 Apple 撤销事件后，该账号下来源未知的历史会话保守失效，明确记录为密码登录的会话保留。迁移不修改密码、生日或资料。

## 恢复交互

Apple 账户已删除时，原生账号安全和导出页面不继续强制要求无法完成的 Apple 核验。有密码的账号保留密码核验；无可用自助核验方式时显示英文客服入口。

已关闭 Apple 邮件转发且当前邮箱仍为该 Apple 邮箱时，不继续向其签发可用邮件验证码。匿名密码找回仍保持统一响应，避免暴露账号或邮件转发状态。

账号安全页先显示统一加载动画，状态就绪后再显示操作。元数据失败时提供重试；返回页面前开始状态校验，避免展示旧的已验证按钮。

中文后台在用户详情展示 Apple 关联、授权、转发及最近事件状态，保留前一批的撤销任务与手动重试入口。

## 验证与配置

- `sh scripts/test_apple_credentials.sh`：直接测试生产使用的原生监听类，覆盖密码隔离、检查合并、错误、换号竞态、取消和系统事件；替身仅用于测试，不放入生产授权提供方。
- `npm run test:apple-lifecycle:mysql`：签名、issuer/audience、重复／乱序通知、会话来源隔离和资料保留，连接独立 numie_test。
- `npm run test:apple-security:mysql`：继续验证重新核验和加密授权撤销。
- 已有开发者配置仍需在上线前提供；必须在 Apple 开发者后台登记 HTTPS 回调。系统真实授权、跨设备真实通知仍需正式配置后联调。
- 凭据转移状态会要求重新认证；跨开发者团队转移时的用户 ID 映射属于独立的 Apple 迁移流程，不能用未验证的邮箱自动合并账号。

官方资料：[处理 Apple 账户变更](https://developer.apple.com/documentation/signinwithapple/processing-changes-for-sign-in-with-apple-accounts)、[原生凭据状态接口](https://developer.apple.com/documentation/authenticationservices/asauthorizationappleidprovider/getcredentialstate(foruserid:completion:))。

最终验证：43 项后端测试通过，20 项外部数据库测试默认跳过；本次另行执行真实 MySQL 的生命周期、安全核验与导出三组专项，均通过。原生凭据监听竞态测试、5 项原生 UI 用例、中文管理系统构建及浏览器回归通过。正常 API、管理系统和 bootstrap 返回 200，正常模拟器已更新，保留原账号数据。
