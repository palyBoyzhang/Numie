# App Store CI

外层 Git 仓库默认入口为 `.circleci/config.yml`；`Numie-App/.circleci/config.yml` 保留 App 目录的对应配置，两份工作流保持一致。CI 检出到 `~/project`，工作目录为 `~/project/Numie-App`，main 分支触发。

流程：安装锁定的 Ruby 依赖 → 匹配 App Store 签名 → 直接归档 `Numie.xcodeproj` 的 `Numie` scheme → 上传 App Store Connect。没有 CocoaPods 安装或 workspace 依赖。IPA 只是上传中间文件，上传成功后删除；CircleCI 只保存打包日志。

上传不自动提交审核、不自动发布，不上传元数据或截图，不创建版本号。先在 App Store Connect 准备对应 App 及版本，上传后等待 Apple 处理构建，再手动选择构建提交审核。

CircleCI 私密环境变量：

- `FASTLANE_USER`：原有 match 使用的 Apple 账号及证书仓库分支。
- `ASC_KEY_ID`、`ASC_ISSUER_ID`、`ASC_KEY_FILEPATH`：有构建上传及证书操作权限的 App Store Connect API Key；运行前将私钥安全写入对应路径。
- `TEAM_ID`：Apple Developer 团队 ID，必须属于本次上传使用的账号和签名。
- 可选 `BUNDLE_ID`：默认从 Xcode Release 目标读取，当前是 `com.numieapps.cn`。如果 CircleCI 已配置该变量，必须与工程一致，或者删除它；不一致时会在请求 Apple 签名前报错。
- `MATCH_GIT_URL`、`MATCH_PASSWORD`：签名仓库及解密密码，并配置私有仓库访问凭据。
- 可选 `SCHEME`、`TARGET`、`APP_NAME`：默认为 Numie。
- 可选 `BUILD_NUMBER`：需高于已上传构建；默认采用 `CIRCLE_BUILD_NUM`。营销版本号来自 Xcode 工程。

导出固定为 App Store，不读取旧的 `EXPORT_METHOD` 环境变量。match 优先只读读取现有签名，失败时延续原配置尝试创建 App Store 签名；不注册 ad hoc 设备。

本次检查仅验证配置语法和工程目标；没有调用 Apple API、创建证书或实际上传构建。实际上传结果需在 CircleCI 配置上述凭据后确认。

2026-12-17 标识检查：Debug 和 Release 均为 `com.numieapps.cn`。Fastlane 的 match、描述文件映射及上传目标统一使用工程 Release 标识，签名和工程使用同一个 `TEAM_ID`。更换 Bundle ID 时，App Store Connect 必须存在同一 Bundle ID 的 App，match 也需要对应 App Store 描述文件；已存在的 App Store App 不能靠更改 Xcode Bundle ID 转换成另一条 App 记录。若更换了 App 记录，还需确认内购商品在该 App 下配置。此处没有修改内购产品 ID或线上后端。
