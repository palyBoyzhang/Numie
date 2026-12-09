# Numie 后台与原生接入

> 2026-12-08 验收补充：当前 schema 为 20，App 已移除 H5。本文保留历史批次记录，当前行为以上线验收清单及代码为准。

当前状态见 [上线验收清单](../../docs/release-readiness-2026-12-08.md)。特别注意以下历史描述已有变化：

- 正常库保存当前业务数据，不能按“空库”处理；验收数据只进入独立测试库或临时内存库。
- 原生购买入口使用 `/iap/complete`，按用户要求信任客户端付款成功，不验 Apple 交易。旧 `/iap/verify` 及通知验签保留兼容。交易去重与账号绑定不能证明真实付款。
- 当前七档商品金币为 20 / 60 / 120 / 300 / 650 / 1800 / 4000，参考美元价格为 0.99 / 1.99 / 4.99 / 9.99 / 19.99 / 49.99 / 99.99。旧 coins150 仅保留交易兼容；App Store 实际商品及价格需正式配置。
- `/wallet/consume` 已实现事务扣币、幂等与余额校验；尚未接实际付费场景。没有定时补单或消息轮询。
- 头像、活动图片、账号安全、数据导出、Apple 再次核验与撤销工作流已实现；Apple 真机验收、正式邮件、APNs 和真实音视频仍待完成。
- 当前 Xcode Bundle ID 为 `com.zww.app.cn.com`，与原先确认的正式 ID `com.numieapps.cn` 不同，需上线前统一。验收不会覆盖现有签名配置。

项目沿用已有 Node.js HTTP 服务（目录为 Numie-Node）。要求 Node.js 22.13+ / 24，兼容 MySQL 5.7 / 8。交接实例为 MySQL 5.7.37，已实库验证；本轮保留原实例版本。Bundle ID 固定为 `com.numieapps.cn`。

## 本地开发

```sh
cd Numie-Node
npm ci --ignore-scripts
NUMIE_SEED_DESIGN=1 npm run dev
```

本地使用 `data/numie.sqlite`，首次启动执行迁移。设计活动只在显式 `NUMIE_SEED_DESIGN=1` 时导入，生产禁止此配置；不会生成默认账号。iOS 使用原生 UIKit，通过 `NumieAPIBaseURL` 连接本地 API；App H5 源码及 `/app/` 托管已移除。

## 已接入的交接数据库

已在交接 MySQL 实例中新建两个独立库：

| 库 | 用途 | 运行账号权限 |
| --- | --- | --- |
| `numie_prod` | App 正式业务数据 | `numie_app`，仅本库 CRUD |
| `numie_test` | 集成测试和网页/模拟器联调 | `numie_test`，仅本库 CRUD |

`numie_migrate` 只在以上两个库拥有建表/索引/迁移权限。所有新增账号限制从数据库服务器 loopback 连接。没有改动其他业务库、原有账号权限、MySQL 监听或全局 TLS 配置。

交接实例是 MySQL 5.7.37，使用 `utf8mb4_unicode_ci`，不依赖 MySQL 8 专属排序规则；JSON、InnoDB 事务和行锁已实测。5.7 不执行 CHECK 约束，人数等规则由 API 校验，名额限制仍由事务和活动行锁保障。

公网直连曾发生 TLS 握手失败，当前通过**固定 SSH 主机密钥的加密隧道**访问服务器 loopback MySQL，不采用关闭公网证书校验的方式。隧道随服务启动，启用 keepalive，断线自动重连。运行凭据只在 Git 忽略的 `.env` / `private/`，权限 0600，不进入 App。

本机 `.env` 已指向 `numie_prod`，关闭自动迁移和设计数据导入。启动：

```sh
cd Numie-Node
npm run start:numie
# API http://127.0.0.1:3401/api/v1/；管理 http://127.0.0.1:3401/admin/
npm run db:preflight
```

`private/mysql-test.env` 是独立联调配置，避免把测试数据写入正式库：

```sh
PORT=3402 NUMIE_TEST_INSTANCE=1 NUMIE_SEED_DESIGN=1 node --env-file=private/mysql-test.env src/server.js
npm run test:mysql
# 原生测试：Xcode 的 App 与 UI Test API 地址均设为 http://127.0.0.1:3402
```

正式库与联调库均已迁移至 schema 13。后续升级使用 `private/mysql-migrate.env` / `private/mysql-test-migrate.env` 配合 `scripts/migrate.mjs`，由单一部署任务串行执行。正常启动不改表，数据库连接/版本异常时拒绝启动，不回退 SQLite。

`private/mysql-server.env` 为将来在同一交接服务器运行 Numie 后端准备，可直接连接本机 MySQL，无须经过 SSH；本轮没有替换或重启服务器上原来的 Node/Nginx 服务。部署前将配置放到服务器私密目录并补齐 Apple/HTTPS 配置。

`npm run verify:runtime` 会对当前 3401 + `numie_prod` 验证注册、登录、群组、活动、同行人报名、票券、收藏、设置和草稿，随后只清理本次生成的临时记录。正式库保留为空，不复制旧 SQLite 演示数据。

`setup-mysql.mjs` 是本次初始化工具，读取私密管理配置，仅创建 Numie 库和账号。交接管理账号缺少 GRANT OPTION，旧版 MySQL 的授权表操作只涉及新增 Numie 账号对应的精确库名记录并刷新权限；没有扩大交接账号权限。库名中的下划线已转义，避免通配符扩大授权范围，参考 [MySQL 授权表说明](https://dev.mysql.com/doc/mysql-security-excerpt/5.7/en/grant-tables.html)。后续正常运行和迁移均使用专用账号，不使用管理账号。

## 登录与数据

邮箱密码由后台校验，scrypt 加盐哈希；服务端只存会话 token 摘要。原生通过 URLSession 请求 `/api/v1/`，token 保存在 Keychain，回传 H5 时移除。浏览器使用 HttpOnly / SameSite=Strict Cookie，生产增加 Secure。登出撤销服务端会话。

资料、设置、群组、活动、收藏、报名、私有票券、草稿、好友关系、拉黑、私聊、金币账本均在后台。H5 与多个 WebView 的状态事件只用于刷新展示，不把业务数据持久化到 NSUserDefaults/localStorage。账号切换会丢弃旧账号在途响应。

好友必须由接收方接受；只有已接受且互不拉黑的双方可读写私聊；消息用客户端 UUID 去重。公共资料不返回邮箱、生日和密码。列表有条数上限，规模扩大前应接游标分页和搜索。通知由真实报名与未读私聊产生，不使用示例消息。

## Sign in with Apple

`NMAppleSignIn` 使用 AuthenticationServices 原生授权。H5 的 `appleSignIn` 只触发原生流程，授权码与 identity token 不进入 JS。服务端生成五分钟、一次性 challenge；原生发送其 nonce 摘要给 Apple。后台用 `.p8` 签 client secret、交换 code，并以 Apple JWKS 校验两个 ID token 的签名、issuer、audience、时效、nonce 和 sub 一致性。

以验证后的 Apple sub 建立身份，邮箱只接受验证后的 token。Apple 不提供任意资料查询接口；姓名只在首次原生授权时可取得，作为显示资料使用。已有同邮箱账号必须先登录再关联，不凭邮箱自动合并。Settings 中可对当前账号关联 Apple。

待上线前配置 `APPLE_TEAM_ID`、Sign in with Apple Key ID / `.p8` 文件路径；Xcode 真机选择签名 Team、启用 Sign in with Apple capability。缺少配置返回 503，不伪造登录。iOS Release 还需在 Build Settings 的 `NUMIE_API_BASE_URL` 配置 HTTPS API 地址。

## StoreKit 1 内购

完全使用 Objective-C：`NMPurchases` + `SKProductsRequest` / `SKPaymentQueue` / `SKPaymentTransactionObserver`，无 StoreKit 2 / Swift 依赖。

商品为消耗型：

| App Store Connect 商品 ID | 到账金币 |
| --- | ---: |
| `com.numieapps.cn.coins20` | 20 |
| `com.numieapps.cn.coins60` | 60 |
| `com.numieapps.cn.coins150` | 150 |

金币数量由后台固定映射，价格使用 `SKProduct.price` 与 `priceLocale`，不在 H5 写死。后台 `/wallet` 生成用户专属 UUID，原生写入 `SKMutablePayment.applicationUsername`；Apple 会将这个 UUID 作为服务端 `appAccountToken` 返回，见 [Apple 文档](https://developer.apple.com/documentation/storekit/skmutablepayment/applicationusername)。

购买成功 → 原生提交交易 ID → 后台调用 App Store Server API `getTransactionInfo` → Apple 官方 Node 库验证签名证书链/JWS → 校验 Bundle ID、环境、消耗型类型、商品、数量、账号 UUID、撤销状态 → 事务写入交易和账本 → 返回真实余额。前端传来的金额/金币数不参与到账。

交易 ID 和账本事件键唯一，同一交易并发重试只到账一次；其他账号不可认领。服务器确认持久化后才 `finishTransaction`。断网/验证失败保留队列，重新启动、回到前台、登录和定时任务会重试。取消/失败结束交易；延期等待审批，不提前到账。消耗型商品不依赖 restore 恢复余额，余额来自后台账本。

配置 App Store Server API Key ID、Issuer ID、`.p8`、App Apple ID、Apple PKI 根证书（DER，来自 [Apple PKI](https://www.apple.com/certificateauthority/)），设置 `.env.production.example` 的变量。Production 与 Sandbox 分开部署/配置，不自动降级环境。

App Store Connect 配置 Notifications V2 地址 `https://你的API域名/api/v1/iap/notifications`。后台验证外层和交易签名，通知 UUID 去重；退款/撤销追加负向账本，退款先于客户端到达也不会后续误到账。已消费后退款可能形成负余额，消费功能上线时须继续校验余额。未实现消费场景；当前没有任意扣款接口。

## 部署与验证边界

建议反向代理终止 HTTPS，Node 仅监听本机；保护私密配置与备份，进程由服务管理器监控。旧 AI 接口在生产返回 503，避免匿名消耗密钥。登录限流持久化在数据库，多实例共享；当前按 socket IP 识别，反向代理场景需按实际部署配置网关限流。

当前已完成网页完整流程（连接远端 MySQL）、5 项 iOS 模拟器测试（登录、TabBar、原生 push/pop、报名半屏、草稿与键盘）、SQLite 回归、真实 MySQL 集成测试（权限隔离、JSON、并发名额、消息、钱包去重/退款和会话撤销）以及正式库持久化检查。Apple JWT 签名有测试覆盖；钱包测试使用验证后的交易测试替身，仅写入 numie_test。真实 Apple 授权、Sandbox 购买、Apple 回调与断网补单仍需上线前补齐 Apple 配置后验收，本轮不宣称 Apple 真实验单已完成。

头像图片上传和运营管理端已接通；活动照片/封面上传、真实直播推拉流、APNs、邮箱验证/找回密码、账号注销仍需后续实现。照片/评论与直播房间展示从数据库读取，无数据为空态，不伪造用户或直播状态。直播页面尚不提供播放能力。

```sh
npm run check
npm test
```

原生自动测试必须连接带 `x-numie-test-instance: 1` 标识的 3402 联调服务，缺少标识即在写入前中止。App 与测试包的 API 地址显式写入各自 Info.plist，避免构建参数被忽略。

App 已移除 H5，原生构建：

```sh
xcodebuild -project Numie-App/Numie.xcodeproj -scheme Numie \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  NUMIE_API_BASE_URL=http://127.0.0.1:3402 \
  NUMIE_TEST_API_BASE_URL=http://127.0.0.1:3402 \
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- test
```

接口文档见 `/docs` 与 `/openapi.json`。所有 `.p8`、真实 env、private 配置、数据库都已排除 Git；不要将它们打入 App 包。

## 管理后台

管理网页由同一服务的 `/admin/` 提供，独立管理 API 位于 `/api/admin/v1/`。管理员账号、会话、状态管理和审计日志对应 schema 7。配置及验证见 [管理后台说明](../../admin/README.md)。新增默认管理员不创建 App 用户，初始化与恢复命令为 `admin:create` / `admin:reset`。

头像文件存储与部署说明见 [管理后台说明](../../admin/README.md#用户头像上传)。schema 7 新增 media_files，文件默认保存在后端 data/uploads，可通过 NUMIE_UPLOAD_DIR 指定持久化目录，需随数据库一起备份。


## 活动内容与举报反馈（schema 10）

新增 `event_photo_posts` 存活动照片的发布者、请求去重键和说明，原照片表保留；`user_reports` 存用户举报和意见反馈、处理状态、处理说明和处理管理员。正常库及 numie_test 均已新增表，未改写现有业务记录。

App 接口：POST `/api/v1/media/photos`、`/events/:id/comments`、`/events/:id/photos`、`/reports`、`/feedback`；DELETE `/comments/:id`、`/photos/:id`。活动内容 GET 支持 `beforeComment` / `beforePhoto` 游标，评论每页50，照片每页20，返回 hasMore 标识。写接口带客户端 UUID 幂等键；评论每用户每小时60条、照片发布30条、举报/反馈20条。

照片上传延续持久化 uploads 目录，最长边1600像素并保留比例，重新编码为 WebP 去除元数据。上传者可删除自己的内容，主办人和报名用户可发布照片；后台可隐藏恢复和处理举报，记录审计。照片列表返回公开地址，不能作为私密附件使用；已下载的图片无法远程收回。


## 会话归档（schema 11）

`conversation_archives(user_id,person_id,created_at)` 以本人/联系人为联合主键。PUT `/api/v1/conversations/:id/archive` 设置归档，DELETE 取消，重复请求不会增加记录。仅接受已存在的本人会话，禁用账号和拉黑关系不能操作；状态仅对当前账号生效，不读取或修改消息已读时间。

会话响应包含 `archived`，App 在同一份后台会话列表上分别展示主列表和归档列表，不把归档状态存到本机。归档保持消息原文和未读数，新消息不会自动恢复主列表。注销任意一方账号时清理关联归档记录。管理 API 用户详情新增 `archivedConversationCount`，后台界面为中文。


## 活动日历

GET `/api/v1/events/:id/calendar` 返回可见活动的当前规范化起止时间、时区和 `.ics` 文件内容。取消活动返回409，缺少完整时间返回422，隐藏活动或停用群组返回404。不会猜测旧版描述日期的年份和结束时间。UID固定关联活动ID，DTSTART/DTEND使用UTC，文本转义且每行最多75个UTF-8字节。

GET `/api/v1/me/calendar` 需登录，返回本人主办/已报名且未结束的活动，按起始时间排序。最多检查最近200条候选活动，返回hasMore/limit和缺少完整时间的数量；未报名的其他用户不会读取到该个人列表。直接活动日历沿用公共活动可见性。数据直接来自现有表，数据库版本仍为11，不记录系统日历内容，不自动同步已保存副本。

验证：`npm run test:calendar:mysql` 仅允许numie_test。


## 候补与入场（schema 12）

新增 event_waitlist、event_checkins、event_admission_log。候补队列按事件/用户唯一、按自增序号排序；每用户最多100个待候补活动，每活动最多1000个请求。确认时复用现有 registrations、真实随机票号和通知逻辑，活动行锁保障与报名、取消、修改名额间不超售；只确认首位有效用户的整组人数。候补为免费活动的人工确认流程，未接收费转正和订阅优先级。

App：GET/PUT/DELETE `/api/v1/events/:id/waitlist`；POST `/events/:id/waitlist/:userId/confirm`；GET `/events/:id/manage?tab=attendees|checked|waitlist&page=1&q=`，每页30；POST/DELETE `/events/:id/check-in`，body为完整票号 `{code}`。GET registration 返回 checked_at，bootstrap 返回 waitlisted 和活动 waitlistCount。公开报名用户接口不返回票号，管理名单仅活动主办人或管理员可读。

管理 API：GET `/api/admin/v1/events/:id/admissions`，POST/DELETE `/events/:id/check-in`，POST `/events/:id/waitlist/:userId/confirm`（均使用相同管理API前缀）。管理操作追加管理员审计日志。报名取消、转正、核销均在事务中校验，重复转正与核销不会增加票数或已入场数。已核销票券禁止用户自助变更/取消，先由主办人撤销核销。

验证命令 `npm run test:admission:mysql` 仅允许 numie_test；真实扫码能力另需真机测试。旧票号及二维码直接兼容，未批量重新生成票券。


## 群组管理（schema 13）

GET `/api/v1/groups/:id/manage?tab=members|banned&q=&page=1` 为群主专用名单，30条/页。POST `/groups/:id/members/:userId/remove|ban|unban|transfer`（均在 App API 前缀下），说明字段为可选 reason（最多500字），转让需 confirmation=TRANSFER。管理员路径为 GET `/api/admin/v1/groups/:id/management` 和同管理前缀的成员操作路径。

限制阻止新群组成员关系、新报名和新候补，清理该群组待候补请求；已存在票券继续有效。解除限制不自动重新入群。普通移除保留重新加入能力。群主不能移除或限制自己，原群主只有交接后才能退出。

交接在事务中锁定群组及相关用户，将群主、唯一 owner 成员角色、全部群组活动 host_id、上传封面引用一起更新。封面按引用复制并归新群主所有，旧文件不受影响；失败或死锁重试会清理新复制文件。群成员和活动参与者批量收到通知。所有者退出后丧失管理接口权限，新群主可以继续编辑和管理原活动。管理员可以对停用群组进行管理，是否恢复公开展示仍由原“恢复使用”操作控制。

新增表为 group_bans、group_management_log；注销清理受限关系及日志个人关联。`npm run test:groups:mysql` 仅允许 numie_test，覆盖复制失败回滚、原群主注销后的图片保留、权限与既有票券保留。
