# 群组欢迎消息

App 入口：Group → Requests & invitations → Welcome message to new members。群主可编辑最多 2,000 字的纯文本，支持计数、预览、保存失败保留输入和未保存退出确认。输入时不重建表单，键盘附带英文 Done 按钮。协同组织者无权修改或读取欢迎语配置。

中文管理后台入口：群组管理 → 查看详情 → 成员管理 / 转让群主 → 加入审批 / 好友邀请，支持欢迎语保存、预览和未保存退出保护。

配置保存在现有 `entity_details` 的群组 `welcome` 字段。已发送正文保存在 `notifications` 的 `group_welcome` 记录中，沿用 schema 16，无需新增表或迁移。

欢迎语只在真正入群时发送：直接加入、审批通过、接受邀请共用同一条逻辑。会员写入和通知发送在同一事务内，通过群组行锁防止并发重试重复发送。已有成员不会补发；离群后再次入群属于新的一次加入，可收到当时的欢迎语。清空配置停止未来发送，不改写旧消息。有欢迎语时替代通用入群确认通知，避免重复提醒。

`PATCH /api/v1/groups/:id/access` 接收 `welcome`，仅群主或后台管理员可修改。普通 bootstrap/group 返回中不包含欢迎语配置。`GET /api/v1/groups/:id/welcome` 只读取当前账号已经收到的消息，`notificationId` 指定某次历史发送，不会返回群主当前草稿或其他用户的消息。接收人离群后保留自己的历史消息；群组停用后不提供阅读接口。个人数据导出包含自己的欢迎通知。

直接入群和接受邀请后，有欢迎语时打开原生阅读页；审批通过后从站内通知进入。未配置时保持普通确认流程。通知正文最多两行，阅读页展示完整内容并标记已读，失败可手动重试。从直接入群欢迎页点击 Explore this group 返回原群组，避免重复 push。

沿用统一加载、原生 push/pop、MVVM/Repository 及事件触发刷新，不增加轮询、定时请求、邮件或系统推送依赖。

后台测试：`node --test test/group-welcome.test.js`。真实 MySQL：`npm run test:group-welcome:mysql`（仅 numie_test）。截图及结果保存在 `docs/previews/group-welcome-2026-12-07/`；测试不向正常库添加用户或群组。
