# 18+ 准入与 Apple 首次登录资料补全

日期：2026-12-07。

## 账号流程

- 邮箱注册必须提供姓名、真实有效的成年生日、性别、城市和至少一个兴趣。无效日期或未满 18 岁返回 422，不创建账号。
- Apple 授权仍由原生授权、后台验证签名和身份、单次 challenge 完成。Apple 不提供生日；新账号先保存已验证的 Apple 身份并签发受限会话，随后进入原生五步资料补全，不再次要求邮箱密码。
- Apple 再次登录根据 provider + subject 找到原账号。已补全的用户直接进入首页；Apple 不再提供姓名或邮箱时保留已有资料。
- 历史账号缺少必填资料时同样进入补全。不会自动填入生日，也不批量更改历史用户、活动或票券。
- 已记录未成年生日的账号显示专用受限页，不能通过补全接口自行改成年份。可联系客服核对；后台可纠正真实资料。页面保留隐私政策、删除账号及退出入口。删除、导出仍沿用现有身份核验，Apple 无邮箱账号的重新授权核验已于 2026-12-08 接入，见 [账号安全说明](apple-account-safety.md)。

## 数据与接口

年龄和完整性由现有 users.profile_json 实时计算，无新表，无数据库清空或数据回填。管理员详情增加中文“App 准入状态”；管理员填写生日时也校验 18+，留空则 App 要求补全。

登录、bootstrap 和 /me 返回：

```json
{
  "profileCompletionRequired": true,
  "eligibility": {
    "ready": false,
    "minimumAge": 18,
    "ageStatus": "missing",
    "missingFields": ["birthdate", "gender", "city", "interests"]
  }
}
```

PATCH /api/v1/me/onboarding 使用当前会话，仅更新该用户资料。全部必填项一次校验、事务保存，保留既有简介、头像、交友目的和人生阶段，不创建新账号，不修改邮箱、密码或 Apple 关联。

受限会话的好友、群组、活动、消息、通知和购买等业务接口返回 403 + PROFILE_COMPLETION_REQUIRED；bootstrap 不返回业务内容。已登录用户的发现列表不展示待补全账号，不能通过用户编号绕过资料页或发送好友请求。旧关系和历史消息不删除。

允许受限会话访问认证、自己的资料快照、补全、账号安全、个人数据导出和注销接口。后台管理 API 继续使用独立管理员认证。

## 日期与原生交互

服务端与原生使用 Gregorian / UTC 的日期规则，生日当天满 18 岁可继续。2 月 29 日出生者在非闰年的 3 月 1 日达到对应年龄；当前日期为 2 月 29 日时，减 18 年的截止日取 2 月 28 日。生日范围从 1900-01-01 起。

生日使用英文系统滚轮底部弹窗，最大日期为成年截止日。滚轮初始展示值不自动保存，需明确确认后提交。补全步骤复用原生注册表单、push/pop、输入组件和统一加载动画。

冷启动持有会话时先校验当前服务端快照；资料不完整时不能从本地旧状态直接进入首页。网络失败保留重试和退出；不放行旧缓存。补全中途重启继续要求补全，提交成功后才切换首页。没有定时刷新。

## 验证与运行

- `npm test`：后端单元与 SQLite 接口回归。
- `npm run test:eligibility:mysql`：仅在 numie_test 验证 Apple 首次登录、身份保留、资料保存、准入拦截、管理状态和注销。
- `node --env-file=private/mysql-test.env scripts/prepare-age-ui.mjs`：仅为 numie_test 准备历史未成年 UI 夹具和测试管理员；禁止用于业务库，脚本强制校验库名。
- 原生 UI 用例：`testNativeIncompleteProfileGateAndCompletion`、`testNativeMinorGateAndLogout`、`testNativeRegistrationCompletes`、`testNativeSessionExpiry`。
- 中文管理系统构建和浏览器 smoke。

Apple 提供方替身仅在隔离接口测试注入；生产没有替身或跳过验证。真实 Apple 登录仍需上线前补齐开发者账号的 Sign in with Apple 配置。年龄判断依赖用户申报的生日，不代表已完成证件年龄认证。

最终结果：39 项后端测试通过，18 项默认跳过的外部数据库测试中，本次年龄专项另行连接 MySQL 通过；4 项原生交互用例通过，中文管理系统浏览器回归通过。正常 API、管理系统已恢复，正常模拟器安装包已更新，保留现有账号数据。

当前工程 Bundle ID 为 `com.zww.app.cn.com`，后台 Apple 默认客户端为 `com.numieapps.cn`。2026-12-08 已新增 APPLE_SIGNIN_CLIENT_ID 并将本地正常配置对齐工程；部署时仍须核对开发者账号、工程与后台客户端 ID，不能仅补密钥。
