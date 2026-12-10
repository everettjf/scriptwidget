# 开箱即用的小组件：计划

更新日期：2026-12-10。状态：P0、S1、S2 完成；P1 三批都完成；P2 的三个只读 API 都完成：CPU 和网络（运行时 1.8）、蓝牙电量（运行时 1.9）、音频输出（运行时 1.10）；System Capsule 已用上 CPU 和网络；Mac 宿主切换音频输出的页面和对应小组件还没做。

目标：Gallery 里有一批好看、拿来就能放到桌面的小组件。用户在表单里打几个勾就能用，不碰代码；想改代码的人点一下 Fork，得到一份自己的副本。

参考的是一组 Mac 桌面小组件的截图：深色圆角底板，中间一个胶囊，里面是液面或大号数字。我们按这种风格做自己的设计，不照搬那款产品的具体样式、图标或文案。

## 现状

- **样式**：运行时没有 path 图形，但有 `zstack`、`clip="capsule"`、`rect`、`ellipse`，可以拼出液面和波峰。还没有验证这种画法在 WidgetKit 和共用渲染器（Android、Windows、Linux）上效果是否一致。
- **配置**：已经有原生配置表单（Countdown、Weather、Quick Launcher、Health Card 等），设置存在 `recordTemplate.config.v1`。但每个模板一种 kind，写死在 `ScriptWidgetRecordStore.swift` 的 `ScriptWidgetRecordKind` 里，目前有 14 种。每加一个可配置的小组件，Apple 和 Android 都要各写一份表单，扩不起来。
- **Fork**：Mac 侧边栏有 "Remix (Duplicate)"，Android 有 "Duplicate"，iPhone 和 iPad 没有。
- **数据**：`$system` 只给内存、磁盘、系统信息，不给整机 CPU 和网络流量；没有蓝牙设备电量和音频输出的 API。（CPU 和网络已在运行时 1.8 补上，蓝牙电量在运行时 1.9 补上，音频输出在运行时 1.10 补上，见 P2。）

## 阶段一览

| 阶段 | 内容 | 依赖 |
| --- | --- | --- |
| P0 | 胶囊和液面的视觉原型，五个平台截图对照 | 无 |
| S1 | Settings 1.0：小组件在 `widget.json` 里声明设置项，各平台生成通用表单 | 无，可和 P0 并行 |
| S2 | Fork：表单里的 "Edit Code"，iPhone 和 iPad 补上复制 | S1 |
| P1 | 用现有 API 做 10 个开箱即用的小组件，全部用 Settings 1.0 | P0、S1 |
| P2 | 新增只读宿主 API（CPU 和网络、蓝牙电量、音频输出）和对应小组件 | P1 的样式 |
| P3 | 暂不做或延后的几项，记录原因 | — |

## P0 视觉原型

- [x] 做一个原型包：胶囊、液面（`rect` 加一排相互重叠的 `ellipse` 当波峰）、大号数字加小号单位、深色底板。液面高度由一个 0～1 的数决定。
- [x] 在 iPhone 模拟器、Mac、Web Studio、Android、Windows 和 Linux 的命令行渲染上截图，看是否走样（字体宽度不同，Android、Windows、Linux 用 Inter）。
- [x] 把这套样式写进 [Widget themes](widget-themes.md)，作为后面所有小组件照抄的约定：颜色、圆角、留白、浅色和深色下的写法、accented 渲染模式下的退路。

完成标准：五个平台截图放在一起，液面和波峰都画得出来，没有明显走样。

结果：内置模板 **Liquid Capsule**，对照图和做法在 [Widget themes](widget-themes.md#liquid-capsule-style)。Android、Windows、Linux 用 Inter 字体，数字略宽，其他一致。

## S1 Settings 1.0（声明式设置）

在 `widget.json` 里加 `settings`，用来声明一组设置项：

```json
"settings": [
  { "key": "city",    "type": "place",  "title": "City" },
  { "key": "unit",    "type": "choice", "title": "Unit", "options": ["°C", "°F"], "default": "°C" },
  { "key": "showSky", "type": "toggle", "title": "Animated sky", "default": true },
  { "key": "accent",  "type": "color",  "title": "Accent", "default": "#4FA3FF" }
]
```

脚本用新的全局对象 `$settings` 读取，例如 `$settings.unit`。没设置过的项返回 `default`。

字段类型第一版只做这几种：`toggle`、`choice`、`text`、`number`、`date`、`color`、`place`（选城市，存名字和坐标）、`calendar`（选日历，存日历 ID）。另外支持 `preset`：包里附几套样式预设（如深色胶囊、浅色），用户在表单里选，不用改代码。

契约和安全：

- 加 `settings` 是 Package 2.0 的新增字段。旧版 App 遇到不认识的字段会拒绝加载，这符合"不认识就拒绝"，所以带 `settings` 的包要把 `minimumRuntimeVersion` 提到新的运行时版本。
- 每一项都有边界：键名格式、标题和文本长度、选项个数、数字范围、整体大小（比照现有 4 KiB 的配置上限）。声明不合法就整个包校验失败。
- 设置只是数据，不改变权限和 `networkDomains`。`place` 存的是用户选的城市，不等于定位权限；`calendar` 只在包已声明 `calendar` 权限时可用。
- 存储沿用 `recordTemplate.config.v1` 这条路和现有的有冲突检查的写入，备份恢复用 Record Backup 1 新增一种通用的 `settings` kind。
- 已有的 14 种 kind 先不动；新小组件一律用 Settings 1.0。以后再把 Countdown、Weather 这类纯配置的 kind 逐个迁过来，迁移要单独计划。——已单独计划并完成第一批，见 [旧配置表单迁到 Settings 1.0](settings-migration-plan.md)：Countdown、Weather（两个模板）、Health Card、Repository Stats 已迁移（模板 2.1.0，运行时 1.7，旧配置在 Apple 和 Android 上打开设置时搬一次）；Photo Card、Quick Launcher、Wallpaper Match 和七种有记录的 kind 留在原生表单。

工作项：

- [x] 设计稿：字段类型、边界、存储、备份、版本号，写进 [Package format](package-format.md)。
- [x] `widget.schema.json`、`WidgetPackageManifest` 和 validator，加确定性测试：合法、缺 `default`、未知类型、超长、重复键名、权限不匹配。
- [x] 运行时 `$settings`：Apple（JavaScriptCore）和共用 JS（`Web/preview-engine`，Android、Windows、Linux 共用），加执行测试。
- [x] Web Studio：按声明生成表单，预览时可以改设置。
- [x] iPhone、iPad、Mac 的通用 SwiftUI 表单。
- [x] Android 的通用 Compose 表单。
- [x] Windows 和 Linux 的管理窗口晚一点接入；在那之前这两个平台用默认值运行，并在 [Platform support](platform-support.md) 里写明。
- [x] 编辑器补全 `scriptWidgetAPI.js`、`platformSupport.js`，跑 `npm run docs` 和 `npm run release`。

结果：契约见 [Widget settings](settings-api.md)，运行时版本 1.7。和上面的草稿有三处不同：

- `choice` 的选项写成 `{ "value", "title" }`，标题和存的值分开。
- 值存在包自己的存储里，键是 `settings.v1`（最多 8 KiB），不走 `recordTemplate.config.v1`，所以不需要新的 Record Backup kind；导出包时不带设置值。
- `preset` 没做。样式预设先用一个 `choice` 设置项表达，确有需要再单独加。

## S2 Fork

- [x] 每个设置表单底部放 "Edit Code"：复制一份到"我的小组件"，打开编辑器。
- [x] 复制品是新的身份，不再跟 Gallery 更新；当前设置一起带过去；不继承原安装的动作身份和存储（和现有的重装规则一致）。
- [x] iPhone 和 iPad 补上复制功能；Mac 的 "Remix (Duplicate)" 和 Android 的 "Duplicate" 改成同一套行为和名字。
- [x] 测试：复制后改代码不影响原件，原件更新不影响复制品，设置正确带过去。（已有的复制测试改成新名字后通过；设置带过去是在 iPhone 模拟器和 Android 模拟器上手动验证的，没有自动测试。）

结果：三处都叫 **Duplicate**，副本名字是 "<名字> Copy"（原来 Apple 和 Android 叫 "Remix"）。Apple 两个 App 共用 `ScriptWidgetFork`，Android 用 `forkPackage`。Web Studio 没有改。说明写在 [Widget settings](settings-api.md#edit-code-and-duplicate)。

## P1 用现有 API 做的 10 个小组件

全部是 Gallery 1.0 包，放在 `Gallery/widgets/` 下，用 P0 的样式和 S1 的设置项，权限只声明实际用到的，没有网络时也能显示合理的内容。

| 小组件 | 用到的 API | 设置项示例 | 可参考的现有模板 |
| --- | --- | --- | --- |
| Weather（随天气变化的天空） | `$weather` | 城市、单位、动画天空 | Weather Glance、Weather Display |
| Battery（液面） | `$device.battery` | 颜色、低电量阈值 | Battery & Brightness、Gauge Battery |
| Timer（倒计时、秒表、计圈） | `<date style="timer">`、按钮写 `$storage` | 默认时长、模式 | Pomodoro Focus |
| Countdown（每年重复） | `$storage` | 标题、日期、每年重复、图标 | Countdown、Birthday Countdown |
| Calendar（日历图标样式和本周） | `$calendar` | 选日历、一周从哪天开始 | Month Calendar |
| Events "Now"（带入会按钮） | `$calendar`，从事件的链接或备注取会议地址 | 选日历、显示几条 | Meeting Countdown |
| Clock（含其他城市） | `<date style="time">` | 城市列表、12/24 小时 | World Clock Faces |
| Shortcuts（三个按钮） | `shortcuts://run-shortcut` 链接 | 三个快捷指令名、图标 | Quick Launcher |
| Quick notes（便签） | `$storage`；内容在 App 里写，小组件显示 | 便签文字、颜色 | — |
| System（内存和磁盘） | `$system.memory`、`$device.freeDiskSpace` | 显示哪几项 | Storage Ring、System Insights |

分三批做：

1. Weather、Battery、Timer、Countdown：最能体现液面和胶囊风格。
2. Calendar、Events、Clock、Shortcuts。
3. Quick notes、System。

第一批结果：内置模板和 Gallery 包 **Battery Capsule**、**Countdown Capsule**、**Timer Capsule**、**Weather Capsule**（`Gallery/widgets/*-capsule`），都要求运行时 1.7，支持小号和中号。数字放在半透明的深色小底板上，液面高低都看得清（写进了 [Widget themes](widget-themes.md#liquid-capsule-style)）。Weather 的 `place` 没有默认值，第一次要在设置里选城市；Timer 到点后系统的计时文字会继续走，直到下一次刷新才显示 Done。还没做到的：Mac 上的电量和 iPhone 上的 Start/Reset 按钮没有在真机上试过，Countdown 和 Timer 在原生对照里按"依赖时间"跳过，只有 Web 和 Android 的图。

第二批结果：**Week Capsule**（Calendar：今天的日期和本周七天，液面随一周过去而升高；设置一周从哪天开始和颜色）、**Agenda Capsule**（Events：今天的下一个事件，液面随今天的事件结束而升高；设置一个日历或全部、颜色）、**Clock Capsule**（时间用 `<date style="time">`，液面是今天过去了多少，中号显示第二个城市的时差；设置城市和颜色）、**Shortcuts Capsule**（三个胶囊按钮，各打开 `shortcuts://run-shortcut`；设置三个快捷指令名和颜色）。和草案不同的地方：Week 只用本地日期，不读 `$calendar`，所以不需要权限；Events 没做"入会按钮"，因为 `$calendar.events` 不给事件的链接和备注；Clock 不做 12/24 小时设置，时间格式跟系统走，第二个城市只显示时差，因为 iPhone 上算出来的时间不会自己走；Shortcuts 只在 iPhone、iPad 和 Mac 上能点，其他系统没有快捷指令。原生对照里只比较了 Shortcuts，其余三个按"依赖时间或数据"跳过。

第三批结果：**Note Capsule**（Quick notes：便签文字、标题和颜色都在设置里写，不用另做存储）和 **System Capsule**（液面是存储用了多少，超过 90% 变红；中号可选显示内存、温度状态和开机时长）。和草案不同的地方：`$system.memory()` 只给内存总量、不给用了多少，所以液面用的是存储；便签用一个 `text` 设置（最多 200 字）而不是 `$storage`，因为设置表单本身就是"在 App 里写"。两个都在原生对照里比较过。

每个包的完成标准：

- [ ] validator 通过，Gallery 索引里的字节数和 SHA-256 更新。
- [ ] Web Studio 预览，所有声明的尺寸都截图。
- [ ] iPhone 模拟器和 Mac 上截图；Android、Windows、Linux 渲染一遍。
- [ ] 按 Prettier 格式化，注释写给第一次接触 ScriptWidget 的人。
- [ ] Mac 上 `$device.battery` 和 iOS 上计圈按钮这类依赖设备的部分，在真机上验证过才算完成。

## P2 新增只读宿主 API

每个 API 单独一个 PR，运行时升一个小版本，同步编辑器补全、[Platform support](platform-support.md)、API 文档和执行测试。平台没有对应能力时 `isAvailable()` 返回 `false`，调用返回 `[unsupported_platform]`。

- [x] **CPU 和网络**：`$system.cpuUsage()`、网络吞吐。Mac、Windows、Linux 能实现；iPhone、iPad、Android 如实返回不可用。做好后把 System 小组件补全成 CPU、内存、网络、磁盘四项液面。

  结果：运行时 1.8。`$system.cpuUsage()` 返回整机 CPU 忙碌比例 0…1，`$system.networkThroughput()` 返回 `{ receivedBytesPerSecond, sentBytesPerSecond }`（除回环外所有网卡之和）。宿主在脚本调用时取两次累计计数、间隔约 200 毫秒，一秒内再调用复用结果。Mac 用 `host_statistics` 和 `getifaddrs`，Windows 用 `GetSystemTimes` 和网卡 IP 统计，Linux 读 `/proc/stat` 和 `/proc/net/dev`。iPhone、iPad、Android 调用时抛出 `[unsupported_platform]`。和上面的写法不同的地方：

  - 两个方法是同步的，和 `$system` 其他方法一样，不是 Promise。
  - `$system` 整体到处都有，所以没有 `isAvailable()`；改为 `$system.supports("cpuUsage")` 和 `$system.supports("networkThroughput")`，别的名字一律 `false`。Web 预览按两个方法的模拟数据回答它，模拟成错误就是 `false`。
  - Windows 和 Linux 只在真机上能验证数值；这次只跑了自动测试（见各平台的 testing.md）。
  - System Capsule 1.1.0 用上了这两个方法，和上面"四项液面"的写法不同：一个小组件只有一个胶囊，所以液面在设置里选存储或 CPU（默认存储；系统量不了 CPU 时自动用存储），中号下面多出 CPU 和网络两项，超过四项时排成每行三项。内存仍然只有总量，没有液面。iPhone、iPad、Android 上 `$system.supports()` 为 `false`，显示和 1.0.0 一样。最低运行时升到 1.8。原生对照的 prelude 补了 `supports`（回答 `false`，和 iPhone 一致），对照文件的运行时版本随之更新为 1.10；Gallery 安装测试（Linux、Android）的运行时从 1.7 改成 1.10。
- [x] **蓝牙设备电量**：AirPods 左右耳和充电盒、鼠标、键盘、触控板。Mac 用 IOKit，Android 用蓝牙电量；需要一个新的包权限声明，只返回名称、类型、电量，不返回地址。

  结果：运行时 1.9，新的包权限 `bluetooth`（要求 `minimumRuntimeVersion` 1.9，否则校验报 `bluetooth_runtime`），新的命名空间 `$bluetooth`：`isAvailable()`、`authorizationStatus()`（`authorized`、`unavailable`，没声明权限是 `undeclared`）、`devices()` 返回 `{ status, items }`。每项只有 `name`（最多 64 个字符）、`kind`（`headphones`、`mouse`、`keyboard`、`trackpad`、`other`）、`battery`（`{ level }`，或耳机的 `{ left, right, case }`，都是 0…1）和 `charging`（`true`、`false`、不知道时 `null`），最多 16 项，按名称排序；地址、序列号和其他标识一律不返回。没声明权限拒绝 `[permission_denied]`，平台读不到拒绝 `[unsupported_platform]`。见 [Bluetooth battery levels](bluetooth-api.md)。和上面的写法不同的地方：

  - **AirPods 哪里都读不到。** Mac 上 AirPods 的电量不在 I/O Registry 里，只有私有框架能读，所以 Mac 只列出 Apple 的蓝牙键盘、鼠标、触控板（`AppleDeviceManagementHIDEventService` 的 `BatteryPercent`），读注册表属性不需要新的 entitlement；`charging` 在 Mac 上总是 `null`。这台开发机上没签名读到了键盘和鼠标的电量，签名沙盒里的小组件扩展还没验证。左右耳和充电盒的字段保留在契约里，Web 的示例数据用到了，原生平台目前不会返回。
  - **Android 不用蓝牙电量。** `BluetoothDevice.getBatteryLevel()` 不是公开 API；改用公开的 `InputDevice.getBatteryState()`（API 31），列出报告电量的外接输入设备（蓝牙或 USB 的鼠标、键盘、触控板、手柄），不需要任何 Android 权限，也就不需要 `BLUETOOTH_CONNECT`。耳机不是输入设备，所以不列出。
  - Linux 读 `/sys/class/power_supply` 里 `scope` 为 `Device` 的电池（类型从名称推断），`status` 在 `/sys/class/rfkill` 里所有蓝牙无线电都关掉时为 `off`；BlueZ 把耳机电量放在系统总线上，没有读。Windows 没有给桌面应用读配件电量的公开 API，如实返回不支持。iPhone 和 iPad 同样不支持。
  - 只有包权限这一道门：各平台读配件电量都不需要用户另外授权，所以没有原生设置页的开关。
  - 真机上的 Mac 小组件、Android 和 Linux 的数值都还没验证（见各平台的 testing.md）。电量小组件后来做成了 **Bluetooth Capsule**（运行时 1.9，权限 `bluetooth`）：液面是电量最低的配件，或者设置里写了名字的那一个；低于设置的百分比变红，充电时名字后面加闪电；中号下面列出其余最多三个。iPhone、iPad、Windows 上显示“Not available on this device.”。AirPods 读不到，所以预览图用的是键盘、鼠标、触控板的模拟数据。原生对照的 prelude 把 `$bluetooth` 固定成 iPhone 的行为（读不到）。
- [x] **音频输出**：当前输出设备和音量，只读。切换设备和静音走 Mac 宿主的 Desktop Tools 页面（比照现有的 `scriptwidget://desktop-tools/...`），不让小组件直接改系统设置。

  结果：运行时 1.10，`$system.audioOutput()` 返回 `{ name, kind, volume, muted }`，没有输出设备时返回 `null`。`name` 最多 64 个字符；`kind` 是 `speaker`、`headphones`、`bluetooth`、`usb`、`hdmi`、`airplay`、`other`；`volume` 是 0…1，设备没有可读音量时为 `null`；`muted` 不知道时为 `null`。设备 UID、型号标识、蓝牙地址、USB 序列号一律不返回。见 [Audio output](audio-api.md)。和上面的写法不同的地方：

  - **放在 `$system` 上，不新开 `$audio` 命名空间。** 和运行时 1.8 的 `cpuUsage()` 一样：同步、不需要包权限、用 `$system.supports("audioOutput")` 判断能不能用（1.8、1.9 上它是 `false`）。不加权限的理由：只有设备名、类型、音量和静音，设备名最多和 `$system.hostName()` 一样带出机主名字，没有能跨机器追踪设备的标识。
  - **各平台**：Mac 用 CoreAudio 的默认输出设备（名称、传输类型、内置设备按数据源分扬声器和耳机、虚拟主音量、静音），读这些属性不需要 entitlement，这台 Mac mini 上没签名读到了；签名沙盒里的小组件扩展还没验证。iPhone、iPad 也支持：读 `AVAudioSession.currentRoute` 的第一个输出和 `outputVolume`，从不激活会话，所以不打断正在播放的声音；iOS 没有公开的静音（响铃开关）状态，`muted` 总是 `null`；扩展里从没激活过的会话读到的音量是系统最近一次报告的值，还没在真机的小组件里验证。Android 用公开的 `getAudioDevicesForAttributes`（媒体用途，就是音乐此刻走的设备）加媒体音量和静音，不需要 Android 权限；内置扬声器和耳机孔 Android 用手机型号命名，所以改叫 `Speaker`、`Headphones`。Linux 用 sw-core 已有的受限子进程（和 `busctl` 一样）调 WirePlumber 的 `wpctl inspect` / `wpctl get-volume`，一秒超时；没装 `wpctl` 就不列出；同一块声卡的耳机孔和扬声器分不出来，都算 `speaker`。Windows 用 Core Audio 的默认输出端点（`IMMDeviceEnumerator.GetDefaultAudioEndpoint(eRender, eMultimedia)`）：友好名称、形态（`PKEY_AudioEndpoint_FormFactor`）加枚举器名称分蓝牙和 USB、`IAudioEndpointVolume` 的主音量和静音。`ScriptWidget.Core` 是 AOT 兼容的，所以直接按 COM 虚表调用，不用内置的 COM 互操作；每次在自己的 MTA 线程上读，一秒超时。只在 Mac 上编译、用假读取器测过，还没在 Windows 电脑上跑（见 [Windows 待办](windows/TODO.md)）。
  - **Desktop Tools 切换页面（后续 PR，已完成）。** Mac 宿主新增 Desktop Tools 的 **Output** 页面，链接是 `scriptwidget://desktop-tools/audio-output`：列出能做默认输出的 CoreAudio 设备（名称、类型，不读 UID），切换系统默认输出，调默认设备的音量（虚拟主音量，没有就用主声道或前两个声道）和静音；设备的音量或静音不可设置时滑块、按钮变灰或不显示（HDMI 这类没有音量的显示"固定音量"）。页面可见时监听设备列表、默认设备、音量、静音和数据源变化，离开页面或窗口关闭时移除全部监听。Mac Desktop Tools 模板加了第六个入口（中号以上改成两行三列，避免标签折行）。新模板 **Audio Capsule**：音量作液面，静音时液面变灰，显示设备名和类型，`$system.supports("audioOutput")` 为假或没有输出设备时如实提示，`minimumRuntimeVersion` 1.10，在 Mac 上整个小组件链接到 Output 页面。和原计划不同的地方：
    - **沙盒里能切换。** Mac App 开着 App Sandbox（`ENABLE_APP_SANDBOX`），没有加任何 entitlement；在这台 Mac mini 上用签名（团队证书）的沙盒 Debug 构建实测：切换默认输出（扬声器 → DELL 显示器 → 扬声器）、拖动音量、静音和取消静音都成功，外部改音量时页面跟着变；测完已恢复原来的默认设备、音量 0 和静音。
    - **修了 Desktop Tools 链接本身。** SwiftUI 的 App 生命周期把 `scriptwidget://` 链接交给 WindowGroup（`CalendarAccessPresentationModifier` 的 `onOpenURL` 依赖这一点），`AppDelegate.application(_:open:)` 收到的是空数组，所以之前所有 `scriptwidget://desktop-tools/...` 链接只会多开一个 Studio 窗口、不会打开工具。现在 Studio 场景用 `onOpenURL` 路由 Desktop Tools 链接，并用 `handlesExternalEvents(preferring:allowing:)` 让已开的 Studio 窗口接收链接，不再每次多开窗口。冷启动和已运行两种情况都实测过。
    - 解析链接仍只认精确的 `scriptwidget://desktop-tools/<页面>`，新增的 `audio-output` 加进了 `macos-widget-link-tests.sh` 的正反例；同一个测试还在这台 Mac 上只读地列出设备、检查未知设备上的写入被拒绝、监听能加能删。
    - 解析器的 parity prelude 原来整个替换了 `$system`，没有 `supports`、`audioOutput`，补了固定值（"MacBook Pro Speakers"、一半音量），和 Web Studio 的示例数据一样。
    - Android、Windows、Linux 的渲染只加进了 REVIEWED 列表，这次没有在这些平台上跑；Mac 小组件扩展里点 Audio Capsule 打开页面、真机 iPhone 上的样子都还没验证。
  - **版本号按数字比较。** 1.10 是第一个两位数的次版本号。检查了 Swift（`WidgetRuntimeRequirement`）、JS（`supportsMinimumRuntime`）、Kotlin（`SystemGate.supportsRuntime`、`GalleryInstaller.supports`）、C#（`SystemGate.SupportsRuntime`）、Rust（`supports_runtime`、Gallery 的 `supports`）：都是拆成主、次两个整数比较，没有按字符串或小数比较的地方。各平台都加了 1.10 对 1.9、1.2 的测试。

## P3 暂不做或延后

| 小组件 | 原因 | 退一步的做法 |
| --- | --- | --- |
| File shelf | WidgetKit 不支持往小组件上拖放文件 | 不做 |
| Calculator & converter | 小组件里不能输入 | 显示 App 里的计算历史和汇率；已有 Currency Pulse |
| Quick controls（防休眠、深色模式、隐藏文件、锁屏、屏保） | 沙盒里的小组件不能改系统设置，有几项 App Store 沙盒里也做不到 | 按钮跳到 Mac 宿主页面，只做沙盒允许的几项 |
| App collections | 拿不到其他 App 的图标，打开 App 受限 | SF Symbols 加 URL scheme 的简化版 |
| AI usage（Claude 用量和花费） | 需要 Anthropic 管理员 API 凭据；按安全约定，导入的小组件不能接触密钥 | 先设计用户自己持有的凭据能力（走 `$services`），之后再做 |

## 验证

- 每批跑 `./Scripts/release-readiness.sh`。
- 改到 `Web/preview-engine` 或共用 JS 时，还要跑 Android、Windows、Linux 的测试，并分别记在 [Android 测试记录](android/testing.md)、[Windows 测试记录](windows/testing.md)、[Linux 测试记录](linux/testing.md)。
- 截图在模拟器上拍的就写模拟器，没有在真机上做的不写成已验证。
