# Hackintosh (i5-13600K + B760M + RTX 2070) 排错记录与防复发指南

> 本文件根据 2026-12-12 至 2026-12-13 的完整对话（97 轮）整理，覆盖此前只有 7 个节点的旧版；此后每次实机实验都继续往本文件追加（见第 7 节实验台账），防止重复实验。
> 旧版 7 节点与本版的对应关系见附录 A。阅读时请注意每条记录的「证据等级」，不要把推测当结论重复尝试。动手做新实验前，先查第 7 节台账里是否已经做过同一个变量组合。

## 证据等级说明

- ✅ **已验证**：有日志原文/截图显示，且后续启动确实越过该卡点。
- 🟡 **相关性证据**：改动后确实越过卡点，但同时改了多项，无法确定是哪一项起效。
- 🔍 **仅推测**：对话中 AI 的推断，未被后续日志或结果验证。
- ❌ **已被推翻**：后续日志证明该归因或建议错误，**不要再试**（汇总见第 4 节）。

## 时间标注说明

- 带具体时刻的记录来自日志本身的 `Boot timestamp` 或日志文件名，均来自对话中贴出的 OpenCore 日志：
  - `2026.12.13 00:32:01` 启动（第 46 轮日志）、`10:14:22`（第 49 轮）、`10:35:22`（第 52 轮）、`10:58:43`（第 58 轮）、`11:12:03`（第 62 轮）、`11:16:33`（第 64 轮）
  - 日志文件 `opencore-2026-12-13-120215`、`opencore-2026-12-13-121021`、`opencore-2026-12-13-142056`
- 只有截图、无日志时钟的事件按对话轮次和日期（2026-12-12 晚 / 2026-12-13）标注，不编造精确时刻。

---

## 0. 双系统同步顺序（⭐ 固定位置：每次切换 macOS/Windows 后先看这里，再动手）

> 本节是唯一的同步规程入口，第 5 节铁律只引用不复述。**在哪个系统改的，就在哪个系统按本节完成同步并登记，再切系统。**

### 0.1 先认盘（认卷标+容量，不认盘符）

| 副本 | macOS 路径 | Windows 路径 | 认盘特征 |
|---|---|---|---|
| U 盘 1401 | `/Volumes/1401/EFI` | `F:\EFI`（盘符可能变） | Kingston 124GB FAT，根目录有 `opencore-*.txt` 日志、`NullMoth\` |
| new disk | `/Volumes/new disk/EFI` | `E:\EFI`（盘符可能变） | 400GB NTFS 数据卷，卷标 `new disk`；macOS 下 NTFS 只读、不能在此侧回写 |
| 硬盘 ESP（200MB） | `disk0s1` 挂载后 `EFI/` | 磁盘管理中 200MB EFI 系统分区（一般无盘符） | 含 `EFI/Microsoft`、`EFI/BOOT`；同步 OC 时**只增 `OC`、替换 `BOOT\BOOTx64.efi`，绝不删/覆盖 `Microsoft`**（铁律 8） |

### 0.2 同步顺序（每次改动照此执行，不可跳步）

1. **定源头**：以台账最新 EXP 编号对应的那份为源（看第 6/7 节），单向覆盖，禁止双向合并编辑。若两份 `config.plist`/`hackintosh.md` 字节数或哈希不一致，先停手核对来源（EXP 编号+时间+哈希），备份较旧一份后再覆盖，**禁止盲目互拷**。
2. **先备份目标**：覆盖前把目标侧旧版改名备份（如 `config.plist.bakup_<实验编号>_<状态>_done`、`hackintosh.md.bakup_before_<事项>`），并核对备份大小/哈希与覆盖前一致。
3. **先同步文档，后同步配置**：`hackintosh.md` 无启动风险，验证前即可同步；`config.plist` 分两阶段——实验验证中只写**当前实际引导的那一份**，验证通过后才双分区（1401 + new disk，ESP 按 0.1 注）扩散。
4. **同步后校验**：两边比对字节数 + SHA256（macOS：`shasum -a 256`；Windows：`certutil -hashfile <文件> SHA256`）；`config.plist` 另在 macOS 侧跑 `plutil -lint` 并抽查关键项（`boot-args`、`Resolution`、本次实验变量）两边一致。
5. **登记**：在第 7 节台账该 EXP 行或第 6 节回填中写清——同步时间、方向（哪侧→哪侧）、同步了哪些文件、哪些**没**同步及原因。没登记的同步视为没发生。
6. **回滚也走同一顺序**：用目标侧备份覆盖回源头侧，校验哈希后再启动验证；禁止直接删备份。
7. **启动外观/日志默认规则（2026-12-17 用户定版，长期有效）**：**U 盘 1401 与 new disk（E:）的主 config 默认「跑码 + 输出 log」**——boot-args 以 `-v` 开头、`Misc→Debug→Target=67`（0x43：含上屏位 0x02 与文件落盘位 0x40）、`AppleDebug=true`、`ApplePanic=true`，每次启动显示内核跑码并在启动卷根目录写 `opencore-*.txt`。**硬盘 ESP 的 config 默认「不跑码、不输出 log」**——由当期主 config 生成无日志变体：boot-args 删除 `-v`、`Misc→Debug→Target=1`（不上屏不落盘）、`AppleDebug=false`、`ApplePanic=true` 保留（仅内核 panic 时落一份诊断，非日常日志）；变体固定存 `F:\NullMoth\esp-config-no-log.plist`，主 config 每次变更都必须按同样三处差异重新生成并把新哈希登记进本 md，同步时 ESP 最终只认该变体（0.4 顺序的最后一步覆盖）。任何静默/跑码实验仅限用户另行明确批准的临时单变量，结束即恢复本规则。

### 0.3 当前待同步快照（历史：2026-12-17 晚三方同步；最新到 2026-12-26 03:42 flip256 测试，见首条）

- ✅ **2026-12-26 03:42:43 重启验证（256MB zero-copy flip opt-in `-nvrmflip256`，保留并运行中）**：仅 ESP 安装测试版 NVRM（`build/pkgroot-phase3c12-lease-default-flip256`，源码 `dev/bar1-v341-flip256` @ `9a9baed`，代码 `78ff003`；仅替换 NVRM 为 `1792017c6afc239cb922e082d702493502436d8188586a9cf2ae11cbfdb0ac6d` 17,397,216 B，UUID `6CB0933C-D42B-3AF8-B61E-ED7A3DA4C428`；NVRMFB/NVAccel/插件未变；安装备份 `/Library/NullMoth/backup-20261226-033858.BWW8qn`）。ESP config 追加 `-nvrmflip256`：**65107 B / SHA256 `05569e4bf581e137353e89c4a58d26d62710929aa5b31a1d3e4c1aa039bdc8f0`**（原 65094 B/`67d4d77b…8ffa50f` 备份 `build/flip256-test/esp-config-before-flip256-20261226-034034.plist`；2026-12-26 04:20 同步 U 盘：本地归档 main config 与 USB 1401 EFI config 也已追加 `-nvrmflip256` → 65110 B / `4a8502de73d32e9fc99537c4d4537f0d79cf3eae5c340c032f4a75dbdef2fdc7`，原 65097 B/`ff5c5399…a48c93` 备份为 `EFI/OC/config.plist.bakup_before_flip256_20261226`（恢复即无参数 copy path 兜底）；E: config 仍 65097B 待 Windows 同步；U 盘测试包 `custom-builds/pkgroot-phase3c12-lease-default-flip256.tar.gz` 189,893,233 B / `a412e60e…ba02`）。验证：`auto-go: -nvrmflip256 set ...`、`nvrm-flip="on"`、`debug.nvaccel_iop_flip=1`、`debug.nvaccel_iop_flips` 8 分钟 19,875 次；`iop_fail`/`flip_refused`/`async_refused`/`surface_gpu_timeouts`/`flip_latch_timeouts`/`flip_latch_late`/`vram_refused_*` 全 0；`bootguard.log` 03:43:37 good、无新 panic。对比：IINA copy path stdev 7.55ms/p95 26.76ms/>25ms 17.4% → boot-flip 60.06 presents/s、stdev 2.14ms、p95 18.62ms、>25ms 0.29%、0 missed/skipped；抖音 boot-flip 0 missed/skipped/timeouts，用户确认撕裂消失且更流畅。完整数据 `reports/iop-pacing/COMPARISON-FLIP-20261226.md`（归档副本 `tools/flip256-test/`）。**回滚**：`sudo bash "/Users/will/Applications/NullMoth ARM/build/flip256-test/disable-flip256-bootarg.sh"` 后重启即回 copy path；完整恢复旧驱动用 `uninstall.sh /Library/NullMoth/backup-20261226-033858.BWW8qn` 或重装 `build/pkgroot-phase3c12-lease-default`；详见 `tools/flip256-test/ROLLBACK.txt`。
- ✅ **2026-12-26 04:15 合并 main**：用户决定停止继续测试并保留改动；driver 仓库 `main` fast-forward `52141c5→9a9baed`（`dev/bar1-v341-flip256`：`78ff003` 代码+测试、`9a9baed` 分支 README），再 README 文档提交 **`ab58c27`**（`docs: record -nvrmflip256 merged into main`），已 push `origin main`（`52141c5..ab58c27`，`origin/main=ab58c27`）；`main` 现为 lease-default + opt-in `-nvrmflip256`（不传 boot-arg 仍 copy path），`dev/bar1-v341-flip256` 保留 @ `9a9baed`；EFI 归档与 U 盘文档同步。
- ✅ **2026-12-26 01:01 部署 / 01:21 重启验证 PASS（方案 B WiFi 驱动升级；ESP + 本地归档 + 1401 U盘已同步，E: 待 Windows 同步）**：ESP `/dev/disk0s1` 的 `ForbiddenItlwm.kext` 0.7.0-beta.4 → **0.8.0-alpha.2**（`e3837702…813f3`）、`BTLEAdvFixup.kext` 0.9.13 → **0.9.15**（`a0a3a495…dc2e`），已校验哈希并自动卸载；`config.plist` 未改（仍 65094B/`67d4d77b…8ffa50f`，无日志变体）、未动 `EFI/Microsoft`/`BOOT`、未 Reset NVRAM。用户级 `com.will.wifi-autofix` LaunchAgent 已 bootout 并把 plist 改名 `.disabled`（下次开机为无脚本测试）；新增只读诊断 `wifi-boot-check.sh`。**已于 01:21:15 重启验证 PASS（见下方条）；本地归档已同步新版 kext（旧版保留 `.bak_*`）并 commit/push，1401 U盘 EFI/文档/回滚 kit 已同步；E: 在 macOS 下 NTFS 只读仍为旧版，待 Windows 同步**；回滚步骤见 HW-02 条末「2026-12-26 方案 B 升级」与 `tools/wifi-alpha2-rollback/ROLLBACK.txt`、`stage/ROLLBACK.txt`。

- ⏳ **最新状态（2026-12-17 23:40 CST，Windows 侧）**：配置三方一致结论不变——F/E 主版 **65097B / `FF5C5399…A48C93`**、ESP 无日志变体 **65094B / `67D4D77B…8FFA50F`**（ESP 盘上 23:22 复核仍为变体、Target=1、boot-args 无 `-v`；`bootx64.efi`/`OpenCore.efi` 哈希与 F: 逐字一致；`Microsoft` 未动，ESP 剩余 98.6MB、根目录 0 份日志）。**未决事项**：① 12-17 23:05 拔盘从 ESP 启动时日志显示加载了 65097 主版（`-v`/Target=67，详见文末“ESP 无日志变体启动对不上”节；判为启动窗口内被额外整包拷贝覆盖后又被换回，已删该日志并存证）；② 拔盘后 F12 菜单丢失 OpenCore 入口，23:40 已用 `bcdedit /copy {bootmgr}` 恢复到 `\EFI\OC\OpenCore.efi`（新 GUID `{3fdb0820-…}`，`{fwbootmgr}` 顺序 Windows → OpenCore，日志 `E:\Mac\esp-bootcheck.log`/`esp-bootfix.log`）；③ **待用户 F12 验收新 “OpenCore” 入口或内置盘 UEFI OS**：进 OC 选择器、只显 Logo/进度条不跑码、登录成功、ESP 根目录不新增 `opencore-*.txt`——若仍跑码，先挂载复核 S: config 哈希仍为 `67D4D77B…` 并保留新日志再查；④ 本 md 最新段（ESP 异常 + bcdedit 恢复）仅写于 E: 仓库并已推送（`master=85e47fb`），**U 盘 1401 插回后以 E: 为源同步 F:**。下方各条为历史记录。
- ✅ **2026-12-26 01:21:15 CST 重启验证（ForbiddenItlwm 0.8.0-alpha.2 + BTLEAdvFixup 0.9.15）PASS**：`wifi-boot-check.sh` 报告 `reports/wifi-boot-check/20261226-012230/` 9/9 通过 — `kmutil` 加载 `ForbiddenItlwm (0.8.0)`/`BTLEAdvFixup (0.9.15)`，`ItlwmAWDLInterfaceBuild=forbidden-0.8.0-alpha.2`、`BuildCheck=verified`、`ItlwmStartResult=started`、`ItlwmFirmwareStartFailures/Error` 无记录（无启动失败）、`ItlwmScanStats req=3 ok=3 busy=0/0/0/0`；airportd 01:21:18.642 发现 en1（开机 +3.6s）、01:21:28.787 成功关联（+13.8s），`driver not available`=0、auto-join 错误=0；LinkQuality=100、IPv4 192.168.8.25、网关 192.168.8.2 ping 0% 丢包；`wifi-autofix` 未加载/无进程（无脚本自动连上）；蓝牙 On 且 MINISO-Q1 已连接；无新 Kernel panic，`bootguard.log` 01:22:05 good。详见 `DEBUG.md` DEV-0130 与 `hackintosh.md` HW-02 条末。
- ✅ **2026-12-17 08:26 CPU-02 默认拓扑模式：已同步 E: 与 ESP（2026-12-17 晚 Windows 侧执行）**：1401 主 config 在 CPU 拓扑栈（CpuTopologyRebuild + 三条 HT 补丁仍 Enabled）基础上删除了 boot-args 的 `ctrsmt=full` 一个词（CPU-02 默认模式测试）→ **65097B / SHA256 `ff5c53995fc521c5d55375fd22619467661c704bcf3619790b3a9a3099a48c93`**；ESP 无日志变体已按 0.2 第 7 条重新生成 → **65094B / SHA256 `67d4d77b2f0a34ff26767dfb61cd96020a734153a4bcd06a620c7c4bd8ffa50f`**（仅去 `-v`、Target=1、AppleDebug=false）。E: 现仍为 65101B/`04a476c2…`（无拓扑栈旧版）、ESP 实盘仍为 65098B/`463a39cb…`（旧变体）；本 md 也仅 F 改了。Windows 待同步：md F→E:、`robocopy F:\EFI\OC → E:\EFI\OC`、**最后**用新变体覆盖 ESP config（→ 65094B/`67d4d77b…`），校验 F/E/S 三处后把本行改 ✅ 并回填日期。下方已同步/历史记录仅作历史。 **✅ 2026-12-17 晚执行记录**：E: 旧版备份 `config.plist.bakup_before_cpu_topology_sync_20261217`（65101B/`04A476C2…`）与 `hackintosh.md.bakup_before_cpu_topology_sync_20261217`（196547B，哈希与覆盖前一致）；md F→E: 覆盖、robocopy OC→E: 退出码 3；E: 实盘 config 变 65097B/`FF5C5399…`。ESP 管理员脚本（`E:\esp-sync-cpu.log`，前置哈希校验通过）：旧变体 65098B/`463A39CB…` 先备份为 `config.plist.bakup_before_topology_restore_20261217` → robocopy 整包 → `BOOTx64.efi` → **最后覆盖新变体**；校验 F/E=`FF5C5399…A48C93`、S:=`67D4D77B…8FFA50F`（65094B），`Microsoft` 未动，S 剩余 98.3MB。**另发现并清理**：ESP 根目录有 1 份 12-16 16:05 旧日志 `opencore-2026-12-16-160549.txt`（`Loaded configuration of 65098 bytes`，时间早于 12-17 00:03 的变体同步，属当时 ESP 曾用静默主版 Target=65 启动的遗留，不构成对 Target=1 不落盘的否证），按用户“ESP 日志全清”要求删除（`E:\esp-clean2.log`，删后根目录 0 份、剩余 98.6MB）。U 盘 12-17 已有 3 份新日志（`122315`/`133442`/`143150`，分别 65101B/65109B/65097B），1401 跑码主版已实测。剩余：ESP 新变体拔盘验收（静默观感 + 根目录不新增日志）。

- ✅ **2026-12-17 已同步到 E:（Windows 侧；ESP 变体已合规未动）**：1401 主 config 已按 0.2 第 7 条恢复为「跑码+log」**65101B / SHA256 `04a476c2088e793acf8589d6e79dd36e2ca22fc259c7974ff3655f97e2268533`**（= GPU-3 跑码基线逐字一致：Target=67、boot-args 带 `-v`）；`F:\NullMoth\esp-config-no-log.plist` 已重新生成为 ESP「不跑码+不落盘」变体 **65098B / SHA256 `463a39cb5f67d6b2427a551a7534b96edfbe3d353d87481c34ba59763d9512a8`**（只比主版少 `-v`、Target=67→1、AppleDebug true→false；ApplePanic=true 保留）；lint 通过。**ESP 上次同步写入的 65098B/`463A39CB…` 无日志变体与本日按新主版重新生成的变体哈希逐字相同，已符合新规则，无需改动**（可在 Windows 挂载复核 S: config 哈希仍为 `463A39CB…`）。**当前仅 E: 与 md 副本待同步**：E: config 现仍为 65098B/`ccbf5d62…159ac`（旧静默版）、E: 的 md 仍是改动前版本（本 md 仅在 F 改了）；Windows 侧只需把 md F→E: 覆盖、并把 `F:\EFI\OC` 整包 robocopy 到 `E:\EFI\OC`（使 E: config 变为 65101B/`04A476C2…`，**不需要**再往 ESP 覆盖任何东西、也不要改 S: config），校验 E:/F: 均为 `04a476c2…` 后把本行改 ✅ 并回填日期。下方 2026-12-16「静默主版」清单为历史记录，其旧哈希已被本行取代。 **✅ 2026-12-17 晚执行记录**：E: 旧版已备份 `config.plist.bakup_before_verbose_rule_20261217`（65098B/`CCBF5D62…`）与 `hackintosh.md.bakup_before_verbose_rule_20261217`（哈希与覆盖前一致）；md F→E: 覆盖、`robocopy F:\EFI\OC → E:\EFI\OC` 退出码 3（新增 2 个文件=新备份）；校验 F/E config 均为 65101B/`04A476C2…2268533`、md 两边同哈希；ESP 未触碰（S: 未挂载）。注：U 盘根目录 12-17 无新 OC 日志，65101B 跑码主版尚未实机启动验证；ESP 拔盘验收待做。

- ✅ **1401 → new disk (E:) 已同步（2026-12-15，Windows 侧执行）**：同步前已备份 E: 旧版 `E:\EFI\OC\config.plist.bakup_before_sync_20261215`（64138B/`C97103B0…6FA7A`，EXP-16 版）与 `E:\EFI\hackintosh.md.bakup_before_sync_20261215`（101413B），备份哈希与覆盖前一致；同步文件：`hackintosh.md` + `EFI\OC` 整包（robocopy，只增改不删 E: 独有旧备份，含新版蓝牙三件/ForbiddenItlwm/BTLEAdvFixup）；校验：两边 config 64639B/`4A811BFA…15F5CBA7E`、md 两边哈希一致、XML 通过、Resolution=1920x1080、ResizeAppleGpuBars=-1、boot-args 尾 `-btlfxallowanyaddr -btleadv`。
- ✅ **ESP（200MB）已同步（2026-12-15）**：管理员脚本执行（日志 `E:\esp-sync.log`）——ESP 原无 `OC\config.plist`（无旧版可备份，`Microsoft` 未动）；同步 `OC` 整包 141 文件 64.24MB + `BOOT\BOOTx64.efi`；同步后校验 F:/E:/S: 三处 config 均为 64639B/`4A811BFA…15F5CBA7E`，已卸载 `S:`。✅ **拔 U 盘验收已通过（2026-12-15）**：拔 1401 后从 ESP 入口进 OC 登录成功，蓝牙、WiFi 均正常；双系统切换时钟无问题（见节点 16 回填）。三方兜底闭环成立。
- ✅ **Git 存档（2026-12-15，Windows 侧执行）**：`E:\EFI` 已建 git 仓库（工作区即 new disk 副本）；F: 的 82 份 OC 日志、整个 `NullMoth\`（pkgroot、安装包、历次 exp/harvest 脚本与结果日志、system-profile.json、ref 参考区）、`com.apple.recovery.boot` 与 6 份 `hackintosh.md.bakup_*` 已全量拷入 `E:\EFI\archive-1401usb\` 本地存档（仅排除 macOS/Windows 元数据杂项 `.Spotlight-V100`、`.fseventsd`、`System Volume Information`、`._*`）；远端仅保留精选 `tools\`（archive 整目录已于当日应用户要求移出追踪并 amend + force-push，见 0.5 C/D 类）。此后 EFI 改动仍按 0.2 顺序：当前系统侧改 F: 源 → 同步 E: → 在 E: 仓库提交（文档先行、config 验证后扩散不变）。EXP-17/18/19 结论与 HW-01/HW-02 更新/回滚见第 6 节尾部、第 8 节。
- ✅ **HW-03 已验证通过、E: 与 ESP 已同步（2026-12-15）**：1401 已部署 HW-03（64635B/`52f6394a…06897ff`，UTBMap 已启用，重启回归通过：Kingston 后置5 SS 5Gbps、DT101 后置1 HS、蓝牙耳机可连有声）；Windows 侧已同步 md+OC 到 E:（E: 旧版备份 `*_before_hw3sync_20261215`，同步后 E: config 与 F: 一致 64635B/`52F6394A…06897FF`），ESP 已同步 HW-03 整包并**最后覆盖无日志变体**（`9D279622…7450818`，`Target=3`；管理员脚本日志 `E:\esp-sync-hw3.log`，ESP 旧 HW-02 版 config 已备份同名规则，`Microsoft` 未动）。其后 1401 又叠加 GPU-2（nvrmsettle，保留）、GPU-3（IONDRVSupport 屏蔽，Dock 已修复不花屏），并于 2026-12-16 部署静默主版（65098B/`CCBF5D62…3159AC`，删 `-v`、`Target=65`），ESP 变体已按静默主版重生成（65098B/`463A39CB…9512A8`，Target=1）；**E: 与 ESP 已同步（2026-12-16 E:、12-17 ESP）**（E: 旧版备份 `*_before_sync_20261216`；ESP 旧变体已备份同名规则、整包同步后**最后覆盖新变体** `463A39CB…`，脚本日志 `E:\esp-sync-quiet.log`，`Microsoft` 未动）；**拔盘验收（新变体）待做**：拔 1401 从 ESP 启动核验进系统 + 蓝牙/WiFi + 静默观感（无跑码滚动）+ 根目录不新增 `opencore-*.txt`，通过后回填三方一致。
- ⏳ **待同步 + 验收清单（静默主版，2026-12-16；E: 已同步、ESP 待办，Windows 侧逐项打勾）**：目标状态——F:/E: 主版 config 65098B/SHA256 `CCBF5D62D6455D53DC2BA99536C603F1E4705099B04349B866EFD196FC3159AC`；ESP 无日志变体 65098B/`463A39CB5F67D6B2427A551A7534B96EDFBE3D353D87481C34BA59763D9512A8`（Target=1）。执行顺序见 0.4，逐项核对：
  - [x] E: 旧 md/config 已改名备份（`bakup_before_sync_20261216`，已验哈希与覆盖前一致）；[x] ESP 旧 config 已备份（`config.plist.bakup_before_sync_20261216`，管理员脚本同步时执行，日志 `E:\esp-sync-quiet.log`）；
  - [x] md 已 F:→E: 覆盖（两边哈希一致）；`tools\wifi-autofix-silent\` 已从 `F:\NullMoth\wifi-autofix-silent\` 拷入 E:（脚本+plist 存档）；
  - [x] `robocopy F:\EFI\OC → E:\EFI\OC`（12-16）与 `→ S:\EFI\OC`（12-17）退出码均 0–7，`BOOTx64.efi` 已拷入 `S:\EFI\BOOT\`，`S:\EFI\Microsoft` 未动（脚本复核仍在）；
  - [x] **最后**已用变体覆盖 ESP config（此后未再往 ESP 跑 robocopy）；三处哈希核对：F/E=`CCBF5D62…3159AC`、S:=`463A39CB…9512A8`，与目标逐字一致；
  - [x] ESP 根目录 `opencore-*.txt` 同步前后均为 0 份（无需清理，优于「只留最近 3 份」要求），剩余空间 98.7MB >30MB，随后 `mountvol S: /d` 已卸载；
  - [ ] 拔盘启动验收：关机拔 1401 → F12 选内置盘 UEFI OS → 选择器无跑码滚动、macOS 过程只显 Logo+进度条、登录成功；
  - [ ] 系统内复核：Dock 不花、蓝牙耳机可连、WiFi 在 1 分钟内自动连上（无需手动开关；自动脚本在系统卷、静默版无日志可看结果行，以连上为准）；
  - [ ] 再从 ESP 重启一次并挂载 ESP 核对：根目录未新增本次启动的 `opencore-*.txt`（变体不写日志生效）；
  - [x] E: 仓库已按 0.5 提交并推送（md+OC 模板+tools 入仓，`archive-1401usb` 不追踪）；[ ] 全部通过后把本条改为 ✅ 并回填日期与 ESP 剩余空间数值。任一项失败即停在该项、回填现象，不要连改第二处（回滚用本清单第 1 项的备份）。
- 🔁 若在 Windows 侧发现两份文档哈希不一致：以 1401 这份为源（更新、含 EXP-17 行），先备份 E: 旧版（`hackintosh.md.bakup_before_syncorder` 同名规则）再覆盖。

### 0.4 三方同步操作手册（切到 Windows 时照此执行；规则见 0.2，本节只给操作）

三方指：**1401 U 盘**（源，惯例 `F:`）、**E: new disk**（惯例 `E:`）、**硬盘 ESP 200MB**（无盘符，靠 `mountvol` 临时挂 `S:`）。盘符以卷标为准，下面命令按惯例盘符写，盘符不同时自行替换。

**Windows（管理员 PowerShell）完整序列：**

```powershell
# 0) 核对盘符/卷标（1401=U盘 Kingston；new disk=400GB 数据卷），确认无误再往下
Get-Volume | Where-Object DriveLetter | Format-Table DriveLetter, FileSystemLabel, SizeRemaining, Size

# 1) 先备份两处目标的旧 config（ESP 先临时挂载，备份+同步+校验+卸载一气完成，勿反复挂载）
Copy-Item E:\EFI\OC\config.plist E:\EFI\OC\config.plist.bakup_before_sync_20261215 -Force
mountvol S: /s
Copy-Item S:\EFI\OC\config.plist S:\EFI\OC\config.plist.bakup_before_sync_20261215 -Force

# 2) 先文档，后整包 OC（E: 与 ESP 各一次；robocopy 退出码 0~7 为成功，≥8 为失败需停手排查）
Copy-Item F:\EFI\hackintosh.md E:\EFI\hackintosh.md -Force
robocopy F:\EFI\OC E:\EFI\OC /E /R:1 /W:1
robocopy F:\EFI\OC S:\EFI\OC /E /R:1 /W:1
Copy-Item F:\EFI\BOOT\BOOTx64.efi S:\EFI\BOOT\BOOTx64.efi -Force

# 3) 校验三处 config 尺寸+SHA256 一致（当前源：64639 字节 / 4a811bfa…15f5cba7e，HW-01+HW-02 版）
Get-FileHash F:\EFI\OC\config.plist, E:\EFI\OC\config.plist, S:\EFI\OC\config.plist -Algorithm SHA256
Get-Item F:\EFI\OC\config.plist, E:\EFI\OC\config.plist, S:\EFI\OC\config.plist | Select-Object FullName, Length

# 4) 卸掉 ESP 临时盘符
mountvol S: /d
```

**红线（同步时最容易出事的四条）：**
1. **绝不对 `S:\EFI` 整体做 robocopy / 镜像复制，不用 `/MIR` 参数**——只同步 `OC` 子文件夹 + 单个 `BOOTx64.efi`，`S:\EFI\Microsoft`（Windows 引导）动都不要动；
2. ESP 提示空间不足时，只清理 `S:\EFI\OC\` 里名字带 `bakup` 的旧备份文件，不要删 Microsoft/BOOT；
3. ESP 挂载窗口内不要断电、不要拔盘、不要在资源管理器里点「格式化」；
4. 三处哈希不一致就停手：先按 0.2 第 1 步核对 EXP 编号与时间（ESP 现行 config 版本在挂载前未知，以第 1 步备份时验到的哈希为准记录），不要盲目重拷。

**验收（同步完成后必做一次）**：关机 → **拔掉 1401 U 盘** → 开机按 F12 选内置硬盘 UEFI 入口 → 应直接进 OpenCore 菜单并可进 macOS，且蓝牙、WiFi 都在。能这样启动 = ESP 这份完整可用、三方兜底成立；进系统后把 U 盘插回。验收结果（日期、三处哈希是否一致、拔盘启动是否成功）回填到 0.3 快照一行。

**ESP 日志占用（2026-12-15 补充）**：从 ESP 引导时 OpenCore 日志同样写在启动卷根目录，文件名 `opencore-<时间>.txt`，每启动一份约 256KB（`Misc→Debug→Target=67` 含文件落盘位，且本机为 DBG 版 OpenCore），旧文件不自动删（1401 上已积累 82 份共 21MB 为例）。ESP 共 200MB，其中 OC 约 64MB、Windows 引导约数十 MB，余量按 256KB/次启动可撑数百次，短期不会撑爆，但长期须清理：在 Windows 里 `mountvol S: /s` 后删除 `S:\opencore-*.txt` 只留最近 3 份，`Get-Volume S` 看剩余空间（低于 30MB 时优先清理），再 `mountvol S: /d`。彻底停写日志需另开单变量改 `Misc→Debug→Target` 去掉文件位（会失去落盘日志，排错时再开启），不在同步时顺手改。 **已定规则（2026-12-15 用户确认，下次进 Windows 时处理）**：ESP config 与主版允许永久差一处——ESP 版设 `Misc→Debug→Target=3`（去掉 0x40 文件落盘位，依据 Dortania 调试页位定义表：67=0x01+0x02+0x40）且 `AppleDebug=false`，保留 `ApplePanic=true`（仅 panic 时写一份便于诊断）；U盘/E: 主版保持 `Target=67` 写日志，作排错启动盘。ESP 变体已生成在 U 盘 `NullMoth\esp-config-no-log.plist`（由当前 65101B 主版（HW-03+GPU-2+GPU-3）仅改此两项生成，SHA256 `7e63d41f5cabf005aff6723e7747a265eb40f7ec231fbf490b56c7703cb8f587`，lint 通过；旧基于 HW-03 主版的变体 `9d279622…` 与 HW-02 的 `791c0775…` 均作废，主版每次变更后必须按本规则重新生成变体）。Windows 同步 ESP 的正确顺序：先 robocopy 整包到 `S:\EFI\OC`，**最后**再用该变体文件覆盖 `S:\EFI\OC\config.plist` 并核对哈希为变体哈希；以后主版 config 每次变更，变体必须按同一规则重新生成、旧变体作废，禁止把主版 config 直接当 ESP 最终版（否则恢复写日志）。验收：覆盖后从 ESP 引导两次，`S:` 根目录不应新增 `opencore-*.txt`（panic 文件仅 panic 时产生）。 **2026-12-15 已执行一次清理检查**（日志 `E:\esp-clean.log`）：ESP 根目录仅 1 份旧日志（`opencore-2026-12-15-132704.txt`，此前拔盘验收那次启动所写），未超保留数故未删，剩余空间 98.8MB；变体启动后不应新增日志，下次 Windows 侧挂载时复核根目录计数不变即可。 **同日应用户要求全清理**（脚本日志 `E:\esp-purge.log`）：根目录旧日志与 ESP 上的 `config.plist.bakup_before_hw3sync_20261215` 备份已删（该 HW-02 config 在 E:/F: 仍有备份，不影响回滚），ESP 根目录日志归零、剩余空间 99.1MB；其余 19 份历史 config 备份仍在 ESP 的 OC 目录内作回滚链，后续仅 panic 时可能产生新日志。 **2026-12-17 更新前核对**：官方 `Configuration.pdf` Misc→Debug→Target 位表确认 0x40 为落盘位、0x01 仅为 logging 使能位；新变体 Target=1（无 0x40）正常启动不生成 `opencore-*.txt`（`ApplePanic` 时除外），同步脚本日志 `E:\esp-sync-quiet.log`（ESP 同步后根目录仍 0 份、剩余 98.7MB）。 **2026-12-17 晚同步时发现并清理**：ESP 根目录有 1 份旧日志 `opencore-2026-12-16-160549.txt`（12-16 16:05、`Loaded configuration of 65098 bytes`，早于 12-17 00:03 变体同步，属当时 ESP 用静默主版 65098B/Target=65 启动所留，非 Target=1 变体所写——变体不落盘结论不受影响）；按用户既有“ESP 日志全清”要求删除（`E:\esp-clean2.log`，删后 0 份、剩余 98.6MB）。同步脚本 `E:\esp-sync-cpu.log`：ESP 新变体 65094B/`67D4D77B…`，旧变体备份 `config.plist.bakup_before_topology_restore_20261217`。

**macOS 替代法（只能同步 ESP 那一份，E: 在 mac 下只读仍需 Windows 补）**：打开「磁盘工具」→ 选中 200MB 分区 →「装载」→ 用访达把 `/Volumes/1401/EFI/OC` 里的内容拷入 ESP 的 `EFI/OC` 覆盖，再把 `/Volumes/1401/EFI/BOOT/BOOTx64.efi` 拷入 ESP 的 `EFI/BOOT` 覆盖 → 推出该分区。终端等价：`sudo mount -t msdos /dev/disk0s1 /Volumes/ESP`（需输入开机密码）拷完 `sudo umount /Volumes/ESP`。

**当前状态（记录时，2026-12-15）**：三方 HW-03 已一致——1401/E: 为主版 64635B/`52F6394A…06897FF`（含 UTBMap 启用），ESP 为同源无日志变体 64635B/`9D279622…7450818`（`Misc→Debug→Target=3`、AppleDebug=false，仅 panic 写日志；2026-12-15 管理员脚本同步，日志 `E:\esp-sync-hw3.log`，ESP 旧 HW-02 版已备份 `*_before_hw3sync_20261215`，`Microsoft` 未动），`hackintosh.md` 1401/E: 两边一致。拔盘验收（HW-02 时已通过：进系统、蓝牙/WiFi、双系统时钟正常）对 HW-03 变体待重验：拔 1401 从 ESP 启动核验进系统 + 蓝牙/WiFi + 根目录不新增 `opencore-*.txt`，通过后回填本行三方已验收。（2026-12-17 晚更新：按 0.2 第 7 条已回切「U 盘/E: 主版跑码+log、ESP 不跑码不落盘」——1401 与 E: 主版均为 65101B/`04A476C2…2268533`（`-v`、Target=67、AppleDebug=true，E: 2026-12-17 晚同步），ESP 为无日志变体 65098B/`463A39CB…9512A8`（Target=1、无 `-v`、AppleDebug=false，仅 panic 留日志；与前主版重置后哈希相同故未改动 ESP）；三方已一致。剩余：从 U 盘 65101B 启动的跑码实测（12-17 尚无新日志）与 ESP 拔盘验收。本行 HW-03 一致状态仅为历史记录。）（2026-12-17 深夜再更新：CPU-01/CPU-02 拓扑栈实验定版为默认模式并已三方同步——F/E 主版 **65097B/`FF5C5399…A48C93`**（`CpuTopologyRebuild` v2.0.2 + 三条 force-HT 补丁 Enabled、boot-args 无 `ctrsmt=full`、`-v` + Target=67 跑码+log），ESP 为无日志变体 **65094B/`67D4D77B…8FFA50F`**（Target=1、无 `-v`、AppleDebug=false）；1401 已实测跑码启动（12-17 三份新日志）且 Geekbench 对比完成；ESP 同步时清掉一份 12-16 旧日志（根目录 0 份、剩余 98.6MB）。剩余仅 ESP 新变体拔盘验收（静默观感 + 登录/蓝牙/WiFi + 根目录不新增日志）。）

### 0.5 文件清单：ESP 部署范围与远端分发（2026-12-15 建仓时定版）

远端：`github.com/gi244876095/MacOS_26_EFI`（**公开**仓库）。原则：ESP 只放能开机进系统的最小集；公开远端只放公开安全集；大文件与真实 SMBIOS 只存本地磁盘（E:/F:）。本地 git 仓库在 `E:\EFI`，`.gitignore` 与本节 D 类一致，历史重写（首提交 amend）后才推送。

**A. ESP（200MB）同步必备**（按 0.4 红线：只增 `OC`、替换 `BOOT\BOOTx64.efi`，绝不覆盖 `Microsoft`）：
- `BOOT\BOOTx64.efi`；`OC\OpenCore.efi`、`OC\config.plist`（当前版；其 SMBIOS 只存本地/ESP，不推公开远端）
- `OC\ACPI\` 6 个（全部 Enabled）：SSDT-EC、SSDT-PLUG-ALT、SSDT-RTCAWAC、SSDT-SBUS、SSDT-USB-Reset、SSDT-USBX
- `OC\Drivers\` 5 个（全部 Enabled）：apfs_aligned、HfsPlus、OpenCanopy、OpenRuntime、ResetNvramEntry
- `OC\Kexts\` 启用集 15 个（2026-12-17 CPU-02 现行版）：Lilu、AMFIPass、BlueToolFixup、BTLEAdvFixup、CpuTopologyRebuild、IntelBluetoothFirmware、NVMeFix、RTL812xLucy、RestrictEvents、VirtualSMC、SMCProcessor、SMCSuperIO、USBToolBox、UTBMap、ForbiddenItlwm；Picker=External，`OC\Resources\`（图标/字体/标签）全套必备。注：UTBMap.kext 为同款板参考来源、只存本地不推远端（见 D 类），`UTBDefault.kext` 文件夹保留作回滚素材但不在 `Kernel→Add` 列表中。
- ESP 可选保留（回滚链，合计约 1.3MB，空间够就留）：`OC\config.plist.bakup_*` 全部；`OC\Kexts\` 内未启用/未引用文件夹（WhateverGreen、IntelBTPatcher、WhateverXe、XHCI-unsupported、NMHDA、itlwm 旧夹、AppleMCEReporterDisabler、UTBDefault）不加载但留作回滚素材。
**B. 不进 ESP**：`archive-1401usb\**`（约 2GB：日志/NullMoth 工具/恢复镜像，只做 E:/F: 本地存档）、`OC\Kexts\*.bak_*` 三个备份文件夹（`BlueToolFixup.kext.bak_2.7.3_exp19pre`、`IntelBTPatcher.kext.bak_2.5.0_exp19pre`、`IntelBluetoothFirmware.kext.bak_2.5.0_exp19pre`，仅 E/F 留证）、根目录 `hackintosh.md*`（文档不参与启动）、`.git\**`。

**C. 推公开远端**：`README.md`、`hackintosh.md`、`hackintosh.md.bakup_*`（历次同步前快照，已核查不含真实 SMBIOS/完整蓝牙 MAC，仅作留证）、`.gitignore`、`.gitattributes`、`BOOT\`、`OC\`（ACPI/Drivers/Kexts/Resources/OpenCore.efi 与下 D 类除外项）、`tools\`（自 archive 精选的 exp 脚本与结果日志、`wifi-autofix-silent\` WiFi 自动修复脚本存档、`nullmoth-installed.sha256`、`system-profile.json`）、`OC\config.plist.template`（脱敏模板，见 D）。
**D. 禁止推公开远端（只存本地 E:/F: 磁盘）**：
- `OC\config.plist` 及全部 `OC\config.plist.bakup_*`：含本机真实 SMBIOS（MLB/ROM/序列号/UUID），公开即泄漏；远端以 `OC\config.plist.template`（四码置 REDACTED/零值，仅结构参考、不可直接启动；克隆后须用 1401 app 生成本机 SMBIOS 再改名启用）替代；
- `archive-1401usb\NullMoth\ref_B760M_Aorus_Elite_AX_Jonnnnnah_Sonoma\` 整夹（`config.plist.reference_only` 含他人 SMBIOS，其余为他人 EFI 的参考副本且无明确再分发许可）：只存本地磁盘、不推远端、不进 ESP；HW-03 阶段如需用，重新从其 GitHub 原仓库取或按本机实测重做映射（本地 `tools\` 下的同名副本亦已于 2026-12-15 移出追踪；`OC\Kexts\UTBMap.kext` 为同一来源的启用副本，同样只存本地、不推远端，已在 `.gitignore` 排除）。
- 超 GitHub 100MB 单文件硬上限的 5 个大文件：`com.apple.recovery.boot\BaseSystem.dmg`（916MB）、`NullMoth\NVIDIA-Linux-x86_64-620.70.06.run`（524MB）、`NullMoth\nullmoth-nvidia-3.4.1.tar.gz`（181MB）、`pkgroot\...\air-runtime\libLLVM.dylib`（139MB）、`pkgroot\ai\Hackintosh-cuda-v3.3.0.zip`（119MB）——本地全量存档，远端由 `.gitignore` 排除；版本与固件引脚都在 `pkgroot\fw_fetch.sh`/`SHA256SUMS` 与 `nullmoth-installed.sha256` 中，可复现下载。
- 注记（2026-12-18 文档巡检补充）：`tools/wifi-autofix-silent/com.will.wifi-autofix.plist` 中的部署路径 `/Users/will/Library/Scripts/wifi-autofix.sh` 与 `tools/exp11-result.log` 的 `User: will` 仍含本机用户名（不含密码/密钥），如需彻底匿名可改为通用路径与 REDACTED；`hackintosh.md.bakup_*` 已随 C 类公开，仅存放脱敏后的历史快照。
- 注记：台账 HW-01 条的蓝牙 MAC 已截断脱敏（`8C:B8:…:61`，2026-12-15 应用户要求，F/E 两份同步改）；`tools/exp11-result.log` 副本中的主机名亦已置 REDACTED（archive 本地原件未改）。注意此脱敏为新增提交、未重写历史，父提交树里仍有旧值，如需彻底清除须另行 amend + force-push。
- `archive-1401usb\` 整目录**不推远端、只存本地磁盘**（2026-12-15 应用户要求移出追踪并 amend + force-push）：内含 82 份 OC 日志（E: 副本已脱敏置 REDACTED，F: 原件未改）、`NullMoth\pkgroot` 与安装包、恢复镜像、台账备份；远端仅保留精选 `tools\`。若日后要推日志类文件，必须先脱敏再提交，严禁用未脱敏副本推送（2026-12-15 首推后复核发现并已处理，见 0.3 Git 存档条）。

---

## 1. 硬件与引导环境概况

| 项目 | 配置 | 备注 |
|---|---|---|
| CPU | Intel Core i5-13600K | ✅ CPU-Z 确认（第 8 轮）。**早期误判为 13600KF**（第 3 轮），后续所有规划以 K 为准，带 UHD 770 核显 |
| 主板 | 技嘉 GIGABYTE B760M AORUS ELITE AX | 曾被 AI 误判为微星主板（第 40 轮），第 42 轮已纠正 |
| 显卡 | NVIDIA GeForce RTX 2070（TU106，8GB） | 图灵架构，macOS 无原生驱动；靠 1401/NullMoth 项目。显示器接独立显卡（第 76–77 轮确认） |
| 内存 | 32GB DDR5-6000 | BIOS 截图（第 16 轮） |
| 引导 | OpenCore `DBG-109-2026-10-21`，5 个 UEFI 驱动 | `MacPro7,1` SMBIOS，目标 macOS 26.x（内核 25.6.0） |
| 安装盘 | 1401 U 盘（Kingston 124GB） | `1401 (F:)` 放 EFI 引导，`NMINSTALL (Z:)` 放安装/恢复数据；插主板后置黑色 USB 2.0 口 |
| 系统盘 | 931.5GB SSD，布局见节点 12 | 另有 2TB 机械硬盘；安装 macOS 前建议拔掉无关硬盘防误选（第 14 轮） |

> 路线变更记录：对话标题为 PVE 方案，但第 9 轮起实际执行的是**物理机双系统**，PVE 方案未再继续。物理机安装阶段的 BIOS 设置（如关闭核显）与 PVE 阶段相反，不要混用两套设置。

---

## 2. 按时间顺序的全部报错记录

### 节点 01｜Windows 压缩卷只能得到 787MB 可用空间

- **时间**：2026-12-12 晚（第 9–13 轮，磁盘管理截图）
- **具体报错**：右键 E 盘（new disk）压缩卷时提示「可用压缩空间大小(MB): 787，无法将卷压缩到超出任何不可移动的文件所在的点」。
- **失败原因**：
  - ✅ E 盘上放着 Windows 页面文件（`pagefile.sys` 锁定），磁盘管理状态栏明确显示「页面文件」；
  - 🔍 其次可能还有休眠文件（`hiberfil.sys`）、系统还原点、以及位于分区尾部的 NTFS 主文件表（`$MFT`）——Windows 自带磁盘管理无法搬移这些不可移动文件。
- **改正方法**：
  1. 转移页面文件：`Win+R` 输入 `sysdm.cpl` → 高级 → 性能「设置」→ 高级 → 虚拟内存「更改」→ 取消「自动管理」，把 E 盘设为「无分页文件」并点「设置」，在 C/D 盘设「系统管理的大小」→ 重启。第 10、11 轮对此重复问了两次，方法相同。
  2. 若仍只有几百 MB：关闭 E 盘系统保护并删除还原点；管理员终端执行 `powercfg -h off` 关闭休眠；再重试压缩。
  3. ✅ 最终方案：用 DiskGenius「调整分区大小」，把 new disk 从 831.20GB 缩到 400.00GB，后部保持 431.20GB 空闲（第 13 轮截图参数正确）。完成后在磁盘管理里看到右侧 431.20GB 黑色「未分配」条，**不要在 Windows 里新建卷**。
- **防复发**：压缩前先备份 E 盘重要文件（当时约 63GB 数据至 D 盘）；盘符在不同截图中出现 D:/E: 两种显示，以卷标+容量认盘，不要只认盘符。

### 节点 02｜BIOS 中找不到 Re-Size BAR Support

- **时间**：2026-12-12（第 16–17 轮 BIOS 截图核对），2026-12-13 再次出现（第 51、60 轮）
- **具体报错/现象**：进 `Settings -> IO Ports` 看不到 `Re-Size BAR Support`；而第 16 轮曾把它列为「1401/NullMoth 硬性要求，必须 Enabled」。
- **失败原因**：
  - ✅ RTX 2070（Turing）硬件本身不支持 Resizable BAR（第 51 轮纠正）；技嘉 BIOS 仅当 `Above 4G Decoding = Enabled` 且 `CSM = Disabled` 时才显示该选项，不显示即等于未开启，不必纠结；
  - ✅ 日志佐证：多次启动日志中 `OCDM: Setting RBAR to 0 inc 0/1 on 3/26`、`RBAR control is 460, total 3 - Success`，说明 OpenCore 侧已在把 BAR 收缩到最小规格，BIOS 侧 ReBAR 并未开启。
- **改正方法**：停止追求该选项。物理双系统阶段核对三项即可：`Above 4G Decoding = Enabled`、`CSM Support = Disabled`、`Initial Display Output = PCIe 1 Slot`（第 51 轮）。OpenCore 侧 BAR 参数的最终收敛值见节点 10。
- ❌ **已被推翻的说法**：「Re-Size BAR 必须 Enabled 否则 1401 跑不了」（第 16 轮）。后续全程在该选项缺席/关闭状态下推进并进入恢复界面。

### 节点 03｜1401 工具下载恢复镜像卡在 0%

- **时间**：2026-12-12（第 19–20 轮）
- **具体报错**：1401 已校验完 `InstallAssistant.pkg`，拉取 macOS 26 Tahoe 恢复镜像时长时间停在 0%，反复出现 `no data from the download server ... at 0% - still trying`，目标节点为苹果 CDN（日志中出现 `usprz22.pie.apple.com:8086` 一类地址）。
- **失败原因**：🔍 网络路由/代理分流或苹果节点超时。完整安装包其实已下载在 `%LocalAppData%\NullMoth\1401\full-installer\InstallAssistant.pkg`（第 20 轮指出路径）。
- **改正方法**：
  1. 把 `apple.com` / `pie.apple.com` 相关域名切到直连或延迟低的稳定节点，点「返回」重新触发下载，观察进度是否从 0% 跳动；
  2. 或勾选「使用已下载的 macOS 恢复镜像」，选择含 `BaseSystem.dmg` + `BaseSystem.chunklist` 的本地文件夹，跳过在线拉取直接写盘（目标盘 Kingston DataTraveler 3.0，124GB）。
- **结果**：✅ U 盘最终做成（`1401` + `NMINSTALL` 两分区），后续全程使用此盘引导。

### 节点 04｜首次引导卡在 ACMTRM（Apple Credential Manager 相关服务）

- **时间**：2026-12-12 晚（第 21–22 轮跑码截图）
- **具体报错**：长时间停在
  `ACMTRM: _notifyClientsLocalHelper: sent kIOMessageServicePropertyChange(0xe0000130) -> 0x0`
- **失败原因（当时归因）**：🔍 内核初始化显卡/显示输出时阻塞；嫌疑包括技嘉 BIOS 仍开着 13600K 核显导致双显卡冲突、显示接线位置、U 盘插在前置/高速 USB 口。
- **改正方法**（第 21 轮给出，用户第 22 轮执行第一步后跑码前进）：
  1. 显示器线确认插在 RTX 2070 上（优先 DP），不要插主板 HDMI/DP；
  2. U 盘插主板后置黑色 USB 2.0 口；
  3. 🟡 BIOS 里暂时关闭核显（`Internal Graphics = Disabled`）。执行后跑码前进到节点 05，不再卡在这一行。
- **证据评价**：关核显与跑码前进有相关性，但当时同时存在接线、U 盘位置等变量，**不能单独断定核显就是唯一原因**。

### 节点 05｜跑码停在 AppleCredentialManager / ACMTRM root pivot 一带（反复出现）

- **时间**：2026-12-12 晚至深夜（第 22–32 轮，多张跑码截图）
- **具体报错**（同一卡点的不同深度）：
  - `AppleCredentialManager: startImpl: called, KE[1].`，同屏还有 `ACM: TRMAccCache_SetupEmpty: called, cacheSize=40 expiration=2592000.`
  - 加 `nv_disable=1` 后仍停在 `AppleCredentialManager: initImpl: returning, KE[1] -> true.`
  - 精简后前进到 `ACM: TRMAccCache_SetupEmpty: called, cacheSize=48 expiration=2592000.` 与 `ACMTRM: start: security.mac.acm.root_pivot_occurred sysctl registe...`（截图截断）
- **失败原因（对话中轮流提出的嫌疑，均为 🔍）**：`CpuTopologyRebuild.kext`、名为 `force HT enabled for Sequoia or later` 的超线程补丁、boot-args 里堆叠的参数（曾包含 `-allow3d`、`ctrsmt=full`、`-ibtcompatbeta`、`revpatch=sbvmm`、`nvfb=1 nvaccel=1 nvfbheads=4`、`-nvkmsnosmooth`、`amfi=0x80` 等，第 27 轮盘点）、蓝牙/Wi-Fi 驱动、USB/存储读取、安全组件（ACM/MCE）初始化。
- **改正方法（实际执行顺序多有重叠）**：
  1. 先等 60 秒排除假性停顿；`Reset NVRAM` 清旧变量缓存（第 25 轮）；
  2. 临时禁用 `CpuTopologyRebuild.kext` 测试（第 25 轮，加 `nv_disable=1` 仍未越过）；
  3. 🟡 把 boot-args 精简为 `-v debug=0x100 keepsyms=1 amfi_get_out_of_my_way=0x1 ipc_control_port_options=0 nv_disable=1`，并临时关掉蓝牙/Wi-Fi 四个 kext（`IntelBluetoothFirmware`、`IntelBTPatcher`、`BlueToolFixup`、`itlwm`）——跑码确实比之前前进了一小步（第 29 轮）；
  4. 外部审查建议（第 30–31 轮）：加入 `AppleMCEReporterDisabler.kext` 验证是否与 SMBIOS/MCE 报告器相关，保持 `ProvideCurrentCpuInfo = true`；若仍卡，可对照测试 SMBIOS 换 `iMac20,2`（代价是核显预期改变，不作首选）。
- **证据评价**：**本卡点在对话内始终没有单一确诊原因**。相关改动是捆绑执行的（关核显+精简参数+关外设驱动），只能确认「精简干扰项有帮助」。不要把其中任何一项单独写成病因（包括 CpuTopologyRebuild，见节点 16）。

### 节点 06｜ACMLockdownModeKernelService 初始化后停住（首次出现）

- **时间**：2026-12-12 深夜至 2026-12-13 凌晨之间（第 39 轮跑码截图）
- **具体报错**：越过 ACMTRM 后停在
  `ACPI: sleep states S3 S4 S5` 之后的 `ACMLockdownModeKernelService: init: called, .`
- **失败原因（当时归因）**：🔍 内核主体已跑完、正在交接图形显示（WindowServer/VESA）时卡住；或 USB/存储介质读取停滞。
- **改正方法（第 39 轮）**：换显卡输出口（DP↔HDMI）或等 1–2 分钟确认不是慢加载；再按单变量思路测试 `NVMeFix.kext`。此症状在第 63–84 轮反复出现，完整处理见节点 10。

### 节点 07｜卡在 EXITBS:START，日志反复出现 `Only 84/256 slide values are usable!`

- **时间**：2026-12-13 凌晨 `00:32:01` 启动（日志：`56:821 #[EB|LOG:EXITBS:START] 2026-12-13T00:32:57`）；`10:14:22` 启动（`57:382`，10:15:19）；`10:35:22` 启动（`60:907`，10:36:23）。另有第 44 轮用户提及「之前备份的这份文件也会卡住」，无日志时刻。
- **具体报错**（三次日志高度一致）：
  - `51:646 OCABC: MMIO devirt end, saved 278672 KB`
  - `51:669 OCABC: Only 84/256 slide values are usable!`，有效范围 `Valid slides - 0-42, 151-191`
  - 分别自动选到 `slide=23`（00:32）、`slide=175`（10:14）、`slide=39`（10:35，后者已含 `nv_disable=1 ctrsmt=full`）
  - 前两次的 `#[EB|MBA:NV]` 里**没有 `nv_disable=1`**，说明当时改过的 config 未真正生效（未覆盖当前引导分区的 EFI，或改后未 `Reset NVRAM`）。
- **重要判读**：✅ `Only 84/256 slide values` 在后来所有成功越过 EXITBS 的日志（10:58、11:12、11:16）中同样出现，**它本身不是卡死原因**，只是 KASLR 可用地址较少。
- **改正方法（第 50、55–56 轮实际执行的一组捆绑改动，之后越过 EXITBS）**：
  1. 删 `DeviceProperties -> PciRoot(0x0)/Pci(0x2,0x0)` 核显注入，禁用 `WhateverXe.kext`；
  2. boot-args 加 `nv_disable=1` 并 **Reset NVRAM 后核对日志 `#[EB|MBA:NV]` 行里真的出现该参数**（第 50 轮，用日志验证而不是凭感觉）；
  3. `Booter -> Quirks` 内存交接组合（第 56 轮落地为：`RebuildAppleMemoryMap = false`、`EnableWriteUnprotector = true`、`SetupVirtualMap = true`、`SyncRuntimePermissions = true`；第 80 轮从日志确认 `RBMAP 0 / WRUNPROT 1 / MAT support is 1` 与之对应）；
  4. 临时关 `CpuTopologyRebuild.kext` 与 `force HT` 补丁、`ctrsmt=full` 移除，只靠 `ProvideCurrentCpuInfo = true`；`Misc -> Security -> SecureBootModel = Disabled`（安装阶段）。
- **结果**：🟡 第 57 轮起屏幕确认越过 EXITBS 进入内核/根文件系统（`BaseSystem environment starting`）。因改动是捆绑的，无法断定只靠其中某一项。**越过后 `Booter -> Quirks` 内存组合被证明可用，不要再来回翻转**（见第 4 节）。

### 节点 08｜PCI 枚举卡在 `PCI configuration PC00`（第一幕）

- **时间**：2026-12-13 上午；10:58:43 启动日志（第 58 轮）与 11:12:03 启动日志（第 62 轮）对应的屏幕卡点，截图 1797130823234（第 57 轮）
- **具体报错**：
  ```text
  [ PCI configuration begin ]
  [IOPCIConfigurator::configure()] PCI configuration PC00
  ```
- **失败原因候选**：① Above 4G 状态与 `npci` 参数不匹配；② 板载设备（Intel 无线网卡 `itlwm`、蓝牙、NVMe 主控等）在 PCI 枚举时阻塞。日志层面只能确认两份日志的 boot-args 均**无 `npci`**、且都顺利记录到 EXITBS（日志永远只写到 EXITBS，屏幕白字才是判据）。
- **改正方法**：
  1. 设计单变量测试（第 60 轮，用户确认 Above 4G = Enabled、ReBAR 无选项）：先只关 `itlwm.kext`，不加 `npci`；
  2. 🟡 第 63 轮截图显示已越过 PCI 枚举、跑完 `ACPI: sleep states S3 S4 S5` 与 ACMTRM 初始化。对话叙述在「是关 itlwm 起效还是同时加了 npci」上并不完全一致，故记为相关性证据；此后配置里 itlwm 保持禁用（见节点 10、13）；
  3. 若仍卡同一行才依次试 `npci=0x2000 → npci=0x3000`（第 59 轮说明：PC00 是整条根总线的扫描入口，内核不会打印具体是哪个设备超时，所以只能按嫌疑逐个排除）。
- **附带排查（第 63 轮）**：U 盘换主板后置黑色 USB 2.0 口；确认显示线在独显、`Initial Display Output = PCIe 1 Slot`、核显 Disabled 时图形交接才有输出通道；安装阶段蓝牙三件套一并禁用。

### 节点 09｜OpenCore 阶段死机：Watchdog 后 GOP 模式数量变垃圾值

- **时间**：日志文件 `opencore-2026-12-13-120215`（12:02:15，第 73 轮）；屏幕症状出现在第 71 轮
- **具体报错**：
  - 屏幕停在 AORUS Logo + `OC: Watchdog status is 0`（已加载 5 个 .efi 驱动后）。注意：`Watchdog status is 0` 在**每次正常启动日志里都会出现**（偏移 00:000），它本身不是错误，屏幕定格只是因为后面没有输出了；
  - 日志最后几行：`03:688 OC: Disconnecting graphics drivers...` → `03:734 OCDC: Disconnected graphics driver handle 2 ... result - Success`（断开旧 GOP 驱动其实成功）→ **`05:939 OCC: GOP exists on ConsoleOutHandle and has 891057424 modes`** 后崩溃。作为对照，正常日志同一行是 `GOP exists ... and has 11 modes`。
- **失败原因**：✅ 两个触发条件同时满足（第 73 轮据日志反推，并与第 70 轮改动对照，第 72 轮自认引入）：
  1. `UEFI -> Output -> ReconnectGraphicsOnConnect` 被从 `false` 改成 `true`：强制断开并重连技嘉主板已建好的 GOP 句柄，重连后返回未初始化的垃圾 GOP 结构体；
  2. `UEFI -> Output -> Resolution = Max`：OpenCore 拿着损坏的 GOP 去遍历「8 亿多个模式」找最高分辨率，直接越界卡死。
- **改正方法**（只改 `UEFI -> Output` 两项，第 73 轮）：
  1. `ReconnectGraphicsOnConnect` 改回 `<false/>`；
  2. `Resolution` 先改为 `1920x1080`（或 `1024x768`）做诊断，锁定基础分辨率防止遍历异常模式列表；
  3. 若仍异常，可把 `Misc -> Boot -> PickerMode` 改 `Builtin`（文本菜单）排除 `OpenCanopy.efi` 渲染问题。
- **后续处理**：第 75、77 轮在 `ReconnectGraphicsOnConnect = false` 的前提下又把 `Resolution` 改回 `Max`（继承 RTX 2070 原生 GOP 分辨率供 VESA 交接）。结论：**Resolution 单独设 Max 不是病因，病因是 Reconnect=true 把 GOP 弄坏后 Max 去遍历它**。以后不要再把 ReconnectGraphicsOnConnect 打开。

### 节点 10｜图形交接定格在 ACMLockdown / `KE[1] INITED.`（贯穿后半程的反复发作）

- **时间**：2026-12-13 上午至午后；11:16:33 启动日志（第 64 轮）、日志 `opencore-2026-12-13-121021`（12:10:21，第 78 轮）、第 63–84 轮多张截图
- **具体报错**（同一阶段的不同定格行）：
  ```text
  ACMLockdownModeKernelService: init: called, .
  ACPI: sleep states S3 S4 S5
  ACMLockdownModeKernelService: init: returning, result = true.
  AppleCredentialManager: initImpl: KE[1] INITED.
  ```
  内核已完成引导、控制权正从文本控制台交给 WindowServer/VESA 帧缓冲时画面停止刷新。
- **已确认的错误点**：
  - ✅ `-wegnoegpu`（第 67 轮被加入 boot-args）：显示器只接在 NVIDIA 独显上时，它会把整张独显从设备树隐藏，导致 WindowServer 找不到任何可输出的显卡（第 69 轮纠正）。**接 N 卡时不要加 `-wegnoegpu`**；
  - ✅ 核显未被屏蔽/未关闭：12:10 日志的 `#[EB|MBA:OUT]` 仍为 `-v debug=0x100 keepsyms=1 nv_disable=1 revpatch=sbvmm amfi_get_out_of_my_way=0x1 ipc_control_port_options=0 slide=10`，没有 `-wegnoigpu`；且 ROM/device 属性注入里只有网卡一处，没有隔离核显的路径。
- **BAR 相关争议（务必看清版本再改，不要互相覆盖）**：
  - 🔍 第 78、81 轮主张：日志 `OCDM: RBAR 1/3 ... 2/3 ... 3/3`、`Setting RBAR to 0` 在动 RTX 2070 的 BAR，要求 `ResizeAppleGpuBars` 与 `ResizeGpuBars` 都改 `-1`；
  - ❌ 第 82 轮依据 OpenCore 文档纠正：`Booter -> Quirks -> ResizeAppleGpuBars = 0` 是给 macOS 的**正确值**（把 BAR 缩回 256MB），改 `-1` 在 BIOS 开 ReBAR 时反而会因 BAR 过大卡死；`UEFI -> Quirks -> ResizeGpuBars` 才是给 Windows 等系统用的，设 `-1` 表示不干预、保持固件原样（双系统时它若为 0 会把 Windows 里 2070 的 BAR 限制在 256MB 影响游戏性能）；
  - ✅ 最终收敛（第 82 轮后半 + 第 83、86 轮确认的实际文件）：**`ResizeAppleGpuBars` 保持 0，`ResizeGpuBars` 设 -1**。第 81 轮「0 = 强制 1MB」的说法已被其同轮后半段自己承认口误。
- **改正方法（最终收敛的两处 + BIOS，第 82 轮极简版）**：
  1. boot-args 在 `nv_disable=1` 后加 `-wegnoigpu`（确保没有 `-wegnoegpu`）；
  2. `UEFI -> Quirks -> ResizeGpuBars`：`0 → -1`；`Booter -> Quirks -> ResizeAppleGpuBars`：保持 `0` 不动；
  3. BIOS：`Initial Display Output = PCIe 1 Slot`、`Internal Graphics = Disabled`、`Re-Size BAR Support = Disabled`、`Above 4G Decoding = Enabled`；
  4. 保存后先选 `Reset NVRAM` 再选 1401 启动；若仍定格，按顺序换线测试：RTX 2070 的其它 DP 口 → 唯一的 HDMI 口（第 68–69、84 轮：VESA/GOP 模式下往往只有一个口真正输出），每换一次只观察，不同时改配置。
- **不要加的参数**：❌ `agdpmod=pikera`（第 78、81 轮曾加入）——它是给 AMD Navi 系列绕过板载 ID 检查的，RTX 2070 不加载 AppleGraphicsDevicePolicy，对此卡点无效（第 82 轮）。
- **可选/无关项**：`Kernel -> Quirks -> DisableRtcChecksum = true`（技嘉防 RTC 校验/唤醒异常，第 74、77、81 轮多次提及）第 82 轮定性为「改不改都行，不是当前卡死原因」，不要把它当显卡修复手段捆绑修改。

### 节点 11｜PCI configuration PC00 复发，并伴随 AppleVTD 行

- **时间**：2026-12-13 午后，节点 10 的 BIOS/参数调整之后（第 85–86 轮）
- **具体报错**：
  ```text
  [addMemoryRange()] AppleVTD is not yet installed as gSystem
  [ PCI configuration begin ]
  [IOPCIConfigurator::configure()] PCI configuration PC00
  ```
- **失败原因（当时归因，🔍）**：刚在 BIOS 关 Re-Size BAR/核显后 PCIe 64 位地址空间与 `npci`/`DevirtualiseMmio` 映射冲突；并怀疑关 ReBAR 时 Above 4G 被联动改回 Disabled。
- **改正方法（第 85–86 轮实际执行）**：
  1. boot-args 末尾追加 `npci=0x2000`（仍卡再换 `0x3000`）；
  2. 进 BIOS 确认 `Above 4G Decoding` 仍为 Enabled（防联动关闭）、ReBAR Disabled；保存后必须 `Reset NVRAM`；
  3. 第 86 轮核对的实际文件：boot-args 已含 `nv_disable=1 -wegnoigpu ... npci=0x2000`，`ResizeAppleGpuBars = 0`、`ResizeGpuBars = -1`。
- **结果**：🟡 第 87 轮已进入 macOS 恢复界面磁盘工具。注意期间也同时执行了节点 10 的 BIOS/输出改动，无法单证 `npci` 独立起效。
- **判读提醒**：`AppleVTD is not yet installed as gSystem` 是注册 VT-d 服务极早期的普通日志，不等于 VT-d 报错。第 85 轮「把 VT-d 设为 Disabled」的建议与节点 07 已验证可用的状态冲突（日志 `AppleIoMapper` 补丁成功），**不要为了这一行去关 VT-d**；物理机阶段也不需要为此改 VT-d（只有规划 PVE 直通时才需要开）。

### 节点 12｜在磁盘工具里差点抹错盘：`new disk` 不是未分配空间

- **时间**：2026-12-13（第 87–88 轮；恢复界面截图与 Windows 磁盘管理截图）
- **具体问题**：
  - 第 87 轮按表面信息误导：磁盘工具默认视图下边栏只有 `disk1s3`（Windows 卷）和 `new disk` 两个卷宗，据此直接下指令「只选中 new disk 抹掉为 APFS」。
  - 第 88 轮核对 Windows 磁盘管理后纠正：**`new disk` 是原 E 盘（400GB NTFS，已用约 63GB，约 16%），昨天压缩出的 431.20GB 未分配空间因未建分区，在磁盘工具默认视图中根本不显示**。照 87 轮抹掉会删光 E 盘数据。
- **磁盘 0（931.50GB）真实布局（第 88 轮逐区核对，从左至右）**：

  | 分区 | 容量 | 说明 |
  |---|---|---|
  | EFI 系统分区 | 200MB | 已是 200MB，满足 OpenCore + Windows 双引导 |
  | C: | 99.25GB NTFS | Windows 系统盘（macOS 里显示 `disk1s3`） |
  | Windows 恢复分区 | 872MB | 勿动 |
  | new disk (E:) | 400.00GB NTFS | 原数据盘，约 63GB 文件，**绝不能抹** |
  | 未分配 | 431.20GB | 压缩 E 盘得出的空白空间，**这才是目标** |

- **改正方法（第 88 轮最终版，最防错）**：
  1. 先在 Windows 磁盘管理里把 431.20GB 未分配「新建简单卷」，卷标起好认的名字如 `macOS_Install`（NTFS/exFAT 均可），使其在两个系统里都可见、不会认错；
  2. 重启进恢复界面 → 磁盘工具 → 左上角「显示 → 显示所有设备」；
  3. 只单击 `macOS_Install`（核对容量 431.20GB），「抹掉」→ 名称 `macOS`、格式 APFS（GUID 分区图）；绝不选物理盘整盘、绝不选 `new disk` 或 `disk1s3`；
  4. 退出磁盘工具 → 安装 macOS → 目标选刚抹好的 `macOS` 卷。安装中自动重启 2–3 次，每次在 OpenCore 菜单选新出现的 macOS 安装项继续，不要回头选 U 盘恢复项。
- **引导合并提醒（第 14–15 轮）**：把 U 盘的 `EFI/OC` 与 `EFI/BOOT` 复制进硬盘 200MB ESP 时，**只替换 `BOOT/BOOTx64.efi` 并新增 `OC` 文件夹，不要删除/覆盖 `EFI/Microsoft`**，否则 Windows 引导丢失（数据仍在，可用 Windows 安装盘/PE 修复引导）。

### 节点 13｜恢复安装提示「需要互联网连接才能安装 macOS」

- **时间**：2026-12-13（第 89–90 轮，抹盘之后、点继续安装时）
- **具体报错**：弹窗 `需要互联网连接才能安装 macOS。`
- **失败原因**：🔍 恢复环境出不了网。在线恢复镜像安装需要联网拉完整文件；配置里 `itlwm.kext`（Intel Wi-Fi）处于关闭（节点 08 的隔离状态延续至今），恢复环境无法手动连加密 Wi-Fi，只能靠有线；有线用 `RTL812xLucy.kext`，若板载网卡实际型号不匹配或 DHCP 未分配 IP，也会无网。
- **改正方法（第 89–90 轮）**：
  1. 不改配置的最快办法：手机数据线开 USB 网络共享（安卓）直供恢复环境，弹窗点「好」→「继续」；
  2. 或直接把网线插主板后置 RJ45，无需重启，等路由分配 IP 后点「继续」（第 90 轮）；
  3. 验证/排查：在恢复界面「实用工具 → 终端」执行 `ifconfig | grep "inet "`（或 `ifconfig` 看是否有 `192.168.x.x`/`10.x`，只有 `127.0.0.1` 即没拿到 IP）；`ping -c 3 apple.com` 能回即通。若插线仍无 IP，进 Windows 设备管理器确认板载网卡型号再换驱动：Realtek RTL8125 → `LucyRTL8125Ethernet.kext`；RTL8111 → `RealtekRTL8111.kext`；Intel I225-V/I226-V → `AppleIGC.kext`。
- **结果**：对话后续已进入「已安装系统」阶段（节点 14），说明联网安装最终走通；具体用的是插网线还是 USB 共享，对话未以文字确证。

### 节点 14｜装后有 NullMoth 日志但进不了图形登录界面；实际 boot-args 仍残留 nv_disable=1

- **时间**：2026-12-13；跑码截图（第 91–92 轮）与日志 `opencore-2026-12-13-142056`（14:20:56，第 93 轮）
- **具体报错/现象**：
  - 第 91 轮截图按当时判读已出现图灵/TU106、`8192 MB VRAM`、`GSP-RM is running on the card under macOS`、`Loading NVIDIA UNIX Open Kernel Mode Setting Driver... (NullMoth Systems)`，并在跑 `boot_guard`，右上角有文字重叠/撕裂；正常等待参考 15–45 秒（重建内核缓存时最长 1–2 分钟）应切入桌面，超过 2 分钟静止即异常；
  - 第 92 轮定格画面含 `[non-fatal] unable to accelerate context: com.apple.UserSelector` 与 `com.apple.activateSettings`——登录界面进程已跑起来，只是图形上下文加速失败，文字控制台盖着画面；`bluetoothd` 反复打印是后台轮询，不是卡死证据；
  - 第 93 轮日志实际传递的参数（偏移 19:119 / 19:159）为：
    `-v debug=0x100 keepsyms=1 nv_disable=1 -wegnoigpu revpatch=sbvmm amfi_get_out_of_my_way=0x1 ipc_control_port_options=0 npci=0x2000 slide=35`
    02:215 之后顺利走到 `#[EB|LOG:EXITBS:START]`（偏移 22:215），即 OpenCore 交接正常，卡点在内核的图形阶段。
- **失败原因**：✅ 当前实际引导的 EFI 里 `nv_disable=1` 还在，强行把 RTX 2070 锁在无加速 VESA 帧缓冲，NullMoth 驱动接管不了 WindowServer（第 92–93 轮共识）。为何改了没生效：第 93 轮给出两种可能——**改错了 EFI 分区**（改了硬盘 ESP 却从 U 盘引导，或反之）或改后未 `Reset NVRAM`，主板仍用旧 NVRAM 缓存参数。
- **改正方法（第 92–95 轮，执行后在对话内未取得验证结果）**：
  1. 打开**当前正在引导的那个分区**的 `EFI/OC/config.plist`，在 `NVRAM -> Add -> 7C436110-AB2A-4BBB-A880-FE41995C9F82 -> boot-args` 删掉 `nv_disable=1`（顺带删 `-igfxvesa` 若有），保留 `-wegnoigpu`、`npci=0x2000` 等；保存后重新打开文件搜索确认无残留；
  2. 进 OpenCore 菜单**先选 Reset NVRAM**，自动重启后再选 macOS 硬盘项启动；NullMoth 初始化时 5–15 秒切换黑屏属正常；
  3. 第 94–95 轮同时要求把 `NVMeFix.kext`、`CpuTopologyRebuild.kext` 的 `Enabled` 改为 `true`（前提：`EFI/OC/Kexts/` 里确有这两个文件夹）并输出了完整 XML。
- **证据评价/风险提醒**：第 3 步是与删 `nv_disable=1` 捆绑的三变量改动，若失败将无法定位是哪一项所致；且 `CpuTopologyRebuild` 在节点 05 曾被当作嫌疑临时关掉。**建议执行顺序：先只删 `nv_disable=1` + Reset NVRAM 验证进桌面，再单独评估 NVMeFix/CpuTopologyRebuild**。对话结束时（第 96–97 轮转去整理报错清单）此修复**尚未被结果确认，不可写为已解决**。
- **后续实测更新（2026-12-13 下午至深夜，EXP-03 / EXP-04）**：
  - **EXP-03 已执行，结果为「撕裂定格」**：14:51:52 写入的 config（64074 字节，SHA256 `CE198E8A…685E4E`，三变量捆绑：删 `nv_disable=1` + 开 `CpuTopologyRebuild` + 开 `NVMeFix`）经 14:54:11 的 Reset NVRAM 启动（日志 `145411` 以 `Restoring FW NVRAM` 结尾）后实际验证生效——日志 `opencore-2026-12-13-145507` 中 `#[EB|MBA:NV]` 已无 `nv_disable=1`（`-wegnoigpu ... npci=0x2000 slide=43`）、`Perform boot MacOS`、Prelinked 12 个 kext 全 Success（含新开的 CpuTopologyRebuild v2.0.2、NVMeFix v1.1.4）、GOP 11 modes、MMIO saved 278672KB、47:271 正常走到 `EXITBS:START`（14:55:54）。**OC 阶段结论：无任何报错，不要再为这一步改 OC 配置。**
  - **屏幕证据（EXP-03 的实际卡点）**：截图 `cdc3e0bf6dc70b46f66f0fa6e3449308.jpg` 显示内核已跑到用户空间（APFS 卷快照挂载、en0 Link up），停在 `NVRM-xnu: starting the NVIDIA card: 85 s left (not a freeze)`；截图 `cf67eb96971fc982791c1cd690a5d2af.jpg` 显示倒计时后画面撕裂重叠，并循环刷 `Failed to load kext com.apple.driver.IOVersatile (error 0xdc00800e) / can't resolve dependencies`、`Couldn't alloc class "IOVersatileHWA/Nub/SoftBitstreamManager"`，伴随 `AppleKeyStore ... unexpected session uid: -1 requested by: bluetoothd`（登录会话未建立的后果，不是原因）。用户确认：**倒计时走完后变为第二张图的撕裂状态，画面不动，不自动重启**。即故障点已收敛到「NullMoth 接管显卡的瞬间」，不在 OpenCore，也不在 APFS/网络（NAT64 刷屏为无害噪音）。
  - **EXP-04 已执行（结果见下；禁止重复 EXP-03 的捆绑组合）**：以 EXP-03 配置为基线，**只**把 `CpuTopologyRebuild.kext` 的 `Enabled` 改回 `<false/>`（64075 字节，SHA256 `73A515FD…F72CC`），其余不变（`nv_disable=1` 仍删除、NVMeFix 仍开启）。改前备份为 `config.plist.bakup_tearing145507_before_cputopo_off`（双分区各一份）；改后 U 盘 `F:\EFI\OC\config.plist` 与硬盘副本 `E:\EFI\OC\config.plist` 哈希一致、XML 解析通过，2026-12-13 23:28 部署完毕。判定标准：选 MacOS 启动，等满 NVRM 85 秒倒计时再加 60 秒——若撕裂消失并进登录/桌面，则 CpuTopologyRebuild 为本次撕裂的元凶并保持关闭；若仍同样的撕裂定格，则 CpuTopologyRebuild 洗清嫌疑，执行台账中预登记的 EXP-05（只删 `amfi_get_out_of_my_way=0x1`、保留 AMFIPass、Reset NVRAM）。
  - **EXP-04 结果：失败，CpuTopologyRebuild 洗清嫌疑（2026-12-13 深夜回填）**。用户实测仍是倒计时后撕裂、未进桌面；按 Enter 键有反应、会跑一段代码，循环重复直至 `Couldn't alloc class "IOVersatileSoftBitstreamManager"` 行，说明内核未死、控制台输入有效，是卡在接管后段反复重试。新截图 `f65dd086aea9e1b3188778436925d370.jpg` 显示 NVRM 完整走完倒计时（85→70→55→40→25→10 s left）并打印 `boot guard / boot raster: head 0 ... 2208x1125 @60Hz MEASURED`、`PASS 1 REACHED: RM initialised, private state built, GSP firmware requested`、`bus master + memory enabled`、MSI armed、`RmInitAdapter`、`Successfully mapped framebuffer and registers`，最后停在 `final mappings; regs: 0x53000000 ...` 一行；截图 `f6645f9cc2796077ff3ace6c63c0ab9e.jpg` 显示撕裂画面下已有 `loginwindow (200)` 启动、`AMFI: unable to accelerate context: com.apple.UserSelector / com.apple.activateSettings`，即登录窗口已拉起但图形上下文加速失败，IOVersatile 循环为并行噪音。结论：驱动-init 前半段全部成功，失败点在 `final mappings` 之后的 GSP 启动/模式切换阶段。
  - **EXP-05 已测，失败（2026-12-13 深夜回填）**：只删 `amfi_get_out_of_my_way=0x1` 后现象基本不变（新截图 `83f51997…` 仍止于 `final mappings` 那一行，NVRM 序列与 EXP-04 逐行一致；另一张为重复附件）。AMFI 双开嫌疑洗清。随后查 U 盘 `NullMoth/pkgroot/install.sh` 第 6 步发现方向反了：原厂要求 `amfi_get_out_of_my_way=0x1 amfi=0x80` **两项都要有**，缺失时 WindowServer 拒绝 NVIDIA Metal 插件；EXP-05 删掉唯一一项只会更缺。另查明驱动包为 NullMoth 3.4.1（Linux 620.70.06 移植，TU106 设备 ID `1F02` 在支持列表内），GSP 固件 `gsp_tu10x.bin`/`ucodes_tu10x.bin` 由 `fw_fetch.sh` 从 `.run` 包提取验签后装入 `/Library/NullMoth/nvfw`，安装脚本在任何变更前先验固件，故「装上了驱动」即意味着固件当时验签通过（系统侧复核留作 EXP-07）。
  - **EXP-06 已部署，部分通过（2026-12-13 深夜部署，12-14 凌晨回填结果）**：以 EXP-04 基线（`73A515FD…`）为准，在 boot-args 末尾补齐整组原厂参数——恢复 `amfi_get_out_of_my_way=0x1`，新增 `nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4`（全串：`-v debug=0x100 keepsyms=1 -wegnoigpu revpatch=sbvmm amfi_get_out_of_my_way=0x1 ipc_control_port_options=0 npci=0x2000 nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4`），新配置 64111 字节、SHA256 `661B4FC1…D3AF23`，双副本一致、XML 通过；EXP-05 配置已备份为 `config.plist.bakup_exp05_amfi_removed_done`。最关键单项是 `gfxrst=4`：install.sh 原文称 WhateverGreen 的开机画面拷贝（除非 `gfxrst=4`）会在驱动显示首次打开时读已释放的控制台映射并在 `IOFramebuffer::postOpen` 触发 panic，本机此前正是止步于显示打开瞬间；且 OC 每次启动覆盖 boot-args，安装脚本单独写 NVRAM 的 `gfxrst=4` 会被冲掉，必须写在 config.plist 里。测试要点：Reset NVRAM **一次**后选 MacOS（改 boot-args 必需），等满倒计时+60 秒；注意 Reset NVRAM 会清零驱动的 `nullmoth-nv-starts` 启动计数，Reset 后不要在每次重试时再 Reset，否则 boot guard「连续 2 次显示失败自动关驱动回 VESA」的护栏永不触发。通过→冻结该参数组；仍撕裂→转 EXP-07 查系统侧固件/kext 完整性，不再逐项猜参数。
  - **EXP-06 结果：撕裂消除，止步苹果 Logo（部分通过）**。新截图 `a39149db…` 显示 NVRM 序列干净走到 `final mappings` 后画面切换、无撕裂（与 EXP-03/04/05 的撕裂分界点一致，`gfxrst=4` 绕过了显示打开瞬间的 panic）；截图 `41c46a85…` 显示已进入苹果 Logo+进度条界面，进度条仅走头部一小段并卡住。截图中 `boot guard: start 1 counted again` 表明本次是 Reset NVRAM 清零后的第 1 次启动计数。结论：失败点已从「显示打开瞬间」后移到「Logo 之后、登录之前」（GSP 后续初始化或 WindowServer 等待图形设备阶段）。
  - **EXP-06b 已执行（同一配置不改任何参数，结果见下）**：断电重启后**不要 Reset NVRAM**，直接选 MacOS 启动并等满倒计时+60 秒（Logo 出现后总等待按 10 分钟计），重点记录：① NVRM 的 `boot guard` 行这次显示 start 第几次 counted（第 2 次？还是因显示已上来被判定成功而清除）；② Logo 进度条是否比上次走得更远或能进登录界面。判定：继续推进/进登录→只是首次 GSP 初始化慢，继续观察；原样卡 Logo→执行 EXP-07（单独禁用 WhateverGreen.kext，保留其余参数组；`-wegnoigpu` 随之失效但核显已在 BIOS 关闭，不受影响）。
  - **EXP-06b 结果：失败，与 EXP-06 现象不变（2026-12-14 回填）**。用户确认同配置复测仍卡苹果 Logo；日志 `opencore-2026-12-13-162233` 交叉确认本次启动无误（64111B、MBA 全参数 `slide=177`、WEG 正常注入、选 MacOS 入口），排除「改错配置/没生效」。boot guard 计数行用户未提供截图，已知结论仅为结果不变。由此确认卡 Logo 不是首次初始化慢、不是偶发，**EXP-06 配置原样禁止再重复启动测试**。
  - **EXP-07 已部署并完成验证（2026-12-14，结果见下）**：在 V-exp06（`661B4FC1…`，已备份为 `config.plist.bakup_exp06_logo_stuck_done` 双分区）基础上**只**把 `WhateverGreen.kext` 的 `Enabled` 改为 `<false/>`，其余一切不动（含 `gfxrst=4` 保留——无 WEG 时该参数惰性，留着可使本实验只差 WEG 一个变量；`-wegnoigpu` 同理失效，核显已 BIOS 关闭无影响）。新配置 64112 字节、SHA256 `EFEBB4A7…631BFE`，双副本一致、XML 通过。该依据与原版对齐：V-orig1401 的 Kernel.Add 里根本没有 WhateverGreen（附录 C）。测试要点：**不用 Reset NVRAM**（kext 开关直接读 config 文件；且不 Reset 可保留 boot guard 计数），选 MacOS 启动，等满倒计时+60 秒（Logo 后总计 10 分钟）判定。判定：进登录/桌面→WEG 与 NullMoth 冲突坐实，冻结「NullMoth 模式不用 WEG」；仍卡 Logo→WEG 洗清，执行 EXP-08 恢复 `nvfbheads=4 -nvkmsnosmooth`（那一步改 boot-args，需 Reset NVRAM 一次）。
  - **EXP-07 结果：失败，WhateverGreen 洗清嫌疑（2026-12-14 回填）**。用户确认 85 秒倒计时后仍卡苹果 Logo；日志 `opencore-2026-12-13-163032` 交叉确认（64112B、MBA 全参数 `slide=25`、Prelinked 列表已无 WhateverGreen、选 MacOS 入口）。即 WEG 开/关不改变 Logo 卡点，EXP-07 配置原样禁止再重复。
  - **EXP-08 已部署并完成验证（2026-12-14，结果见下）**：在 EXP-07 配置（`EFEBB4A7…`，已备份为 `config.plist.bakup_exp07_weg_off_done` 双分区，WEG 维持禁用）基础上**只**在 boot-args 末尾恢复 V-orig1401 的两个帧缓冲参数 `nvfbheads=4 -nvkmsnosmooth`（全串末尾：`... gfxrst=4 nvfbheads=4 -nvkmsnosmooth`），其余不动。新配置 64139 字节、SHA256 `D3E7B32D…63A8CD`，双副本一致、XML 通过。依据见附录 C 与 EXP-08 台账行（原版有、当前缺；截图中 head 1–3 未运行）。测试要点：改了 boot-args，**Reset NVRAM 一次**后选 MacOS（Reset 会清 boot guard 计数，只做这一次），等满倒计时+60 秒、Logo 后总计 10 分钟判定。判定：进登录/桌面→帧缓冲头声明缺失坐实，冻结该两项；仍卡 Logo→转 EXP-09 系统侧固件/kext 完整性核查（恢复终端），不再继续猜参数。
  - **EXP-08 结果：失败，原版帧缓冲参数组洗清嫌疑（2026-12-14 回填）**。用户确认 85 秒后仍卡苹果 Logo（截图 `dd5cd6d1…` 与 EXP-06/07 同一 NVRM 序列、止于 `final mappings`）；日志 `opencore-2026-12-14-104953` 交叉确认（64139B、MBA 含 `nvfbheads=4 -nvkmsnosmooth`、`slide=153`、WEG 未注入），另有 `104909` 为本次 Reset NVRAM 启动日志。即补回 `nvfbheads=4`/`-nvkmsnosmooth` 不改变卡点，EXP-08 原样禁止重复。
  - **EXP-09 已部署（系统侧只读核查，不改 config）**：不再动 OC 参数，改用 U 盘 1401 恢复终端直接读取已装系统，核查四项——① `/Library/Extensions` 下 NVRM/NVAccel/NVRMFB/NVRMAGDC/NMXAudio.kext 与 `/Library/GPUBundles/NVMTLDriver.bundle` 是否齐全；② `/Library/NullMoth/nvfw/nvidia/620.70.06/` 四个固件文件（重点 TU106 的 `gsp_tu10x.bin` SHA256 应为 `92af243e…83fd8`、`ucodes_tu10x.bin` 应为 `db482009…a4f`，与 `fw_fetch.sh` 引脚一致）是否存在且哈希正确；③ `/Library/NullMoth/driver-version`、`added-boot-args`、`lastgood.log` 与 `/Library/KernelCollections/AuxiliaryKernelExtensions.kc` 时间戳；④ `/Library/Logs/DiagnosticReports/` 有无 panic 日志。判定：固件缺失/哈希不对→在系统内按 README 用 U 盘 `.run` 文件重跑 `install.sh` 补装固件；文件齐全哈希正确→问题在驱动与本机显示链路/GSP 握手本身，带 `final mappings` 后日志与 panic（如有）找 NullMoth 上游，不再改 OC。
  - **EXP-09 扩展核查（2026-12-14 项目审计后加入，仍只读）**：除上述四项外，必须加查 `Library/NullMoth/lastgood.log`/`bootguard.log`、`Library/GPUBundles/nvmtl-allow.txt` 的 644 可读性与 `nvmtl/aircache`+`spvcache` 的 `_windowserver:wheel` 属主、`Library/Logs/DiagnosticReports/WindowServer*.ips`、NVRAM 的 `nullmoth-nv-starts`/`nullmoth-nv-ok`/`nullmoth-remove`/`nullmoth-ws-loop`。依据：`install.sh` 第 585–589/753–759/897–905 行记录过一条与当前卡 Logo 高度吻合的 WindowServer/Metal 崩溃回路；若 `bootguard.log` 出现 `WindowServer keeps dying` 或 allow-list 不可读，先修权限再重启，不要继续猜 OC 参数。已做成 U 盘只读脚本 `F:\NullMoth\exp09-audit.sh`，恢复终端运行 `sh /Volumes/1401/NullMoth/exp09-audit.sh` 即可（自动找 Data 卷、跑 `nullmoth-installed.sha256` 的 67 个包内文件 + 4 个固件校验）。
  - **关于 85 秒倒计时的释义（2026-12-14 用户提问后补记）**：`NVRM-xnu: starting the NVIDIA card: N s left (not a freeze)` 是驱动自己的等待预算，不是人工设定的等待时间——驱动在等 GSP-RM 固件启动握手完成，约每 15 秒打印一次剩余量（85→70→…→10），期间其他内核日志（APFS tx_flush、AMFI、spindump 等）仍在穿插输出，说明只有等显卡的线程在阻塞、系统其余部分在继续跑；中途的 `busy timeout[0], (60s): 'NVRM'` 是另一线程等 NVRM 锁的 60 秒超时。倒计时归零后驱动继续打印 `boot raster / PASS 1 REACHED / final mappings`，证明它不是「卡死在倒计时里没工作」，而是「初始化前半段能跑、GSP 握手慢」。但需要等满 85 秒预算本身就是异常信号：原生 Linux NVIDIA 驱动的 GSP 初始化通常在数秒内完成，这里作者预留长预算并反复写 `(not a freeze)` 正是因为 macOS 侧从系统内加载固件（`GSP boot from inside macOS`）这条路径慢而脆弱。后续判定口径：等满倒计时归零+2 分钟 Logo 静止即可判与此前同一失败，不必每次都等满 10 分钟；10 分钟仅是 EXP-06 首次出现 Logo 卡点时的保守上限，EXP-06b/07/08 复现同一图形后已无必要重复长等。
- **附带非致命提示**：同一份 14:20:56 日志前段有 `GoldenGate` 主题图标 `Not Found`——`Misc -> Boot -> PickerMode = External` 启用了 `OpenCanopy.efi`，但 `EFI/OC/Resources/Image/` 缺少对应主题资源。只影响选单图标，不影响启动；需要修就补匹配版本的 `OcBinaryData`，或把 `PickerVariant` 改成现有主题名。

### 节点 15｜配置审查中发现的潜在隐患（未证明是开机失败原因）

> 以下来自第 30、38、44、94 轮及旧版节点 4–7 的逐项审查。它们是风险项/待办，不是已证实故障，不要与上面的卡点混为一谈。

1. **WhateverXe.kext 与核显注入残留**：早期配置同时加载了给 Intel 核显的 `WhateverXe.kext`，并在 `DeviceProperties` 里给 `PciRoot(0x0)/Pci(0x2,0x0)` 注入旧式 `framebuffer-stolenmem` 等参数，而当时 SMBIOS 是无核显的 `MacPro7,1`、输出走 RTX 2070，属逻辑冲突（第 30、38、44、50 轮）。改正：删该核显属性整块、禁用 `WhateverXe.kext`。
2. **AMFIPass 与启动参数（已定论，2026-12-14 复核）**：`AMFIPass.kext` 与 `amfi_get_out_of_my_way=0x1` 不是二选一。NullMoth 3.4.1 的 `install.sh` 明确要求 `nvfb=1 nvaccel=1 amfi_get_out_of_my_way=0x1 amfi=0x80` 同时存在（否则 WindowServer 拒绝 Metal 插件，报 `Failed to create MetalDevice`），EXP-05 也已实测删掉该参数会回到撕裂。**当前定论：保留 AMFIPass + 两个 AMFI 参数，禁止再删 `amfi_get_out_of_my_way`；本条不再是待办。**
3. **13 代大小核相关补丁（2026-12-17 起重新启用，见「CPU 大小核拓扑栈恢复」CPU-01/CPU-02 节）**：`CpuTopologyRebuild.kext`（v2.0.2）与三条 `force HT enabled` 补丁当前均为 **Enabled**（`ProvideCurrentCpuInfo=true` 保留）；CPU-01 恢复该栈后 Geekbench 6 单核/多核由 1517/12744 升至 1683/13338（`ctrsmt=full`），CPU-02 去 `ctrsmt=full` 的默认模式为 1568/13991（多核最高），**当前定版为默认模式（boot-args 无 `ctrsmt=full`）**。EXP-04 曾只关该 kext 未见现象变化，那是卡 Logo 阶段的事、与本性能栈不冲突。**注意**：上游 README 注明该栈在 verbose 启动下可能偶发随机启动失败；如遇早期卡死先按 CPU-02 备份回滚，不要盲目重试。
4. **`NVMeFix.kext = <false/>`**：Windows/macOS 共用同一块非苹果 NVMe时，APST 电源状态切换异常、高待机功耗或睡眠唤醒报错风险。最后一次审查（第 94–95 轮）要求改 `true`（需确认 Kexts 目录内实体存在）。
5. **USB 使用通用映射 `UTBDefault.kext`**（+ `USBToolBox.kext`）：安装阶段够用，但 B760M 物理口可能超过单控制器 15 端口上限，装好后可能部分 USB 失灵或睡眠异常；第 53 轮同时明确：`EXITBS:START` 阶段 USB 驱动尚未加载，USB 映射**不是**该阶段卡死原因（那时若映射有问题，表现会是后段的 `Waiting for root device`/禁止符号或进系统后掉口）。改正：进桌面稳定后用 USBToolBox 按实插设备生成专属 `UTBMap.kext` 替换 `UTBDefault.kext`，装机阶段不要为它反复折腾；U 盘物理上插后置黑色 USB 2.0 口。
6. **无线/蓝牙/声卡驱动关闭**：`itlwm.kext`、`IntelBluetoothFirmware.kext`、`IntelBTPatcher.kext`、`BlueToolFixup.kext`、`NMHDA.kext`（实验声卡）在审查时均为 `false`。其中无线/蓝牙是节点 08 排查期主动隔离的，属预期内临时状态。改正顺序：先进桌面并稳定显卡 → 再确认板载芯片实际型号（Intel AX211 或 Realtek，以 Windows 设备管理器为准）→ 逐个启用、逐个验证。注意 `itlwm` 与节点 08 的 PCI 卡点关联，进系统前不要提前全开。
7. **来路不明的 PCI 路径注入**：第 42 轮指出早期 `DeviceProperties` 里有 `PciRoot(0x0)/Pci(0x1c,0x2)/Pci(0x0,0x0)` 一类其他主板的路径，在本机未必对应板载网卡。处理原则：借鉴同款主板成功 EFI（技嘉 B760M AORUS ELITE AX + 13600K 的公开仓库）时**只搬运 Booter/ACPI/核显隔离等底层项，不要整包覆盖**（第 54 轮），且逐项核对实体路径。
8. **SMBIOS 为 `MacPro7,1`**（`ProcessorType 3841`）：与「核显参与输出」的配置互相矛盾时，以核显注入/驱动的取舍为准（本对话路线是关核显+独显输出）。第 31 轮的 `iMac20,2` 仅是对照测试备选，未采用。

### 节点 16｜双系统切换后时间乱（差 8 小时）

- **时间**：系统装好后发现；Windows 侧于 2026-12-13 23:19 修复并验证（EXP-T01）。
- **具体现象**：macOS 与 Windows 来回切换时时间互相改错，呈时区级偏差（中国为精确 8 小时，分钟部分准确）。
- **失败原因**：✅ 双重根因——① macOS 将主板 RTC 视为 UTC 写入，Windows 默认将其视为本地时间，每次切换都被对方「纠正」一次；② Windows 侧只读检查显示 `RealTimeIsUniversal` 注册表值缺失、W32Time 为手动启动且时间源为 `Local CMOS Clock`（从未和网络对时，修复前 Windows 显示 15:18，与实际 23:19 差 8 小时）。
- **改正方法（Windows 管理员 PowerShell，EXP-T01 已执行并验证）**：
  ```powershell
  reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f
  Set-Service W32Time -StartupType Automatic
  w32tm /config /manualpeerlist:"ntp.aliyun.com time.apple.com" /syncfromflags:manual /reliable:NO /update
  Restart-Service W32Time -Force
  w32tm /resync /force
  ```
  验证结果：`RealTimeIsUniversal = 0x1`、服务 `Running/Automatic`、源为 `time.apple.com`（Stratum 3，Last Successful Sync 2026/12/13 23:19:55），显示时间由 15:18 跳回正确的 23:19。
- **踩过的弯路（不要重复）**：第一次在普通（非管理员）PowerShell 里执行上述命令，四条全部 `Access is denied / 0x80070005`，无任何生效。必须右键开始菜单选「终端（管理员）」并在 UAC 点「是」后执行；可先用 `[Security.Principal.WindowsPrincipal]...IsInRole(Administrator)` 确认 `IsAdmin=True` 再动手。
- **✅ 已验证（2026-12-15）**：用户确认 macOS/Windows 双系统来回切换后时钟无跳变问题。节点 16 双侧均已修复并验证，关闭未决项；后续若再现时差问题，按本条 Windows 侧命令复核（`RealTimeIsUniversal=1`、W32Time 自动对时）。

### 节点 17｜项目审计（2026-12-14，只读，不改任何配置）

- **背景**：应在「EXP-08 失败后、EXP-09 未回填」时点做全面检查。审计范围：双分区 EFI 一致性、`config.plist` 关键项、kext 启用状态、NullMoth 包完整性、boot guard/install.sh 失败模式、日志占用。
- **结论（按优先级）**：
  1. **当前最该做的是 EXP-09 证据回流，不是继续改 OC**：boot-args 组已冻结，EXP-06b/07/08 三次失败现象完全一致（倒计时→卡 Logo），剩余变量都在系统侧（固件/Metal 插件/权限）。不要再加删 boot-args、换 WEG、换 SMBIOS。
  2. **上游兼容性存疑，不是本机配置错误**：`F:\NullMoth\BASELINE-IDENTITY.json` 只把 macOS 15.8.1 + RTX 5060 列为 qualified，**macOS 26 为 unqualified**；`system-profile.json` 自己也标 `identity_status: build_bound_live_unverified`。若 EXP-09 全部正常，应带日志找 NullMoth 上游，而不是继续猜 quirk。
  3. **EXP-09 已回填（2026-12-14）：二分结果是「已到 launchd 且 WindowServer 进程稳定」，失败在显示呈现层**：审计当时的头号嫌疑（`install.sh` 第 585–589 行的 `nvmtl-allow.txt` 0600 → WindowServer 崩溃回路）已被排除——allow-list 为 644、`aircache/spvcache` 属主正确、无任何 `WindowServer*.ips`、NVRAM 无 `ws-loop/remove`。**判读口径修正**：bootguard 的 `the desktop came up and stayed up` 只代表「同一个 WindowServer PID 存活 45 秒且无新增 .ips」（install.sh 第 791 行），**不是肉眼看见桌面**；它在 EXP-03/05/06/06b/07/08 每次启动都触发，与屏幕卡 Logo 同时成立。故当前故障层收窄为：WindowServer/loginwindow 已在跑，但画面仍停在开机 Logo 帧缓冲、未切换到登录界面 scanout。
  4. **双分区 EFI 已完全同步（127 个文件逐一哈希一致）**，`hackintosh.md` 与 `config.plist.bakup_original` 也已复制到 F:。**以后每次改 E: 必须同步 F:**，否则 U 盘救援盘会悄悄过期。
  5. **Reset NVRAM 是 boot guard 的消音器**：每次重试都 Reset 会把 `nullmoth-nv-starts` 清零，护栏永不触发、证据也丢。只有改 NVRAM 键值时 Reset 一次（已写入第 5 节第 3 条）。
  6. **验收标准要升级**：能进安装器 ≠ 装好了；bootguard 的 `desktop came up` 也 ≠ 装好了（见第 3 条修正）。真正的验收线是**肉眼看到登录界面并能完成登录操作**。**此线已于 2026-12-14 EXP-16 达成**（用户确认登录成功）；但桌面呈现质量验收未过（EXP-19 判定细化为：1920 直开全屏不闪、Dock 不花、接管停车覆盖 8MB 控制台、5 分钟内 mapped/refused 不打满，见 EXP-19 行）。在它（呈现质量线）达成前，同样不启用 itlwm/BT、不做 USB 定制、不做睡眠验证。
- **非阻塞小项（知道即可，别和卡 Logo 混为一谈）**：
  - `AppleMCEReporterDisabler.kext` 在 Kexts 目录但未加入 `Kernel → Add`，无害；保留或删除都行。
  - `NMHDA.kext` 的 Min/MaxKernel 是 24/24.99（Sonoma 范围），macOS 26 下本就不加载；声卡走 NullMoth 的 `NMXAudio`。
  - `DeviceProperties` 里 `PciRoot(0x0)/Pci(0x1c,0x2)/Pci(0x0,0x0)` 的 `built-in` 来源不明；进桌面后用 `ioreg` 核对实体再决定删留（节点 15 第 7 项）。
  - F: 根目录 50 个 OC 日志共 ~12.5MB，F: 剩 14.4GB；EXP-09 后可清理旧日志，保留 EXP-05 之后与每次实验的「确认日志」。
  - `system-profile.json` 是安装时快照，不是当前系统状态；不要拿它当「已适配 macOS 26」的依据。
- **审计新增产物**：`F:\NullMoth\nullmoth-installed.sha256`（67 个包内文件 + 4 个固件引脚，共 71 行，已用包根自检 67/67 OK）、`F:\NullMoth\exp09-audit.sh`（恢复终端只读脚本，自动找 Data 卷、跑校验、打印 boot guard/NVRAM/WindowServer 证据）。

---

## 3. 对话收敛出的阶段化基线（以后照此分阶段，不要混改）

### 安装阶段（VESA 基础显示、先进恢复界面）

- BIOS：`Above 4G Decoding = Enabled`、`CSM = Disabled`、Secure Boot = Disabled、`Initial Display Output = PCIe 1 Slot`、`Internal Graphics = Disabled`、Re-Size BAR = Disabled/无此项（2070 不支持，见节点 02）。
- boot-args 基线（安装期 VESA 版，仅作历史参考）：`-v debug=0x100 keepsyms=1 nv_disable=1 -wegnoigpu revpatch=sbvmm amfi_get_out_of_my_way=0x1 ipc_control_port_options=0 npci=0x2000`。**装后 NullMoth 阶段不要照抄这一串**；节点 15 第 2 条已定论两个 AMFI 参数都要保留，当前实际基线见第 7 节版本速查的 V-exp08。
- Kext：`itlwm` 与 Intel 蓝牙三件套禁用；`WhateverXe` 禁用并删除核显 `DeviceProperties`；`CpuTopologyRebuild`/HT 补丁装机期按当时能进恢复的那版冻结（见节点 15 第 3 项）；WhateverGreen 放在 Lilu 之后且确认实体文件已复制进 `EFI/OC/Kexts/`（第 65–67 轮曾「只改 plist 没放文件」的隐患提醒）。
- UEFI：`ReconnectGraphicsOnConnect = false`（**绝不要打开**，见节点 09）；`ProvideConsoleGop = true`；Resolution 安装期可用 `1920x1080` 诊断，进系统后再决定是否改回 `Max`。
- Quirks：`ResizeAppleGpuBars = 0`、`UEFI -> Quirks -> ResizeGpuBars = -1`（节点 10 最终版）；`Booter` 内存组合以日志确认能越过 EXITBS 的那组为准（节点 07），不要再翻。
- 每次改 boot-args/NVRAM 后：先 `Reset NVRAM`，并用新日志的 `#[EB|MBA:NV]` 行核验参数真的生效。

### 装后阶段（NullMoth 硬件加速）

- 只在这一阶段删除 `nv_disable=1`（及 `-igfxvesa` 若有），保留 `-wegnoigpu`、`npci=0x2000`，然后 Reset NVRAM（节点 14）。删完仍黑屏/重启循环，则回退到安装阶段 boot-args 并留存新日志，不要连环改其它项。**当前实测状态（2026-12-13 深夜）：EXP-03 捆绑版、EXP-04（仅关 CpuTopologyRebuild）、EXP-05（仅删 amfi 参数）均已测出接管撕裂，后两者嫌疑均已洗清；EXP-06（SHA256 `661B4FC1…`，补齐 NullMoth 3.4.1 `install.sh` 要求的 `nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4` 参数组）已测**部分通过：撕裂消除、止步苹果 Logo**；EXP-06b 同配置复测已确认仍卡 Logo（失败）；EXP-07 只禁用 WhateverGreen 已测仍卡 Logo（失败）；EXP-08 只恢复 `nvfbheads=4 -nvkmsnosmooth` 已测仍卡 Logo（失败）；现执行 EXP-09 只读核查系统侧固件/kext（不改 config、保持 V-exp08 基线），细节见第 7 节台账。**
- 进桌面确认 `关于本机/系统信息 → 图形卡` 显示 RTX 2070 且无感叹号、分辨率/动画正常后，再做：USB 定制（UTBMap）、逐个启用无线/蓝牙/声卡、NVMeFix 与睡眠验证。

---

## 4. 已被推翻的错误建议（防复发黑名单，不要重试）

| 错误建议 | 出处 | 为什么错（日志证据） |
|---|---|---|
| 开 `ProvideCustomSlide`、关 `DevirtualiseMmio` 治 EXITBS | 第 79 轮外部分析 | 日志 `01:728 CSLIDE 1`、`54:398 slide=10` 已自动选好 slide；`52:683 MMIO devirt end, saved 278672 KB` 说明 DevirtualiseMmio 在本机有益，关掉反而真卡 EXITBS（第 80 轮逐条核对） |
| 手动写死 `slide=0` 或 `slide=151` | 第 79 轮 | 系统已自动分配可用 slide 并完整跑完内核，写死无意义 |
| BIOS 关 VT-d、关全部 E-Cores 治 EXITBS | 第 79 轮 | 日志 `57:666 AppleIoMapper [OK] Patch success`、`56:214 Patching MSR 35h ... Success`（已正确识别 14 核 20 线程）；关 VT-d 在 PVE 规划下还会破坏直通 |
| 再去开 `AppleXcpmCfgLock` | 第 79 轮 | 日志 `55:960 OCAK: [OK] Success XcpmCfgLock patch` 早已开启成功 |
| 把 `ReconnectGraphicsOnConnect` 设为 `true` 修复 GOP 交接 | 第 68/70 轮引入 | 直接制造节点 09 的 `GOP has 891057424 modes` 崩溃；自认引入见第 72 轮。**永远保持 false** |
| 接 N 卡时加 `-wegnoegpu` | 第 67 轮加入 | 把唯一输出的独显从设备树隐藏，WindowServer 无显示设备（第 69 轮纠正）。需要的是 `-wegnoigpu`（屏蔽核显） |
| 给 RTX 2070 加 `agdpmod=pikera` | 第 78/81 轮 | 该参数针对 AMD Navi 的 AGDP 检查；2070 走无加速 VESA、不加载该框架，完全无效（第 82 轮）。同理「MacPro7,1 黑屏必加 pikera」不要套用 |
| 把 `ResizeAppleGpuBars` 从 0 改 -1「彻底禁用」 | 第 81 轮（第 82 轮后半自认口误） | 0 才是 macOS 侧正确值（缩 BAR 至 256MB）；-1 在 BIOS 开 ReBAR 时反而可能因 BAR 过大卡死。需改的是给 Windows 的 `ResizeGpuBars → -1` |
| 「0 = 强制 1MB」之类 BAR 参数解释 | 第 81 轮 | 与 OpenCore 文档定义不符，已被第 82 轮纠正（见节点 10） |
| `SetupVirtualMap = false` 等内存项反复翻转 | 第 48/71/74 轮零散建议 | 与最终能越过 EXITBS 的组合（节点 07）冲突且无单变量验证；已越过 EXITBS 后**冻结 Booter 内存项** |
| 整段覆盖来路不明的完整 config.plist | 第 81 轮曾给出 | 会冲掉本机已验证的 13 代 CPU/ACPI（PR20–PR63）/USB 定制（第 82 轮警告）。要用本机文件逐项改，并跑 ocvalidate |
| 默认 Re-Size BAR 必须 Enabled、默认主板是微星、默认 CPU 无核显 | 第 16/40/3 轮 | 分别被节点 02、42 轮、CPU-Z 确认证伪。动手前先核对硬件清单，不要按模板假设 |
| 磁盘工具默认视图里直接抹「new disk」 | 第 87 轮 | 差点删掉 400GB E 盘数据（节点 12）。必须先「显示所有设备」+核对容量，或先在 Windows 建好命名分区 |
| 其次级连环归因（USB 映射导致 EXITBS 卡死、关 ReBAR 触发 PCI 卡死等） | 第 42/85 轮 | 第 53 轮已指出 EXITBS 发生时 USB 驱动未加载；第 85 轮把自己上一轮 prescribed 的 BIOS 变更又当成病因。**归因必须能被日志时间线支持，否则只记为嫌疑** |

---

## 5. 防复发操作铁律（每次改动 EFI 必查）

1. **先核对当前真正引导的分区再改文件**：是 U 盘 EFI、硬盘 ESP 还是备份文件夹，改前挂载确认（节点 14 的残留参数就是栽在这里）。改完要用新日志 `#[EB|MBA:NV]` 核验参数，而非只看编辑器保存成功。
2. **读日志有边界**：OpenCore txt 日志永远只记录到 `EXITBS:START`，之后的卡死必须看屏幕最后几行或 Verbose 跑码截图（第 62、79–80 轮）。不要拿 txt 结尾就是「卡在 EXITBS」下结论。
3. **只有改 NVRAM 键值才 Reset 一次，不要每次重试都 Reset**：修改 `boot-args`/`csr-active-config` 等 NVRAM 键值后，进 OC 菜单选一次 Reset NVRAM（空格显示隐藏项），否则旧缓存继续生效（第 50、93 轮实证）；但 **kext 开关、只读检查、同一配置复测都不要 Reset**，因为 Reset 会清零 NullMoth 的 `nullmoth-nv-starts` boot guard 计数，反复 Reset 会让「连续两次失败自动关驱动」的护栏永远不触发，也掩盖真实证据。
4. **单变量原则 + 实验台账**：一次只改一处（第 60 轮关 itlwm 的设计是范例），动手前先查第 7 节台账编号确认没做过同一组合，实验后当场回填结果（配置哈希/变量/屏幕与日志现象/结论）。禁止整份 plist 覆盖、禁止一次捆绑删参数+开 2 个 kext+改 BIOS；已做过且结果明确的组合（如 EXP-03）禁止原样重复。
5. **阶段分离**：安装期 VESA 参数（`nv_disable=1`）与装后 NullMoth 参数（删之）是两套基线，切换时整表替换并标注，不要在同一文件里叠加两阶段参数（节点 10、14）。
6. **Kext 开关与实体一一对应**：开启前确认 `EFI/OC/Kexts/` 有整个 `.kext` 文件夹（不是压缩包残缺文件）；判断文件完整性用大小+解压结构+SHA256 校验（第 33 轮）；`Lilu.kext` 始终排在最前，WhateverGreen 紧随其后；改完跑 ocvalidate / ProperTree 检查 XML 闭合与编码。
7. **越过 EXITBS 后冻结 Booter 内存映射项**：`RebuildAppleMemoryMap / EnableWriteUnprotector / SetupVirtualMap / DevirtualiseMmio / ProvideCustomSlide` 已被日志证明可用（节点 07），不要再来回翻转。
8. **单盘双系统防误删**：认盘以「卷标 + 精确容量」为准，不认默认视图顺序和盘符字母；抹盘前先在 Windows 给目标空间建命名分区（节点 12）；向 ESP 拷贝 EFI 时保留 `EFI/Microsoft`，只增 `OC` 并替换 `BOOT/BOOTx64.efi`；操作分区前备份 E 盘数据和当前 EFI。
9. **图形输出三要素每次核对**：线插 RTX 2070（哪个口有效要实测换口）、BIOS 首选输出 PCIe + 核显按当前阶段开关、`-wegnoigpu`/`-wegnoegpu` 绝不可互换写错（节点 10）；同时保持 `ReconnectGraphicsOnConnect = false`。
10. **冻结一版能用的 EFI 并按日期命名备份**（如 `EFI-2026-12-13-install-ok`），任何新改动都在副本上做；上下文里曾同时存在 config、config_2、config_4、config_5 多版并行，是反复改错文件的重要原因。双分区与本文档的同步方向、顺序、校验一律执行第 0 节（固定位置），不在此处另立版本。
11. **分享配置前给三码脱敏**：贴 config.plist/日志到公开渠道前，遮挡 `MLB`、`ROM`、`SystemSerialNumber`、`SystemUUID`。本次对话的公开分享中已包含完整三码，建议重新生成一套 SMBIOS 三码再对外分享（不要把三码写进本文档）。

---

## 6. 当前状态与未决事项（持续更新中，最新至 EXP-19 部分通过、HW-01/HW-02/HW-03 已验证通过、GPU-2/GPU-3 已录入（Dock 已修））

- ✅ 系统安装已走通重难点：分区调整（节点 01）→ 进入恢复（节点 07、10、11）→ 抹对磁盘安装（节点 12）→ 联网安装（节点 13）。
- 🔴 **当前唯一阻塞：已能进登录/桌面，但桌面呈现质量未验收——1920×1080 主画面已不花屏，Dock 条已由 GPU-3（IONDRVSupport 屏蔽）修复，预算打满/vblank 锁存待长时复测（EXP-19 冻结后 GPU-2/GPU-3 续测，2026-12-15）**（节点 14 / EXP-03→16 历史沿革见下；登录线已由 EXP-16 达成，详见本条尾部回填）。根因已收窄到 BAR1 预算：`ResizeAppleGpuBars=0` 把固件 256MB BAR1 缩到 64MB，分配持续被拒、硬件 vblank 锁存不上。删 `nv_disable=1` 已确认生效且 OC 阶段全绿；EXP-04（只关 CpuTopologyRebuild）已测**失败**——NVRM 已完成 PASS 1 并打印到 `final mappings`，loginwindow 亦已启动，仍撕裂循环、Enter 有反应但进不了桌面，CpuTopologyRebuild 嫌疑已洗清（禁止再反复开关）。EXP-05（删 `amfi_get_out_of_my_way`）已测**失败且方向被原厂文档推翻**。**EXP-06 已测部分通过**：按 U 盘 NullMoth 3.4.1 `install.sh` 第 6 步补齐原厂参数组 `nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4` 并恢复 `amfi_get_out_of_my_way=0x1`（配置 SHA256 `661B4FC1…`）后，**撕裂消除**（`gfxrst=4` 绕过显示打开 panic 已确认），画面干净进入苹果 Logo 界面，但卡在 Logo 进度条头部未进登录。**EXP-06b 已测失败**（同配置复测仍卡 Logo，日志 `162233` 交叉确认启动无误，EXP-06 配置原样禁止再重复）。**EXP-07 已测失败**（只禁用 WhateverGreen 后仍卡 Logo，日志 `163032` 交叉确认，WEG 洗清）。**EXP-08 已测失败**（恢复 `nvfbheads=4 -nvkmsnosmooth` 后仍卡 Logo，日志 `2026-12-14-104953` 交叉确认，参数组洗清）。**EXP-09 已回填（2026-12-14 恢复终端实跑，不改 config）**：kext/KC/GPUBundles 齐全、`nvmtl-allow.txt` 644、`aircache/spvcache` 属主正确、无 panic、无 `WindowServer*.ips`、NVRAM 仅 `nullmoth-nv-ok=1`；bootguard 8 条成功行经核对（install.sh 第 791 行标准 = 同一 WindowServer 存活 45 秒）覆盖每一次失败启动，证明已到 launchd 且 WindowServer 进程稳定——故障层收窄为显示呈现交接（Logo 帧缓冲不切换到 loginwindow）。固件已装哈希 EXP-09b 已关闭（恢复环境无 shasum/openssl/python3、perl 缺 Digest::SHA；最终 /sbin/md5 四固件 4/4 对齐实测引脚，日志 U 盘 `exp09b-result.log`）。**EXP-10 已测诊断成功**（2026-12-14，日志 `124524` 交叉确认）：安全模式成功进登录界面并登录，基座清白，故障坐实 NullMoth 显示交接，`-x` 已撤下不残留。**EXP-11 已完成并定位到 BAR1 预算耗尽**（2026-12-14，`exp11-result.log`）：EXP-08 批次模式设置成功（1920x1080 COMMIT、GOP console 已释放），随后 8MiB 显存申请被 `BAR1 budget spent (…/40828928)` 持续拒绝（自 02:52:36 起，尾窗内编号已至 #14336 未停）且硬件 vblank 被拒，画面停留在 boot raster；71 清单 48 过（含四固件 SHA256），失败为权限/未装路径/重签等非阻塞项。驱动字符串证实小 BAR1 有专门等待接管路径，2070 无 ReBAR 能力时本应缩放到 256MB，且有 `-nvrmsmallbar`/`-nvrmkeepbar1` 两个开关。**EXP-13 部分收获**：FB 阶段 BAR1 仍为固件 64MB@0x40000000、预算由此计算（与 256MB 缩放预期不符），但 NVRM 放置分支行被海量拒绝行淹没。为效率不再多跑收获轮次，**EXP-14 未通过**（只加 `-nvrmsmallbar`，日志 `133450` 确认生效，倒计时后 Logo 静止 3 分钟无变化）：256MB 缩放要么放置失败要么预算未随之扩容，必须看放置原文。**EXP-15 终判未果于统一日志**：过滤后全部批次（含 EXP-14 smallbar 批次）FB 侧完全一致（BAR1 64MB@0x40000000、预算 40828928、`BAR1 full` 数字逐字相同，证明 `-nvrmsmallbar` 未改变可见 BAR1/预算），且 NVRM 的 `bar1:` 放置行根本不在统一日志库内（只应存在于内核消息缓冲）。**EXP-12 单用户抓取已放弃**（照片证据：单用户下 diskutil/sudo/firmlink 均不可用、`mount -uw /` 被拒，仅 Preboot 可写且 dmesg 中 bar1 行已被刷屏挤出；三次 `-s` 启动后按用户要求停止，config 已恢复 V-exp08 基线）。放置原文的替代通道（安全模式 GUI 预置 LaunchDaemon 早期落盘）保留备用。现部署 **EXP-16**：V-exp08 基线只改 `UEFI → Output → Resolution` 为 `1024x768`（64138B/`C97103B0…6FA7A` 双分区一致、XML 通过，boot-args 不变），Reset 一次清掉固件残留的 `-s` 后正常启动——依据是被拒分配恰为一块 1080p 帧缓冲（8MiB）且预算仅剩约 7MB，更小 boot raster 约 3MB 可能塞得进预算；失败则二选一：LaunchDaemon 落盘抓原文，或带 EXP-11/13/14/15 全套证据升级上游。各实验已用日志字节数+MBA 参数交叉认批次（EXP-04=`233349`/64075B、EXP-05=`154809`/64048B、EXP-06=`160134`/64111B），认批次方法见第 7 节开头。**禁止重复 EXP-03 捆绑组合、EXP-04/EXP-05 原样；EXP-06 参数组冻结保留。** **EXP-16 已回填（2026-12-14 PST，部分通过）**：部署版 64138B/`C97103B0…6FA7A` 双分区一致；Reset 后日志 `opencore-2026-12-14-150237`（64138B、MBA 全参数 slide=184、无 `-x/-s/-nvrmsmallbar`）交叉确认生效。07:03:25 `boot screen: copied 1024x768 pitch 4096 (3072 KB)`，越过 Logo，**用户肉眼确认已能登录**——节点 17 的登录验收线达成。但登录后桌面实际模式仍为固件 **1920×1080@60**（`keeps the firmware's mode`、scanout 9024KB；`system_profiler` 复核），OC 分辨率不改变桌面模式。1080 下**持续抖动撕裂**（用户确认持续性）：`hw vblank` 07:05:09–07:06:04 以 0 次锁存连拒 12 次；`nvAllocVram(8388608)` 07:05:16 起持续拒绝，预算烧至 `40370176/40828928`（剩 458752B）；WindowServer 提交失败 `0xe00002be` 于 07:10:19、07:12:34。系统内把桌面改到 1024×768（07:25:15 `switchMode COMMIT … flipResult 0`，非配置实验）：切换瞬间事务错误爆发至 07:25:21 后停止，静态桌面不再闪（用户确认）；但 `refused_budget` 仍以同速上涨（23205@07:15:29→35109@07:26:37→41127@07:28:09→46347@07:30:40），`mapped/display bytes`（37224448/9502720）不变，vblank 只锁存切换那 1 次翻页、07:26:11 试满 12 次放弃；**1024 下拖窗口/看视频仍抖**（用户确认；该时段最后 5 分钟事务/WindowServer 提交错误为 0，抖动机制判读为无 vblank 锁存＋新表面分配被拒，非提交失败）。1024×768 仅为静态保底，不得冻结为最终方案。**新根因证据（OC 日志）**：`OCDM: RBAR 2/3 supports 0x1C0, sizing 0 results setting from 8 to 6`——固件 BAR1 本是 256MB（档位 8），`ResizeAppleGpuBars=0` 将其缩到最小支持档 64MB（档位 6），驱动 `placeLargeBar1`/`-nvrmsmallbar`（EXP-14）未能长回 256MB（放置失败原文仍未抓到）。节点 10「0 = 给 macOS 缩到 256MB」的结论适用于 BIOS 已开 ReBAR 的场景，本机无 BIOS ReBAR 选项、固件 BAR1 为 256MB@4GB 以下，故在本机该 quirk 是主动缩小、为害。**现部署 EXP-17（已部署待测）**：2026-12-14 07:32 PST 在黑苹果本机经 PlistBuddy 只改 **1401 U 盘**一份：`Booter→Quirks→ResizeAppleGpuBars 0→-1`（唯一变量；`Resolution=1024x768`、boot-args 全不动），备份 `config.plist.bakup_exp16_flicker_done`（64138B/`C97103B0…6FA7A`），新配置 64140B/`DA08797F…661A`，`plutil -lint` 通过、新旧解析 diff 仅此一行，不 Reset NVRAM。**ESP（new disk）副本尚未同步**（macOS 下 NTFS 只读），验证通过后从 Windows 同步 config 与本文档；截至 07:35 本机仍是 EXP-16 那次启动（uptime 33 分钟），EXP-17 未重启验证。判定：重启后以新 OC 日志 64140B + RBAR 不再 `8 to 6` 认批次；`BAR1 metadata: 256 MB`、`vram_budget_bytes` 远大于 40828928 且 `refused_budget` 不再上涨、vblank 能锁存，再把桌面切回 1920×1080 做拖窗/视频验收；仍 64MB 则放置原文问题未解，转 `-nvkmsnosmooth`（smooth takeover OFF，从未在桌面阶段测过）桌面单变量或 LaunchDaemon 抓放置原文/升级上游。 **EXP-17 已回填（2026-12-14 PST，部分通过）**：07:42 启动日志 `154225`（64140B、`ARB ARBAR -1`）确认生效；`BAR1 metadata: 256 MB`、预算 218169344B，该启动分配拒绝为 0、事务错误为 0——`ResizeAppleGpuBars=0` 缩小 BAR1 的根因假设确认。1024×768 下拖窗/视频明显好转（用户确认）。切回 1920×1080 则**花屏**：切换瞬间分配器自 BAR1 基址 `0x40000000` 起反复 `OVERLAPS THE CONSOLE — parking`，面板采样 `nonzero 0~2`（对比 1024 的 64/64）；1080 表面使 mapped 涨至约 211MB/218MB 后拒绝计数再现（165@07:55）。规律（用户实测＋日志）：**高→低切没事，低→高切花屏/黑屏**；往高切后即使切回 1024，当前会话画面仍花（表面内容已污染），重启回 1024 恢复。系统设置所选「1280×720」从未产生 1280 栅格（日志 COMMIT 只有 1920/1024，系缩放模式帧缓冲 1920），真 1280 栅格未测到。**现部署 EXP-18（已部署待测）**：1401 备份 EXP-17 版为 `config.plist.bakup_exp17_1024ok_1080garbled`（64140B/`DA08797F…661A`），唯一变量 boot-args 删 `-nvkmsnosmooth`（开 smooth takeover；该参数 EXP-08 仅在 Logo 阶段测过，vblank 在全部启动中未锁存、往高切的重叠停车均发生于其下），新配置 64125B/`FDE9B1F8…A95B`，`plutil -lint` 通过、解析 diff 仅 boot-args 一行，不 Reset NVRAM 先行（以新 OC 日志 MBA 行核验参数消失，未消失才 Reset 一次）。判定：重启落 1024 干净桌面→拖窗/视频；再**向上**切 1920 一次，无 OVERLAPS/空采样/花屏且运动不撕裂为通过；仍花则 EXP-19 候选改 `Resolution=1920x1080`（boot raster 与固件模式一致，BAR 已 256MB、8MiB 拷贝有余量），与 EXP-18 严格分开单变量。 **EXP-18 已回填（2026-12-14 PST，无改善）**：08:10 启动日志 `161057`（64125B，MBA 已无 `-nvkmsnosmooth`、未 Reset 即生效）确认至 1920 直开测试全程：vblank 仍连拒 12 次（08:14:45、2 次锁存后放弃）；开机 1920 阶段 `OVERLAPS THE CONSOLE` 停车照样出现（08:13:40，尝试 0–5 恰覆盖 3MB 的 GOP 1024 控制台区）；预算在 1024 桌面约 2 分钟即打满（08:15:39 mapped 214958080B、`refused_budget` 861 且续涨）。用户补充定位：**只有底部 Dock 一条花、桌面和窗口干净；把 Dock 改到左侧后花屏跟着 Dock 走；一进系统就花；杀 Dock 重建两次后花纹位置不变、图标仍可认**——排除随机/残留表面，判读为确定性表面布局错误（停车区只覆盖 3MB 控制台、落位表面与扫描区重叠，或 pitch 按 1920 栅格计算而 1024 显示）。本会话向上切 1920 后全屏花到不能用（用户确认：低→高切必坏、须强制重启，高→低切正常），重启直开 1920 后花屏勉强可用但闪屏严重（面板采样 08:31:12 nonzero 0~2＋停车重现，约 80 秒预算再打满，08:34:59 `refused_budget` 1062）。**现部署 EXP-19（已部署待测，用户确认留在 1920 继续优化、禁止再做低→高切换测试）**：1401 备份 EXP-18 版为 `config.plist.bakup_exp18_smoothon_1920direct_flicker`（64125B/`FDE9B1F8…A95B`），唯一变量 `UEFI→Output→Resolution` `1024x768→1920x1080`（`ForceResolution` 等其余不动；新配置 64126B/`E5BC9EB2…508B`，`plutil -lint` 通过、解析 diff 仅此一行，仅 1401，不 Reset NVRAM）。依据：停车 0–5 号恰覆盖 3MB 控制台，GOP 改 1920 后控制台占满固件帧缓冲 8128KB，停车区应覆盖完整扫描区、首个落位表面到扫描区之外；256MB BAR 下 boot 拷贝 8MiB 无压力。桌面偏好现已是 1920×1080，重启直达 1920、**全程不再做任何分辨率切换**。判定：新 OC 日志 64126B 且 `boot screen: copied 1920x1080 pitch 7680`、接管停车尝试应延伸至覆盖 8MB 控制台、面板首批采样、Dock（现左侧）是否干净、全屏闪屏有无、1/3/5 分钟 `mapped/refused` 增长曲线；若仍打满闪屏，则剩余根因是 1920 表面占用增长触及 256MB 上限（掩码最高仅 256MB），下一步在系统内减表面占用（如关闭透明效果、关闭 Dock 放大等系统内单变量，以实测为准）或带全套证据升级上游，禁止再用切换分辨率试错。**EXP-19 回滚**：1401 覆盖 `config.plist.bakup_exp18_smoothon_1920direct_flicker`（64125B/`FDE9B1F8…A95B`）重启回 V-exp18；次级回滚 `bakup_exp17_1024ok_1080garbled`（V-exp17）/ ESP 的 V-exp16，顺序见第 0 节，校验哈希后再启动。
- ✅ 双系统时间（节点 16 / EXP-T01）已双侧验证关闭（2026-12-15 用户确认切换无跳变）。
- 🔍 历史未决：节点 05 的 AppleCredentialManager 系列卡点最终是哪项组合解除的；节点 08 第一幕中 itlwm 与 npci 各自的贡献（记录不一致，已被后续状态覆盖，不再单独重测）。
- 待办：NullMoth 进桌面确认后，再做 USB 定制 UTBMap、Wi-Fi/蓝牙/声卡逐个启用验证、睡眠/唤醒；EFI 已完整迁入硬盘 ESP 并能拔 U 盘启动的验证（对话只演示过复制方法，未见拔盘验证记录；当前双副本哈希一致，拔盘测试时注意这一点）。

---

## 7. 实验台账（持续更新，动手前必查，防止重复实验）

> 规则：每次实验登记一行——编号、时间、基线配置（SHA256 前 8 位+字节数）、唯一变量、操作要点（是否需要 Reset NVRAM）、结果、结论。已登记且结论明确的组合**不要再原样重复**；要重测必须先写清这次与上次的变量差异。所有结论以日志 `#[EB|MBA:NV]` 行和屏幕最后几行为准，不凭「改对了」的口头判断。
> 认批次的方法：`F:\opencore-*.txt` 文件名时刻存在时区歧义（RTC UTC 与本地时间混杂），一律以日志内 `Loaded configuration of N bytes` + `#[EB|MBA:NV]` 实际参数认实验批次，不只看文件名时刻。每次改 boot-args 后通常会多出一份只以 `Restoring FW NVRAM` 结尾的 Reset NVRAM 日志，属正常现象、不是失败。

**配置版本速查**

| 版本 | 字节 | SHA256（前8位…后4位） | 关键差异 | 文件 |
|---|---|---|---|---|
| V-orig1401（1401 原始基线） | 63883 | `C53F1997…3669` | 2026-12-12 22:52 的 1401 builder 原版：无 WhateverGreen、iGPU 注入+WhateverXe 开、itlwm/BT 开、CpuTopology 开、三条 HT 补丁开、boot-args 含 `nvfbheads=4 -nvkmsnosmooth ctrsmt=full -igfxdvmt -allow3d -disablegfxfirmware`，无 `npci/gfxrst/-wegnoigpu`（对照详情见附录 C） | `config.plist.bakup_original` |
| V-old（装后 VESA 基线） | 64089 | `85D2C3DA…3CBA9` | boot-args 含 `nv_disable=1`；CpuTopologyRebuild 关；NVMeFix 关 | `config.plist.bakup_12132235_installed` |
| V-tear（EXP-03，撕裂版） | 64074 | `CE198E8A…685E4E` | 删 `nv_disable=1` + 开 CpuTopologyRebuild + 开 NVMeFix（三变量捆绑） | `config.plist.bakup_tearing145507_before_cputopo_off` |
| V-test（EXP-04，已测失败） | 64075 | `73A515FD…F72CC` | 与 V-tear 仅差 CpuTopologyRebuild 关 | `config.plist.bakup_exp04_cputopo_off_done` |
| V-exp05（已测，失败） | 64048 | `8C6A3BF9…44FCD` | 在 V-test 上只删 boot-args 的 `amfi_get_out_of_my_way=0x1` | `config.plist.bakup_exp05_amfi_removed_done` |
| V-exp06（已测：撕裂消除但卡 Logo，EXP-06/06b） | 64111 | `661B4FC1…D3AF23` | 在 V-test 基线上补齐原厂要求参数组：`nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4` 并恢复 `amfi_get_out_of_my_way=0x1` | `config.plist.bakup_exp06_logo_stuck_done` |
| V-exp07（已测，失败） | 64112 | `EFEBB4A7…631BFE` | 在 V-exp06 上只禁用 `WhateverGreen.kext`（与原版无 WEG 对齐） | `config.plist.bakup_exp07_weg_off_done` |
| V-exp08（已测，失败） | 64139 | `D3E7B32D…63A8CD` | 在 V-exp07 上只恢复 `nvfbheads=4 -nvkmsnosmooth`（WEG 维持禁用） | `config.plist.bakup_exp08_nvfbheads_done`（EXP-09 期间配置保持此版不动） |
| V-exp16（EXP-16 部分通过：能登录，1080 桌面持续抖动，1024 静态保底） | 64138 | `C97103B0…6FA7A` | 在 V-exp08 上只改 `UEFI→Output→Resolution` `1920x1080`→`1024x768`，双分区一致 | `config.plist`（EXP-17 部署前备份 `config.plist.bakup_exp16_flicker_done`，1401） |
| V-exp17（EXP-17 部分通过：BAR1 256MB 已验证，1024 运动好转、1080 往高切花屏） | 64140 | `DA08797F…661A` | 在 V-exp16 上只改 `Booter→Quirks→ResizeAppleGpuBars` `0`→`-1`（仅 1401 U 盘一份） | `config.plist`（1401，已被 V-exp18 覆盖）；1401 备份 `config.plist.bakup_exp17_1024ok_1080garbled`；ESP 仍为 V-exp16 |
| V-exp18（已测：无改善，vblank/重叠停车/预算打满与 EXP-17 相同） | 64125 | `FDE9B1F8…A95B` | 在 V-exp17 上只删 boot-args 的 `-nvkmsnosmooth`（仅 1401） | `config.plist`（1401，已被 V-exp19 覆盖）；1401 备份 `config.plist.bakup_exp18_smoothon_1920direct_flicker` |
| V-exp19（部分通过：1920 主画面已修，Dock 仍花、预算仍打满；GPU 线暂停，现为 HW-01 基线） | 64126 | `E5BC9EB2…508B` | 在 V-exp18 上只改 `UEFI→Output→Resolution` `1024x768`→`1920x1080`（仅 1401） | `config.plist`（1401）；备份见上行 |

| 编号 | 时间 | 基线 | 唯一变量（操作要点） | 结果 | 结论 / 下一步（禁止重复项） |
|---|---|---|---|---|---|
| EXP-01 | 2026-12-13 上午（第 60–63 轮） | V 当时版 | 只关 `itlwm.kext`、不加 npci（单变量设计） | 越过 `PCI configuration PC00` 进入 ACMTRM 阶段 | 🟡 相关性成立，itlwm 此后保持关闭。**进桌面稳定前不要提前重开 itlwm** |
| EXP-02 | 2026-12-13 午后（第 85–87 轮） | V 当时版 | boot-args 末尾加 `npci=0x2000`（与同轮 BIOS 输出改动捆绑，需 Reset NVRAM） | 进入恢复界面磁盘工具 | 🟡 已保留该参数。贡献无法与同轮 BIOS 改动完全分离，不单独重测 |
| EXP-03 | 2026-12-13 14:51 改、14:55 验证 | V-old | **三变量捆绑（反面教材）**：删 `nv_disable=1` + 开 CpuTopologyRebuild + 开 NVMeFix，Reset NVRAM 后选 MacOS | OC 日志全绿（`145507`），但 NVRM 倒计时结束后画面撕裂定格不动（截图 cdc3…/cf67…，含 IOVersatile 循环） | 🔴 已证明「捆绑组合」会撕裂，但元凶未定（nv_disable 删除是预期变量，另两项为污染变量）。**禁止原样重复 EXP-03 配置期望不同结果**；回滚基线用 V-old 备份 |
| EXP-04 | 2026-12-13 23:28 部署，深夜完成验证（日志 `opencore-2026-12-13-233349`，64075B，MBA 含 `amfi_get_out_of_my_way=0x1`、Prelinked 无 CpuTopologyRebuild，交叉确认） | V-tear (CE198E…） | **只**关 `CpuTopologyRebuild.kext`，不用 Reset NVRAM；选 MacOS 启动，等满 NVRM 85 秒倒计时+60 秒 | ❌ 未通过：没进桌面，倒计时后仍撕裂定格；Enter 有反应、跑一段代码后循环至 `Couldn't alloc class "IOVersatileSoftBitstreamManager"`。截图 `f65dd086…` 显示 NVRM 已完成 `PASS 1 REACHED`、GSP 请求、MSI armed、`final mappings` 后停滞；`f6645f9c…` 显示 loginwindow 已启但加速上下文失败 | **CpuTopologyRebuild 洗清嫌疑，禁止再反复开关它做测试**。该变量维持关闭仅因基线连贯，下一步执行 EXP-05 |
| EXP-05 | 2026-12-13 深夜部署并完成验证（日志 `154729` 为 Reset NVRAM 启动、无 MBA 行；`154809` 为正式测试，64048B，MBA 已无线 `amfi_get_out_of_my_way`、`slide=22`） | V-exp04 (`73A515FD…`,64075B) | **只**删 boot-args 中 `amfi_get_out_of_my_way=0x1`（保留 AMFIPass.kext），Reset NVRAM 后选 MacOS | ❌ 未通过：现象基本不变，仍 NVRM 倒计时后撕裂定格（新截图 `83f51997…` 与 EXP-04 时同一序列，止于 `final mappings`；另一张为重复附件）。结论：删 amfi 参数不是修复方向——且事后查 U 盘 `NullMoth/pkgroot/install.sh` 第 6 步发现该方向与原厂要求相反（见 EXP-06） | **AMFIPass+`amfi_get_out_of_my_way` 双开不再单独归罪**；本机正确写法以后按 install.sh 为准（两项 AMFI 参数都要），EXP-05 配置仅作备份 `config.plist.bakup_exp05_amfi_removed_done`，不要重复测试 |
| EXP-06 | 2026-12-13 深夜部署，12-14 凌晨验证（依据原厂 install.sh，非盲猜；日志 `160056` 为 Reset NVRAM 启动，`160134` 为正式测试：64111B，MBA 含 `nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4`、`slide=179`，`Perform boot MacOS`） | V-exp04 基线 (`73A515FD…`) | 在 boot-args 末尾补齐 NullMoth 安装脚本要求的整组参数：恢复 `amfi_get_out_of_my_way=0x1`，并新增 `nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4`（新配置 64111B / SHA256 `661B4FC1…D3AF23`，双副本一致）。依据：`install.sh` step 6 检查指出缺 `nvfb=1/nvaccel=1` 时驱动帧缓冲不完整、缺 AMFI 两参数时 WindowServer 拒绝 NVIDIA Metal 插件；且 WhateverGreen 启用时**必须** `gfxrst=4`，原文称其开机画面拷贝会在「NVIDIA 显示器第一次打开时」读已释放的控制台映射并在 `IOFramebuffer::postOpen` panic——与撕裂定格时机吻合。OC 每次启动覆盖写 boot-args，安装脚本写进 NVRAM 的值会被冲掉，故必须写进 config.plist。需 Reset NVRAM 一次后启动。注意：Reset NVRAM 会清掉驱动的 `nullmoth-nv-starts` 计数（boot guard 靠它在连续 2 次显示失败后自动关驱动回 VESA），故 Reset 后**不要每次开机都重置**，否则护栏永远不触发 | 🟡 部分通过：撕裂消除（截图 `a39149db…` 干净切到图形界面），止步苹果 Logo+进度条头部（截图 `41c46a85…`），`boot guard: start 1 counted again`。`gfxrst=4` 绕过显示打开 panic 已确认有效 | 参数组**冻结保留不要删**；失败点后移一阶。先执行 EXP-06b 同配置复测（不 Reset NVRAM），仍卡 Logo 再做 EXP-07（禁用 WhateverGreen 单测），再不行 EXP-08 恢复原版帧缓冲参数；系统侧固件核查顺延为 EXP-09。本组为安装脚本明示整组要求，与 EXP-03 盲目捆绑性质不同 |
| EXP-06b | 2026-12-14 已执行（日志 `opencore-2026-12-13-162233` 交叉确认：64111B、MBA 全参数 `slide=177`、WEG 注入成功、选 MacOS 入口） | V-exp06 (`661B4FC1…`,64111B) | **不 Reset NVRAM**，直接选 MacOS 启动，Logo 后总等待 10 分钟；记录 boot guard 计数行与进度条位置 | ❌ 未通过：现象与 EXP-06 保持不变，仍卡苹果 Logo（用户文字确认；boot guard 计数行未提供截图） | 「首次初始化慢/偶发」排除，**EXP-06 配置原样禁止再重复测试**；卡 Logo 是稳定现象，转 EXP-07 |
| EXP-07 | 2026-12-14 已部署并完成验证（日志 `opencore-2026-12-13-163032`：64112B、MBA 全参数 `slide=25`、Prelinked 无 WhateverGreen，交叉确认） | V-exp06 (`661B4FC1…`,64111B) | **只**禁用 `WhateverGreen.kext`（`Enabled`→false；其余参数组、kext、BIOS 状态全保留，含惰性保留的 `gfxrst=4`/`-wegnoigpu`；依据：V-orig1401 原版根本无 WEG）。新配置 64112B / SHA256 `EFEBB4A7…631BFE`，双副本一致、XML 通过。**不用 Reset NVRAM**（kext 开关不走 NVRAM，且保留 boot guard 计数） | ❌ 未通过：85 秒后仍卡苹果 Logo，现象与 EXP-06/06b 一致 | **WhateverGreen 洗清嫌疑，EXP-07 原样禁止重复**（WEG 维持禁用仅因与原版对齐、且非变量）；转 EXP-08 |
| EXP-08 | 2026-12-14 已部署并完成验证（日志 `2026-12-14-104953`：64139B、MBA 含 `nvfbheads=4 -nvkmsnosmooth`、`slide=153`，交叉确认） | V-exp07 (`EFEBB4A7…`,64112B，WEG 已禁用维持） | **只**在 boot-args 末尾恢复原版帧缓冲参数 `nvfbheads=4 -nvkmsnosmooth`（其余参数组与配置不动），**需 Reset NVRAM 一次**后选 MacOS，等满倒计时+60 秒、Logo 后总计 10 分钟。新配置 64139B / SHA256 `D3E7B32D…63A8CD`，双副本一致、XML 通过。依据：原版 1401 boot-args 有这两项、此前缺失；实测截图中 NVRM `boot raster` 只有 head 0 被 armed、head 1–3 为 `not running / unknown`，与缺 `nvfbheads=4` 的头枚举现状吻合 | ❌ 未通过：85 秒后仍卡苹果 Logo（截图 `dd5cd6d1…`，NVRM 序列止于 `final mappings`；日志 `2026-12-14-104953` 交叉确认参数生效） | **原版帧缓冲参数组洗清嫌疑，EXP-08 原样禁止重复**，也不要连带恢复 `-allow3d/-igfxdvmt` 等 iGPU/WEG 旧参数；转 EXP-09 系统侧核查 |
| EXP-09 | 2026-12-14 已部署（恢复终端只读核查，**不改 config**，EXP-08 失败后执行） | V-exp08 (`D3E7B32D…`,64139B) 保持不动 | 从 U 盘 OC 菜单进 **1401 恢复系统** → 实用工具 → 终端：`diskutil apfs list` 找 Role=Data 的卷并挂载，然后核查（路径前缀为该卷在恢复中的挂载点，如 `/Volumes/MacOS - Data`）：① `Library/Extensions/` 下 NVRM/NVAccel/NVRMFB/NVRMAGDC/NMXAudio.kext 与 `Library/GPUBundles/NVMTLDriver.bundle` 是否齐全；② `Library/NullMoth/nvfw/nvidia/620.70.06/` 四个固件，重点 TU106 的 `gsp_tu10x.bin`（SHA256 应为 `92af243e…83fd8`）、`ucodes_tu10x.bin`（`db482009…a4f`）与 `fw_fetch.sh` 引脚是否一致；③ `Library/NullMoth/driver-version`、`added-boot-args`、`lastgood.log` 与 `Library/KernelCollections/AuxiliaryKernelExtensions.kc` 的时间戳；④ `Library/Logs/DiagnosticReports/` 的 panic 与 `WindowServer*.ips`；⑤ `lastgood.log`/`bootguard.log`、`nvmtl-allow.txt` 可读性、`nvmtl/aircache`+`spvcache` 属主、`nullmoth-*` NVRAM 变量。以上已做成 U 盘只读脚本 `NullMoth/exp09-audit.sh`（自动挂 Data 卷并跑 `nullmoth-installed.sha256`）。缺固件则在系统内按 README 用 U 盘上的 `NVIDIA-Linux-x86_64-620.70.06.run` 重跑 `install.sh`（fw_fetch 会先验签再装） | 🟡 基本完成（2026-12-14 恢复终端实跑 `exp09-audit.sh`，四张照片回填，config 未动仍 V-exp08 `D3E7B32D…63A8CD`）：① 五个 kext 齐全且二进制可执行、driver-version=3.4.1、added-boot-args 仅 `gfxrst=4`（安装时其余参数已由 config 提供）；② GPUBundles 齐全，`nvmtl-allow.txt` 为 644 root:wheel 共 3 行（`*` + `!WindowServer`），`aircache/spvcache` 均 `_windowserver:wheel` 且为空、无 group/world 可写；③ KC 含 NMTrustList/NMXAudio/NVAccel/NVRM/NVRMAGDC/NVRMFB/xkpi，kmutil 显示四件驱动 3.4.1（无 NVPrimarySelector，未启用选择器属正常路径）；④ 无 panic、无 `WindowServer*.ips`（仅 cpu_resource.diag 与 shutdown_stall）；⑤ NVRAM 仅 `nullmoth-nv-ok=1`，无 nv-starts/remove/ws-loop；bootguard.log 共 8 条「同一 WindowServer 194 存活 45s」——按 macOS 时钟与 OC 日志名差 8 小时对照，正好覆盖 EXP-03/05/06/06b/07/08 每次启动（PST 06:56/07:49/08:03/08:23/08:31 与 12-14 02:51），即失败启动时 WindowServer 进程同样稳定。**固件已装哈希已补验关闭（EXP-09b，2026-12-14；三次运行日志存 U 盘 `exp09b-result.log`）**：探针实测恢复环境无 shasum/openssl/python3、有 perl 与 `/sbin/md5`+md5sum+cksum；perl 分支因缺 Digest::SHA 模块（探针原文 `Can't locate Digest/SHA.pm in @INC`）输出为空假阴性，已重排工具链并加空输出守卫；最终以 md5 模式按 Windows 侧从 `.run` 解包实测的 MD5 引脚比对，**四固件 4/4 OK**。Windows 侧另已比对四固件尺寸与系统内完全一致（gsp_ga10x 18266264 / gsp_tu10x 16692112 / ucodes_ga10x 56128512 / ucodes_tu10x 12532480）且解包 SHA256=引脚。71 文件全量清单未在恢复环境跑（需 shasum 或 python3），留待完整系统环境补跑，不阻塞本结论 | 系统侧文件/权限/KC/WindowServer 全部正常，崩溃回路与 launchd 前故障均排除，故障层收窄为显示呈现交接（Logo 帧缓冲不切换到 loginwindow scanout）。EXP-09b 已收尾（四固件已装哈希 4/4，见结果列）。下一步（已封成 U 盘 `NullMoth/exp09b-firmware-check.sh`：自动找 Data 卷，哈希工具链逐级自动探测 shasum→openssl→python3（接 SHA-256 引脚）、md5/md5sum（接 MD5 引脚）、cksum（接 CRC32 引脚）、perl 垫底（第二次运行证实恢复环境 perl 的 Digest::SHA 输出为空、假阴性 MISMATCH，已降级并加空输出守卫与 Digest 探针；探针实测恢复环境有 perl、`/sbin/md5`、`/sbin/md5sum`、cksum，无 shasum/openssl/python3），MD5/CRC32 引脚由 Windows 侧从 `.run` 解包实测；背景：2026-12-14 首次运行日志证实恢复环境无 shasum 也无 openssl（`STOP: neither shasum nor openssl found`），这正是 EXP-09 校验段 0/0 的原因，逐个比对四固件引脚并打印 OK/MISMATCH，有 shasum 或 python3 时再跑 71 文件全量清单；恢复终端一条命令 `sh /Volumes/1401/NullMoth/exp09b-firmware-check.sh`，输出同步写入 U 盘 `exp09b-result.log` 无需拍照）；然后 EXP-10 安全模式一次启动（只加 `-x`，其它不动）验证无 NullMoth 时基座能否到登录界面，以区分基座问题与 NullMoth 显示交接问题；仍异常则带证据包（EXP-08 OC 日志、`final mappings` 后屏幕序列、bootguard.log、本行回填）找 NullMoth 上游，不再改 OC 内存项 |
| EXP-10 | 2026-12-14 已部署，**待测**（EXP-09b 关闭后执行） | V-exp08（`D3E7B32D…63A8CD`，64139B；备份 `config.plist.bakup_exp08_before_safemode_x` 双分区） | **只**在 boot-args 末尾加 ` -x`（安全模式），其余全不动（新配置 64142B / SHA256 `10BBF428…7229B`，双分区一致、XML 通过、boot-args 尾核对含 `-x`），Reset NVRAM 一次后选 MacOS。安全模式下第三方 kext（含 NullMoth KC）被延后加载，显示回退 GOP 帧缓冲。判定：进登录界面→macOS 基座/loginwindow 正常，故障在 NullMoth 显示交接；仍卡 Logo→基座层问题（与 NullMoth 无关）。测完从备份删回 `-x`、同步双分区、Reset 一次恢复 V-exp08 基线 | ✅ 诊断成功：安全模式进入登录界面并成功登录（用户回报，2026-12-14；OC 日志 `2026-12-14-124524` 交叉确认：64142B、MBA 末尾 `-x`、`slide=166`、Perform boot MacOS；`124437` 为其前一次 Reset NVRAM 启动） | **基座清白，故障坐实 NullMoth 显示交接**：无 NullMoth kext 时 GOP 显示/loginwindow/登录全部正常；与 EXP-09（正常启动中 WindowServer 进程稳定、固件/权限/KC 全对）合并，故障层锁定为 NullMoth 帧缓冲接管后 loginwindow 画面不呈现（scanout 未切换），非基座、非固件、非权限、非 WindowServer 崩溃。`-x` 已按备份撤下不残留；转 EXP-11 单用户抓取 `final mappings` 之后的内核日志 |
| EXP-11 | 2026-12-14 已执行并完成（安全模式收获，日志 `exp11-result.log`） | V-exp08（`D3E7B32D…63A8CD`，64139B；备份 `config.plist.bakup_exp08_before_safemode_x` 双分区） | **只**加 ` -x`（安全模式，与已验证的 EXP-10 配置同一字节内容，64142B / SHA256 `10BBF428…7229B`，双分区一致、XML 通过；pivot 前短暂部署的 `-s` 版 `9BA3C63E…D72A` 未实跑）。安全模式下 NullMoth 未加载、**不能复现故障**，但 GUI 与完整用户环境可用，可高效翻上次正常启动的统一日志原件，并补跑 71 文件清单（有 shasum）：登录后开终端运行 U 盘 `exp11-safemode-harvest.sh`（双写 `exp11-result.log`；内容：近 1 天 kernel 的 NVRM/GSP/IOFB 记录、WindowServer/loginwindow 错误行、DiagnosticReports、71 文件全量校验）。本次**不** Reset NVRAM（config 与 EXP-10 已验证启动字节一致 `10BBF428…7229B`、固件 NVRAM 内即 `-x` 串，`-s` 版从未实跑；参数内容无变化故无需刷；启动后以 OC 日志 MBA 行末尾 `-x` 复核，若未生效再补 Reset 一次），直接选 MacOS，登录后运行脚本，跑完关机回 Windows，不在安全模式里改设置 | ✅ 收获成功并定位（2026-12-14）：EXP-08 批次（PST 02:52）模式设置成功——`switchMode COMMIT 1920x1080 flipResult 0`、`framebufferConsoleDisabled()` 已发、GOP console 已释放；**但其后 8MiB 显存申请被无限拒绝**：`nvAllocVram(8388608): REFUSED — BAR1 budget spent (… of 40828928 bytes)` 自 02:52:36 起每约 2 秒一次，尾窗内计数已至 #14336 且未停，`BAR1 full: live 25165824, console parks 8388608, display 9502720, budget 40828928, BAR1 67108864`（BAR1 仅 64MiB、预算约 40.8MB），同时 `hw vblank on head 0: REFUSED by NVKMS` 反复出现——帧缓冲/光标面分配失败、翻页停滞，画面停留在 boot raster 即 Logo。71 文件清单 48 OK（含四固件 SHA256 与 NVRM/GPU 插件）：失败项为普通用户读不到的 root 文件（Permission denied，非不符）、7 个从未装到清单路径的包内暂存文件（boost/ryzenadj/vulkan）、NVAccel 二进制与包内哈希不一致（疑安装时重签），均不构成阻塞。驱动字符串证实小 BAR1 有“等待后接管”设计路径且含 `-nvrmsmallbar`（缩放到 256MB）/`-nvrmkeepbar1`（保持固件 BAR1）两个开关。转 EXP-13 定向抓放置早期日志再定开关 | 故障层已下探到 BAR1 预算：EXP-13 先定向抓放置/缩放早期日志（config 不变），再在 EXP-14 单变量试 `-nvrmsmallbar` 或 `-nvrmkeepbar1`（按早期日志二选一）；EXP-12 单用户顺延。禁止没看放置日志就盲试开关；禁止改 BIOS ReBAR（2070 无此能力，node 02）与 `ResizeAppleGpuBars`/`ResizeGpuBars` 组合乱改 |
| EXP-12 | 2026-12-14 已执行，捕获失败后放弃（见结果列；三次 `-s` 启动日志 `143632/144410/145051`） | V-exp08（备份同上） | 在 V-exp08 基线上只加 `-s`（64142B/`9BA3C63E…D72A`，该配置曾在 EXP-11 pivot 前短暂部署但未实跑），单用户模式下 NullMoth **加载**，在 root shell 运行已备好的 U 盘 `exp11-collect.sh` 抓 dmesg/统一日志/kextstat/sysctl 现场证据（写 `exp11-result.log`） | ❌ 捕获环境不可用，放弃单用户路线（用户照片证据）：单用户下 `diskutil` 报 DiskArbitration 不可用、`sudo` 报 passwd database 不存在、`/Users` firmlink 未展开（`/Users/Shared` 不可达）、`mount -uw /` 报 Permission denied failed 66；仅 `/System/Volumes/Preboot` 可写，用户将 dmesg 写至 Preboot 的 `ext12.txt` 后 `grep -i bar1` 为零（早期行已被满屏 stitched 刷屏挤出缓冲或不在缓冲内）。三次单用户启动后按用户要求停止此路线，config 已恢复 V-exp08 基线。放置原文改走替代通道：EXP-16 先试经验式修复（降 boot raster），仍需原文时在安全模式 GUI 里预置 LaunchDaemon 于正常启动早期落盘 dmesg（GUI 下 sudo/权限正常），不再进单用户 |
| EXP-13 | 2026-12-14 已执行（安全模式定向收获，日志 `exp13-result.log`；OC 日志 `132134` 交叉确认 `-x` 启动） | V-exp08+`-x`（64142B/`10BBF428…7229B`，与 EXP-11 相同） | 安全模式登录后终端运行 U 盘 `exp13-bar1-harvest.sh`（双写 `exp13-result.log`）：定向捞近 1 天 kernel 日志中 `bar1/aperture/starting the NVIDIA/CONSOLE` 行，判明 EXP-08 批次 BAR1 是被驱动缩放到 256MB、保持固件 64MB、还是放置失败（no slot / window cannot hold / no 64-bit window 等原文），并统计 REFUSED 总数；据此在 EXP-14 单变量选 `-nvrmsmallbar` 或 `-nvrmkeepbar1` | 🟡 部分收获：捞到 EXP-08 批次关键行——`BAR1 metadata: 64 MB at 0x40000000; normal surface budget 48 MB`、`BAR1: pa 0x40000000 len 67108864`、`verifyAperture … *** MATCH ***`、`boot screen: … (unreadable aperture) - not painted, black takeover`，即 FB 阶段 BAR1 仍为固件 64MB（低于 4G）、预算按此计算，与 256MB 缩放预期不符；但 NVRM 的 `bar1:` 放置分支行仍被海量 REFUSED 行（`tail -300`）淹没未捞到（Dec13 EXP-07 批次拒绝编号已至 #30720）。效率决定：不再为此多跑一轮收获，直接 EXP-14 单变量试驱动开关 `-nvrmsmallbar`（强制 256MB 缩放路径）：若生效则预算扩容、拒绝停止；若仍卡 Logo，其放置行（含 `-nvrmsmallbar set` 分支原文）再用 grep -v 定向收获作终判 |
| EXP-14 | 2026-12-14 已部署并完成验证（日志 `133450`，64153B、MBA 含 `-nvrmsmallbar`、`slide=32`；`133410` 为 Reset 启动） | V-exp08（`D3E7B32D…63A8CD`，64139B；备份 `config.plist.bakup_exp08_before_safemode_x` 双分区） | **只**在 boot-args 末尾加 ` -nvrmsmallbar`（驱动 NVRM 自带开关：无 ReBAR 能力卡强制走 256MB BAR1 缩放路径），其余与 V-exp08 完全一致（新配置 64153B / SHA256 `89712C29…66EC`，双分区一致、XML 通过、尾核对含 `-nvrmsmallbar` 无 `-x/-s`）。Reset NVRAM 一次后选 MacOS 正常启动。判定：进登录/桌面→小 BAR 缩放坐实，冻结该开关为新基线并回归验证；倒计时后 Logo 静止满 3 分钟仍无变化→关机回 Windows，下步用安全模式 grep -v REFUSED 定向收获其放置行终判（含 `-nvrmkeepbar1` 对照与 OC ResizeGpuBars 方向），禁止连环加参 | ❌ 未通过：倒计时结束后 Logo 静止满 3 分钟无变化（用户回报，日志交叉确认参数生效） | `-nvrmsmallbar` 单加未解决问题：或 256MB 放置失败、或放置后 FB 预算仍按 64MB 计算，必须看放置分支原文区分。原样禁止重复 EXP-14；转 EXP-15 安全模式定向收获（grep -v 拒绝行）捞含 `-nvrmsmallbar set` 分支的放置原文终判，再三选一：`-nvrmkeepbar1` 对照 / OC `ResizeGpuBars` 方向 / 带完整证据升级上游 |
| EXP-15 | 2026-12-14 已执行并完成（日志 `exp15-result.log`） | V-exp08+`-x`（64142B/`10BBF428…7229B`，与 EXP-10/11 同一已验证配置，双分区一致、XML 通过） | config 换回 `-x` 安全基线（相对 EXP-14 撤掉 `-nvrmsmallbar`）：Reset NVRAM 一次后选 MacOS 进安全模式，登录后终端运行 U 盘 `exp15-bar1-placement.sh`（双写 `exp15-result.log`）：以 grep -v 滤掉海量 `nvAllocVram/REFUSED` 行后定向捞近 1 天全部正常批次（重点 EXP-14）的 `bar1:` 放置/缩放/等待分支原文，终判 256MB 路径是放置失败（slot/window/mask 原文）、保持 64MB 还是放置成功但预算未扩容 | 🟡 完成但放置原文不在统一日志：全部批次 FB 输出逐字一致（含 EXP-14 `-nvrmsmallbar` 批次 PST 05:37：`BAR1 metadata: 64 MB at 0x40000000; normal surface budget 48 MB`、`BAR1 full: 7 grants vs 4 releases … budget 40828928` 与未加开关时完全相同，证明该开关未改变 FB 可见的 BAR1 与预算），grep -v 后全文件 94 行里没有任何 `NVRM-xnu: bar1:` 或 `starting the NVIDIA` 行——该批早期 kprintf 不进统一日志库，只存在于内核消息缓冲。终判改由 EXP-12 单用户 dmesg 完成 |
| EXP-16 | 2026-12-14 已部署并回填（结果见结果列；EXP-12 放弃单用户后的经验式单变量） | V-exp08（`D3E7B32D…63A8CD`，64139B；备份 `config.plist.bakup_exp08_before_safemode_x` 双分区） | **只**改 `UEFI → Output → Resolution`：`1920x1080` → `1024x768`（boot-args 与其余配置与 V-exp08 完全一致；新配置 64138B / SHA256 `C97103B0…6FA7A`，双分区一致、XML 通过）。依据 EXP-11/13/15：被拒分配恰为 8388608B 即一块 1080p 帧缓冲，预算在拒绝点仅剩约 7MB；更小 boot raster 的帧分配（1024x768 约 3MB）可能在预算内完成接管。Reset NVRAM 一次（同时清掉固件里残留的 `-s`）后正常启动。判定：进登录/桌面→降分辨率绕开预算坐实，冻结并确认登录后的实际显示模式；倒计时后 Logo 静止满 3 分钟→关机回 Windows，下步二选一：安全模式预置 LaunchDaemon 早期落盘 dmesg 抓放置原文，或带现有全套证据（EXP-11/13/14/15）升级上游 | 🟡 部分通过（2026-12-14 PST 回填，日志 `150237` 交叉确认 64138B 生效）：07:03:25 boot screen 成功拷贝 1024×768(3072KB) 越过 Logo，**用户确认已登录**（登录验收线达成）；但桌面实际模式仍是固件 1920×1080@60（driver `keeps the firmware's mode`、scanout 9024KB），1080 下持续抖动撕裂：vblank 0 锁存连拒 12 次、`nvAllocVram(8MiB)` 自 07:05:16 持续拒绝至预算 `40370176/40828928`、WS 提交失败 `0x2be` @07:10:19/07:12:34。系统内（非配置变量）把桌面改 1024×768 后（07:25:15 COMMIT）：静态不再闪、事务错误切换爆发至 07:25:21 后停止；但 `refused_budget` 继续同速上涨（23205@07:15:29→46347@07:30:40）、mapped/display 字节不变、vblank 仅锁存切换 1 次后试满 12 次放弃（07:26:11），**1024 下拖窗/看视频仍抖**（该时段事务错误为 0）。OC 日志另定位：`RBAR 2/3 supports 0x1C0, sizing 0 results setting from 8 to 6`，固件 256MB BAR1 被 `ResizeAppleGpuBars=0` 缩到 64MB | 1024×768 仅为静态保底（已实测可用但动态未过），**禁止把 EXP-16 原样冻结为最终方案**；转 EXP-17 单变量 `ResizeAppleGpuBars -1` 验证 BAR1 恢复 256MB。EXP-16 配置在 1401 已被 EXP-17 覆盖（备份保留），ESP 仍是本版 |
| EXP-17 | 2026-12-14 07:32 PST 已部署，**待测**（截至 07:35 未重启，仍运行 EXP-16 那次启动；在本机 macOS 会话内经 PlistBuddy 改 1401） | V-exp16（`C97103B0…6FA7A`，64138B；1401 备份 `config.plist.bakup_exp16_flicker_done`，hash 与原版一致） | **只**改 `Booter→Quirks→ResizeAppleGpuBars` `0→-1`（仅 1401 U 盘一份；`Resolution=1024x768`、boot-args、`UEFI→Quirks→ResizeGpuBars=-1` 全不动；新配置 64140B/`DA08797F…661A`，`plutil -lint` OK，解析 diff 仅此一行）。依据 EXP-16 回填的 OC 日志 RBAR 原文（固件档位 `8`=256MB 被缩至 `6`=64MB；掩码 `0x1C0` 支持 64/128/256MB）。不 Reset NVRAM（quirk 读 config，非 NVRAM 键）。**ESP 尚未同步**（macOS 下 NTFS 只读），验证通过后从 Windows 同步。判定：重启后以新 OC 日志 64140B + RBAR 不再 `8 to 6` 认批次；`BAR1 metadata: 256 MB`、`vram_budget_bytes`≫40828928、`refused_budget` 不涨、vblank 能锁存为通过要件，再切桌面回 1920×1080 做拖窗/视频验收；仍 64MB 则查放置失败原文（LaunchDaemon 落盘）或转 `-nvkmsnosmooth` 桌面单变量候选（smooth takeover OFF，只在 Logo 阶段测过 EXP-08） | 🟡 部分通过（2026-12-14 回填）：07:42 启动日志 `154225`（64140B、`ARB ARBAR -1`）确认；`BAR1 metadata: 256 MB`、预算 218169344B、该启动分配拒绝为 0、事务错误为 0；1024×768 拖窗/视频明显好转（用户确认）。切 1920×1080 花屏：往高切瞬间 `OVERLAPS THE CONSOLE` 反复停车（07:53:02、08:02:15，phys 自 0x40000000 起逐 512KB 试放）＋面板采样 nonzero 0~2，mapped 约 211MB 后拒绝再现（165@07:55）；往高切后切回 1024 当前会话仍花，重启回 1024 恢复。无 1280 栅格 COMMIT（「1280×720」系缩放、帧缓冲 1920），真 1280 未测 | 1401 的 V-exp17 配置保留为 EXP-18 基线（备份 `bakup_exp17_1024ok_1080garbled`），**不得在宣称 1080 通过前同步 ESP**；往高切花屏转 EXP-18（删 `-nvkmsnosmooth`）单变量，仍花再转 EXP-19（`Resolution=1920x1080`）候选。回滚链：1401 覆盖 `bakup_exp17_1024ok_1080garbled` 回 V-exp17、`bakup_exp16_flicker_done` 回 V-exp16 |
| EXP-18 | 2026-12-14 已部署，**待测**（EXP-17 当日部署后、往高切花屏定位后在本机经 PlistBuddy 改 1401） | V-exp17（1401 `DA08797F…661A`，64140B；备份 `config.plist.bakup_exp17_1024ok_1080garbled`，1401） | **只**删 boot-args 末尾 `-nvkmsnosmooth`（开 smooth takeover；其余 boot-args、`ResizeAppleGpuBars=-1`、`Resolution=1024x768` 不动；新配置 64125B/`FDE9B1F8…A95B`，`plutil -lint` 通过，解析 diff 仅 boot-args 一行）。依据：vblank 在全部启动中均未锁存（EXP-16 为 0 次、EXP-17 仅 modeset 翻页），往高切的 `OVERLAPS THE CONSOLE` 停车与面板空采样均发生于 nosmooth 之下；EXP-08 只在 Logo 阶段测过该参数组。不 Reset NVRAM 先行，以新日志 MBA 行核验该 token 消失，未消失才 Reset 一次。判定：重启落 1024 干净桌面→拖窗/视频；再向上切 1920 一次，无 OVERLAPS/空采样/花屏且运动不撕裂为通过；仍花转 EXP-19（`Resolution=1920x1080`） | ❌ 无改善（2026-12-14 回填）：08:10 日志 `161057`（64125B、MBA 无 nosmooth）确认生效；vblank 仍连拒 12 次（08:14:45，2 次锁存后放弃）；开机 1920 阶段停车照现（08:13:40，尝试 0–5 恰覆盖 3MB GOP 控制台）；1024 桌面约 2 分钟预算打满（08:15:39 mapped 214958080、`refused_budget` 861 续涨至 2308+）。用户定位：只有底部 Dock 一条花、改 Dock 到左侧花屏跟随、一进系统就花、杀 Dock 重建两次花纹位置不变且图标可认（确定性表面布局错误，非提交失败/随机残留）。向上切 1920 全屏花到不能操作（低→高切必坏须强制重启，高→低正常）；重启直开 1920 花屏勉强可用且闪屏严重，预算约 80 秒再打满（08:32:32）、`refused_budget` 1062@08:34:59。结论：`-nvkmsnosmooth` 对 vblank 锁存、停车重叠、预算打满均无影响，洗清嫌疑；smooth 开/关不再作为变量反复测试。往高切路径作废，后续一律 1920 直开、禁止切换试错 | 回滚链：1401 `bakup_exp18_smoothon_1920direct_flicker` 回 V-exp18、`bakup_exp17_1024ok_1080garbled` 回 V-exp17。转 EXP-19（`Resolution=1920x1080`）验证控制台停车区覆盖假设 |
| EXP-19 | 2026-12-14 已部署，**待测**（用户确认留在 1920 继续优化、禁止低→高切换；在本机经 PlistBuddy 改 1401） | V-exp18（1401 `FDE9B1F8…A95B`，64125B；备份 `config.plist.bakup_exp18_smoothon_1920direct_flicker`） | **只**改 `UEFI→Output→Resolution` `1024x768→1920x1080`（仅 1401；boot-args 已无 nosmooth、`ResizeAppleGpuBars=-1` 不动；64126B/`E5BC9EB2…508B`，lint OK，diff 仅此一行）。依据：停车尝试 0–5 恰覆盖 3MB 的 GOP 控制台，首个落位表面疑与扫描区重叠致 Dock 条确定性花屏（跟随 Dock、重建不变）；GOP 改 1920 后控制台占固件帧缓冲 8128KB，停车区覆盖完整扫描区。桌面偏好已是 1920×1080，重启直达 1920，**全程不切换分辨率**。不 Reset NVRAM，以新日志 64126B＋`boot screen: copied 1920x1080 pitch 7680` 认批次。判定：接管停车尝试是否延伸覆盖 8MB、面板首批采样、Dock 是否干净、全屏闪屏、1/3/5 分钟 mapped/refused 曲线；仍打满闪屏则剩余根因是 1920 表面占用触上限（BAR1 掩码最高 256MB），转系统内减表面单变量或升级上游 | 🟡 部分通过，GPU 线暂停（2026-12-14 回填，用户截图+日志确认）：08:39 启动日志 `163905`（64126B、MBA 无 nosmooth）确认；`boot screen: copied 1920x1080 pitch 8192 (8640 KB)`；全程仅一次 COMMIT 1920、零切换，主画面不再花屏/闪屏（用户确认「1920 不花屏了，除了 dock 栏其他地方都好了」），tx 错误为 0、面板 #600 采样 64/64。未过项：Dock 条仍确定性花屏（跟随 Dock、重建不变，与 EXP-18 同）；预算仍约 2 分钟打满（08:43:36 起拒绝，08:44 `refused_budget` 1191、mapped 206MB）；vblank 仍连拒 12 次；停车尝试本次启动仅记 1 次（08:41:37 attempt0，上轮 6 次）。用户决定暂停 2070 转外设（HW 系列见第 8 节），本行现为冻结基线；1401 的 config 已在此基础上叠加 HW-01 蓝牙改动（备份链见第 8 节） | 回滚链：1401 `bakup_exp18_smoothon_1920direct_flicker` 回 V-exp18（ESP 仍 V-exp16 亦可互拷）；HW-01 已另有独立回滚（第 8 节），两线备份不要混用。**禁止切换分辨率试错、禁止未验证同步 ESP**；重启1920线再议时从第 8 节下面的新实验编号另起，不得在本行后直接续改 |
| EXP-T01a | 2026-12-13 晚（第一次尝试） | Windows 未提权终端 | 在普通 PowerShell 执行时间修复四条命令 | 全部 `Access is denied / 0x80070005` | ❌ 无效尝试已登记：今后改 HKLM/系统服务必须用「终端（管理员）」并先验 `IsAdmin=True` |
| EXP-T01b | 2026-12-13 23:19 | Windows 提权脚本 | `RealTimeIsUniversal=1` + W32Time 自动 + NTP（aliyun/apple）+ 重启服务对时 | ✅ Windows 侧验证通过（源 `time.apple.com`，显示由 15:18 纠正为 23:19） | Windows 侧收工并冻结该注册表值；macOS 侧已于 2026-12-15 验证：双系统切换时钟无问题，本实验关闭 |

> **EXP-09 回填判读（2026-12-14 实跑后定稿，取代审计时的预判，旧预判作废）**：`bootguard.log` 的 `the desktop came up and stayed up (WindowServer 194 for 45 s)` 按 `install.sh` 第 791 行只是「同一 WindowServer PID 存活 45 秒 + 无新增 .ips」，**不证明屏幕出现过桌面**——它在 EXP-03/05/06/06b/07/08 每次失败启动上都触发（macOS PST 时钟与 OC 日志名差 8 小时，可逐条对照）；实测排除：WindowServer 崩溃回路（无 .ips、无 ws-loop）、allow-list/缓存权限错误、kext/KC 缺失、launchd 前故障（已到 WindowServer）。故障层 = 显示呈现交接：开机 Logo 帧缓冲未切换到 loginwindow 的 scanout（与撕裂期 Enter 有反应、loginwindow 已启动的现象一致）。校验段原 0/0 已查明：恢复环境无 shasum/openssl/python3（EXP-09b 探针实测），perl 又缺 Digest::SHA 模块（`Can't locate Digest/SHA.pm in @INC`）输出为空；最终以 /sbin/md5 按 Windows 侧解包实测 MD5 引脚比对，四固件 4/4 OK，日志存 U 盘 `exp09b-result.log`。SHA-256 引脚（gsp_tu10x `92af243e…fd8`、ucodes_tu10x `db482009…a4f`、gsp_ga10x `26a32926…4b6`、ucodes_ga10x `b8f3d94d…cbf`）已在 Windows 侧对 `.run` 解包文件验证一致、尺寸与已装文件一致。`.run` 源 SHA256=`29118e3a…d4b1` 与引脚一致。`lastgood.log` 缺失不作判据（新鲜安装走 bootguard 路径）。`nullmoth-nv-starts`/`nullmoth-remove` 出现时不要用 Reset NVRAM 掩盖证据。

---

## 8. 外设驱动修复（HW 系列，RTX 2070 暂停期间）

> 背景：显卡线冻结在 EXP-19（1401 已部署：Resolution 已改回 1920x1080、BAR1 256MB、主画面已不花屏，仅 Dock 条仍花、预算约 2 分钟打满），ESP 仍为 EXP-16。本节记录与显卡无关的外设驱动实验，纪律与正文相同：单子系统单变量、先备份、写清回滚、一次只动 1401 验证后再按第 0 节同步。**若因本节实验开不起机，进 Windows 打开本文档第 8 节的回滚步骤照做即可，不需要先读全局。**

### 8.0 硬件盘点（2026-12-14/15 实机核对）

| 硬件 | 芯片/ID | 现状 |
|---|---|---|
| 音频 | Realtek ALC897（Intel PCH HD Audio 8086:7a50） | ✅ 已在工作：NullMoth 驱动，前/后模拟口与默认输入输出均在 |
| 有线网卡 | Realtek 2.5GbE（RTL8125 系） | ✅ en0 正常（RTL812xLucy 1.1.1） |
| 无线网卡 | Intel Wi-Fi 6E AX211（PCI 8086:7a70） | ✅ HW-02 已验证通过（ForbiddenItlwm：WiFi/AirDrop/重连均可用；旧 itlwm 2.3.0 文件夹保留未删） |
| 蓝牙 | Intel AX211 Bluetooth（USB 8087:0033） | ❌ 未驱动：系统蓝牙显示假 Broadcom `BCM_4350C2`/地址 NULL/State Off（与 IntelBluetoothFirmware #505 帖中 Tahoe 卡死状态一致） |
| USB | B760 PCH USB + ITE 控制器 | ⚠️ UTBDefault 通用映射，已插设备（1401 U 盘、2.4G 接收器、Hub、ITE）均可枚举；端口数上限与睡眠未验证，后续 HW 视情做 UTBMap 定制 |
| 睡眠 | — | 未验证（同款板 Sonoma 案例作者亦注记只能唤醒一次而关闭睡眠），放最后 |

同款板案例（联网核实，2026-12-15）：① GitHub `Jonnnnnah/Hackintosh-Gigabyte-B760M-Aorus-Elite-AX-13600K-6600xt`——同板 + 同款 i5-13600K + MacPro7,1，Sonoma/Ventura 下 WiFi/蓝牙正常；② Reddit `universo_hackintosh` 同板（14700KF+RX 6700 XT）macOS Tahoe 26.4.1 带 AirDrop 成功帖（正文被 Reddit 403 未拉到，标题规格确认）；③ Olarila Z790 AORUS ELITE AX Tahoe 26.0 beta3（同 AX211/2.5GbE，WiFi=itlwm+HeliPort、蓝牙/音频/USB 全通，睡眠与 AirDrop 不行）。**驱动按芯片选型不按板型**：AX211 无线/蓝牙 kext 两板互通；ACPI/USB 映射/声卡 layout 是板级，必须用本机现行且已验证能启动的版本，禁止整包抄 Z790 EFI（Z790 声卡为 ALC798，本机为 ALC897）。

### HW-01 蓝牙 Tahoe 热修复组合（已备份待替换部署，状态见条末）

- **依据**：OpenIntelWireless/IntelBluetoothFirmware#505 评论（macOS 26.7.3/25G342 + AX211 8087:0033 实测组合）；kgp-macPro/AirportItlwm-Tahoe v2.1.0-beta.1 发布说明（BlueToolFixup 2.7.6 热修复在 26.7.3/26.7.4 RC 确认）。本机系统为 26.7.3 (25G342)，Lilu 1.7.3（≥1.7.2，无需换）。
- **更新内容（芯片级，与板型无关）**：

| 组件 | 旧版（二进制 SHA256） | 新版（二进制 SHA256 / UUID） | 来源 |
|---|---|---|---|
| IntelBluetoothFirmware.kext | 2.5.0（`ad1765c4…a44c30`） | 2.5.3（`397376f7…18db` / `8A592930-1B4B-3F66-8CD9-42296DBBE924`） | kgp base 包内 lshbluesky 2.5.3 原版 |
| IntelBTPatcher.kext | 2.5.0（`441907ed…91ca7ed`） | 2.5.3（`ddef8d04…dc69` / `774BECF2-1E9A-3753-9A94-7C2925AC8E5C`） | 同上 |
| BlueToolFixup.kext | 2.7.3（`e11fc029…1ff57f0b`） | **2.7.6 热修复**（`43686e31…51199` / `BE8B2187-41AA-3EF6-963D-2C4CEBA49982`） | kgp BlueToolFixup-2.7.6-Tahoe-Hotfix.zip（项目改版，非官方 2.7.6；替换 base 包内的 2.7.5，不要两个都放） |

  下载包校验（2026-12-15 本机下载）：`AirportItlwm-Tahoe-2.1.0-beta.1-RELEASE.zip` SHA256 `df5e2efa1a0ae96bc91032cdaab735264f8b9dd1e9a58fefb202294a1e67f40a`（与官方 SHA256SUMS.txt 一致）；热修复包内三二进制哈希与 BUILD_IDENTITY.json 逐个一致。本次**只用包内蓝牙三件**，不装 AirportItlwm（无线另立 HW-02），不装 BTLEAdvFixup/Injector。
- **config 改动（计划）**：`Kernel→Add` 中三项 `Enabled=false→true`；加载顺序按发布 INSTALL 调为 IntelBluetoothFirmware 在 IntelBTPatcher 之前（Lilu 第 1 位不变）；boot-args 末尾追加 `-btlfxallowanyaddr`（#505 实测组合的参数）。GPU 相关配置（EXP-19 的 Resolution/BAR/no-smooth 状态）不动。不先 Reset NVRAM，以新 OC 日志 MBA 行核验参数生效与否，未生效才 Reset 一次。
- **备份记录（2026-12-15 02:59 PST，部署替换前已完成并验哈希）**：
  - 配置：1401 `EFI/OC/config.plist.bakup_exp19_before_bt_hw1`（64126B，SHA256 `e5bc9eb2d01fbba131db7ac30485d9f4a33e6bcd1db0ce93dfd211d2047508b0`，即 EXP-19 版）；
  - 旧 kext 文件夹副本（留在 `EFI/OC/Kexts/` 下，改名不被 OC 加载）：`IntelBluetoothFirmware.kext.bak_2.5.0_exp19pre`、`IntelBTPatcher.kext.bak_2.5.0_exp19pre`、`BlueToolFixup.kext.bak_2.7.3_exp19pre`（副本二进制哈希已核对与旧版一致，见上表旧版列）。
- **部署步骤（按序执行）**：① 删除 Kexts 下旧三文件夹（备份副本保留）；② 从解压包复制新版三文件夹入 Kexts（BlueToolFixup 用热修复包内 2.7.6 版）；③ 按上行改 config（开关/顺序/boot-args）并跑 `plutil -lint`、解析 diff 只应含这三处；④ 记录新 config 尺寸/哈希到本条状态行；⑤ 重启验证。
- **验证（重启后）**：OC 日志 Loaded 为新字节数且 MBA 含 `-btlfxallowanyaddr`；`kmutil showloaded | grep -i BlueToolFixup` 显示 2.7.6 且 UUID 为上表值；系统信息蓝牙芯片显示 Intel、地址非 NULL；蓝牙可开关、可配对一个设备。
- **⭐ Windows 回滚步骤（开不起机/蓝牙装失败时照此做）**：
  1. 关机进 Windows（F12 选 Windows Boot Manager；或拔掉 1401 用 ESP 的 EXP-16 引导项先进系统/Windows 确认机器可用）；
  2. 认卷标 `1401` 的盘（惯例 `F:`，以卷标为准），打开 `F:\EFI\OC\Kexts`；
  3. 把新版三文件夹 `IntelBluetoothFirmware.kext`、`IntelBTPatcher.kext`、`BlueToolFixup.kext` 改名加后缀 `.failed_hw1` 留证（不要直接删）；
  4. 把三份备份 `*.bak_2.5.0_exp19pre` / `*.bak_2.7.3_exp19pre` 文件夹**复制**回原名（`IntelBluetoothFirmware.kext` 等），核对文件夹内 `Contents\MacOS\` 二进制存在；
  5. 配置恢复：把 `F:\EFI\OC\config.plist` 改名留证（如 `config.plist.bakup_hw1_failed`），再把 `config.plist.bakup_exp19_before_bt_hw1` 复制为 `config.plist`，校验大小 **64126** 字节、SHA256 `e5bc9eb2d01fbba131db7ac30485d9f4a33e6bcd1db0ce93dfd211d2047508b0`（PowerShell：`(Get-FileHash <路径> -Algorithm SHA256).Hash`）；
  6. 重启选 1401 的 macOS 项，应回到 EXP-19 状态（蓝牙仍 Off、其余同前）；不需要 Reset NVRAM（boot-args 随 config 恢复）。
  7. 终极兜底：`E:\EFI`（new disk）仍是未动过的 EXP-16 整套（config 64138B/`C97103B0…6FA7A`、旧版三 kext），1401 完全不可用时用其引导 macOS（GPU 回 EXP-16 状态），再从 E: 把 config 拷回 F: 恢复 EXP-19。
- **风险备注**：BlueToolFixup 已知与 macOS 增量 OTA 校验冲突（发布说明记录），以后系统更新优先用完整安装包；内存压力下偶见 decmpfs verification failed，重启清除（#505 记录）。蓝牙固件加载失败的预期表现是能开机、蓝牙 Off，长按强制关机后按上回滚、不要连改第二处。
- **状态**：✅ 已验证通过（部署 2026-12-15 03:03 PST；03:21 PST 核验：OC 日志 `110931` 64142B＋MBA 含 `-btlfxallowanyaddr`，kmutil 三件 UUID 与发布身份一致——BTF 2.7.6 `BE8B2187…49982`、Firmware 2.5.3 `8A592930…BE924`、Patcher 2.5.3 `774BECF2…E5C`，蓝牙地址 `8C:B8:…:61`、Transport USB，EDIFIER Lolli Pods Pro 已连且为默认输入＋输出，用户确认可用；后续快检全过（2026-12-15 用户确认：蓝牙开关重连、耳机麦克风 HFP、有线模拟音频输出均正常）。替换完成：Kexts 内三文件夹已换新版（2.5.3/2.5.3/2.7.6，`.bak_` 备份保留）；config 新版 64142B/SHA256 `70c7f2faddabb86b62599ddb2edfedd5c7aed720c60f6c98cd073ba40829acda`，`plutil -lint` 通过，解析 diff 仅三项开关 true、固件/补丁调序、boot-args 追加 `-btlfxallowanyaddr`。未 Reset NVRAM。重启后先核验本条「验证」四项，再操作蓝牙开关/配对；失败即按上「Windows 回滚步骤」恢复（备份 config 为 `bakup_exp19_before_bt_hw1`，64126B/`E5BC9EB2…508B`）。
- **同款板对照（2026-12-15 部署前用户要求核对，已下载逐项比对）**：参考源 GitHub `Jonnnnnah/Hackintosh-Gigabyte-B760M-Aorus-Elite-AX-13600K-6600xt`（同板 + 同款 i5-13600K + MacPro7,1，Sonoma EFI）。对照结论：① SMBIOS 同为 MacPro7,1；② 其蓝牙三件为 Sonoma 版（IntelBluetoothFirmware/IntelBTPatcher 2.3.0、BlueToolFixup 2.6.8，config 顺序为 BlueToolFixup→IntelBTPatcher→IntelBluetoothFirmware），在 Tahoe 26.7 上不可用，**不抄版本**，本机按 #505 的 26.7.3 实测组合（2.5.3/2.5.3/2.7.6）部署，加载顺序按 kgp INSTALL（固件在补丁之前）；③ 其显卡路线为 RX 6600XT（`agdpmod=pikera`、WhateverGreen、AppleALC 1.8.5 + `alcid=11`、LucyRTL8125Ethernet、CpuTscSync、UTBMap+USBWakeFixup、SSDT-GPRW/HPET/USBW+HibernationFixup），与本机 2070+NullMoth 路线互不通用，**禁止整包/整段抄**（本机声卡走 NullMoth NMXAudio 已工作，抄 AppleALC 会双驱动冲突；ACPI 的 HPET/GPRW 需配套 Patch/Delete 条目，盲抄 .aml 可致开不起机）；④ 唯一可直接留作后续资产的是其 **UTBMap.kext（同板定制 USB 映射，v1.1）**，已存入 U 盘参考区 `F:\NullMoth\ref_B760M_Aorus_Elite_AX_Jonnnnnah_Sonoma\`（含该 EFI 的 `config.plist.reference_only` 仅供对照，含对方 SMBIOS 三码，禁止直接用于本机或外传）；USB/睡眠阶段（HW-03）再对照实测启用，不在 HW-01 动。⑤ 其 `ResizeAppleGpuBars=-1`、`Resolution=Max` 与本机 EXP-19 的 -1/1920x1080 等效。结论：HW-01 维持已部署组合不变，对照未发现需要追加的 Tahoe 必需项（其 boot-args 无 `-ibtcompatbeta`/`-btlfxallowanyaddr`，属版本差异）。

### HW-02 无线网卡 AX211 + AirDrop（ForbiddenItlwm 路线，已验证完全通过，状态见条末）

- **硬件**：Intel Wi-Fi 6E AX211，CNVi 槽（check_compat 实测：`CNVW@14,3 device 0x7a70 subsystem 8086:0094 rev 0x0011`），当前无驱动（旧 itlwm 2.3.0 禁用中）。有线 en0 正常，WiFi 为可选增强。
- **路线选择及依据**：两条 Tahoe 原生路线对比后选 **retropineaple/ForbiddenItlwm**：① kgp-macPro/AirportItlwm-Tahoe R49（AirDrop beta）：官方注明 AX211 的 AirDrop 硬件结果仍待报（BE200/AX210 已证双向），且必须打 OCLP-CustoMac 的 Ventura Legacy 无线 root 补丁、固定信道 44、boot 参数多；② ForbiddenItlwm（AirportItlwm 分支 + AWDL）：作者机 AX211/macOS 26.7.1 上 AirDrop 双向实测（约 20–33MB/s、连接 1–4s）、Handoff/通用剪贴板可用，26.7.3 (25G342) 有 AX211 用户报告（issue #140，Instant Hotspot 可用）；同款 B760M 板另有 Tahoe 26.4.1 AirDrop 成功帖。Forbidden 用 Tahoe 自带无线栈，**不需要 root 补丁**。部署前已核查本机干净：`Kernel→Block` 为空、Kexts 无 IOSkywalkFamily/IO80211FamilyLegacy 注入（无 OCLP 无线补丁需还原）。
- **本机兼容检查（2026-12-15 只读运行官方 `tools/compat/check_compat.sh`）**：macOS 26.7.3 (25G342) 支持 ✓；蓝牙 8087:0033 与测试机同款、固件 2.5.3/BTF 2.7.6/Lilu 1.7.3 已就位、BTLEAdvFixup 四组 bluetoothd 特征各匹配 1 次 ✓；网卡档位为「近亲未实测」（脚本原话：close relative of the tested AX211, should work as is, but nobody has reported it yet）；国家代码未学到（装驱动并连网后由路由器广播教会，学到前 AirDrop 落信道 6 慢速）；`pf` 不兼容警告指向 `Kernel→Quirks→PowerTimeoutKernelPanic=true`（本机为 true），仅影响 AirDrop QUIC 速度，HW-02 不改该 quirk（另开变量再议）；检查结论：Worth testing。
- **驱动包（均已下载并验哈希）**：`ForbiddenItlwm-0.7.0-beta.4-Tahoe.zip` SHA256 `62e6d50abc433e9ae453fc309e046ff63b8cce9452dada64915daddb5ce03fa8`（kext 二进制 SHA256 `5a39e88a…21451`，com.retropineaple.ForbiddenItlwm 0.7.0）；`BTLEAdvFixup-0.9.13-Tahoe.zip` SHA256 `1dfa5d337fa7f2b1a4845e6417c2211a6c89f9a520cf970eabeb7b99d5baca62`（二进制 `6b51add3…1a86`，com.retropineaple.BTLEAdvFixup 0.9.13）。两者为 Tahoe 专用构建（MinKernel 25.0.0 / MaxKernel 25.99.99），与本机 25G342 内核对版。
- **备份记录（2026-12-15 03:29 PST，部署前完成并验哈希）**：配置 `config.plist.bakup_hw1_before_wifi_hw2`（64142B，SHA256 `70c7f2faddabb86b62599ddb2edfedd5c7aed720c60f6c98cd073ba40829acda`，即 EXP-19+HW-01 版）；文档备份 `hackintosh.md.bakup_before_hw2`。旧 `itlwm.kext` 文件夹不删（仅被 config 条目替换，回滚靠恢复备份 config 即可，文件夹仅作留证）。
- **config 计划改动（部署时执行）**：① `IntelBTPatcher` Enabled true→**false**（必须：BTLEAdvFixup 与其钩同一函数，双开 Lilu panic；BTLEAdvFixup 接管其职责，蓝牙耳机回归为必测项）；② 在 BlueToolFixup（现索引 3）之后**新增** BTLEAdvFixup 条目（索引 4，Enabled true，MinKernel 21.0.0，ExecutablePath `Contents/MacOS/BTLEAdvFixup`）；③ 现 itlwm 条目（索引 17）改指 ForbiddenItlwm（BundlePath/ExecutablePath 改名、Enabled true、MinKernel 25.0.0、MaxKernel 25.99.99）；④ boot-args 只追加 `-btleadv`（可选测试集 `-btleadvnodupfilter` 等暂不加）。不先 Reset NVRAM，以新日志 MBA 行核验。不动 GPU 相关任何项。
- **验证（重启后）**：连上 5GHz WiFi 等 1 分钟 → `ioreg -l -w0 | grep -E 'ItlwmAWDL(InterfaceBuild|BuildCheck)|ITLAWDLCoex(Added|Channel|CountryLearned)'` 应见 build=`forbidden-0.7.0-beta.4`、BuildCheck=`verified`、Added=Yes、Channel=149 或 44（6=国家未学/慢速，先靠近路由器或开 iPhone 热点教它，仍不行再议 `itlwm_cc=CN` 单变量）；再跑 check_compat 复核；蓝牙耳机仍可连接（Patcher 关闭的回归检查）；AirDrop 双向各传一个小文件（收发各一次，用 Everyone 10 分钟）。
- **已知开机问题（2026-12-15 记录）**：开机后 WiFi 列表刷不出来、自动连接不上，需手动关闭再打开 WiFi 才恢复（开关后扫描计数 `req=7 ok=7 busy=0/0/0/0`、`ItlwmStartResult=started`、LinkQuality=100、网关 ping 0 丢包；`networksetup -getairportnetwork` 在此驱动下误报 not associated、不可信）。官方排障文档「Networks are missing from the Wi-Fi list」条：0.6.0-beta.1 已修复断开后扫描标志卡住的同类问题（`ItlwmScanStats` 第三个 busy 计数持续上升），本机为 beta.4、仍在开机场景复现，属未定性。下次开机先不要动 WiFi、等 2 分钟后先读 `ItlwmScanStats/ItlwmScanLast` 与 AWDL 键再处置（计数值可证伪/证实卡忙假设），结果回填本条；在此之前手动开关即为已知可用的临时处置，不为此连改配置变量。2026-12-15 09:08 CST 这次复现为 ESP 无日志变体引导（非 U 盘引导），排除启动盘来源影响；按变体设计该次启动不应在 ESP 根目录新增 OC 落盘日志（下次挂载 ESP 时核对计数确认）。2026-12-16 一次 1401 引导启动运行 71 分钟后复读：累计 `req=70 ok=70 busy=0/0/0/0 notready=0 nochan=0 beacons=3658`（均为手动开关后统计，未见卡忙计数）。**同日冷启动登录取证已定性**（用户级 LaunchAgent 在登录 +30s/+120s 自动快照 `~/Desktop/wifi-evidence/`，08:48:53 起）：airportd 在开机约 21s 发起 AUTO-JOIN 扫描，前两次 `APPLE80211_IOC_SCAN_REQ` 立即返回 `0xe00002bc`（duration 1–2ms、0 结果），第三次挂起 3.5s 后被 BACKGROUND SCAN CANCELLED 终止，airportd 随即判 `driver not available` 并放弃重试（08:49:21 起连续 abort）；+30s/+120s 两次快照中 en1 均为 inactive、LinkQuality=-2，且驱动的 `ItlwmScanStats`/AWDL Coex 键尚未出现（仅有 Build/BuildCheck）；08:52:23 仍为同样的即时失败，08:52:26 用户手动开关 WiFi 触发 `processResetInterfaceEvent` + `Driver Availability: available`，扫描随即成功（9 结果、3.6s）并自动关联，事后计数 `req=5 ok=5` 全正常。定性：驱动在开机早期发布了 en1 但扫描子系统未就绪（疑似固件/上下文初始化与 airportd 首次扫描的竞态），首次扫描被拒后 airportd 放弃、驱动扫描统计亦未创建，手动开关 WiFi 等于给驱动一次复位（重新走 power-on 路径）从而恢复——与信道/国家无关（开关后同信道即成功）、非 busy 卡忙变体。临时处置仍为手动开关；脚本化自动开关修复（登录延时检测未关联则 toggle 一次并复查）列为待部署项，不先连改 boot-args 变量。 **诊断计划已定（2026-12-16 用户选定先诊断）：仅在 1401 主配置 boot-args 追加 `-itlawdloff`（官方排障文档的隔离法：关 AWDL 监听、驱动退化为普通 WiFi，`-btleadv` 保留，测完删除该词即恢复 AirDrop）**。备份：`config.plist.bakup_gpu3_before_itlawdloff_diag`（65101B/SHA256 `04a476c2…2268533`，GPU-3 版，已验）+ 文档备份 `bakup_before_itlawdloff`；ESP 与 E: 不动（ESP 变体仍为基于 HW-03 主版的 `9d279622…`，已作废注记不变）。**回滚（Windows）**：把 1401 当前 config 改名留证，用上述备份覆盖回 `config.plist` 并校验 65101B/`04A476C2…`，重启即回 GPU-3 状态（含 AirDrop）。**判定**：必须从 U 盘（1401）F12 启动，进桌面后 **3 分钟内不碰 WiFi 开关**（登录取证脚本仍在岗会自动快照），看是否能自动关联：能 → AWDL 监听为元凶，后续再议保留关闭（失 AirDrop）或另找共存参数；不能且日志同形（SCAN_REQ 立即失败/`driver not available`）→ AWDL 洗清，删除该词恢复，再部署登录延时自动 toggle 修复。状态：✅ 已部署待重启诊断（2026-12-16 09:02 CST）：新 config 65113B/SHA256 `f59651658253ed6664888463f1c09a080fbe4c174411588ac3f08b9602f54224`，lint 通过、解析 diff 仅 boot-args 一行。未 Reset NVRAM。重启必须从 U 盘（1401）F12 启动，进桌面 3 分钟内不碰 WiFi 开关（登录取证脚本会自动在 +30s/+120s 快照到桌面 `wifi-evidence\`），回来后按上判定读数；测完无论结果都删除 `-itlawdloff` 恢复（除非结论是长期关 AWDL）。**诊断结果（2026-12-16 09:11 CST）：AWDL 洗清嫌疑**——该次启动 BuildCheck=`off: -itlawdloff` 确认监听已关，但故障形态逐字重现：开机约 20s 首次扫描 `APPLE80211_IOC_SCAN_REQ` 即时返回 `0xe00002bc`（耗时 0.000172s），airportd 判 `driver not available` 放弃重试，+30s/+120s 快照 en1 仍 inactive/LinkQuality=-2/无扫描统计键；用户手动开关后恢复（事后 `req=5 ok=5`）。即根因在驱动开机扫描引擎未就绪 + airportd 首次失败后放弃重试的竞态，与 AWDL 共存无关。处置：删除 `-itlawdloff` 恢复 AirDrop（1401 配置回滚备份 `bakup_gpu3_before_itlawdloff_diag`），转部署登录延时自动 toggle 修复（75s 时未关联才开关、复查、足够未恢复再开关第二次，全程落盘快照）。 **联网同类问题核对（2026-12-16，GitHub retropineaple/ForbiddenItlwm 议题原文）**：① #34（AX201/Sequoia 0.5.x）：症状与本机几乎一致（开机 WiFi 开着但列表全空、永不自愈、开关一次即好，关 AWDL 的旧构建无此症）；报告者假设 airportd 在驱动 start() 安装 AWDL 侧的窗口期就发出首扫、请求无法服务且因接口已标 powered 不再重试；作者回应「理论可信、若每开必现请重开并附开机首分钟 airportd 日志」，该议题以 not planned 关闭。② #119（AX210/Tahoe 26.7.3 与本机同 build）：开机 auto-join 只见 2.4G、开关后得 5G；作者归因 #108 监听丢信标并在 beta.1 修复扫描侧（信标不再丢、扫描结束清 stale 标志），beta.3 再加扫描完成前重发结果；但报告者实测 `-itlawdloff`（内置关监听）后慢速首连照样出现（+66s），作者确认「`The -itlawdloff boot rules out AirDrop, delay is in the plain station path`」；关键副发现是首扫在国家码（802.11d）到达前什么都听不到、国家码早到（+11~13s）则首连快、晚到则慢，且其登录 toggle agent 在 +50s 开关反而让 airportd 多等约 37s 才扫。③ 本机为 beta.4（已含 beta.1/beta.3 扫描修复），10s 级复现信号更强：SCAN_REQ 在 IOCTL 层即时被拒（`0xe00002bc`）、驱动 `ItlwmScanStats` 键在开关前根本不存在（#119 慢速启动时计数键存在且计数增长，本机未创建）。上游无现成配置修复；作者在 #34/#119 两处明确征集的正是「慢速启动的 airportd 首分钟日志」，本机登录取证文件（桌面 `wifi-evidence\`）可直接用于向 #34 回帖/新报（AX211 CNVi、25G342、beta.4、-itlawdloff 仍复现、统计键缺失）。本地可落地的修复仍为自动 toggle（吸取 #119 教训：触发点延至登录后约 90s、只开关一次、间隔足够再复查，避免 +50s 过早开关让 airportd 再等 37s）。 **自动开关修复已部署（2026-12-16，用户指定登录后 5 秒触发、覆盖上述 90s 建议；登录时刻已晚于开机约 60s、首批失败扫描在此之前已发生，故 5s 时机不属过早）**：先删 1401 配置的 `-itlawdloff` 恢复 AirDrop（配置应回到 GPU-3 版 65101B/`04A476C2…` 并核对），再把登录取证脚本升级为用户级自动修复 LaunchAgent（`~/Library/Scripts/wifi-autofix.sh` + `com.will.wifi-autofix`）：登录后 5s 先快照落盘并检查关联状态（LinkQuality>0 且 en1 active 才算已连接，已连接直接退出不动 WiFi）；未关联则 `networksetup -setairportpower en1 off` 等 3s 再 on，轮询 45s 复查，仍未关联再开关第二次并复查，全程快照追加到桌面 `wifi-evidence\autofix-*.log` 并同步一份到 1401 根目录（在盘时）。驱动级根因不变，本脚本为对症绕行（等价于手动开关那次 Driver Availability 复位）。**回滚**：`launchctl bootout gui/$(id -u)/com.will.wifi-autofix` 并删除其 plist 与脚本即停用（旧取证 agent 已改名 `.plist.disabled` 保留可恢复）；config 侧如需回诊断态用备份 `bakup_itlawdloff_diag_done`（65113B/`F5965165…`）。**验证**：从 1401 重启，登录后约 5s 应自动开关（机场图标闪动），45s 内自动关联则通过；已关联的启动不应有任何开关动作（看 autofix 日志的 already-connected 记录）。状态：✅ 已部署并重启验证通过（2026-12-16 09:24 CST）：1401 config 已删 `-itlawdloff` 并核对回到 GPU-3 版 65101B/`04A476C2…2268533`（与备份逐字一致，AirDrop 恢复）；自动修复脚本与 LaunchAgent 已上线并完成安全测试（已连接状态正确判定 already-connected 不做 toggle、退出码 0、无 err 日志），旧取证 agent 已 bootout 并改名 `.plist.disabled` 保留。**重启验证已通过（2026-12-16 09:24 CST）**：从 1401（F12）启动，登录+5s 快照仍为 inactive/LinkQuality=-2 且 BuildCheck=`verified`（确认非 off 态、AirDrop 已恢复），脚本 09:23:50 自动关开 en1，9 秒轮询后即关联（result=`connected-after-toggle-1`，不需要第二次开关；当次扫描 `req=1 ok=1` 一次成功、LinkQuality=100，AWDL `Added=Yes`）；ESP/E: 的 config 不受本次脚本影响（脚本在系统卷用户目录、任何启动源皆运行）。**后改为静默版（2026-12-16 用户决定）**：脚本删去全部日志/快照/拷贝逻辑，只保留「登录 5 秒检查—未关联才开关—轮询复查—必要时第二次」；LaunchAgent 输出改 `/dev/null`；桌面 `wifi-evidence` 文件夹（证据已归档至 1401 `NullMoth\wifi-evidence-archive-20261216\`）已删除。带日志版备份为 `wifi-autofix.sh.with-logs.bak` 与 `com.will.wifi-autofix.plist.with-logs.bak`（同目录），恢复即把两个 `.with-logs.bak` 改回原名并重新 bootstrap；静默版已在已连接状态下实测（判定 already-connected、不开关、零文件生成、退出码 0），重启后行为与带日志版一致但无任何落盘。ESP 无日志变体仍为 HW-03 基线版，下次同步时按 65101B 主版重新生成。
- **⭐ Windows 回滚步骤（开不起机/无 WiFi/蓝牙受损时照此做）**：
  1. 关机进 Windows（F12 选 Windows Boot Manager；或拔 1401 用 ESP 的 EXP-16 引导项先确认系统可用）；
  2. 认卷标 `1401` 的盘（惯例 `F:`）打开 `F:\EFI\OC\Kexts`，把 `ForbiddenItlwm.kext`、`BTLEAdvFixup.kext` 两文件夹改名加后缀 `.failed_hw2` 留证（不要直接删）；
  3. 配置恢复：`F:\EFI\OC\config.plist` 改名留证（如 `config.plist.bakup_hw2_failed`），再把 `config.plist.bakup_hw1_before_wifi_hw2` 复制为 `config.plist`，校验大小 **64142** 字节、SHA256 `70c7f2fa…929acda`（全文见备份记录行）；
  4. 重启选 1401 macOS 项，应回到 HW-01 状态（蓝牙耳机由 IntelBTPatcher 接管、无 WiFi 菜单图标，其余不变），无需 Reset NVRAM；
  5. 终极兜底同 HW-01 条第 7 步（E: 的 EXP-16 整套未动）。
- **风险/注记**：作者明确警告该 beta 为实验性内核代码，可能 panic/bootloop/丢 WiFi 蓝牙；本机以「1401 全量备份 + ESP EXP-16 兜底」对冲，失败先回滚不要连改第二处。**系统更新前必须先以无 `-btleadv` 启动一次（或禁用 BTLEAdvFixup）再更新**，且核对新 build 是否在支持列表；BlueToolFixup 的增量 OTA 冲突注记同 HW-01。信道与国家、`pf` 警告处理均另开单变量，不在本条叠加。
- **状态**：✅ 已验证完全通过（部署 2026-12-15 03:30 PST；03:52 PST 核验监听键全对；其后用户确认：蓝牙耳机重连可工作（Patcher 关闭后由 BTLEAdvFixup 接管无回归）、隔空投送工作、WiFi 关开可自动重连；MINISO-Q1 音箱首次配对需先关手机蓝牙并使音箱进配对模式，之后连接成功并成为默认输出（2026-12-15 04:05 PST 核验，RSSI -64），属配对流程问题非驱动故障、未改配置）：OC 日志 `113720` 64639B、MBA 含 `-btleadv`（未 Reset 即生效）；kmutil 确认 ForbiddenItlwm 0.7.0 `BCFBCC7B…13DD`、BTLEAdvFixup 0.9.13 `28E1C990…0E4` 已加载、IntelBTPatcher 未加载（禁用正确、无双钩冲突）；用户确认 WiFi 已可连接（en1）；ioreg 监听键全对：`ItlwmAWDLInterfaceBuild=forbidden-0.7.0-beta.4`、`BuildCheck=verified`、`ITLAWDLCoexAdded=Yes`、`Channel=149`、`CountryLearned=Yes`。待测：AirDrop 双向小文件、蓝牙耳机重连回归（核验时配对在但耳机未连接，需用户重连确认后才算回归关）。替换完成：两新 kext 已放入 Kexts（ForbiddenItlwm 0.7.0 / BTLEAdvFixup 0.9.13），旧 itlwm.kext 文件夹未删仅配置条目改指；config 新版 64639B/SHA256 `4a811bfafb422f67ceae0a847008e4f9ae1b30371e4990ce9a9819615f5cba7e`，`plutil -lint` 通过，解析 diff 仅 Patcher 禁用、插入 BTLEAdvFixup 条目（索引 4，在 BlueToolFixup 之后）、itlwm 条目改指 ForbiddenItlwm（Min/MaxKernel 25.0.0/25.99.99）、boot-args 追加 `-btleadv`。未 Reset NVRAM。失败按上回滚（备份 config `bakup_hw1_before_wifi_hw2`，64142B/`70c7f2fa…929acda`）。

- **2026-12-26 方案 B 升级（官方 ForbiddenItlwm 0.8.0-alpha.2 + BTLEAdvFixup 0.9.15，ESP 已部署、2026-12-26 01:21 重启验证 PASS）**：
  - **原因/修复**：开机 `driver unavailable` / 扫描失败根因是 0.7.0-beta.4 `iwx_load_firmware()` 只等固件 ALIVE 1000 ms 且失败不重试；上游 0.8.0-alpha.2 已并入 PR #194（等待 3000 ms）+ commit `ed63b72a`（最多再重试 2 次；失败写入 PCI 设备属性 `ItlwmFirmwareStartFailures`/`ItlwmFirmwareStartError`），另含 #170 扫描 20s 超时与 BTLEAdvFixup 0.9.15（蓝牙耳机连接、`-btleadvswirk` 等）。Tahoe 构建覆盖本机 26.7.3 (25G342)；依赖 Lilu 1.7.3 / IntelBluetoothFirmware 2.5.3 / BlueToolFixup 2.7.6 已满足；boot-args 已含 `-btleadv`、IntelBTPatcher 已禁用。
  - **官方包校验**：`ForbiddenItlwm-0.8.0-alpha.2-Tahoe.zip` SHA256 `7c50b261…3e7757a`；二进制 `e3837702665406cc9725c483ee27e1833a8177cc61d9f948a28325bf744813f3`（17,185,392 B，0.8.0/`forbidden-0.8.0-alpha.2`）；`BTLEAdvFixup-0.9.15-Tahoe.zip` SHA256 `bc470047…849e6268c`；二进制 `a0a3a495699a504fc020c64b1bcd7bb64bdb18a8f0261021d22ed26034b4dc2e`（94,016 B）。zip 完整性/官方 SHA256SUMS 均已核对。
  - **改动范围（2026-12-26 01:01 CST 完成）**：只替换内置硬盘 ESP `/dev/disk0s1`（卷标 `NO NAME`，209,715,200 B）的 `EFI/OC/Kexts/ForbiddenItlwm.kext` 与 `BTLEAdvFixup.kext`（旧版 0.7.0-beta.4 `5a39e88a…21451` 16,307,184 B / 0.9.13 `6b51add3…1a86` 73,624 B）；`config.plist` 逐字节未改（65094 B / SHA256 `67d4d77b2f0a34ff26767dfb61cd96020a734153a4bcd06a620c7c4bd8ffa50f`，ESP 无日志变体），未动 `EFI/Microsoft`、`BOOT` 与其他 OC 项，未 Reset NVRAM。部署脚本先校验旧/新哈希、将旧 kext+config 备份到 `build/wifi-0.8.0-alpha.2/stage/backup-20261226-010154/`（root 属主）、复制到 `.new` 校验后原子切换、最后复核并卸载 ESP；日志 `stage/deploy-result-20261226-010154.txt`、`stage/deploy-osascript.log`。
  - **部署时状态（未重启前，历史）**：运行内核仍加载旧版 `ForbiddenItlwm 0.7.0`（`BCFBCC7B…13DD`）/ `BTLEAdvFixup 0.9.13`（`28E1C990…0E4`），重启后才会加载新版；`kmutil showloaded` 应显示 `ForbiddenItlwm (0.8.0)` / `BTLEAdvFixup (0.9.15)`，`ioreg` 的 `ItlwmAWDLInterfaceBuild` 应为 `forbidden-0.8.0-alpha.2`。另 `~/Library/LaunchAgents/com.will.wifi-autofix.plist` 已 bootout 并改名 `.disabled`，脚本备份在 `stage/wifi-autofix-disabled-20261226/`；只读开机诊断脚本 `build/wifi-0.8.0-alpha.2/wifi-boot-check.sh`（快捷方式 `~/Library/Scripts/wifi-boot-check.sh`），重启后运行 `bash ~/Library/Scripts/wifi-boot-check.sh`，报告写入 `reports/wifi-boot-check/<时间戳>/`，期望 `RESULT: PASS`。当前预重启试跑报告 `reports/wifi-boot-check/20261226-010829/` 因旧驱动未加载而 CHECK（正常）。
  - **重启验证（2026-12-26 01:21:15 启动，01:22:30 检查，✅ PASS）**：`wifi-boot-check.sh` 报告 `reports/wifi-boot-check/20261226-012230/` 9/9 PASS：加载 `ForbiddenItlwm (0.8.0)` UUID `580C4EBC…` / `BTLEAdvFixup (0.9.15)` UUID `3A344F19…`；`ItlwmAWDLInterfaceBuild=forbidden-0.8.0-alpha.2`、`BuildCheck=verified`、`ItlwmStartResult=started`、`ItlwmFirmwareStartFailures/Error` 无记录；`ItlwmScanStats req=3 ok=3 busy=0/0/0/0`、`ItlwmScanLast=scan done 0x0 after request #3`；airportd 01:21:18.642 Found AirPort interface en1（开机 +3.6s）、01:21:28.787 Successfully associated（+13.8s）、auto-join COMPLETED result=1，`driver not available`=0/auto-join 错误=0；LinkQuality=100、IPv4 `192.168.8.25`、网关 `192.168.8.2` ping 3/3 0% 丢包；`wifi-autofix` 仍未加载/未运行（无脚本自动连接成功）；蓝牙 On、MINISO-Q1 已连接、EDIFIER 未连（既有状态）；无新 Kernel panic（仍仅旧 12-24 045620 / 12-22 094843），`bootguard.log` 01:22:05 good。
  - **回滚方法 A（macOS 可启动，推荐）**：`sudo bash "/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/stage/rollback-esp.sh"` → 校验旧 kext 哈希、挂载 `disk0s1`、把当前新版备份到 `stage/backup-rollback-<时间戳>/`、用 `stage/rollback/Kexts/` 的 0.7.0-beta.4 + 0.9.13 替换、复核旧哈希并卸载 ESP；重启即回旧版（config 未改，无需动 config/NVRAM）。若需恢复自动开关脚本：`mv ~/Library/LaunchAgents/com.will.wifi-autofix.plist.disabled ~/Library/LaunchAgents/com.will.wifi-autofix.plist && launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.will.wifi-autofix.plist`。
  - **回滚方法 B（macOS 无法启动，Windows 侧）**：进 Windows 管理员终端 → `mountvol S: /s` → 用旧版 kext（`E:\EFI\OC\Kexts\` 当前仍为旧版；或 1401 U盘 `F:\NullMothRollback\wifi-alpha2\rollback-Kexts\`，等价于 `F:\EFI\OC\Kexts\ForbiddenItlwm.kext.bak_0.7.0-beta.4` / `BTLEAdvFixup.kext.bak_0.9.13`）分别 `robocopy ... /MIR` 覆盖 `S:\EFI\OC\Kexts\` 对应两个目录（只动这两个目录，绝不动 `S:\EFI\Microsoft`、`BOOT`，勿整体镜像 ESP）→ 校验旧二进制 SHA256（`5a39e88a…21451` / `6b51add3…1a86`）→ `mountvol S: /d` → 重启。**不需要改 config.plist**。若重启前 E: 已同步新版，旧版将保留为 `E:\EFI\OC\Kexts\ForbiddenItlwm.kext.bak_0.7.0-beta.4` 与 `BTLEAdvFixup.kext.bak_0.9.13`（同步后在 Windows 侧确认）。
  - **回滚记录文件**：`/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/stage/ROLLBACK.txt`；本地归档副本 `tools/wifi-alpha2-rollback/ROLLBACK.txt`（含脚本与 README）；`DEBUG.md` DEV-0130。本地归档 `tools/wifi-alpha2-rollback/` 与 1401 U盘 `NullMothRollback/wifi-alpha2/` 均有副本；E: 在 macOS 下只读仍为旧版，待进 Windows 时同步 `hackintosh.md`/`tools` 并把新 kext 复制到 E:（旧版保留 `.bak_*`）。

---

### HW-03 USB 端口普查与 UTBMap（已验证完全通过，状态见条末）

- **普查方法**：UTBDefault 通用映射下，用 DT 101 II（USB2 盘）逐口插拔，系统侧以 ioreg 枚举树确认落点与速度（每口等 5 秒，前置 2 首次未枚举、重插后正常，判为接触不良非死口）。
- **结果（物理口 → 通道）**：后置 1 = 内部 USB2.0 Hub 下级口 1（HS06 之后）480Mbps ✅；后置 2 = 同 Hub 下级口 3 ✅；后置 3 = 同 Hub 下级口 4 ✅；后置 4 = Kingston 1401（同 Hub 下级口 2，480Mbps，常驻）✅；后置 5 = XHCI 直连 HS04 ✅；后置 6 = XHCI 直连 HS10 ✅；后置 7 = USB2.1 Hub 下级口 1 ✅；后置 8 = USB2.1 Hub 下级口 2 ✅；前置 1 = USB2.1 Hub 下级口 4 ✅；前置 2 = USB2.1 Hub 下级口 3 ✅（2.4G 接收器同 Hub，常驻）。内部设备：蓝牙模块 HS14、ITE 控制器 HS11，均正常枚举。**结论：10 个外置口的 USB2 通道在通用映射下全部可用，无死口。**
- **SS 抽测结果（2026-12-15，用户插拔实测）**：Kingston DataTraveler 3.0（USB3 盘）插后置 5 直连口后完全不枚举（等 5 秒复查仍无节点、磁盘列表无此盘），而同口插 DT 101 II（USB2 盘）可正常枚举 HS04——证明通用映射 UTBDefault 只放行 HS 通道、SS 通道未映射，USB3 设备在这类口直接消失（此前一支 USB3 盘在后置 5 同样不枚举、同理）。Kingston 移回后置 4 后恢复正常枚举，盘本身无恙。决定：启用同板参考 UTBMap（其端口表含 SS 口（UsbConnector=3 的 0x11 起端口）与内部口（255 型，对应本机 HS14 蓝牙内接口，与普查落点 HS14 一致）。
- **参考映射**：同板参考 UTBMap v1.1 已存 `NullMoth\ref_B760M_Aorus_Elite_AX_Jonnnnnah_Sonoma\UTBMap.kext`（15 端口，含 SS 口与内部口 255 型，对应本机 HS14 蓝牙内接口）。是否更换须在 SS 抽测结论后单变量决定：换时先备份 config（改指 UTBMap 条目、停用 UTBDefault 条目），换后回归全口抽测 + 蓝牙枚举 + 再进睡眠测试；回滚为恢复备份 config 即可（两 kext 文件夹都保留在 Kexts 内不删）。
- **备份记录（2026-12-15 部署前完成并验哈希）**：配置 `config.plist.bakup_hw2_before_utbmap_hw3`（64639B，SHA256 `4a811bfafb422f67ceae0a847008e4f9ae1b30371e4990ce9a9819615f5cba7e`，即 EXP-19+HW-01+HW-02 版）；文档备份 `hackintosh.md.bakup_before_hw3`。UTBDefault.kext 文件夹保留在 Kexts 内不删（仅条目改指），回滚只需恢复备份 config。
- **config 改动（部署时执行）**：把参考 `UTBMap.kext`（v1.1）从 `NullMoth\ref_B760M_Aorus_Elite_AX_Jonnnnnah_Sonoma\` 复制入 `EFI/OC/Kexts/`；config 中 UTBDefault 条目（索引 15）的 BundlePath 改指 `UTBMap.kext`（两者同为 USBToolBox codeless 注入器，ExecutablePath 仍为空，其余字段不动）。其余配置不动，不 Reset NVRAM。
- **⭐ Windows 回滚步骤（换映射后开不起机/USB 全失时照此做）**：
  1. 关机进 Windows（F12 选 Windows Boot Manager；或拔 1401 用 ESP 引导——注意 ESP 当前仍是 HW-02 版配置+UTBDefault，本身就是一块回滚底板）；
  2. 认卷标 `1401` 的盘（惯例 `F:`），把 `F:\EFI\OC\config.plist` 改名留证（如 `config.plist.bakup_hw3_failed`），再把 `config.plist.bakup_hw2_before_utbmap_hw3` 复制为 `config.plist`，校验大小 **64639** 字节、SHA256 `4a811bfa…15f5cba7e`；
  3. （可选）把 `F:\EFI\OC\Kexts\UTBMap.kext` 改名加后缀 `.failed_hw3` 留证，无此文件夹也不影响回滚后的启动（05 版配置不引用它）；
  4. 重启选 1401 macOS 项，应回 HW-02 状态（UTBDefault 通用映射、SS 口仍不枚举、其余不变）。
- **验证（重启后）**：Kingston 插后置 5 应枚举且速度为 5Gbps 级（USBSpeed≥4）；DT 101 II 后置 1 仍 HS 枚举；蓝牙模块 HS14 仍在、蓝牙耳机可连；Hub 两组设备都在。再跑一次 10 口快速回归（每口插拔一次看枚举）后才算通过，之后进睡眠测试。附带观察（2026-12-15）：系统自动维护睡眠/DarkWake 循环中 NVRM 电源切换耗时约 15.7s（睡）/7.2s（醒）、`powerd` 整体约 28s，唤醒慢但无 panic，正式睡眠测试时一并记录。
- **状态**：✅ 已验证完全通过（部署 2026-12-15 08:31 CST；重启回归全过：Kingston 后置 5 从完全不枚举变为 SS 5Gbps 枚举（USBSpeed=4，@14b00000），DT 101 II 后置 1 HS 480Mbps 正常，蓝牙耳机重连有声；新映射下拓扑重编号（蓝牙 HS09、ITE HS08、USB3.2 Hub HS14 现身），全部基线设备保留）。UTBMap.kext v1.1 已放入 Kexts，config 仅 BundlePath 一行改指（UTBDefault.kext 文件夹保留未删），新版 64635B/SHA256 `52f6394af78e94b4bef9784847cdaaecb4202d189122bf56f45bae5c406897ff`，lint 通过、解析 diff 仅此一行。未 Reset NVRAM。失败回滚见上（备份 config `bakup_hw2_before_utbmap_hw3`，64639B/`4a811bfa…15f5cba7e`）；当前 1401 配置待下次 Windows 同步至 E:/ESP（见 0.3 待同步行）。
- **睡眠暂缓（2026-12-15 用户决定）**：正式睡眠/唤醒测试推迟（原拟 HW-04），当前以禁自动休眠方式日常运行——用户在终端执行 `sudo pmset -a sleep 0 displaysleep 0 disksleep 0 powernap 0`（已核验四值均为 0）。手动「睡眠」菜单仍有效且未测；重启睡眠测试前先确认该决定是否收回。历史观察（维护 DarkWake 循环中 NVRM 电源切换慢 7–16s、无 panic）见上 HW-03 验证记录。

### 显卡线调研与下一步（EXP-19 冻结后复盘，2026-12-15 联网核对上游）

- **上游现状**：仓库 `nullmoth/nvidia-macos-driver`，最新正式版即本机已装的 **3.4.1**（2026-12-09，驱动本体与 3.4 相同，3.4.1 仅修 1401 App），无更新可装。官方排障文档首条即「先用最新 1401 与驱动」——本机已在最新版。
- **同类案例（有直接参考价值）**：
  - **#399（已关闭，官方称 2.6.3 修复、3.1 确认）**：RTX 2070 SUPER（TU104，ReBAR mask 同为 `0x1c0` 仅 64/128/256MB）、macOS 26.7.1、MacPro7,1：正常桌面用几小时后 256MB BAR1 预算打满（mapped 234/243MB）、整窗表面被拒走拷贝路径；机理是「每个 grant 在整个表面生命周期内都保留内核 BAR1 映射，256MB 只够约 29 个全高清窗口」，另有碎片化（只用掉 194–242MB 就因找不到连续 7.6MB 而拒）与停车保留区浪费（#204 指出控制台孔径与首个表面间约 47MB 间隙）。修复是插件拷贝路径廉价化（已含在本机 3.4.1），解决的是「满了之后不卡」，不是「不满」本身。本机残留（打满后 Dock 条确定性花屏、计数以分钟计攀升）与该机理同源但表现更重、更快。
  - **#602 / #462 / #595**：3060 Ti 三屏、X99、HEDT 等 256MB BAR1 机器的预算打满 + 拖窗卡顿报告群；3.2 版改了扫描输出预留随 BAR1 与屏数缩放（本机 3.4.1 已含）。
  - **#232**：RTX 2070 在 Tahoe 26.7.1 驱动 2.0.3 下 DP 黑屏仅光标（8→10bit 切换相关），旧版问题，本机 3.4.1 无此症状，仅作版本对照。
  - **官方排障文档（TROUBLESHOOTING.md）对 Turing 的两条直接建议**：① Turing 卡固件上电需要更多时间，Setup 自 1.13 起加 `nvrmsettle=10000`——**本机 boot-args 没有这一项**（OC 每启覆盖 NVRAM 参数，安装时单独写 NVRAM 的会被冲掉，必须写 config.plist）；② 睡眠支持已在新驱动内含文档（SLEEP-WAKE.md），旧版规避法就是 `pmset sleep 0`（与本机当前设置一致，正式睡眠测试仍单列）；另有 DarkWake 每分钟被 USB GPE（0x6D）唤醒的条目，修法为 SSDT-GPRW 改名 `GPRW→XPRW`（本机维护睡眠循环待睡眠测试时一并看，属 HW-04 范围）。
  - **#399 附带实测**：`NVRM_EVENT_WAIT=1` 在 Turing 上同帧率下进程 CPU 降约 44%（120Hz 占核时约 32%→20%），只降拷贝/等待开销、不改变预算耗尽本身。
- **本机对照计数（2026-12-15 09:21 CST，开机 14 分钟）**：`nvrmfb_vram_mapped_bytes` 200MB（预算 218MB）、`nvrmfb_vram_refused_budget` 947、`nvaccel_vm_alloc/refused` 1634/1469（拒收比接近 1:1）、`nvrm610.conf` 为 `NVMTL_VRAM_HEADROOM_MB=256` 等出厂值。比 #399 报告者（数小时打满）更快，与 EXP-19 结论一致：剩余问题是打满速度与 Dock 表面落位，不是拷贝路径卡顿（主画面已干净）。
- **下一步（单变量顺序，禁止捆绑）**：GPU-1 系统内减压测试（不重启：开「减少透明度」、关 Dock 放大，逐项观察 10 分钟 mapped/refused 增速与 Dock 花纹，不改 config）；GPU-2 boot-args 加 `nvrmsettle=10000`（上游 Turing 官方版本，先备份 config 再改，重启看接管停车次数/面板采样/Dock 是否变化）；GPU-3 `NVRM_EVENT_WAIT=1`（仅当 WindowServer CPU 偏高时再试，属性能项）；GPU-4 带 EXP-11→19 全套证据向官方提 issue（Dock 确定性花纹+停车日志+计数曲线，官方对 #399 的处理方式表明此类报告会被修复）。睡眠正式测试仍按 HW-04 另列，不与以上混测。
- **GPU-2 执行记录（2026-12-15，用户批准）：boot-args 加 `nvrmsettle=10000`**：依据官方排障文档 Turing 条目（Setup 自 1.13 起自动加此项，本机因 OC 每启覆盖 NVRAM 而缺失，需写进 config.plist 才长期生效）。备份：`config.plist.bakup_hw3_before_nvrmsettle_gpu2`（64635B/SHA256 `52f6394a…06897ff`，即 HW-03 主版）+ 文档备份 `hackintosh.md.bakup_before_gpu2settle`，均已验哈希。改动仅 boot-args 末尾追加一个词；不 Reset NVRAM（以新日志 MBA 行核验）。**回滚（Windows）**：把 1401 当前 config 改名留证，用上述备份覆盖回 `config.plist`（校验 64635B/`52F6394A…06897FF`），重启即回 HW-03 状态（细节同 0.2）。**判定**：从 U 盘启动（1401 才是改后配置的所在盘；ESP 仍 HW-02 版勿用本轮测试）后对照 EXP-19 基线：接管停车尝试次数、面板首批采样（EXP-19 为全零）、进桌面耗时、Dock 花纹、5 分钟 refused/mapped 增长。状态：✅ 已验证保留（2026-12-15）：09:28 启动日志 64652B＋MBA 含 token 确认生效；接管等待由 EXP-19 的 85 秒倒计时变为明确等待 10 秒（到首帧约快 90 秒），但停车尝试 1 次、面板首批全零、拒绝增长与 Dock 花纹与基线无异——对症状无效，保留该词（官方 Turing 基线且开机更快）不作变量反复。新 config 64652B/SHA256 `d44014ae79c2238ad93ca051c60c2cb2998aa28e5d2d7532a2f0db9a158c6e02`，lint 通过、解析 diff 仅 boot-args 一行（已被 GPU-3 的 65101B 取代为当前 1401 主版）。
- **GPU-3 执行记录（2026-12-15，用户批准）：Kernel→Block 加 Exclude `com.apple.iokit.IONDRVSupport`**：依据同款 2070 案例配置（其 Kernel.Block 仅此一条，注释「firmware framebuffer would take display index 0 from NVRMFB」，源自上游 HOW-IT-WORKS 文档推荐步骤；本机 Kernel.Block 此前为空，属于缺失的官方步骤）。机理：`IONDRVSupport` 是苹果固件帧缓冲（GOP 控制台显存）驱动，不屏蔽时它在系统中认领一块显示设备，与 NVRMFB 的表面分配/停车逻辑互相纠缠；屏蔽后只剩 NVRMFB 管显示。备份：`config.plist.bakup_gpu2_before_iondrv_gpu3`（64652B/SHA256 `d44014ae…158c6e02`，GPU-2 版，hash 已验）+ 文档备份 `bakup_before_gpu3`。改动仅新增一条 Block 条目（Identifier=`com.apple.iokit.IONDRVSupport`，Strategy=`Exclude`，Enabled=true，Comment 照抄案例原文，其余字段照其它条目惯例）。**回滚（Windows）**：删该条目或用备份 config 覆盖（校验 64652B/`d44014ae…158c6e02`）重启即回 GPU-2 状态；1401 完全不可用时从 ESP（无此条目）启动亦可。**风险**：屏蔽后无苹果后备显示驱动，NVRMFB 若加载失败将黑屏无画面（恢复模式同理），届时从 ESP 启动或 Windows 删条回滚。**判定**：必须从 U 盘（1401）F12 启动测试；进桌面先确认主画面在，再看 Dock 花纹、接管停车次数、面板首批采样、5 分钟计数增速；ESP 无日志变体须在本条验证通过后再按新主版重新生成（旧 `9d279622…` 变体基于 HW-03 主版、届时作废）。状态：✅ 已验证通过（2026-12-15 09:47 CST）：新 config 65101B/SHA256 `04a476c2088e793acf8589d6e79dd36e2ca22fc259c7974ff3655f97e2268533`，lint 通过、解析 diff 仅新增 Block 条目。未 Reset NVRAM（Block 读 config）。结果：用户确认 Dock 条已修复不花屏；ioreg 确认系统中仅剩 NVRMFramebuffer 一个帧缓冲设备（IONDRVSupport 模块仍在已加载列表但匹配数为 0，Block 的实际效果是阻止其认领固件帧缓冲）；本次启动拒绝计数仍为 2、mapped 181MB（对照 GPU-2 同期 63 次/196MB、EXP-19 的 1191 次），预算打满速度显著缓解，仍需长时观察是否再攀升；停车尝试 1 次、面板首批仍全零、vblank 仍连拒 12 次（与基线相同，不影响本次 Dock 判定）。ESP 仍无此条目，同步时 ESP 最终版须含本条（变体按 65101B 主版重新生成，见 0.4，`7e63d41f…8f587`）。
- **同款 2070 参考案例核对（2026-12-15，用户提供 Gemini 分享汇总后逐字核对原仓库）**：GitHub `artpetrow-cmyk/opencore-b550-5600g-rtx2070`——RTX 2070（TU106，256MB BAR1）+ macOS 26.7.1 + NullMoth **fork 分支** `rtx2070-macos26-2.3.4`（基于 2.3.4），双屏（2560x1440@100 + 1080p60）日常可用、静默启动。其 config 与本机关键异同：同有 `nvfbheads=4`、`-nvkmsnosmooth`（本机 EXP-18 已删、实测无差异）、`nvrmsettle=10000`（GPU-2 已对齐）、`ResizeAppleGpuBars=-1`、`SecureBootModel=Disabled`、csr `0x0A43`；**其有而本机没有：`Kernel→Block` Exclude `com.apple.iokit.IONDRVSupport`（注释「firmware framebuffer would take display index 0 from NVRMFB」，源自上游 HOW-IT-WORKS 文档的推荐步骤，本机安装时缺失）**——列为 GPU-3 候选单变量（仅加此一条 Block entry，重启看 Dock 花纹/面板采样/计数曲线，失败即删条回滚）。不抄的部分：RELEASE OpenCore+Target=0 静默日志（本机 DBG+ESP 无日志变体已等效分工）、其 `btfix.sh` 系统卷改写脚本（本机 BTLEAdvFixup 0.9.13 已含 APFS verify hook 修复同类 bluetoothd SIGBUS）、fork 旧基线（本机 3.4.1 已含上游 2.6.3 起的 #399 拷贝路径修复与 3.2 的小 BAR1 预留修正）；Gemini 转述的 `nvmaxbpc=8` 属 #232 旧版 DP 黑屏处置，本机 3.4.1 无该症状不采用。

### 剩余待办总表（2026-12-15 盘点，实机核对）

已完善（不再动）：显示主画面 + Metal 4、蓝牙（含耳机/音箱/麦克风）、WiFi + 隔空投送、模拟声卡、有线网、NVMe、USB 映射（HS 全口 + 后置 5 SS 5Gbps 已验）、双系统时钟、三方同步基线（1401/E:/ESP，ESP 为 HW-03 时点版）。

未完善按下次处理顺序：

1. **Windows 同步收尾（2026-12-17 深夜已全部同步，剩 ESP 拔盘验收）**：12-17 晚已同步 CPU-02 默认拓扑模式到 E:（65097B/`FF5C5399…`）与 ESP（变体 65094B/`67D4D77B…`，最后覆盖，旧变体备份在 ESP）；1401 跑码主版已在 12-17 三次实机启动（新日志 `122315`/`133442`/`143150`）。剩余仅拔盘验收：拔 1401 从 ESP 启动核验静默观感（无跑码）+ 进系统/蓝牙/WiFi + ESP 根目录不新增 `opencore-*.txt`。细节见 0.3 待同步行与 0.4。
2. **睡眠正式测试（HW-04，用户决定暂缓后重启项）**：当前以 `pmset sleep/displaysleep/disksleep/powernap=0` 禁自动休眠日常运行；手动睡眠/唤醒全流程（画面/蓝牙/WiFi/USB 恢复）未测，NVRM 电源切换慢（睡 15.7s/醒 7.2s、`powerd` 约 28s）为已知风险点，测前备强制重启与回滚。DarkWake 每分钟唤醒的 GPE 0x6D 问题若在睡眠测试中出现，按上游修法 SSDT-GPRW 改名 `GPRW→XPRW` 单变量处理。
3. **WiFi 开机问题（方案 B 已验证解决，2026-12-26 01:21 重启 PASS）**：根因已定位为 ForbiddenItlwm 0.7.0-beta.4 开机固件启动等待仅 1000ms 且失败不重试；上游 0.8.0-alpha.2 已修复（3000ms + 最多重试 2 次）并同 BTLEAdvFixup 0.9.15 于 2026-12-26 01:01 部署到 ESP、01:21:15 重启验证 PASS（无脚本自动连 Wi-Fi：en1 开机 +3.6s 出现、+13.8s 关联、LinkQuality 100、ping 0 丢包、airportd `driver not available`=0、无固件启动失败/新 panic、bootguard 01:22:05 good；报告 `reports/wifi-boot-check/20261226-012230/`）。`com.will.wifi-autofix` 已 bootout/改 `.disabled` 且验证无它运行，保持禁用；回滚用 `stage/rollback-esp.sh` 或 U 盘 `NullMothRollback/wifi-alpha2/rollback-esp-from-usb.sh`。**归档同步**：本地归档已同步新版 kext（旧版保留 `OC/Kexts/*.bak_0.7.0-beta.4` / `.bak_0.9.13`）并 commit/push；1401 U盘 `EFI/OC/Kexts` + `EFI/hackintosh.md` + `EFI/README.md` + `EFI/tools/wifi-alpha2-rollback` 已同步（旧 kext 保留 `.bak_*`，U盘 kit 同步更新）；E:（new disk）在 macOS 下 NTFS 只读仍为旧版，待 Windows 侧同步。
4. **显卡长尾（冻结观察）**：BAR1 预算长时增长曲线（GPU-3 初测时拒绝计数显著下降，但 2026-12-16 09:29 复读发现本次启动仅约 6 分钟桌面活动后 refused_budget 已达 4988、7 秒内再涨 548 次、mapped 209MB/218MB——饱和仍在；09:31 用户当面确认 Dock 无问题、画面干净（refused 8793、WindowServer 约 45% CPU，即饱和后走拷贝路径但呈现正常，GPU-3 的 IONDRVSupport 屏蔽使症状消失）；GPU-1 系统内减压测试优先级降低，改为长时定向观察：数小时高负载使用后复读计数与 Dock/拖窗流畅度，若 CPU 占用居高不下或症状复发再做减压/报上游）；vblank 锁存从未成功（定时器回退，运动撕裂程度未正式量化）；低→高分辨率切换禁用（必花屏），直开 1920 为固定路径；HDMI/DP 音频设备已枚举但未实听输出测试；NVENC/NVDEC 硬件编解码未做正式验证（浏览器视频硬件解码可作快速判据）。**间歇启动故障（2026-12-16 复发并定性）**：一次重启在 `final mappings` 后（照片定格于该行）实际链路为 GSP put_firmware 触发 `GPPut < WATCHDOG_GPFIFO_ENTRIES` assert（近 2 小时仅此一次）→ NVKMS CONTROL 命令连环失败（0xffff/0x56/0x31）→ `verifyAperture: CONTROL FAILED` 重试 → 09:20:31 `kapiInit failed -- refusing to start ... stays up without a display`（机器无显示定格，日志尾在内核日志库留全）；同配置（65101B）Reset NVRAM 后 slide 188→39 正常启动（bootguard 09:24:01 good、nv-ok=1），中间无任何配置改动，判为 GSP 初始化竞态间歇复发（与 EXP-03~06 同点位），非新回归。照片顶部 seal_break/MobileSoftwareUpdate 行每启动都有、且 `_sysCreateOs ... 0x56` 成功启动同样出现，均为噪音。处置定版：再遇此定格先等满 3 分钟确认无进展，首次强制重启**不要** Reset NVRAM（让 bootguard 计数，连续 2 次显示失败会自关驱动回 VESA 桌面，反而能进系统采日志）；反复 Reset NVRAM 会清掉 guard 计数与证据（铁律 3）。若频率升高再议加大 nvrmsettle 等单变量，不常态预改。
5. **USB 剩余抽测**：SS 通道仅后置 5 用 Kingston 实证 5Gbps，其余直连口（后置 6、Type-C、前置 USB3 口）未逐口验 SS；HS 全口已验。需要时用 Kingston 逐口补测即可，不急。
6. **连续互通小项（5 分钟快检）**：Handoff/通用剪贴板未测（链路已具备：同 Apple ID + 蓝牙/WiFi 通即大概率可用）；Instant Hotspot 需额外两个 boot 参数（`-btleadvlocalkeys -btleadvirklist`），想要时再单开一项。
7. **卫生与未来更新前置**：1401 根目录旧 OC 日志（82 份/21MB）可择机清理；启动外观按 0.2 第 7 条固定规则执行（U 盘/new disk 主版默认跑码+输出 log，ESP 变体默认不跑码+不输出 log，不再另议静默启动）；`DeviceProperties` 里来路不明的 `Pci(0x1c,0x2)` built-in 条目待核对实体（无害项）；系统更新前先以无 `-btleadv` 启动一次、优先完整安装包（BlueToolFixup 增量 OTA 冲突），并核对新 build 在 ForbiddenItlwm/BTF 支持列表内再恢复参数。（2026-12-16 用户决定保持当前启动菜单显示不变：`HideAuxiliary` 维持 false、BIOS 两个入口（UEFI OS/OpenCore 与 Windows Boot Manager）都保留，不精简；BIOS 默认第一启动项是否改 UEFI OS 由用户下次进 BIOS 时自行决定。）
8. **pf/QUIC 慢速（可选单变量）**：`net.filter_state=pf`、`enable_netagent=0`（check_compat 第 7 节警告，源于 `Kernel→Quirks→PowerTimeoutKernelPanic=true` 改写内核字符串）——只影响 AirDrop QUIC 节奏等用户态网络路径；上游建议「若不靠它也能正常启动/睡眠则设 false 重启」，本机禁止睡眠设置下可测（先备份 config，从 1401 启动验证 pf 清空且无电源状态 panic；注意 NVRM 电源切换耗时长，属风险项，非必修）。另系统时区当前为 America/Chicago（双系统时钟已验无跳变、仅显示时区偏差），需要时在系统设置改固定 Asia/Shanghai。

### 静默启动（2026-12-16 实验记录，已被 2026-12-17 新规则取代并回切）

- **改动（1401 主版，仅此两处）**：boot-args 删除开头的 `-v`（保留 `debug=0x100 keepsyms=1`，屏幕不再显示内核跑码、但统一日志里 NVRM 等调试行仍可回读，排障能力基本保留）；`Misc→Debug→Target` 67→65（0x43→0x41，去掉 0x02 上屏位、保留 0x40 文件落盘位，F: 每次启动仍写 `opencore-*.txt` 只是不在屏幕显示）。`AppleDebug` 保持 true、`ApplePanic` 保持 true。
- **ESP 变体同步规则更新**：无日志变体由新主版重新生成（`Target` 3→1：既不上屏也不落盘，只保留 panic 文件），文件仍在 `NullMoth\esp-config-no-log.plist`，部署后回填其新哈希到本条；旧变体 `7e63d41f…8f587` 作废。Windows 同步 ESP 的顺序不变（最后覆盖变体）。
- **备份**：`config.plist.bakup_gpu3_before_quietboot`（65101B/SHA256 `04A476C2…2268533`，GPU-3 版）+ 文档备份 `bakup_before_quietboot`。
- **回滚（Windows）**：把 1401 当前 config 改名留证，用上述备份覆盖回 `config.plist`（校验 65101B/`04A476C2…`）重启即恢复跑码显示。
- **验证**：从 1401（F12）启动——OC 阶段无文字滚动、选择器正常、macOS 过程只显示苹果 Logo + 进度条；进桌面后核对 1401 根目录生成了本次启动的新 `opencore-*.txt`（证明文件日志仍在）。若 GPU 竞态再发卡死，屏幕将只剩 Logo 定格（无文字线索），现场照片仅供时间点记录，细节靠进系统后读统一日志（debug=0x100 保留）。
- **状态**：✅ 已部署待重启验证（2026-12-16 09:42 CST）：1401 新主版 65098B/SHA256 `ccbf5d62d6455d53dc2ba99536c603f1e4705099b04349b866efd196fc3159ac`（Target=65、boot-args 无 `-v`），ESP 变体已按新主版重生成 65098B/`463a39cb5f67d6b2427a551a7534b96edfbe3d353d87481c34ba59763d9512a8`（Target=1），两文件 lint 通过、diff 仅计划内行。未 Reset NVRAM。重启必须从 1401（F12）启动验证（ESP 仍为旧变体、仍会显示跑码，直到下次 Windows 同步覆盖）；验证点：OC 阶段无滚动文字、选择器正常、内核段只显 Logo+进度条、进桌面后 1401 根目录产生本次启动的新 OC 日志文件（文件日志保留的证明）。

### 启动外观规则回切 + NVRM_EVENT_WAIT（2026-12-17）

- **规则（定版见 0.2 第 7 条）**：U 盘 1401 与 new disk（E:）主 config 默认「跑码 + 输出 log」（`-v`、`Target=67`、`AppleDebug=true`）；硬盘 ESP 变体默认「不跑码、不输出 log」，由主版按三处差异生成（去 `-v`、`Target=1`、`AppleDebug=false`，`ApplePanic=true` 仅 panic 留诊断）。2026-12-16 的静默主版实验按此结束并回切。
- **本次配置改动（仅 1401 主版）**：`Misc→Debug→Target` 65→67、boot-args 开头补回 `-v`；新主版 **65101B / SHA256 `04a476c2088e793acf8589d6e79dd36e2ca22fc259c7974ff3655f97e2268533`**，与 GPU-3 跑码基线逐字一致（`plutil -lint` 通过）。`F:\NullMoth\esp-config-no-log.plist` 已按新主版重新生成：**65098B / SHA256 `463a39cb5f67d6b2427a551a7534b96edfbe3d353d87481c34ba59763d9512a8`**（与主版解析 diff 仅 AppleDebug、Target、boot-args `-v` 三处；ApplePanic=true）。E: 实盘仍为旧静默版、本 md 也仅 F: 已改（待 Windows 同步）；ESP 实盘的无日志变体哈希与本日重新生成的变体逐字相同（65098B/`463A39CB…`），已符合新规则无需改动。Windows 同步指引见 0.3 顶部当前待同步行 + 0.4。
- **备份**：改前静默版 `config.plist.bakup_quiet_65098_before_verbose_rule_20261217`（65098B/`CCBF5D62…`）、文档 `hackintosh.md.bakup_before_verbose_rule_20261217`；跑码基线 `config.plist.bakup_gpu3_before_quietboot`（65101B/`04A476C2…`）仍在。
- **NVRM_EVENT_WAIT 优化（2026-12-17 已应用，用户试测）**：`NVRM_EVENT_WAIT=1` 不是 OpenCore 启动参数、不能写进 config.plist；它是 NullMoth Metal 插件读取的 `/Library/GPUBundles/nvmtl/nvrm610.conf` 键（上游 `docs/EVENT-WAIT.md`：普通应用等 GPU 完成从轮询改事件等待；只影响之后新启动的普通应用，WindowServer 本来就默认事件等待；不改 GPU 频率/功耗、不改 BAR1 预算、不启用零拷贝）。已备份原文件到 `F:\NullMoth\nvrm610.conf.bakup_before_eventwait_20261217`（原 SHA256 `2e0c42d9…526a2f`），在原 5 行后追加一行 `NVRM_EVENT_WAIT=1`（保留原设置；改后 SHA256 `2af7cb8a…c12bdbe`），已用管理员授权写入成功；**重开应用或重启后生效**。**回滚**：`sudo cp "/Volumes/1401/NullMoth/nvrm610.conf.bakup_before_eventwait_20261217" /Library/GPUBundles/nvmtl/nvrm610.conf`（或删掉 `NVRM_EVENT_WAIT=` 一行），重开应用即恢复默认轮询。预期效果：频繁同步等 GPU 的普通应用 CPU 降低；极短计算总耗时可能略增，属可逆微优化，是否长期保留以实测体感/CPU 为准。

### CPU 大小核拓扑栈恢复（CPU-01，2026-12-17，仅恢复 V-orig1401 的 CpuTopology 栈）

- **背景**：实测本机 macOS 当前把 i5-13600K（真实 6P+8E、20 线程）识别为 `hw.ncpu=20 / physicalcpu=20 / logicalcpu=20`、`hw.nperflevels=1`（name=Standard）——20 个线程全被当成等价标准核心，不区分 P/E，也未把 P 核超线程成对识别（`ProvideCurrentCpuInfo=true` 只是开启全部大小核但不等价调度）。上游 `b00t0x/CpuTopologyRebuild` README：默认把 E 核伪装为 P 核的 N 路 SMT 逻辑线程以改善调度（System Information 显示实际核数）；`ctrsmt=full` 是 V-orig1401 原版用的选项（System Info 只显示 P 核数，性能影响标注 uncertain，同 v1.x.x 的 `-ctrsmt` 行为）；可选 `ctrsmt=off` 按真实拓扑但上游称性能会降；README 另注明已知问题「May cause random boot failure with verbose (-v) boot」。本次按用户要求只恢复 V-orig1401 原版的拓扑组合。
- **改动（仅 1401 主 config，共四行/三组；与改前备份解析 diff 仅下列项）**：
  1. `Kernel→Add` 索引 5 `CpuTopologyRebuild.kext` `Enabled false→true`（Kexts 实体 v2.0.2 本来就在）；
  2. `Kernel→Patch` 索引 0/1/2 三条 `force HT enabled` 补丁 `Enabled false→true`（Comment 分别为 Sequoia or later / Mojave to Sonoma / High Sierra or earlier；Identifier kernel、Base `_cpu_thread_alloc`、Find/Replace/Count/Skip 等字节与 V-orig1401 备份逐字一致）；
  3. boot-args 末尾追加 `ctrsmt=full`。
- **保持不动的项（其余一切未改）**：`ProvideCurrentCpuInfo=true`（原本就是 true）、GPU-3 的 `Kernel→Block` Exclude `com.apple.iokit.IONDRVSupport`、`ResizeAppleGpuBars=-1`/`ResizeGpuBars=-1`、`Resolution=1920x1080`、HW-01/HW-02/HW-03（蓝牙三件新版+BTLEAdvFixup+ForbiddenItlwm+UTBMap）、`nvrmsettle=10000`、`-v`+`Target=67`+`AppleDebug=true`（0.2 第 7 条跑码+log 主版）、其余 boot-args（含 `-wegnoigpu`、`amfi_get_out_of_my_way=0x1`、`amfi=0x80`、`gfxrst=4`、`npci=0x2000`、`nvfbheads=4` 等）、NVRM_EVENT_WAIT 的系统 `nvrm610.conf`。**没有整份回滚 V-orig1401**（它与当前共有 84 处叶子差异，只采纳拓扑这 3 组：kext 开关 + 3 条补丁开关 + `ctrsmt=full`）。注意补丁字节里的叶子差异按值比较完全一致，故只需翻转 Enabled。
- **备份**：改前 1401 主 config `config.plist.bakup_before_topology_restore_20261217`（65101B/SHA256 `04a476c2088e793acf8589d6e79dd36e2ca22fc259c7974ff3655f97e2268533`，即跑码+log、GPU-3 基线无拓扑栈版）；文档 `hackintosh.md.bakup_before_topology_restore_20261217`；旧变体 `NullMoth\esp-config-no-log.plist.bakup_before_topology_restore_20261217`（65098B/`463a39cb…`）。
- **改前 Geekbench 6 基线（2026-12-17 07:18 PST，本次 65101B 无拓扑栈启动，Geekbench 6.5.0 for macOS AVX2，结果页 https://browser.geekbench.com/v6/cpu/19608919 ）**：**Single-Core 1517 / Multi-Core 12744**。系统信息：macOS 26.7.3 (25G342)、MacPro7,1、i5-13600K 3.50GHz、Topology `1 Processor, 20 Cores` / `Cluster 1: 20 Cores`、L1I 32KB×10、L1D 48KB×10、L2 2MB×2、L3 24MB×1、32GB 内存。与公开的 13600K 原生水平（单核约 2700–2800、多核约 14000–15000 的量级）相比，**改前单核 1517 明显偏低**，与当前 macOS 把 20 线程当 20 个等价标准核、不区分 P/E 的识别状态相符（相关性判断）。完整分项与结果存 U 盘 `NullMoth\geekbench6-before-topology-20261217.txt`。改拓扑后重启用同一 Geekbench 6.5.0（`/Applications/Geekbench 6.app/Contents/Resources/geekbench6 --cpu`，结果页链接记入后回填本条）复测对比。
- **部署结果（2026-12-17 06:41 CST）**：1401 主 config = **65109B / SHA256 `34f6068668d85e3a0beb0d6ad7ee74b8145b5da7a340048fcbe57fdaeb6ab3d1`**，`plutil -lint` 通过、解析 diff 仅 4 处 Enabled false→true + boot-args 追加 `ctrsmt=full`；按 0.2 第 7 条重新生成的 ESP 无日志变体 = **65106B / SHA256 `be963f45a4357a097637aa74f0e6f41fce68ccd8af201aca2a21f6fbaa9ce7f6`**（与主版差异仅 AppleDebug true→false、Target 67→1、boot-args 去 `-v`，拓扑 kext/HT 补丁/`ctrsmt=full` 一致；ApplePanic=true 保留）。lint 通过。E: 与 ESP 实盘未同步（见 0.3 顶部当前待同步行）。
- **验证（重启从 1401 F12 启动后）**：启动应能过跑码并进桌面——但注意当前主版为 `-v` 跑码，而上游 README 警告 verbose 下 CpuTopologyRebuild 可能偶发随机启动失败；若卡死/重启，先不要反复试，按回滚恢复或从 ESP 启动。进系统后检查：`kmutil showloaded | grep -i TopologyRebuild` 应见 2.0.2；`sysctl hw.physicalcpu hw.logicalcpu hw.nperflevels`、系统信息→硬件里核数/线程数变化（`ctrsmt=full` 预期系统信息只显示 P 核数量，具体以实测为准）；对比改造前后日常体感、单线程/多线程（如 Geekbench 6 单核/多核）是否有改善。结果回填本条与 0.3 快照。
- **回滚方法（首选，无需 Windows，立即生效）**：在 macOS 终端恢复备份即可——`cp "/Volumes/1401/EFI/OC/config.plist.bakup_before_topology_restore_20261217" "/Volumes/1401/EFI/OC/config.plist"`（或把当前 config 改名留证后复制备份回）；校验大小 **65101** 字节、SHA256 `04a476c2088e793acf8589d6e79dd36e2ca22fc259c7974ff3655f97e2268533`，重启即回跑码+log 的 GPU-3 基线（无拓扑栈），**无需 Reset NVRAM**。若 1401 无法启动时的兜底：直接改从硬盘 ESP 启动（其当前 config 仍是 65098B/`463a39cb…` 旧变体，可正常进系统），进系统后或进 Windows 再恢复备份。**Windows 回滚**：认卷标 1401（惯例 F:），把 `F:\EFI\OC\config.plist` 改名留证，将 `config.plist.bakup_before_topology_restore_20261217` 复制为 `config.plist` 并校验 65101B/`04a476c2…` 即回；若此前已同步 ESP 新变体，也要把 `esp-config-no-log.plist.bakup_before_topology_restore_20261217` 拷回变体文件并用它恢复 ESP config（65098B/`463a39cb…`），未同步 ESP 则无需动 ESP。

- **改后 Geekbench 6 结果（2026-12-17 07:44 PST 上传，65109B 拓扑栈启动：1401 新日志 65109B、CpuTopologyRebuild 2.0.2 已加载、`hw.physicalcpu=6/hw.logicalcpu=20`，Geekbench 6.5.0 AVX2）**：**Single-Core 1683 / Multi-Core 13338**；Geekbench 显示 `Topology: 1 Processor, 6 Cores, 20 Threads / Cluster 1: 6 Cores`。与改前基线（1517 / 12744）对比：**单核 +166（+10.9%）、多核 +594（+4.7%）**。结论：恢复的 CpuTopologyRebuild + 三条 force HT + `ctrsmt=full` 栈有正收益，**保留为 1401 当前主版**（65109B/`34F60686…`）；仍低于 13600K 原生 Windows 公开量级（约 2700–2800 / 14000–15000），单核差距更大。完整改后分项存 U 盘 `NullMoth\geekbench6-after-topology-20261217.txt`（第二次结果页 URL 未提供；改前结果页 https://browser.geekbench.com/v6/cpu/19608919 ）。后续可选单变量（不急）：去掉 `ctrsmt=full` 试 CpuTopologyRebuild 默认 SMT 伪装模式再跑 Geekbench 对比（README 称默认用于 better performance，full 为 uncertain），或查 XCPM 单核频率/调度等因素；不要动当前已有正增益的基线配置除非做登记对比。E:/ESP 待同步状态见 0.3 顶部当前待同步行。

### CPU-02：CpuTopologyRebuild 默认模式（去掉 ctrsmt=full）对比测试（2026-12-17）

- **动机**：CPU-01 恢复 orig1401 的 `ctrsmt=full` 后 Geekbench 6 从 1517/12744 提升到 1683/13338（单核 +10.9%、多核 +4.7%），但单核仍明显低于 13600K 原生量级（约 2700–2800）。上游 CpuTopologyRebuild README：默认模式（不传 `ctrsmt` 参数）是把 E 核伪装为 P 核 N 路 SMT 逻辑线程以获更好性能（System Information 显示实际核数 P+E），`ctrsmt=full` 标注性能效果 uncertain，`ctrsmt=off` 上游称会降性能。本次按用户决定单变量测试默认模式。
- **唯一变量（2026-12-17 08:26 CST，仅 1401 主 config）**：boot-args 去掉 `ctrsmt=full` 一个词；`Kernel→Add` 的 `CpuTopologyRebuild.kext` Enabled=true 与 `Kernel→Patch` 三条 force HT 补丁 Enabled=true 全部保留；其余一切不动（GPU-3/IONDRVSupport 屏蔽、`ResizeAppleGpuBars=-1`、Resolution=1920x1080、HW 蓝牙/WiFi/UTBMap 栈、`-v`+`Target=67` 跑码+log、NVRM_EVENT_WAIT 系统 conf 等）。解析 diff 仅 boot-args 一行。
- **备份**：改前 1401 主 config `config.plist.bakup_ctrsmt_full_before_default_20261217`（65109B/SHA256 `34f6068668d85e3a0beb0d6ad7ee74b8145b5da7a340048fcbe57fdaeb6ab3d1`，CPU-01 ctrsmt=full 版）、文档 `hackintosh.md.bakup_before_ctrsmt_default_20261217`、旧变体 `NullMoth\esp-config-no-log.plist.bakup_before_ctrsmt_default_20261217`（65106B/`be963f45…`）。
- **新配置**：1401 主版 **65097B / SHA256 `ff5c53995fc521c5d55375fd22619467661c704bcf3619790b3a9a3099a48c93`**（`plutil -lint` 通过）；按 0.2 第 7 条重新生成的 ESP 无日志变体 **65094B / SHA256 `67d4d77b2f0a34ff26767dfb61cd96020a734153a4bcd06a620c7c4bd8ffa50f`**（lint 通过；与主版差异仅 Target 67→1、AppleDebug true→false、boot-args 去 `-v`）。E:/ESP 实盘尚未同步（见 0.3 顶部当前待同步行）。
- **验证**：从 1401（F12）重启进桌面后先确认 `kmutil showloaded | grep -i TopologyRebuild` 仍加载、`sysctl hw.physicalcpu hw.logicalcpu hw.nperflevels` 记录实际值（默认模式上游称显示实际核数，待实测）；然后跑 Geekbench 6.5.0 CPU 一次，对比 CPU-01 `ctrsmt=full`（1683/13338）和改前无拓扑栈（1517/12744）：单核若进一步明显上升则采用默认模式为新基线；若不如 1683/13338 则回滚到 ctrsmt=full 版。结果回填本条。
- **回滚（首选，立即，无需 Windows）**：`cp "/Volumes/1401/EFI/OC/config.plist.bakup_ctrsmt_full_before_default_20261217" "/Volumes/1401/EFI/OC/config.plist"`，校验大小 **65109** 字节、SHA256 `34f6068668d85e3a0beb0d6ad7ee74b8145b5da7a340048fcbe57fdaeb6ab3d1`，重启即回已验证的 ctrsmt=full 状态（1683/13338），**无需 Reset NVRAM**。若 1401 无法启动可改从 ESP 启动进系统再恢复备份；Windows 回滚：把 `F:\EFI\OC\config.plist` 改名留证后用备份覆盖为 `config.plist` 并校验上述哈希；若此前已同步 ESP 新变体，还需用 `esp-config-no-log.plist.bakup_before_ctrsmt_default_20261217`（65106B/`be963f45…`）恢复 ESP 变体。
- **实测结果（2026-12-17 08:40 PST 上传，Geekbench 6.5.0 macOS AVX2）**：默认模式 **Single-Core 1568 / Multi-Core 13991**；Geekbench 显示 `Topology: 1 Processor, 6 Cores, 20 Threads / Cluster 1: 6 Cores`；启动核实：1401 日志 `143150` 加载 65097B 配置、`CpuTopologyRebuild 2.0.2` 已加载、`hw.physicalcpu=6/hw.logicalcpu=20`。三组对比：
  - 无拓扑栈（改前）：1517 / 12744
  - `ctrsmt=full`（CPU-01，65109B）：1683 / 13338
  - 默认模式去 `ctrsmt=full`（CPU-02，65097B）：**1568 / 13991**
  - 默认 vs 改前：单核 +51（+3.4%），多核 +1247（+9.8%）；默认 vs full：单核 −115（−6.8%），多核 +653（+4.9%）；full vs 改前：单核 +166（+10.9%），多核 +594（+4.7%）。
- **判读与当前取舍**：两种拓扑伪装各有胜负——`ctrsmt=full` 单核最强（1683，较默认 +7.3%），默认模式多核最强（13991，较 full +4.9%），也都高于无拓扑栈；单核本次未复测多遍，存在一定运行波动。当前 1401 主版为 CPU-02 默认模式（65097B/`FF5C5399…`），适合多核吞吐优先；若更看重单核/菜单响应，用下条回滚到 `ctrsmt=full`（65109B/`34F60686…`）即可。**用户已确认（2026-12-17）保持当前默认模式为基线、不回滚**（`ctrsmt=full` 备份保留备查）。完整分项存 U 盘 `NullMoth\geekbench6-cp02-ctrsmt-default-20261217.txt`（第三次结果页 URL 未提供）。
- **状态**：✅ 已验证完成（2026-12-17 08:40 PST）；当前保留默认模式，配置待 Windows 同步（见 0.3 顶部）。

### ESP 无日志变体启动对不上：异常观察与 Windows 待查（2026-12-17 09:05 CST）

- **已核实事实**：只读挂载 `/dev/disk0s1` 看到 ESP `EFI/OC/config.plist` = **65094B / SHA256 `67d4d77b2f0a34ff26767dfb61cd96020a734153a4bcd06a620c7c4bd8ffa50f`**，`Misc.Debug.Target=1`、`AppleDebug=false`、boot-args 无 `-v`（正确的无日志变体）。但用户从 ESP 启动且确认开机看到了跑码；ESP 根目录出现新日志 `opencore-2026-12-17-150520.txt`，日志开头 `Loaded configuration of 65097 bytes`、`#[EB|MBA:NV]` 带 `-v`；当前内核 `Boot args` 与 `nvram boot-args` 也带 `-v`（65097 字节是主版尺寸，E:/F: 主 config 为 65097B/`FF5C5399…`）。即此次实际运行的是主版「跑码+写日志」，与 ESP 盘上的 65094 无日志变体不符（ESP 文件本身现在仍是正确的 65094 变体；可能是实际经另一份主版配置/入口引导，或启动与同步时序问题）。功能不受影响：`CpuTopologyRebuild 2.0.2` 已加载、`hw.physicalcpu=6 / hw.logicalcpu=20`、boot-args 无 `ctrsmt=full`。
- **Windows 侧待查（下次进 Windows，供用户核对）**：① `mountvol S: /s` 后复核 `S:\EFI\OC\config.plist` 的 SHA256 仍为 `67D4D77B2F0A34FF26767DFB61CD96020A734153A4BCD06A620C7C4BD8FFA50F`（65094B、Target=1、boot-args 无 `-v`）；② 把 ESP 根目录的 `opencore-2026-12-17-150520.txt`（以及任何新增的 `opencore-*.txt`）改名留证或删除；③ 确认**拔掉 1401 U 盘**，开机 F12 选内置盘 `UEFI OS (KINGSTON SNV2S1000G)` 启动一次，看是否只显 Logo/进度条而**不跑码**；进 macOS 后再挂载 ESP 核对根目录**未新增** `opencore-*.txt`；④ 若拔掉 U 盘仍跑码或仍写日志：回报后继续查另一个含 OpenCore 的启动入口、`S:\EFI\BOOT\BOOTx64.efi` 与 F: 的哈希是否一致、S: 的 `EFI/OC/OpenCore.efi` 是否与 F: 一致（可能旧版 OpenCore 或第二份入口）；⑤ 本 md 改动只在 1401，Windows 侧可把 F: 这份拷到 E:（覆盖前备份）同步。检查期间无需改任何配置。
- **Windows 侧检查结果（2026-12-17 23:22 CST，管理员只读脚本，日志 `E:\esp-mystery.log`）**：
  - ① `S:\EFI\OC\config.plist` 复核 = **65094B / SHA256 `67D4D77B…8FFA50F`**，`Misc.Debug.Target=1`、`AppleDebug=false`、boot-args 无 `-v`——盘上确实是正确的无日志变体；
  - ② ESP 根目录有且仅有 1 份日志 `opencore-2026-12-17-150520.txt`（262144B，mtime 2026-12-17 15:05:26 = UEFI/FAT 时钟，即 UTC 15:05 = 本地 23:05 的拔盘启动）：关键行 `OC: Boot timestamp - 2026.12.17 15:05:20`、`BS: Booter path - \EFI\BOOT\BOOTX64.EFI`、`OC: Storage root EFI\OC\OpenCore.efi`、**`OC: Loaded configuration of 65097 bytes`**、`OC: Setting NVRAM …boot-path = …/HD(5,GPT,C40B9B8C…)/EFI\OC\OpenCore.efi`（确从 ESP 分区加载）、`AAPL: #[EB|MBA:NV] <"-v debug=0x100 keepsyms=1 … nvrmsettle=10000 slide=7 ">`、`Perform boot MacOS` → 该次启动实际运行的是**主版 65097B/带 `-v`/Target=67 的配置**（与 E:/F: 主版逐字一致），不是当时盘上应加载的 65094 变体。证据已存档到本地 `E:\EFI\archive-1401usb\logs\ESP-opencore-2026-12-17-150520.txt`（不进 git），ESP 根目录该日志已删（删后 0 份、剩余 98.6MB，符合“ESP 日志全清”）；
  - ④ 排除第二入口/旧二进制：`S:\EFI\Boot\bootx64.efi` = `C4C8E264AD0F59EA9ACD17F48457B1F30DD0B08439E5AC960DCC2043288236E2`（53248B）、`S:\EFI\OC\OpenCore.efi` = `CD8E3C20C2748E8261A3AC78AB93F70B0508A4A02081AD951593FBC34C641E6E`（872448B），均与 F: 的对应文件哈希逐字一致；`S:\EFI` 下仅 `Boot`/`OC`/`Microsoft`/`APPLE` 四目录，递归搜索仅此 1 份 `OpenCore.efi` 与 1 份 `bootx64.efi`（OpenCore DBG-109-2026-10-21，5 drivers）；
  - **时序对照（关键）**：Windows 同步脚本 22:59:45 写完并校验；23:00:54 再次挂载复读 S: 配置 = 65094 变体；23:05:20（UTC 15:05:20）ESP 启动日志却显示加载 **65097** 主版；23:22:43 再读 S: 配置 = 65094 变体。→ 即 23:00:54–23:05 之间 ESP 盘上的 `config.plist` 曾被换成主版、之后又被换回变体——最可能是这窗口内有某次“把 F:\EFI\OC 整包复制到 ESP/同步”操作只覆盖了 `OC`（连主版 config 一起写进去）而未跟上“最后覆盖变体”这一步（或 Mac 侧/手动再次拷贝 ESP 所致），并非 OpenCore 无视盘上配置；本次检查期间未改任何配置、未往 ESP 写任何东西（仅删了那份旧日志）。
- **状态**：🔍 已查明（2026-12-17 23:22 CST）：ESP 盘上变体正确、二进制与 F: 一致、无第二入口；启动日志证明当时加载的是 65097 主版（`-v`、Target=67），与 23:00:54–23:22 两次读到的 65094 变体不符，判为启动窗口内 ESP 配置被额外整包拷贝覆盖为主版后又换回。**待用户无写入复测**：当前 ESP 已是 65094 变体（23:22 复核）且根目录 0 份日志，直接拔 1401 U 盘再从内置盘 UEFI OS 启动一次，预期只显 Logo/进度条、不跑码、根目录不新增 `opencore-*.txt`；若仍跑码，先挂载核对 S: config 哈希是否仍为 `67D4D77B…` 并保留新日志再查。Windows 侧已把 F: 这份 md（含本节与结果）同步到 E: 并推送。
- **固件引导项丢失与恢复（2026-12-17 23:37–23:40 CST，Windows 侧）**：用户拔掉 1401 U 盘后 F12 菜单只剩 Windows。`bcdedit /enum firmware` 显示 `{fwbootmgr}` 的 `displayorder` 仅 `{bootmgr}`，原先的 `UEFI OS`（OpenCore）入口已不在固件 NVRAM；ESP 文件完好（`EFI\Boot\bootx64.efi`=`C4C8E264…8236E2`、`EFI\OC\OpenCore.efi`=`CD8E3C20…4C641E6E`、`config.plist`=65094B/`67D4D77B…`，S: 剩余 98.6MB；当时 1401 U 盘未插）。已用管理员 bcdedit 恢复：`bcdedit /copy {bootmgr} /d "OpenCore"` → `bcdedit /set {3fdb0820-785c-11f1-bf22-8cb87ecb3b61} path \EFI\OC\OpenCore.efi`，`{fwbootmgr}` displayorder 变为 `{bootmgr}` → `{3fdb0820-…}`（Windows 仍第一默认）。恢复前固件项快照 `E:\Mac\bcd-firmware-before.txt`，操作日志 `E:\Mac\esp-bootcheck.log`、`E:\Mac\esp-bootfix.log`。**待用户 F12 验收新 “OpenCore” 入口**（预期进 OC 选择器、无跑码、ESP 根目录不新增日志；若菜单仍不显示或报错先回报勿多存）。本段仅写于 E: 仓库（1401 U 盘未插），U 盘插回后以 E: 为源同步 F:。

---

## 附录 A：旧版 7 节点在本版的归并去向

| 旧版节点 | 本版位置 | 说明 |
|---|---|---|
| 旧节点 1：GoldenGate 图标缺失 | 节点 14 附带项 | 时间订正到 14:20:56 日志，不再排第 1 位 |
| 旧节点 2：nv_disable 残留未 Reset NVRAM | 节点 14 | 补上第 91–92 轮的装后现象与因果链 |
| 旧节点 3：内核交接后停在控制台 | 节点 10、14 | 与节点 09 的 GOP 崩溃区分开（后者是 OpenCore 阶段，未进内核） |
| 旧节点 4：CpuTopologyRebuild 未启用 | 节点 15 第 3 项 | 降级为潜在隐患：对话中它曾被临时禁用做测试，最终值来回过 |
| 旧节点 5：NVMeFix 未启用 | 节点 15 第 4 项 | 潜在隐患，最终审查要求启用 |
| 旧节点 6：UTBDefault 通用映射 | 节点 15 第 5 项 | 补充第 53 轮「不是 EXITBS 阶段原因」的限定 |
| 旧节点 7：无线/蓝牙/声卡关闭 | 节点 15 第 6 项 | 明确多为安装排查期主动禁用，非故障 |
| （旧版遗漏）磁盘压缩、下载卡 0%、ReBAR 找不到、ACMTRM 系列、EXITBS/slide、PCI PC00 两幕、Watchdog/GOP 崩溃、磁盘工具认错盘、联网安装、全部「已被推翻建议」 | 节点 01–13、第 4 节 | 本次补齐 |

## 附录 B：关键日志速查（原文片段）

```text
# 正常启动（多次日志一致，含成功越过 EXITBS 的 10:58 / 11:12 / 11:16 三次）
OC: Got 5 drivers / OC: Watchdog status is 0      ← 正常现象，不是报错
OCABC: MMIO devirt end, saved 278672 KB
OCABC: Only 84/256 slide values are usable!      ← 出现于成功日志，不单独定罪
Valid slides - 0-42, 151-191
OCC: GOP exists on ConsoleOutHandle and has 11 modes   ← 正常值

# 异常日志 opencore-2026-12-13-120215 的收尾
OCDC: Disconnected graphics driver handle 2 ... result - Success
OCC: GOP exists on ConsoleOutHandle and has 891057424 modes   ← 异常：ReConnect=true 弄坏 GOP
```

```text
# 装后问题日志 opencore-2026-12-13-142056 的实际 boot-args（节点 14）
-v debug=0x100 keepsyms=1 nv_disable=1 -wegnoigpu revpatch=sbvmm amfi_get_out_of_my_way=0x1 ipc_control_port_options=0 npci=0x2000 slide=35
```

---

## 附录 C：1401 原始 plist 对照（`config.plist.bakup_original`，2026-12-14 加入）

文件：`E:\EFI\OC\config.plist.bakup_original`，63883 字节，2026-12-12 22:52，SHA256 `C53F1997…3669`（V-orig1401）。与当前 V-exp06（64111B / `661B4FC1…`）做结构化逐项对比（plistlib 解析，SMBIOS 三码只比是否一致、不输出值），全部差异仅 19 处；ACPI 补丁表、Kernel Quirks、SecureBootModel=Disabled、机型 MacPro7,1 及三码、`csr-active-config`、`ResizeGpuBars=-1`、`ResizeAppleGpuBars=0`、`ReconnectGraphicsOnConnect=false`、`DevirtualiseMmio/ProvideCustomSlide/SetupVirtualMap` 等均与原版一致，证明当前配置是原版演进而来、并非整份替换过。

### 保留当前版、不要还原原版的差异（已有实测依据）

| 项 | 原版 V-orig1401 | 当前 V-exp06 | 结论 |
|---|---|---|---|
| Booter 内存三项 | `RebuildAppleMemoryMap=true`、`EnableWriteUnprotector=false`、`AllowRelocationBlock=true` | 三项全翻转（false/true/false） | 翻转后的组合实测能越过 EXITBS 并进恢复/登录后端（节点 07），原版组合对应早期反复卡 EXITBS 的时期。**冻结当前值，禁止还原** |
| `itlwm` + Intel 蓝牙三件套 | 全部 Enabled | 全部禁用 | EXP-01 隔离 PCI PC00 的结果，进桌面稳定前保持关闭 |
| `WhateverXe` + 核显注入 | Enabled，且 `DeviceProperties` 有 `PciRoot(0x0)/Pci(0x2,0x0)` 的 `framebuffer-stolenmem` 等 | 禁用并已删注入 | 当前路线是 BIOS 关核显 + RTX 2070 输出（节点 10、15），还原会与之冲突 |
| `XHCI-unsupported.kext` | Enabled | 禁用 | B760M 不需要该旧控制器支持，保持现状 |
| `npci=0x2000` | 无 | 有 | EXP-02 实测保留项 |
| `UEFI.Output.Resolution` | `Max` | `1920x1080` | 诊断期锁定值；Logo 阶段若仍卡可作为后续单独变量考虑回 `Max`，现在不改 |
| `NVRAM.Delete` 多一项 `boot-args` | 无 | 有 | 保证每次启动参数干净生效（日志 MBA 行可验证），保留 |

### 原版有、当前无——恢复候选（按台账顺序逐个测，不要整份覆盖）

| 项 | 原版 | 当前 | 处置 |
|---|---|---|---|
| `WhateverGreen.kext` | **不存在**（Kernel.Add 共 18 项、无 WEG） | 新增并 Enabled（第 65–67 轮加入，位于 Lilu 之后） | **EXP-07 单独禁用它**与原版对齐；`gfxrst=4` 在无 WEG 时是惰性参数，保留无害 |
| `nvfbheads=4`、`-nvkmsnosmooth`（boot-args） | 有 | 无（精简 boot-args 时被删） | **EXP-08** 恢复这两项；截图里 NVRM 只有 head 0 被 armed、head 1–3 `not running`，与缺头数声明吻合，优先级高于其他猜测 |
| `ctrsmt=full` + 三条 `force HT` 补丁 + `CpuTopologyRebuild` 开 | 全开（原版拓扑栈完整形态） | 全关（ctrsmt 已删、补丁已关、CpuTopo 经 EXP-04 关闭） | 仅作最后储备：EXP-07/08 都不通过时，才按「原版拓扑栈整组恢复」登记为新实验单独评估，不要与帧缓冲参数混改 |
| `-allow3d`、`-disablegfxfirmware`、`-igfxdvmt` | 有 | 无 | 属原版核显/WEG 路线参数，与当前 BIOS 关核显路线不符，**不恢复**（除非将来回退到核显路线） |

### 结论

**要参考，但禁止整份回滚到 V-orig1401。** 原版是 Dec12 晚未实测打磨的生成基线，其 Booter 组合、核显注入、itlwm 开启状态正是早期卡 EXITBS/PCI 的来源之一；当前版已实测走通安装全程。正确用法是按上表分类：已证伪的差异冻结现值，未测试过的原版独有项（帧缓冲参数、WEG 缺席）按 EXP-07→EXP-08 顺序选择性恢复。每次恢复都登记台账、单变量验证。
