# App 界面本地化

支持 `es`、`en` 和 `zh-Hans`，未保存语言偏好时默认西班牙语。欢迎页语言按钮、设置 → App 语言均使用同一个自定义底部弹窗。选择立即保存到 App 自身的 UserDefaults 并通知协调器重建界面；已登录状态保留选中的 Tab 并回到设置页。

## 数据边界

`NML()` 只用于开发者编写的界面文字和本地枚举的显示值。用户昵称、简介、地点、活动及群组正文、标签、聊天、评论、通知正文均保留服务端原文。路由、筛选键、性别及举报原因的存储值、接口地址、请求字段和时间传输格式保持原值。没有翻译服务或语言切换网络请求。

源文案作为三份 `Localizable.strings` 的稳定 key，共 1163 条；新增文案须同时补齐三种语言。协议和隐私正文使用独立语言文件。图片不修改。日期选择器及显示格式使用 App 语言，出生日期及活动时间的解析、保存仍使用原有 ISO/Gregorian 逻辑。系统弹窗及 App Store 的系统界面由 iOS/商店管理。

## 布局与验证

- 通用 NMButton 支持两行文案、居中及最低字号比例，表单按钮按内容计算高度。
- Explore 分类名称允许两行，分类栏高度 88pt，避免西班牙语第二行被裁切。
- 设置语言行显示当前语言名称，导航和按钮的 accessibilityIdentifier 保持稳定。
- `python3 Numie-Develop/scripts/verify_localization.py`：目录完整性、格式参数和内容边界检查。
- Debug build/analyze、Release build、原生资源及无定时刷新检查通过。
- 独立模拟器 QA：三种语言 × 320/393pt × 10 个页面，共 60 张截图。验证首次默认语言、切换持久化、重建后的选中 Tab、设置页以及资料原文保留。未捕获到 Auto Layout 约束冲突。

精选截图与结果在 `docs/previews/localization-2026-12-16/`。`scripts/localization_layout_qa.py` 只在 `/tmp/NumieLocalizationQA` 创建临时源代码副本，替换该副本的网络与支付读取为离线数据，安装时须使用独立 Bundle ID `com.numie.qa.localization`；不能将该副本用于发布。正式工程没有 QA 数据、测试入口或测试桩。QA 没有请求生产 API、购买商品或修改线上内容。

新增的 UserDefaults 语言偏好仅用于 App 自身，隐私清单声明了 `NSPrivacyAccessedAPICategoryUserDefaults` / `CA92.1`。参考：[Apple 隐私清单说明](https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest)。

## 首页角标和 TabBar 回归

图标使用固定的 5 组普通态/选中态资源名，不再从本地化标题或 Selected 文案拼接。首页通知按钮保留圆角背景并关闭对子视图的裁剪，角标自身保留圆角、增加数字左右留白并关闭交互，避免截掉数字或拦截按钮点击。

补充了三种语言 × 两种宽度的主 Tab 容器预览。逐一切换 5 个 Tab、检查每个按钮的图标，共 150 次图标非空断言；角标检查 0、1、9、10、99、100、128，其中大于 99 显示 99+。结果与截图在同目录的 `chrome-results.json` 和 `*-tabBar.png`。离线 QA 数据没有进入正式包。
