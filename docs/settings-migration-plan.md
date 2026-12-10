# 旧配置表单迁到 Settings 1.0：计划

更新日期：2026-12-10。状态：Countdown、两个天气模板（Weather）、Health Steps Ring（healthCard）、GitHub Repo Stats（repoStats）已迁移，模板版本 2.1.0、运行时 1.7；其余 10 种 kind 留在原生表单，原因见下表。

背景见 [开箱即用的小组件：计划](ready-made-widgets-plan.md) 的 S1：Settings 1.0 让小组件在 `widget.json` 里声明设置，各平台按声明生成表单，脚本用只读的 `$settings` 读取，值存在包自己的存储里，键是 `settings.v1`（`{ "formatVersion": 1, "values": {…} }`，最多 8 KiB）。契约见 [Widget settings](settings-api.md)。

旧办法是 `Shared/ScriptWidgetRuntime/Common/ScriptWidgetRecordStore.swift` 里的 `ScriptWidgetRecordKind`，一共 14 种 kind，每种在 iPhone、iPad、Mac 上有一份手写的 **Records & Configuration** 表单，配置存在 `recordTemplate.config.v1`（`{ "version": 1, "kind": …, "values": {…} }`，最多 4 KiB，Quick Launcher 32 KiB）。包里的 `record-template.json` 写明 kind。Android、Windows、Linux 和 Web Studio 从来没有这些表单：脚本只读这个键，没有原生写入方。

## 原则

- 只迁纯配置、字段能用 Settings 1.0 的八种类型（toggle、choice、text、number、date、color、place、calendar）原样表达的 kind。
- 有记录（每天的打卡、历史、撤销）的 kind 不动：记录不是设置，Records 页的历史、备份和恢复都还要用。
- 凭据不进设置。设置存在普通存储里，脚本能读，所以令牌、密码之类只能留在原生的 Keychain 能力里。迁移的四种 kind 都没有凭据。
- 不丢数据：迁过去的值以外，原来那段文本原样留着。
- 迁移只做一次，可以反复调用；旧数据读不懂就不动它，不猜。

## 14 种 kind

| kind | 模板 | 有记录 | 能否用 Settings 1.0 | 结论 |
| --- | --- | --- | --- | --- |
| `countdown` | Countdown | 否 | 能：`title`→text（≤40），`targetDate`→date，`repeatYearly`→toggle，`accent`→choice | **已迁移** |
| `weather` | Local Weather (Location)、Weather Now (MET Norway) | 否 | 能：`city`+`latitude`+`longitude`→一个 place，`useLocation`→toggle，`unit`→choice | **已迁移** |
| `healthCard` | Health Steps Ring | 否 | 能：`metric`→choice，`stepsGoal`、`energyGoal`→number | **已迁移** |
| `repoStats` | GitHub Repo Stats | 否 | 能：`repository`→text（≤140，格式由脚本检查），`accent`→choice | **已迁移** |
| `photoCard` | Photo Card | 否 | 不能：照片要用原生选择器导入包里（裁剪、去掉位置信息），设置没有照片类型；`photos` 是最多 4 项的有序列表 | 留原生 |
| `launcher` | Quick Launcher | 否 | 不能：1–6 个链接组成的列表，每项有标题、图标、网址或快捷指令名，设置没有列表类型；配置上限 32 KiB，超过设置的 8 KiB | 留原生 |
| `wallpaper` | Wallpaper Match | 否 | 不能：按尺寸和外观裁剪的背景图（最多 10 张），还有包里的 `wallpaper.json` 默认值 | 留原生 |
| `hydration` | Hydration Goal | 是（`hydration.v1`） | 配置（`goal`、`glassML`）能用 number，但有每天的记录 | 留原生 |
| `mood` | Mood Check-in | 是（`mood.v1`） | 配置（`intention`）能用 text，但有记录 | 留原生 |
| `checklist` | Packing Checklist | 是（`checklist.v1`） | 不能：1–8 项不重复的清单，没有列表类型；也有记录 | 留原生 |
| `habitStreak` | Habit Streak Tracker | 是 | 配置能用 text，但有记录 | 留原生 |
| `habitHeatmap` | Habit Heatmap | 是 | 配置（三个名字）能用 text，但有记录 | 留原生 |
| `plantCare` | Plant Care | 是（`plantCare.v1`） | 配置能用 text 和 number，但有记录 | 留原生 |
| `pocketPet` | Pocket Pet | 是（`pocketPet.v1`） | 配置能用 text，但有记录 | 留原生 |

有记录的七种如果以后要把配置那一半挪到 Settings，表单就会分成两处（Settings 和 Records），对用户更乱，所以先不做。照片、列表这三种要等 Settings 有了对应类型（照片、有上限的列表）再单独计划。

## 字段对照

**Countdown**

| 旧字段 | 设置 | 说明 |
| --- | --- | --- |
| `title`（1–40 个 UTF-16 单位，不能空） | `title`，text，`maxLength` 40，默认 "Your next moment" | 设置里空的标题，脚本按默认标题处理 |
| `targetDate`（`""` 或 1970–9999 的日期） | `targetDate`，date，默认 `null` | `""` 不写；1900–2200 以外的日期设置不收，迁移时丢掉（读成没选日期） |
| `repeatYearly`（布尔） | `repeatYearly`，toggle | |
| `accent`（blue、rose、green） | `accent`，choice | |

**Weather**（两个模板共用 `lib/weather.js`）

| 旧字段 | 设置 | 说明 |
| --- | --- | --- |
| `city`（≤60）、`latitude`、`longitude` | `city`，place：`{ name, latitude, longitude }` | 旧脚本在城市名为空时不看坐标，所以名字为空就不写 place |
| `useLocation`（布尔） | `useLocation`，toggle，默认 true | |
| `unit`（c、f） | `unit`，choice | |

城市只是用户选的地点，不是定位权限；包的 `location`、`network` 权限和 `api.met.no` 不变。

**Health Steps Ring**

| 旧字段 | 设置 | 说明 |
| --- | --- | --- |
| `metric`（steps、energy、heart） | `metric`，choice | |
| `stepsGoal`（1–100000 的整数） | `stepsGoal`，number，0–100000，步长 500 | 滑杆从 0 开始，脚本把小数四舍五入，0 当 1 |
| `energyGoal`（1–10000 的整数） | `energyGoal`，number，0–10000，步长 50 | 同上 |

设置里只有目标，没有 HealthKit 读数和授权状态。

**GitHub Repo Stats**

| 旧字段 | 设置 | 说明 |
| --- | --- | --- |
| `repository`（owner/name） | `repository`，text，`maxLength` 140 | 生成的表单不检查格式；脚本去掉首尾空格后照旧检查，不合格就报错让用户改 |
| `accent`（blue、green、rose） | `accent`，choice | |

模板从来不要令牌。私有仓库要等专门的原生凭据能力，不能把令牌放进设置。

## 数据迁移

**谁来迁。** iPhone、iPad、Mac 上是 `ScriptWidgetSettingsMigration`（`ScriptWidgetRecordStore.swift`），Android 上是 `LegacySettingsMigration`（`Android/core/.../pkg/LegacySettingsMigration.kt`），两边规则一样。打开小组件的 Settings 表单、以及 Duplicate 复制设置之前各调用一次。小组件刷新时不迁：在迁移之前，脚本自己会读旧配置（见下面"脚本的回退"），显示的内容一样。

**条件。** 包的 `record-template.json` 写的是上面四种 kind 之一，并且 `widget.json` 声明了 `settings`。还是旧版本（2.0.0，没有 `settings`）的副本不迁，Records & Configuration 也照旧显示。

**步骤**（在包存储的锁里一次写完，要么全写，要么不写）：

1. `recordTemplate.config.v1` 不存在：什么都不做（从没配置过，或已经迁过）。
2. `settings.v1` 已经存在：设置优先。把旧值原样挪到 `recordTemplate.config.v1.migrated`，删掉旧键，不改设置。
3. 旧值不是文本，或者按原生校验器读不懂（不是 JSON、kind 不对、字段多了少了、值越界、超过 4 KiB）：什么都不写，旧值原样留着。表单显示默认值；用户保存设置后，下次打开表单走第 2 步。
4. 否则按上面的对照表换成设置值，再用设置的校验器过一遍（和 `$settings` 读取时一样）：不合格的值丢掉，读成默认值。写入 `settings.v1`，把旧文本存到 `recordTemplate.config.v1.migrated`，删掉 `recordTemplate.config.v1`。

**为什么挪走旧键。** 只要旧键还在，"恢复默认"（删掉 `settings.v1`）之后脚本又会读到旧配置，迁移也会再跑一遍，用户就恢复不了默认。挪到 `.migrated` 之后，迁移只发生一次，旧数据又没丢。

**脚本的回退。** 新的 `main.jsx` 先看 `$storage.keys()` 里有没有 `settings.v1`：有就用 `$settings`；没有而旧键在，就照旧读 `recordTemplate.config.v1`（读不懂时报错，提示到 Settings 里重新保存）；都没有就用 `$settings` 的默认值。之后再叠加小组件参数，参数的写法都没变。这样：

- 刚更新、还没打开过表单的小组件，显示和以前一样；
- 迁移之后、或者用户保存过设置，设置优先；
- Windows、Linux、Web Studio 没有迁移代码也没关系：那里没有原生写入旧键的地方，脚本走默认值或预览里的设置。

**Records & Configuration。** 迁移过的 kind，在声明了 `settings` 的包上不再显示 Records & Configuration（`ScriptWidgetRecordKind.offersRecords(for:)`），只显示 Settings。`record-template.json` 留在包里，用来认出 kind；`Scripts/validate-release.mjs` 要求这四种 kind 的模板声明 `settings` 并且 `minimumRuntimeVersion` 是 1.7，其余 kind 不能声明 `settings`。

**备份。** Record Backup 1 的 `countdown`、`weather`、`healthCard`、`repoStats` 四种 kind 保留，旧备份还能恢复到旧版本的副本里。新版本的包没有 Records 页，所以不能直接恢复；设置值本来就不随包导出。以后如果需要，可以加"把旧备份导入设置"。

**版本。** 五个模板的 `version` 从 2.0.0 改成 2.1.0，`minimumRuntimeVersion` 从 1.3 改成 1.7（Settings 1.0 要求）。更老的 App 会拒绝安装新包，而不是装上后忽略 `settings`。Gallery 的五个种子用 `node Scripts/sync-gallery-templates.mjs --write` 同步。

## 测试

- Apple：`Tests/ScriptWidgetRuntimeTests/RuntimeUnitTests.swift` 的 `SettingsMigrationTests`：只迁一次、恢复默认后不再回来；读不懂的旧值（不是 JSON、假日期、未知颜色、多余字段、错 kind、错版本、二进制值、超长）原样不动；超出设置范围的日期丢掉、旧文本保留；四种 kind 的字段对照；已有设置时只挪开旧值；只有声明了设置的新包才不显示 Records，其余 10 种 kind 照旧。
- Android：`LegacySettingsMigrationTest`（核心 JVM 测试），同样的几组情况，另加设置校验和共用 kernel 一致的检查。
- 共用 JS：`Web/preview-engine/test/settingsMigrationTemplates.test.js`：模板读 `$settings`、没有设置时读旧配置、设置优先于旧配置（包括旧值损坏时）、健康目标取整、仓库名去空格后仍然检查格式。原来四个模板的测试不改也都通过。

测试记录：

2026-12-10，在 Apple silicon Mac 上（iPhone 18 Pro Max 模拟器，iOS 27.2）：

- `xcodebuild test -project iOS/ScriptWidget.xcodeproj -scheme ScriptWidgetRuntimeTests -destination 'id=EFEF9FDF-98E7-4E91-9A16-60F9BB5917A1' -only-testing:ScriptWidgetRuntimeTests/SettingsMigrationTests`：6 个通过。
- `TEST_RUNNER_SCRIPTWIDGET_UPDATE_PARITY=1 … -only-testing:ScriptWidgetRuntimeTests/BrowserPreviewParityTests`：重新生成 `native-trees.json`，变化只有两个天气模板没配置城市时的提示文字，以及记录的运行时版本 1.7→1.10。
- 同一个模拟器上 `RuntimeExecutionTests`、`BrowserPreviewParityTests`、`SettingsMigrationTests`：110 个通过、11 个跳过、0 个失败；`GalleryTests`、`ScriptWidgetRecordStoreTests`、`TemplateInstallationTests`、`WidgetRuntimeRequirementTests`、`PackageListRefreshTests`：51 个通过、2 个跳过、0 个失败。没有跑整套 `ScriptWidgetRuntimeTests`，也没有跑 `./Scripts/release-readiness.sh`。
- `ScriptWidget`（iOS 模拟器）和 `ScriptWidgetMac`（`CODE_SIGNING_ALLOWED=NO`）编译成功；两个 `.pbxproj` 没改，`plutil -lint` 通过。
- `cd Android && ./gradlew :core:testDebugUnitTest :app:testPlayDebugUnitTest :app:testFossDebugUnitTest :app:assembleDebug`：核心 569 个 JVM 测试通过（含新加的 `LegacySettingsMigrationTest` 7 个），两个 flavor 都编译成功；`app` 没有 JVM 测试。（`:app:testDebugUnitTest` 这个名字有两个 flavor，Gradle 认为有歧义，所以分开写。）
- `node Linux/scripts/build-shared-js.mjs` 后 `cd Linux && PKG_CONFIG_PATH=/opt/homebrew/opt/icu4c/lib/pkgconfig cargo test --locked --workspace`：904 个通过、0 个失败、2 个忽略。
- `cd Web/preview-engine && npm test`：236 个通过。`cd Web/studio && npm test`：132 个通过，2 个失败（`materialStudy`、`visualLayout`），原因是这个工作区的 `Editor/editorfe` 没装依赖，找不到 `@codemirror/lang-javascript`，和本次改动无关。
- `node Scripts/sync-gallery-templates.mjs`、`node Scripts/validate-release.mjs`、`node Scripts/validate-doc-links.mjs`：通过。

没做：没有在真机或模拟器上点开表单看迁移结果；没有在 Android 设备或模拟器上跑仪器测试；Windows 没有跑（需要 Windows 11）。
