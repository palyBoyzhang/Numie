# 群组功能与通知设置 — 2026-12-15

当前状态：**已部署线上**。接口及中文管理系统运行于 `/srv/apps/numie/releases/20261215-groups`，数据库已升级为 Schema 22。公网健康、群组配置与内容、用户通知偏好、管理页面及静态资源均验证正常。原生 App 代码已完成；手机上已安装的二进制仍需重新编译安装才能显示新增页面。

## 已实现

- 群主通过群组详情的更多菜单进入 Group Settings，分为 Basic information、New Member Settings、Privacy Settings 和 Optional features。
- 基本信息支持名称、介绍、城市、国家、邮编、封面、最多 15 个话题、YouTube/Vimeo HTTPS 链接、成员称谓、群组 URL 标识。名称和标识检查重复，封面校验所有权。
- 新成员设置整合审批、头像要求和最多 2,000 字欢迎消息；欢迎消息仍走原有正式入群的幂等投递逻辑。
- 公开转私密有 App 风格确认弹窗，不允许恢复公开；旧成员、票券保留。群组名称、封面、简介、人数及活动基础信息仍公开；详细讨论、名单、精确地点和照片继续执行私密权限。
- 留言板、群组相册、邮件列表公告、成员介绍都有持久化内容列表、发布、分页和软隐藏；群组开关同时控制原生入口与接口读写。关闭时保留历史数据，恢复后可继续使用。
- 普通成员可发表留言、介绍和相册照片；邮件列表公告由群主发布。成员可以移除自己的内容，群主可以移除/恢复群内内容，管理系统可审核全部状态。其他作者内容可举报群组并附带帖子/作者上下文，也可屏蔽作者。
- 照片复用现有相机/相册授权与上传封装，校验上传者、图片类型、群组可见性；原图及头像/封面别名都执行相同私密访问检查。账号删除和个人数据导出覆盖新增群组内容。
- 每个群组独立保存 Get Group Notifications、Photos and comments、New event announcements；只改当前用户的偏好。关闭后不补发历史活动通知。
- 全局 Push notifications 页按设计增加活动提醒、新活动、消息、好友请求、照片评论分类。总开关保留子分类选择，关闭时禁用子项编辑；管理系统能查看修改全局及已设置的单群组偏好。
- 新消息、好友请求、活动发布/更新、活动照片/评论及群组动态记录分类和投递资格。重复发送消息不重复产生通知。活动提醒在用户进入通知页时为未来 24 小时内的已报名活动幂等生成，不增加 App 轮询或定时刷新。
- 报名、取消、群组邀请、欢迎消息、隐私变更等必要业务记录继续保留；推送总开关仍可关闭其系统推送资格。
- **参加活动和加入群组不消耗金币**。历史 `priceCoins` 数据不再阻断报名，对 App 统一返回 0；创建活动接口拒绝设置非零参加价格。移除系统活动价格标签、Free 和模板中的相关费用宣传。发布新活动、创建新群组仍各收 20 金币，编辑/草稿不扣币。

## 通知投递边界

App 内记录与系统推送分开。全局通知分类控制系统推送资格，单群组偏好也控制该群组的可选站内动态。已有站内记录不会因关闭偏好而删除。关闭消息通知不会影响正常聊天。

APNs、SMTP 尚未配置。新建 `notification_delivery` 记录明确保存 `unconfigured`、`disabled`、`not_requested` 状态；本轮没有实现实际系统推送或邮件发送，也没有把这些状态标为“已送达”。邮件列表公告可在 App 查看并触发符合偏好的站内通知。真正发邮件/系统推送仍需接入提供商、发送 worker 和配置；不得把本表当成已有发送服务。

## 接口

| App 路径 | 方法 | 用途 |
| --- | --- | --- |
| `/api/v1/groups/{id}/settings` | GET / PATCH | 群主读取及保存基本信息、加入规则、隐私和功能开关 |
| `/api/v1/groups/{id}/notification-preferences` | GET / PATCH | 成员自己的群组通知偏好 |
| `/api/v1/groups/{id}/entries?kind=board&page=1` | GET | 类型支持 board/photo/announcement/introduction；20 条分页 |
| `/api/v1/groups/{id}/entries` | POST | 发布；clientId 幂等；每用户每分钟最多 10 条 |
| `/api/v1/groups/{id}/entries/{entryId}` | PATCH | 软隐藏/恢复 |
| `/api/v1/me/notification-preferences` | GET / PATCH | 全局分类以及群组偏好摘要 |
| `/api/v1/me/settings` | PATCH | 兼容现有设置接口并接受新增分类 |

管理接口前缀 `/api/admin/v1`：群组 settings/entries 同名路径；用户 `/users/{id}/notification-preferences`、`/users/{id}/groups/{groupId}/notification-preferences`；新增 `/media/photos?ownerId=...` 上传。所有管理写入保留审计日志、原有管理员会话及 CSRF 请求头。

中文管理系统入口：群组管理 → 详情 → 成员管理 → 群组设置 / 可选功能 / 内容。用户详情下增加通知偏好；站内通知列表展示推送/邮件状态。内容编辑提示英文，操作界面中文。

## 数据库及上线

Schema **22** 新增 `group_entries` 和 `notification_delivery`，提供 SQLite 和 MySQL 两套迁移。群组配置在原有 `entity_details.detail_json` 中，全局/单群组用户偏好在原有 `users.settings_json` 中。旧群组四项功能默认开启；没有写入任何线上测试数据。

部署包生成：`python3 Numie-Develop/scripts/package-group-release.py`。输出 `/tmp/numie-groups-release-20261215.tgz`，包含 backend、编译后的 admin、app-assets 和 SHA-256 清单；不含密钥、环境配置、数据库、node_modules、测试代码或 App 二进制。

### 本次部署记录

- 已校验完整备份：`/var/backups/numie/20261215T053321Z`，数据库、文件和配置压缩包校验和全部通过。
- 原版本：`/srv/apps/numie/releases/20261209-coins`。新版本：`/srv/apps/numie/releases/20261215-groups`。
- 使用迁移账号在真实 MySQL 执行 Schema 22，两张新增表初始为空；受限运行账号连接、版本及新表读取通过。
- 依赖锁未变化，复用原不可变版本的 node_modules；管理系统按现有环境路径发布为 `admin/dist`，补齐封面选择器 `/app/assets` 的只读图片路径。
- 采用原子软链接切换和 Numie 服务重启；本机与公网烟雾测试通过。未修改其他项目域名、端口或数据库。
- 兼容回滚版本：`/srv/apps/numie/releases/20261215-pre-groups-rollback`。保留原业务代码和管理系统，仅将其 schema 接受版本调整为 22，使附加迁移后可回滚而不删除新表或覆盖数据库。原版本目录未被修改。
- 发布包 SHA-256：`d06bd57e81a02153235f144fd551a9c88bf6c18ce2eeb245b5bc3da92dd7a56d`。
- 公网管理员验证仅登录、只读查询和退出本次会话，未发帖、调整偏好、扣币或修改社交关系。
- APNs / SMTP 仍未配置，系统推送和实际邮件投递尚未开启。

## 验证记录

- 后端完整回归：76 项，51 通过、25 MySQL 条件项跳过、0 失败。
- 新增集成测试覆盖群主/成员/外部用户权限、关闭后读写限制、请求幂等、作者校验、私密照片、软隐藏/恢复、消息分类、提醒幂等、通知偏好、管理端同步、历史参加价格兼容及钱包余额不变。
- App 签名 Debug 编译和静态分析通过；原生检查为 53 路由、36 个原始素材，通过统一加载与无定时刷新检查。Release 检查结果单独记录在任务状态中。
- 独立 `com.numie.qa.groups` 安装使用临时 API / 数据库及独立钥匙串，没有覆盖正式 App 的会话。实测设置卡片起点滑动、功能开关保存返回、新成员页、隐私选择/确认/取消、群组通知页、全局分类开关保存并重新进入。基础信息完整表单和真实图片权限最终操作仍需继续专项验收。
- 浏览器实测独立管理系统的功能开关保存、群组内容发布和软隐藏。仅临时测试数据。
- 最后按 Figma 调整 Save 的摆放、欢迎消息占位/字数、标题、封面预览；这些末尾视觉调整完成编译检查，不宣称所有设备逐像素验收完成。

隔离环境脚本：`Numie-Develop/scripts/group-settings-acceptance.mjs`；不会读取配置中的生产 MySQL，遇到 NODE_ENV=production 会拒绝启动。
