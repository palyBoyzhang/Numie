# Numie 直播与视频目录视觉验收

final result: passed

## 范围与证据

目标是用户提供的直播首页截图及 ZIP 原稿；实现保持 Objective-C/UIKit，不创建网页或替换原生导航。最新需求明确将内容改为七条 6–10 秒的授权视频，因此图片、标题、房间数量按新数据展示，标签按最新要求统一显示 Live，不伪造直播状态和在线人数。

- 原图：`docs/previews/live-video-2026-12-08/reference.png`，722×697 像素；左侧设计区域裁取 x=21、y=135、280×562。
- 原生截图：`docs/previews/live-video-2026-12-08/live-home-final.png`，1206×2622 像素，402×874 pt，3×。
- 全视图比较：`docs/previews/live-video-2026-12-08/design-comparison-final.png`。原生截图等比缩至 280 像素宽，裁同高562，左右并排；比较 App 内容，系统状态栏/设备边框不作为误差。
- 重点比较：`docs/previews/live-video-2026-12-08/header-comparison.png`，同一对比图顶部区域放大，核对 Live 标题、下划线标签、分类描边、字号和间距。
- 播放详情：`docs/previews/live-video-2026-12-08/video-playing-final.png`。
- 加载状态：同目录 `home-loading-final.png`、`live-loading.png`。

## 比较历史

1. 原实现为大胶囊标签、空目录，无法呈现原稿的下划线标签、推荐图卡、双列图片和外置标题：P1。已替换为原生 Collection 单元格和分组标题，数据从后台读取。
2. 第一轮截图比较中，顶部偏低、推荐卡偏高、两列卡片偏长、推荐头像与标题间距偏大：P2。证据为 `design-comparison-before.png`。已按相同宽度修正顶部起点、28 pt 标题/17 pt 分组标题、16:9 推荐卡、接近方形的双列图片、自适应标题高度及推荐作者位置。
3. 最终同尺度对比显示：顶部标签与分类栏、推荐卡起止位置、分组层级和两列内容密度接近原稿。房主头像和真实视频首帧已加载，第二排在同等高度开始出现。无待修 P0/P1/P2。

## 五项核对

- 字体：系统字体，标题/正文/小标签粗细层级与原稿一致；小卡标题在图片外，最多两行。
- 布局：18 pt 侧边距、双列12 pt间隙；卡片可复用，图片起手滚动正常；顶部筛选保持可操作。
- 色彩：白底、深色标题、玫红强调、细描边与黑色选中分类。原稿下划线渐变的轻微差异记为 P3。
- 图片：七条后台视频的最终第0帧，无新增本地假数据；原型照片按最新视频需求替换。没有伪造封面/在线人数。
- 文案：App 全英文；VIDEO 与 Discover rooms 如实表示预录内容。管理系统中文。

## 功能验证与限制

大屏/小屏 UI 测试均通过：直播默认与 Books 分类、分类加载、原生解码播放、返回、图片起手滑动；首页活动分类加载、更多按钮新位置、举报路由、屏蔽落库及横纵滑动回归通过。47 条原生路由校验通过。

后端回归46通过、22项环境限定跳过；真实 MySQL 房间管理通过；视频详情、GET/HEAD/Range、206/416、预告封面及下架访问测试通过。正常后台七条视频与封面逐一验证。

本次视觉通过结论针对原生页面。管理端完成 TypeScript/Vite 构建与接口验证；浏览器工具连续超时，未声称完成管理页面的浏览器视觉验收。

## 最新交互与适配验收

- 全屏房间参考用户提供的第二张直播详情图，保留房主/返回/弹幕输入；AVPlayerLayer铺满、AVPlayerLooper循环，无播放/暂停/进度条、点赞或礼物。顶部徽标固定48pt，房主胶囊190pt，短弹幕从输入框上方排起。
- 共享重试组件在 Table/Collection 背景、自然高度表单、整页四种尺寸中通过：高度44–90pt、宽度至少140pt、不越界、长文案不重叠、回调正常。大/小屏均通过。
- 蒙版改为贴合图片的UIView；三轮Home/Live切换后尺寸稳定，截图无斜切变形。证据在 `docs/previews/live-loop-retry-2026-12-08/*cover-before.png` 与 `*cover-after.png`。
- Live主目录仅首次进入/筛选/下拉加载，返回与Tab切换用缓存；主屏及小屏的缓存返回断言通过。房间弹幕进入/发送/手动重试加载，无轮询；旧GET不能覆盖刚发送结果。
- 大屏全屏循环超过10秒、弹幕发送、退出重进后读取均通过。最终截图为同目录 `final-live-room.png`；小屏紧凑头部和缓存截图为 `small-final-header.png` / `small-final-cached-return.png`。
- 正常后台弹幕路径已验证200；数据库升级schema19保留现有业务数据。后端回归47通过、23项环境限定跳过；真实MySQL弹幕幂等/限流/屏蔽/后台隐藏恢复通过。

final result: passed

## Live room options — December 8, 2026

- Featured and grid covers share a 44pt top-right more button and the native Numie action sheet. VoiceOver provides a Room options custom action on each room cell.
- Report room opens the native report composer, stores the room ID with entity type live, and displays as 直播房间 in the management system. Unavailable and blocked targets are rejected by the server.
- Block host reuses the account block API, removes the host’s cached rooms immediately, filters pending feed responses, and returns from a blocked room without a feed refresh.
- The full-screen player includes an English community reminder above the composer; no polling was added.
- Four curated English messages each were inserted into existing rooms 1–3, with deterministic identifiers and administrator audit entries. Repeat import added zero records; running API returned all 12 records with existing author names and avatars.
- Native build, backend suite (47 pass / 23 conditional skips), real MySQL room comments/report tests, admin build, native-only and loading checks passed. Main-screen and iPhone SE UI tests passed and cover both card menus, native report navigation, detail menu, guideline and blocked cache removal.
- Screenshots: docs/previews/live-options-2026-12-08/.

## Unified moderation sheets — December 8, 2026

- Person cards and profile options share NMPersonOptionsPresenter and the same NMActionSheet component used by Home and Live. Card more is at the upper left with a 44pt touch target; the existing friendship control remains upper right.
- Profile, group, event, comment/photo options, report reasons and user/group block confirmations use Numie bottom sheets. The group owner dissolve flow uses the same sheet while retaining its explicit irreversible-action confirmation. Existing report/block APIs and management data are preserved.
- User blocks remove the matching discovery and connection records immediately after success; cancelled discovery responses cannot put the person back. Returning from report composition retains the discovery list, while profile changes still trigger an event-driven refresh.
- Sheet geometry is resolved before installing the entrance transform. Only interrupted animations capture presentation-layer values; opening a modal cancels tracking on the originating control.
- Native build, native-only bundle check, no-polling/loading check and diff whitespace check passed. UI checks cover person-card reporting/reasons/blocking, profile friendship removal/blocking, group report/block/unblock and a small-screen card flow. Screenshots are in docs/previews/unified-moderation-2026-12-08/.

- Final shared-sheet regression: Live featured/grid options, detail reporting and host block passed after the entrance animation fix.

## Explore fidelity and category feedback — December 8, 2026

Final result: passed for the requested native layout and category-loading scope.

- Reference: the supplied 13:40 screenshot’s left design viewport, cross-checked with the original ZIP’s Explore CSS and existing category assets. Native main-screen and iPhone SE captures were inspected. The final direct comparison is docs/previews/explore-2026-12-08/comparison-final.png (source left, native right, normalized content width). Event names, cities, dates and attendance vary with the actual test data; missing distance/rating fields are not fabricated.
- Restored compact heading/search/filter spacing, whole-tile gradient category selection with the original illustrated icons, compact date segments, full Social Activities label, event typography/date formatting, original-sized covers and circular share/save actions. First comparison found hidden action glyphs and oversized category backgrounds; final capture confirms their fixes. Native 44pt hit areas are retained.
- Switching date, category or event/group scope shows the shared page animation in the result row while keeping filter controls interactive. Refresh is event driven, coalesces in-flight bootstrap requests, and uses a generation guard so the latest selection wins. No polling or artificial loading delay was added.
- Bootstrap event records now include up to three actual attendee avatar previews, batched in one query and excluded when discussion visibility is locked or the attendee is blocked/moderated. No schema change or new fixture data was applied to the normal database.
- Validation: native build and native-only bundle check; no-polling/loading check; backend suite 47 passed with 23 conditional skips; explicit SQLite and real MySQL preview privacy checks; Explore search/filter/favorite regression; main-screen loading/empty-state test and SE full category/date/rapid-switch test passed. Latest normal simulator and local backend updated.

## Explore pinned navigation, moderation and metadata — December 8, 2026

- Explore title/subtitle/location now sit outside the table and remain fixed while search, filters and lists scroll below. The existing native table and cancellable control touches are retained.
- Event cards have a More action immediately to the right of the heart. Group cards have an independently accessible 44pt More control with a 28pt visible icon at the upper-right cover corner. Both use the Home-style NMActionSheet and existing report/block APIs; owned groups offer dissolve with explicit confirmation. Blocking updates the shared snapshot and removes corresponding list content.
- Metadata now shows a pin with Unknown until geographic distance is available, and a heart with actual favoriteCount. The backend counts unique active accounts in favorites, excluding banned/deleted accounts; repeated PUT stays at one and DELETE reduces the count. Aggregate counts are preserved in private-event summary views without exposing attendee identities. No database schema or normal user data was changed.
- Native build, no-H5/no-polling checks, backend suite (47 passed / 23 conditional skips), real MySQL favorite/privacy checks passed. Main and SE UI tests verify pinned navigation, More position, native report composition, event blocking and group block confirmation with backend state. A separate UI regression clicks Save and verifies the visible count becomes 1 while search/filter/favorite flows remain functional.
- Latest evidence is in docs/previews/explore-nav-options-2026-12-08/. Normal local API and simulator updated; isolated test data was kept separate.

## Event detail continuous layout — December 8, 2026

Final result: passed for the requested native event-detail layout and existing flow integration.

- Compared against all three supplied event-detail screenshots. The initial comparison found segmented content, a fixed booking footer and absent inline photo/comment/recommendation sections. The page now follows the continuous design, with registration/save under the title, compact group identity, date/time/location, attendee avatars and roles, expandable introduction, a two-column photo grid with native upload, comment cards and same-group upcoming events. Fixed native navigation and original media paths remain intact.
- Main/SE captures are in docs/previews/event-detail-2026-12-08/. final-comparison.png pairs the reference with the updated main viewport. Fixture photos/dates/city/counts vary from the source; device safe areas are provided by iOS. Earlier text clipping in related-event rows was fixed by preserving the text column’s natural height and removing the clear row button’s corner clipping. upcoming-final-unclipped.png verifies the correction. The comment entry now matches the avatar/placeholder/send-icon composition.
- Comment likes are persisted in schema 20’s event_comment_likes table, with unique per-user state, explicit unlike, permission checks, rate limiting, blocks/moderation filtering, export and account-deletion cleanup. Both isolated SQLite and real MySQL tests verify persistence, duplicate requests, author blocks, hidden comments and cascading cleanup. Both normal and test databases migrated successfully; existing normal business data was preserved.
- Reply opens a focused native composer with the mention prefix and the cursor at the end; the prefix alone cannot be posted. Photos use the existing native media permission/picker/upload and organizer/registered-attendee checks. Booking, waitlist, ticket, owner management and private-group guards are retained. Time ranges use the actual event time zone and its DST abbreviation.
- Verification: native build, native-only bundle audit, no-polling/loading checks, full backend suite (47 pass / 23 conditional skips), real MySQL content/likes flow, main and SE full-detail interaction tests, actual photo publication/report regression, and final SE unclipped-related-row test passed. A later main simulator rerun stalled before test execution and was stopped; final cosmetic corrections were verified on SE and in the generic simulator build. Normal app/API updated. Isolated visual fixtures were never applied to the normal database.


## 活动与群组创建还原 — 2026-12-09

目标：用户提供的新建活动起始页和编辑页截图，以及 ZIP 原型中的群组五步创建。核对的是 App 内容，系统状态栏、键盘和设备边框由 iOS 提供。

- 已在 Device Hub 的 iPhone 18 Pro / iOS 27.2 观察实际原生画面，非仅构建检查。
- 活动起始页：标题、黑色起始卡、两个续接卡、费用提示；数量使用账号真实草稿和本人活动，未照抄原型数字。
- 活动编辑：固定导航关闭/确认，费用横幅，渐变虚线空封面，白底描边输入，Start/End 分组，群组行、地点上下两行、介绍与主题、后续设置。
- 从头创建不再继承已有草稿；继续草稿回填完整日期和信息；复制只使用本人活动，并清空日期重新确认。均未点击发布或保存。
- 群组：城市、三项主题、五字符名称、五十字符介绍、封面预览，五段进度和渐变底部按钮。返回步骤保留内容；选择封面回填；费用确认取消后仍保留内容。
- 从活动表单的按钮行起手拖动，列表正常滚动。无新增数据轮询。
- 没有创建线上活动、群组，没有保存验收输入或扣币。验收输入仅保留于本地内存，重启后清除。
- 当前后台提供一份活动草稿；入口真实显示 1，不伪装成设计原型中的 2。
- 原型中的金币报名开关仍遵循上一批待确认的支付范围；本批未变更收费规则。

本批核心视觉与路径检查通过。P3：起始卡的数量徽标靠右排列，未逐像素匹配原型中紧挨标题的排法。

final result: passed
