> 2026-12-09：工程已整理为四个顶层目录。当前路径、Git 和 CI 约定以 [项目目录说明](PROJECT-LAYOUT.md) 为准；下文包含历史记录。

# Numie

Numie iOS App 使用 Objective-C / UIKit，采用 MVVM、Coordinator、Repository 架构。现有 45 个业务路由均为原生页面，最低支持 iOS 16.6，当前工程 Bundle ID 为 `com.zww.app.cn.com`，内购使用 StoreKit 1。

已移除 App 的 React / TypeScript H5 源码、构建产物、WKWebView 容器、JavaScript 桥接、原生/H5 切换开关和 H5 路由回退。未知路由显示原生提示页。后台 API 与中文管理系统继续使用原有 Node.js / MySQL，没有迁移或清空业务数据。

## 运行

先启动后端，再使用 Xcode 打开 `Numie-App/Numie.xcodeproj` 运行：

```sh
cd Numie-Node
npm ci
npm start
```

正常模拟器使用 `http://127.0.0.1:3401`，管理系统为 `http://127.0.0.1:3401/admin/`。本机已有私密配置指向 `numie_prod`，不要用测试配置覆盖。真机与生产构建需配置 `NUMIE_API_BASE_URL` 为可访问的 HTTPS 地址，并设置自己的签名团队。

```sh
npm --prefix Numie-Admin ci
npm --prefix Numie-Admin run build
```

管理系统是独立网页应用，保留在 `admin/`；它不属于 iOS App 的 H5 页面，不打入 App 包。

## 原生工程

- `Numie-App/Numie/App/`：启动、登录流程和会话失效后的根页面切换。
- `Numie-App/Numie/Navigation/`：原生路由、push/pop、返回保护和未知路由提示。
- `Numie-App/Numie/Features/`：登录引导、首页、通知、个人资料、好友、发现、活动、群组、报名、票券、直播目录、消息与设置。
- `Numie-App/Numie/DesignSystem/`：按钮、Toast、加载/错误状态、底部弹窗和表单组件。
- `Numie-App/Numie/Repositories/`、`Numie-App/Numie/Models/`：接口访问、业务模型与视图状态。
- `Numie-App/Numie/Core/`：Keychain 会话、AppStore 和图片下载/解码/缓存。
- `Numie-App/Numie/Core/Networking/NMAPIClient`：URLSession 网络请求与 Keychain 凭据传输。
- 账号入口：邮箱密码登录、注册；未登录仅可访问欢迎页、账号入口、密码找回和协议。
- `Numie-App/Numie/Core/Media/`：头像/封面选择与上传、相机/相册等权限。
- `Numie-App/Numie/Core/Commerce/NMPurchases`：StoreKit 1 交易监听、购买回报与后台金币入账（当前按约定不验单）。
- `Numie-App/Numie/Navigation/NMNavigationController`、`NMTabBarController`：原生导航栈、手势返回与 Tab 容器。
- `Numie-App/Numie/Assets.xcassets/`：原生图标和分类插画。
- `Numie-App/Numie/NativeResources/Media/`：从设计 ZIP 保留的 36 张原始图片，欢迎图、空态、封面、头像和金币；不经过 H5 打包。

App 使用系统原生字体，网页字体、HTML、JavaScript、CSS 和网页模拟键盘资源已移除。图片使用原文件校验和保存，迁移目录不改变原图内容。

原始 ZIP 可重复提取当前需要的原生素材：

```sh
python3 Numie-Develop/scripts/extract_design.py /path/to/Numie-Interactive-Overview-2026-11-05.zip
python3 Numie-Develop/scripts/verify_native.py
# 对构建后的 App 同时检查资源完整性和 H5 清理结果：
python3 Numie-Develop/scripts/verify_native.py --bundle /path/to/Numie.app
```

## 数据与业务行为

账号、资料、群组、活动、收藏、报名、票券、草稿、好友、私聊、偏好与金币均使用现有后台持久化。管理系统读取同一个数据库。免费活动支持创建、编辑、取消、容量与时区校验、带宾客报名/取消及真实票号 PDF 导出。 创建群组与发布活动现分别消费 20 金币；草稿和编辑免费，业务创建、去重订单与扣费在同一后台事务中完成。取消活动不退发布费。线下报名仍免费，付费门票支付方案待确认，详见 [金币消费说明](docs/coin-consumption-2026-12-09.md)。

消息不轮询、不使用 WebSocket 或后台自动拉取，只在进入页面、手动刷新及发送消息后加载；历史消息每页 100 条，发送失败保留文本并复用请求 ID，服务器幂等入库。直播目录也只在进入页面、手动刷新或切换筛选时加载，尚无直播播放服务。

后端的旧 `/app/` H5 托管入口已移除，访问返回 404。API `/api/v1/`、上传 `/media/` 与管理系统 `/admin/` 保留。上传文件位于后台上传目录，删除 App 网页源码不会删除用户头像、封面或数据库记录。

## 验证

```sh
python3 Numie-Develop/scripts/verify_native.py
npm --prefix Numie-Node run check
npm --prefix Numie-Node test
npm --prefix Numie-Admin run build
npm --prefix Numie-Admin run test:smoke
```

2026-12-09 按发布版清理要求，已移除 App UI Test target、测试源码及启动测试入口。此前隔离验收结果保留在 docs/previews，属于历史证据；当前工程不再提供这些测试入口。后台测试和只读发布检查脚本不属于 App 编译内容，继续保留。

迁移覆盖与历史验证见 [迁移状态](docs/native-migration-status.json)，各批次截图保存在 `docs/previews/`。删除 H5 后需重新构建并覆盖安装，原 App 账号数据保留。

## 剩余范围

现有页面已迁移为原生。2026-12-09 按要求移除 App 的 Apple 登录、绑定、原生凭据检查和登录 entitlement，并移除游客入口；欢迎页提供 Log in / Create an account，已有有效会话保持登录。APNs、正式邮件投递、收费活动规则和真实音视频通话未接入；当前 Live 播放后台授权视频，通话为约定的 UI 展示。生产地址、图标、身份配置和最终验收见 [上线验收清单](docs/release-readiness-2026-12-08.md)。

后台配置、数据库与生产部署说明见 [后台接入说明](Numie-Node/NUMIE-BACKEND.md)，管理系统说明见 [管理系统](admin/README.md)。私密配置与密钥保留在 Git 忽略目录，不提交到源码。


## 账号安全（2026-12-07）

新增原生 Account security 路由，包含邮箱验证、修改密码、永久注销；登录页新增 Forgot password。邮箱验证码为后端生成的六位随机数，十分钟有效、六十秒重发间隔、五次错误上限，验证后单次消费。密码重置撤销全部旧会话，修改密码撤销旧会话并为当前设备轮换凭据。更换邮箱会清除邮箱验证状态与旧验证码。

按当前联调要求，设置 `NUMIE_AUTH_CODE_DELIVERY=local` 后，后端响应返回 `verificationCode`，Debug 原生页面显示该验证码；未接入 SMTP。此模式只接受本机 loopback 且没有转发头的请求，`NODE_ENV=production` 时禁止启用，Release App 不显示直返验证码。生产环境目前不能投递验证码，不会假报发送成功。

数据库新增 schema 9 的 `account_security` 和 `account_codes`，保存验证状态及验证码摘要，不保存验证码明文。测试库与正常独立库均已迁移，迁移不改变现有用户业务记录。

邮箱密码账号可验证当前密码注销；有邮箱的账号也可通过本人验证码注销。注销会撤销会话、移除资料和私聊等个人记录、关闭自建群组与尚未结束的活动，并通知受影响的报名用户；源站上传文件解除引用并清理。用户 ID、交易和金币账本作为对账记录保留，账号无法恢复，剩余金币不再可用。管理系统展示“已注销”、注销时间和邮箱验证状态，并禁止恢复或编辑已注销用户。Apple 无邮箱账号仍需完成 Apple 再次授权与 token 撤销；本批不宣称该分支完成。

验证截图与结果位于 `docs/previews/account-security-2026-12-07/`。


## 协议、社区内容与反馈（2026-12-07）

欢迎页、注册最后一步及设置页接入用户提供的完整英文服务条款和隐私政策，生效日期 December 7, 2026，联系邮箱 numieSupport@gmail.com。全文位于 `Numie-App/Numie/NativeResources/Legal/`，使用原生 UITextView 离线阅读，支持动态字号、滚动和邮件链接。

活动详情的 Photos / Comments 可进入原生分页列表。评论支持发布、重试去重、删除本人内容；照片使用原生相册/相机选取，上传后预览、填写说明并发布，只有主办人或已报名用户可发布照片。服务端重新编码图片并移除 EXIF；列表过滤隐藏内容、封禁账号及双向拉黑关系。用户、群组、活动、评论及照片均可举报；Settings → Send feedback 可提交意见。

管理系统新增“内容与反馈”，可搜索筛选举报、反馈、评论和照片，填写处理说明、处理反馈或隐藏/恢复内容，所有处理入库并记入操作日志。App、管理系统读取同一数据库。schema 10 新增 `event_photo_posts`、`user_reports`；原有设计照片保留，原生列表映射到随包图片。

新增接口与验证命令见后台 OpenAPI，以及 `npm --prefix Numie-Node run test:content:mysql`（仅 numie_test）。


## 消息归档（2026-12-07）

消息首页右上角 Archive 打开原生归档列表。列表左滑或长按可归档/取消归档，会话的 Chat options 菜单也有对应操作。使用系统侧滑和 push/pop，归档不会删除消息、取消好友或改变未读状态，主消息列表和 Tab 红点不计归档会话。收到新消息后仍保留归档状态，进入归档列表读取；不增加消息轮询。

归档状态存于后台 `conversation_archives`，按当前用户和联系人分别记录，跨重启、跨设备同步；双方状态独立。账号注销清除双方涉及的归档记录。管理系统用户详情显示“归档会话数”。数据库 schema 11 为新增表，旧聊天与用户数据保留。

接口为 PUT / DELETE `/api/v1/conversations/:personId/archive`，幂等设置/取消，仅能操作本人已有且可用的会话；`/conversations`、bootstrap、发送和读取消息响应的会话对象包含 `archived` 字段。


## 活动日历（2026-12-07）

活动详情日期行、Event options、报名成功页和票券页新增 Add to calendar；Settings → Connect to calendar 展示本人已报名或主办的未结束活动，选择后打开原生日历详情。先显示原生加载页，再获取后台当前标题、地点、开始/结束时间与时区，缺少完整时间或已取消的活动会显示原因。

Add to Apple Calendar 使用系统 EKEventEditViewController，由用户确认后保存，仅收到系统保存回调后提示成功。iOS 17+ 使用系统隔离编辑器，无需读取用户日历；iOS 16 在主动添加时请求旧版权限并提供英文用途说明，拒绝后仍可分享日历文件。Share calendar file 导出后台生成的 RFC 5545 `.ics`，使用固定活动 UID、UTC 时间、UTF-8 按字节折行及文本转义，分享结束后清除临时文件。

日历是用户保存的独立副本，不是订阅或自动同步。App 页面会提示后续改期/取消需在 Numie 查看，重复添加可能产生副本。不会读取、上传或批量修改个人日历，也不在后台保存个人系统日历内容。API /me/calendar 最多读取最近200条候选活动，支持提示未确认时间的活动及超出上限的情况。

接口：GET `/api/v1/events/:id/calendar`，GET `/api/v1/me/calendar`。复用现有活动和报名表，不新增数据库表。管理后台修改活动后，重新进入原生日历详情会获取最新信息。

实现依据：[Apple Calendar / EventKitUI](https://developer.apple.com/documentation/eventkit/accessing-calendar-using-eventkit-and-eventkitui)、[RFC 5545](https://www.rfc-editor.org/rfc/rfc5545.html)。


## 候补与核销（2026-12-07）

免费活动满员或已有候补队列时，活动详情提供 Join waitlist。原生候补页支持同行人数、队列位置、更新请求、退出、手动刷新状态、日历与分享。候补不占座、不扣币；主办人按先到先确认的顺序处理，足够容纳整组时才可转正，并生成唯一正式票券及站内通知。没有自动扣款、订阅优先级或自动转正。已报名用户可减小同行人数，新增报名不能绕过现有队列。

主办人的 Manage attendees 进入原生入场管理页，按 Attendees / Checked in / Waitlist 切换、搜索与翻页。可按票号手动核销、扫描票券二维码、撤销核销及确认候补。扫码仅申请相机权限，不申请麦克风；模拟器或权限拒绝时可以手动输码。每张票号只对应一个活动、一组报名，核销包含同行人，重复提交不重复计数。

票券页显示后台实际核销状态。已核销票券需主办人先撤销核销，用户才能取消或变更同行人数。活动取消后不再允许核销或候补转正，并通知候补用户、清理待确认队列。主办人仍可读取已取消活动的管理历史。

管理后台：活动管理 → 查看详情 → 候补与核销。中文界面支持票号核销/撤销、候补转正、状态筛选、搜索、分页和最近操作记录，与原生 App 共用数据。所有写入按活动行锁校验容量及角色；入场日志记录操作者，不保存票号原文。

数据库 schema 12 新增 `event_waitlist`、`event_checkins`、`event_admission_log`，不改写现有票号。核销记录与报名通过外键关联，注销清除本人的队列及报名/核销，并解除入场日志中的个人关联。二维码实机识别与相机权限体验仍需真机验收。


## 群组成员管理与转让（2026-12-07）

群主从群组详情底部 Manage group 进入原生管理页，支持成员/受限用户切换、搜索、分页、查看资料、移除成员、限制加入及解除限制。所有变更先显示具体影响与确认，操作说明选填。移除后可以重新加入；限制会移除成员关系及该群组的待候补请求，并阻止重新加入及新的活动报名；已有票券、核销状态和聊天记录保留。解除限制不自动恢复成员关系，公开群组内容仍可查看。

Transfer ownership 只能选择已有且未受限制的正常成员。群组与全部群组活动的管理权一并交接，原群主仍为普通成员，原票号/报名/核销数据不变。交接会复制该群组及活动实际引用的上传封面给新群主，同一个封面在本次交接中只复制一次，不影响原群主其他群组的原图。复制失败会回滚权限与资料变更并清理新文件，避免半完成状态。成员和活动参与者会收到站内通知。

管理后台在群组详情新增“成员管理 / 转让群主”，操作页面为中文，支持同样的限制、解除和交接功能及最近操作日志。所有操作校验当前群主/管理员权限，群组行锁保证交接和成员操作一致，注销会清除限制关系并解除日志中的个人关联。

schema 13 新增 `group_bans` 和 `group_management_log`，保留现有数据。群组邀请与加入审批已在下一批补齐；协同主办角色尚未加入。验证截图与结果位于 `docs/previews/group-management-2026-12-07/`。


## 个人数据导出（2026-12-07）

Settings → Download your data，或 Account security → Download your data，进入纯原生导出页。使用当前密码或本人邮箱验证码重新验证后创建异步 ZIP 任务；页面通过 Refresh status 查看进度，不阻塞导航。准备完成后下载并校验 SHA-256，调用 iOS 系统分享。下载凭据只保存在内存，临时文件使用完整文件保护，分享结束或下次冷启动清理。分享至 App 外的副本由用户自行保管。

ZIP 包含 `data.json` 和本人上传的图片，数据限定为本人账号、资料、偏好、群组/活动记录、报名/候补/核销、消息、通知、评论/照片、金币/内购摘要和本人提交的反馈。对话对方仅保留参与者编号，不导出其他用户的私有账号资料。密码摘要、会话、验证码摘要、Apple 令牌、原始验单内容及内部审核备注不导出。原图缺失会在清单及页面明确显示，不伪造完整备份。

schema 14 新增 `data_exports`。文件位于独立私有目录 `Numie-Node/data/exports`，可通过 `NUMIE_EXPORT_DIR` 指定，不能映射到公开静态目录。有效期 24 小时；文件下载必须同时具备本人登录会话和 15 分钟的导出授权。修改密码、注销及管理员撤销会关闭访问，后台每分钟清理到期/撤销文件。服务重启时未完成任务标记失败，用户可重新发起。每账号每天最多 3 次、同时 1 个任务；全局最多 20 个待处理任务。单任务最多 256 MB 图片、每类 5 万行、约 24 MB 紧凑 JSON，超限明确提示联系支持，不静默截断。

当前导出采用单 Node 进程、单工作队列、持久私有磁盘。部署多实例前必须拆出独立任务工作进程、持久共享文件存储与跨进程领取机制；不可让多个 API 进程同时操作同一导出队列。备份、磁盘容量和离线支持导出由部署方配置。Apple 无密码且无邮箱账号仍需后续接入 Apple 再次授权，不绕过身份校验。邮箱验证码沿用本地联调方式；生产 SMTP 未接入。

管理系统新增中文“数据导出”，支持按账号和状态查询、分页、查看数量/下载时间、撤销副本并记录审计；没有管理员下载用户私有 ZIP 的入口。验证记录见 `docs/previews/data-export-2026-12-07/`。


## 首页原生列表结构（2026-12-07）

顶部品牌、通知和头像放在固定导航区域，独立于滚动内容。下方为 `UITableView`，其 `tableHeaderView` 内的 Coming up 和 Your groups 分别使用横向 `UICollectionView`。活动、群组、下方活动行分别封装为可复用 Cell，内容视图只更新数据；首页不再用覆盖整张卡片的按钮处理点击，跳转改为原生 Cell 选中代理。分享保留独立按钮和 VoiceOver 自定操作。

`NMContentScrollView` / `NMContentTableView` / `NMContentCollectionView` 允许拖动取消普通按钮按压，保留输入、滑块等控件的原有语义。横向列表保留原生惯性；数据在拖动/减速结束后再渲染，避免重建列表打断手势。业务接口和后台数据结构不变。UI 测试使用当前工程目标 App，避免 Bundle ID 修改后误启动旧安装。


## 群组申请与邀请（2026-12-07）

群组详情 → Requests & invitations，或 Manage group → Requests & invitations，可设置 Require approval for new members，分页审核加入申请、搜索可邀请好友、查看和撤销邀请。普通用户在需要审批的群组点击 Request to join 后保持非成员状态，可点击 Request pending 撤回。通过审批后才写入成员关系；拒绝后等待 24 小时才能再次申请。关闭审批不自动批准已有申请，用户仍可按新的公开加入规则自行加入。

群主只能邀请自己已添加的好友。邀请有效期 7 天，不会自动入群；接收人从站内通知或群组详情的 View invitation 进入，确认接受后直接成为成员，拒绝则不加入。群主的邀请代表已同意接纳该好友，因此接受邀请无需再次审批。过期、撤销、限制加入、账号不可用或双方屏蔽都会阻止新的确认入群。重复申请、重复邀请及重复审批按已有状态处理，不重复增加成员或发送通知。每用户每分钟最多 5 次新申请，每群主每小时最多 20 次新邀请。

schema 15 新增 `group_join_requests` 和 `group_invitations`。原有群组审批默认关闭，既有成员及活动票券保留。App 与管理系统使用同一准入服务和数据库，申请人只能读取自己的申请/邀请状态，只有当前群主与管理员可查看完整待处理名单、审批、修改规则和发送/撤销邀请。名单支持按姓名筛选及每页 30 人，相关操作记录群组日志，管理操作另记审计。个人数据导出包含本人的申请/邀请记录；账号注销会清除相关申请和邀请。

管理后台入口：群组管理 → 查看详情 → 成员管理 / 转让群主 → 加入审批 / 好友邀请，操作页面为中文。App 页面保持英文，按进入页面、下拉刷新及操作结果加载，不增加消息轮询。相关验证记录在 `docs/previews/group-access-2026-12-07/`。私密群内容隔离、入群头像要求和限定权限的协同组织者已在 schema 16 接入。


## 私密群、头像准入与协同组织者（2026-12-07）

群主在 Requests & invitations 中设置 Require profile photo 或 Make group private；规则位于列表内的可滚动 Header，小屏幕仍可滚动访问成员列表。转为私密需明确确认，App 与管理系统均不能改回公开。群组名称、封面、城市、简介及人数仍公开；非成员只获得活动基本摘要，接口不返回精确地点、详细描述、成员名单、规则及讨论/照片。个人主页也不会把私密群成员关系或私密活动报名关联泄露给外人。

已有报名者即使尚未入群或后来退出，仍可读取本人票券、活动地点和日历副本，并可取消本人报名；这不授予读取私密成员名单及讨论照片的权限。新的报名与候补、候补转正均重新验证成员身份。评论/照片提交、报名和候补写入在群组行锁下重新校验规则，避免隐私切换时出现不一致的写入。已读取、保存或分享至 App 外的历史内容无法远程收回。

头像规则由后台校验，适用于新申请、批准申请和接受邀请；必须是本人有效上传头像或合法的设计预设头像，不能用任意 URL/空头像绕过。修改规则不踢出现有成员。原生页面提供 Add profile photo 入口，失败会给出英文原因。

群主在 Manage group 的成员选项任命/撤销 Co-organizer，中文后台也可操作。协同组织者可审核申请、邀请自己的好友、撤销自己发送的邀请、管理该群组活动的入场/候补；不能修改隐私/入群规则、任免角色、限制成员、编辑群组/活动或转让群主。邀请候选名单使用当前邀请人的好友，不暴露群主的私人好友列表。撤销角色、主动退出、移除或限制加入会清除协同权限并撤销其待接受邀请；重新加入不恢复角色。全站停用账号不能继续通过历史邀请授权新成员入群。

schema 16 新增 `group_staff`、`media_kinds` 和照片 URL 索引。现有群组默认公开、头像可选，现有成员、活动与票券保留。私密照片的原始文件也校验权限，替换 URL 的 photos/avatars/covers 前缀不能绕过；尚未发布的上传照片只允许本人和管理员预览。原生媒体统一通过 NMAPIClient 携带身份，拒绝重定向，不使用远程图片缓存，并在异步解码前后校验账号身份。管理员通过 `/api/admin/v1/media/...` 使用管理会话查看照片，避免将受保护文件放回公开目录。

个人数据导出包含本人的协同角色；账号注销清理相关角色。私密群与角色验证记录位于 `docs/previews/group-policy-2026-12-07/`。真机、小屏幕/动态字号与全 App 回归仍需继续验收；群组个性化欢迎消息尚待补齐。


### 统一加载与刷新策略（2026-12-07）

全 App 不做定时数据刷新，已删除 Live 15 秒轮询及内购验单的 30 秒自动重试。数据请求只由页面进入、手动下拉/点击、筛选和操作结果触发；StoreKit 的交易回调与重新进入 Numie coins 会恢复待验证交易，未获后台确认的交易继续保留在 StoreKit 队列。验证码倒计时、Toast 关闭、App Store 请求超时和触摸安全的 UI 延迟合并不触发后台刷新。

设计系统统一使用“相遇星点”：珊瑚粉与玫红圆点围绕主题星芒轻轻聚合。页面使用 `NMPageStateView`，Header 使用 `NMRefreshControl`，分页使用 `NMLoadFooterView`。组件无网络逻辑、无额外等待时间，动画离屏/后台停止，开启 Reduce Motion 后使用静态星点。Header 只在用户下拉时发送 valueChanged，不自行请求。Footer 显示 Loading more… / Tap to load more / You're all caught up / Couldn't load more. Tap to retry。加载和结束状态不可点击，失败重试保留对应请求游标或页码；分页列表保留原内容。聊天的历史分页位于时间线顶部，复用同一个分页组件。

运行 `python3 Numie-Develop/scripts/verify_loading.py` 检查无轮询及统一组件接入。Debug 专用 `--preview-loading` 提供隔离组件测试视图，不进入账户/后台流程，Release 不含该入口。


Group welcome messages: see [implementation and validation](docs/group-welcome.md).

Native form input and small-screen validation: [details](docs/native-form-input.md).

Group options, date capsule and system sharing: [implementation](docs/group-options-sharing.md).

18+ 准入、Apple 首次登录资料补全及历史账号处理规则见 [说明](docs/adult-eligibility.md)。

Apple 无邮箱账号的注销、个人数据导出重新核验及 schema 17 的加密撤销任务，见 [Apple 账号安全说明](docs/apple-account-safety.md)。

Apple 撤销通知、原生授权监听与会话来源记录见 [schema 18 说明](docs/apple-authorization-lifecycle.md)。个人导出文件已按数据库隔离，并迁移现存旧副本，见 [导出存储说明](docs/export-storage-isolation.md)。

### 滚动交互与照片来源弹窗（2026-12-08）

App 所有业务滚动容器统一采用 NMContentScrollView／NMContentTableView／NMContentCollectionView。按钮按下立即反馈，拖动达到滚动阈值后取消按钮跟踪，交给原生 pan，不产生 touch-up 跳转；文本输入、开关、滑块和日期选择保留自己的操作。日历、资料表单、相册网格及首页横向列表均使用此策略，verify_native.py 防止新增默认滚动容器绕过。

RSVPs 使用 UITableView + 可复用 NMRSVPEventCell，以 didSelectRow 打开详情，不覆盖整卡按钮；更多入口使用统一 NMActionSheet，支持举报活动、屏蔽活动。屏蔽存储在当前账号 settings_json.blockedEvents，后台列表与 App bootstrap 同步过滤；报名和票据保留，Settings → Blocked events 可恢复，自办活动禁止屏蔽。举报沿用后台管理系统的举报记录。

头像、群封面和活动图片选择来源统一使用通知同款 NMActionSheet，底部弹入、遮罩、下拉关闭及取消；关闭动画完成后先检查所选来源的相册／相机权限，再打开 PHPicker 或相机；首次相册访问请求系统授权，已有部分授权同样允许选图，拒绝后再次使用会引导系统设置，受限制则提示原因。来源菜单本身不申请权限。取消会清理 picker 状态，可立即重新选择。

首页 Coming up 横向卡片与 Your events 纵向列表均在底部分享按钮左侧提供 44pt 更多按钮，复用统一 App 底部弹窗和事件举报／屏蔽接口。分享按钮独立保留，Cell 仍通过原生选择打开详情；更多按钮按下后拖动可交还滚动。VoiceOver 提供 Event options 自定义操作。

直播页面已按设计改为原生 Collection 推荐大卡与双列列表，接入 7 条约 8 秒的已授权短视频；首帧封面、视频和来源信息均在后台。管理系统新增“直播房间”。详情及部署媒体目录见 [视频目录说明](docs/live-video-library.md)。首页活动分类切换显示统一加载状态，更多按钮在分享按钮左侧。

Live 房间现为全屏自动循环，隐藏播放控制并支持后台持久化文字弹幕（schema 19），没有点赞/礼物。Live 主列表返回时使用缓存。重试组件已统一修复拉伸问题，推荐蒙版避免独立 layer 几何动画。详见 [视频与弹幕说明](docs/live-video-library.md)。

## App Store 上架前检查

- [ ] 提醒用户补充 Numie 在 App Store Connect 中的数字 Apple ID（不是 Bundle ID）。
- [ ] 将设置页的“Rate Numie app”改为打开 `https://apps.apple.com/app/id<数字AppleID>?action=write-review`，替换当前按钮调用的 App 内评分弹窗。
- [ ] 在准备上架时验证评价链接指向 Numie 的正确商店页面，确认可以进入评分／撰写评论流程。

以上为用户于 2026-12-08 要求在上架前提醒的待办；尚未提供数字 Apple ID。

## Production deployment (2026-12-09)

API: https://numieapi.numiesprout.store ; admin: https://numieapi.numiesprout.store/admin/ . App Debug and Release use this HTTPS origin. The retired local API is stopped to prevent writes to the old database; its previous private configuration is preserved. Current business data is in numie_prod_live on the new server; the previous database remains a rollback copy. Deployment paths and multi-project isolation: [deployment notes](deploy/README.md). Rebuild/install on your iPhone to use the new origin.

## App release code cleanup (2026-12-09)

Removed the unused ViewController/Main storyboard template, loading and StoreKit preview harnesses, UI test target and source, native credential test harness, test launch arguments, Debug-only route/action diagnostics, local verification-code display and local API fallback. Removed unused native consumeCoins and products convenience overloads. Business call preview, dynamic delegate/selector callbacks, permissions, routing and original assets remain. Release build, clean static analysis and native/resource checks passed; production API remains https://numieapi.numiesprout.store. App Store metadata, signing and Apple service configuration still require the separate release checklist.


### 原生创建流程（2026-12-09）

首页 New event 先进入起始页，可从头创建、继续后台草稿或复制本人活动；复制会保留内容并清空日期，不修改原活动。活动编辑使用固定导航、费用横幅、封面占位和分组字段。New group 使用城市、主题、名称、介绍、封面五步，过程中返回保留输入；最终仍由既有后台事务处理创建和扣费。页面与交互验收见 design-qa.md。


### Xcode 本地 StoreKit 配置

`Numie-Develop/StoreKit/numieStore.storekit` 包含 7 档 Consumable 商品，与后台 COIN_PACKS 一致：20/$0.99、60/$1.99、120/$4.99、300/$9.99、650/$19.99、1800/$49.99、4000/$99.99；ID 为 `com.numieapps.cn.coins<金币数>`。美国商店、英文，保留购买确认弹窗，不默认注入失败场景。历史 coins150 不作为新售卖商品。

Xcode 文件列表已引用该文件，选择 `Numie-StoreKit` Scheme 运行即可启用本地内购模拟；该文件不参与 App target 打包。日常运行、Apple Sandbox 及正式归档使用 `Numie` Scheme，不启用本地 StoreKit 配置。本地配置不会创建或上传 App Store Connect 商品。

当前 App 的 API 仍为线上域名，本地模拟购买成功后也会向线上 `/iap/complete` 回报并给当前账号加币，请使用专用测试账号。更新配置时只检查了商品一致性、Xcode 编辑器识别及 Release 打包，未执行购买或改动线上余额。


### 金币充值状态反馈（2026-12-09）

金币页底部操作区使用统一 NMLoadingMark，依次反馈商品加载、准备购买、等待 App Store 和后台入账。成功后更新服务端余额并隐藏动画；取消、失败、等待批准或入账失败同样结束动画，恢复可操作状态并显示英文结果。进行中禁止重复提交，未到账交易仍按原机制保留，不添加轮询。

Release 构建和静态检查通过；使用隔离的购买回调验证了成功、取消、失败、批准等待、入账待处理、同步失败和重复点击，未执行实际购买。临时检查代码仅在 /tmp，不进入 App。


### 相机／麦克风权限与照片入口（2026-12-09）

拍照、票券扫码、通话预览及相机／麦克风开关统一使用 NMMediaPermissions：先检查现状，未决定时请求系统授权，拒绝后提供 Open Settings，受限制不当成允许。通话的旧布尔权限接口已移除；权限说明先关闭再请求下一项，回调携带代次校验，退出后不再启动相机。扫码在界面显示后才请求，并在从设置返回、捕获恢复和启动前重新检查；不添加轮询。

活动详情照片区和照片列表的 Add photos 使用同一上传资格判断：仅已登录主办人或已报名用户，在活动未取消且有讨论访问权时显示。普通浏览者、候补与无访问权限者不显示；活动结束后合资格者仍可分享。打开选择器及提交前再次检查，后台原有鉴权保留。权限和资格使用隔离模拟测试，未改变设备权限、启动实际采集、上传照片或写入线上数据。


## 账号入口调整 — 2026-12-09

欢迎页保留原图、主题和协议链接，仅提供 Log in 和 Create an account，分别 push 登录页和现有六步注册流程。删除原生 NMAppleSignIn / NMAppleCredentialMonitor、设置 Link Apple 行和 Sign in with Apple entitlement。主页面与业务路由统一要求有效会话；登录过期回到账号入口。StoreKit 1、内购商品和支付流程保留。

账号注销和数据导出继续使用当前密码或邮箱验证码验证，无法使用这两种方式的历史账号提供联系支持入口，不绕过验证。后端历史 Apple 身份、撤销和对账记录保留兼容；未修改现有用户、金币和线上数据库。此前文档关于原生 Apple 登录、授权监听及待配置的描述以本次调整为准。

2026-12-09 游客分支清理：移除消息、好友的游客空状态，以及首页、Explore、活动、群组、Live、内容页的按钮游客跳转分支和游客列表加载判断。账号访问由根控制器、路由和 API 会话过期统一处理；上传、购买、角色权限、请求身份隔离继续校验。报名中的 guests 是随行人数，保留原业务。

素材校验清单位于 `Numie-Develop/scripts/media-manifest.json`，仅供开发提取和完整性检查使用，不参与 App 打包；原生资源检查会拒绝包含该清单的构建产物。

2026-12-14：使用 numie@gmail.com 在 iPhone 18 Pro / iOS 27.2 模拟器执行原生页面验收，进入 45 个路由；逐项结果、修复及未覆盖状态见 [本轮验收记录](docs/previews/primary-account-ui-2026-12-14/results.json)。未提交线上付费、发布、删除、核销或社交关系变更；完整最终操作和真实设备验收仍需按记录补齐。

2026-12-15：Figma 设计与交互复核，已建立 163 个状态的节点索引，并复测主要页面；补齐首页 See all、新消息入口和联系人搜索。仍有群组可选功能、通知分类及条件状态的视觉验收缺项，详见 [核对报告](docs/figma-audit-2026-12-15.md)。索引数量不代表全部状态已验收通过。

2026-12-15：群组设置、四项可选功能、内容与通知分类已接入 App / Node / 中文管理系统；活动参加和群组加入不扣金币，移除活动系统价格标签。隔离回归和主要 UI 验收通过；线上 SSH 连接关闭，Schema 22 尚未部署，详见 [本轮功能与部署记录](docs/group-settings-notifications-2026-12-15.md)。

2026-12-15 线上发布完成：群组功能与通知设置已部署至 20261215-groups，真实 MySQL 升级 Schema 22，备份、受限账号和公网接口验收通过。管理系统刷新即可使用；原生新增页面需重新编译安装。
