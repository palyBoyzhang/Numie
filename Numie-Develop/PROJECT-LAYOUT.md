# 项目目录与 Git / CI 约定

所有命令默认从最外层 Numie 仓库执行。

```text
Numie/
├── .git/                         唯一 Git 仓库
├── .gitignore                    共用忽略规则
├── Numie-App/
│   ├── Numie.xcodeproj/           App 工程及共享 Scheme
│   └── Numie/                     Objective-C 源码、图片、协议、plist 和 entitlement
├── Numie-Admin/                   管理系统源码、依赖锁文件及构建配置
├── Numie-Node/                    后端源码、SQL、运行资源、测试及维护脚本
└── Numie-Develop/
    ├── README.md                 项目说明和历史实施记录
    ├── PROJECT-LAYOUT.md          本文件
    ├── docs/                     设计、验收和接口资料
    ├── scripts/                  原生检查、素材提取及素材校验清单
    ├── deploy/                   服务器部署配置模板
    ├── StoreKit/                 本地内购测试配置，不打进 App
    ├── admin/                    管理系统操作文档
    ├── backend/                  后台交接与开发文档
    └── private/                  本地私密交接资料（Git 忽略）
```

不创建子仓库或 submodule。App、Admin、Node、Develop 作为一个版本提交到外层仓库，便于一次提交追踪接口与客户端的对应关系。目录整理没有执行 git add、commit 或 push，也没有修改 Git 索引或线上部署。

## App 打包与 CI

打开 `Numie-App/Numie.xcodeproj`。Xcode 原来的窗口仍可能指向旧路径，关闭旧工程后重新打开新位置即可。Scheme、target 和源码内部相对路径保持不变。

CI 的打包 / 导出 / 上传脚本可以放在 `Numie-App/ci/`，例如 `archive.sh`、`export.sh`；Fastlane 配置可以放 `Numie-App/fastlane/`。这些文件属于构建输入，应该提交 Git。当前未虚构上传配置，后续接入实际 CI 平台时再添加。

CI 工作目录设为 `Numie-App`，工程参数是 `Numie.xcodeproj`；从仓库根目录调用时，工程参数是 `Numie-App/Numie.xcodeproj`。正式 Archive 不依赖 Numie-Admin、Numie-Node 或开发检查脚本。共享 Scheme 的本地 Run 引用 Numie-Develop/StoreKit 配置，仅影响本地调试，不参与 Archive 和 IPA。

```sh
xcodebuild -project Numie-App/Numie.xcodeproj -scheme Numie \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath Numie-App/build/Numie.xcarchive archive
```

归档 / 导出所需签名证书、provisioning profile、上传用 App Store Connect API Key 通过 CI 的 Secrets 或安全文件注入，不写进仓库。无密钥的 ExportOptions.plist 可以提交。生成的 IPA、xcarchive、dSYM、xcresult、DerivedData，以及 Numie-App/build、artifacts、output 均被忽略；使用 CI Artifacts 或制品存储保存。

如果以后使用 GitHub Actions，入口工作流需放外层 `.github/workflows/`，脚本仍可放 Numie-App/ci。平台要求的根目录 CI 文件不需要移动 .git，也不代表它会被打进 IPA。当前尚未选择 CI 平台，没有新增平台专属工作流。

## Git 忽略与生产数据

node_modules、dist、运行数据库 / 上传数据、.env、私密交接资料、private 目录、证书及私钥均不提交。公开 .env.example / .env.production.example、package-lock.json、App 资源和业务源码需要提交。Numie-Node/private 保留在后台项目内供现有工具读取，但会被 Git 忽略。

生产环境继续使用现有 `/srv/apps/numie/current/backend`、环境配置和数据库；本地目录变动没有迁移或重启线上服务。未来部署任务从 Numie-Node 打包到服务器 backend，从 Numie-Admin/dist 部署管理页面，不上传整个仓库、node_modules 或 private。

## 开发与检查

```sh
python3 Numie-Develop/scripts/verify_native.py
python3 Numie-Develop/scripts/verify_loading.py
npm --prefix Numie-Admin run build
npm --prefix Numie-Node run check
npm --prefix Numie-Node test
```

后端测试默认使用隔离内存数据库；不要为目录验收启用 MYSQL 测试或加载生产私密配置。App 在真机和模拟器仍连接现有线上 API。
