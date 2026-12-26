# MacOS 26 EFI — B760M AORUS ELITE AX + i5-13600K + RTX 2070（NullMoth 驱动）

> 一台物理双系统 Hackintosh 的完整 EFI 工作区：macOS 26.7.3（Tahoe，25G342）+ Windows，
> 独显 NVIDIA RTX 2070（TU106）通过 NullMoth 3.4.1 驱动实现硬件加速，
> 蓝牙与 WiFi（AX211）已验证可用；Dock 花屏已由 GPU-3 修复，图形线剩余为 BAR1 预算饱和与 vblank 不锁存（见下文「已知问题」）。
>
> 本仓库是个人排错存档：**`hackintosh.md` 是权威台账**（每次实验的配置哈希、唯一变量、日志证据、回滚方法都在里面），这份 README 只是面向读者的导览与配置速览。动手前请先读台账第 0、5、6、7 节。
>
> 许可：仓库作者原创的文档、脚本与配置模板采用 **MITNC-1.0（MIT + NO CLAUDE License，`LicenseRef-MITNC-1.0`）**；OpenCore、第三方 kext/驱动/资源仍遵循各自原许可证，详见文末「来源与许可」与根目录 [`LICENSE`](LICENSE)。MITNC-1.0 为 source-available 协议，不是 OSI 开源许可证。

## 目录

- [硬件配置](#硬件配置)
- [软件栈](#软件栈)
- [当前配置速览（HW-03 + GPU-2/GPU-3 + 跑码主版）](#当前配置速览hw-03--gpu-2gpu-3--跑码主版)
- [功能状态](#功能状态)
- [从零复现要点](#从零复现要点)
- [关键排错历程](#关键排错历程)
- [仓库结构](#仓库结构)
- [已知问题与注意事项](#已知问题与注意事项)
- [来源与许可](#来源与许可)

---

## 硬件配置

| 部件 | 型号 / ID | 备注 |
|---|---|---|
| CPU | Intel Core i5-13600K（Raptor Lake-S，6P+8E / 20 线程） | `ProvideCurrentCpuInfo=true`；CPU-01/02 起启用 `CpuTopologyRebuild` v2.0.2 + 3 条 `force HT` 补丁（默认模式，boot-args 无 `ctrsmt=full`），系统信息显示 6 核 20 线程 |
| 主板 | GIGABYTE B760M AORUS ELITE AX（B760，BIOS F4a） | 与同款板公开 EFI 对照时**只借鉴蓝牙/无线驱动选型**，不整包抄 |
| 独显 | NVIDIA GeForce RTX 2070（TU106，PCI `10DE:1F02`，8GB） | **全机唯一显示输出**；无 Resizable BAR 能力（无 BIOS 选项） |
| 核显 | Intel UHD 770（`8086:A780`） | BIOS 关闭、boot-args `-wegnoigpu` 屏蔽；SMBIOS 用无核显的 MacPro7,1 |
| 显示器 | 单显示器 1920×1080@60（2260W） | macOS 下由 RTX 2070 经 NullMoth 接管 |
| 有线网卡 | Realtek RTL8125 2.5GbE（`10EC:8125`，PC00.RP03） | RTL812xLucy，`en0` 正常 |
| 无线网卡 | Intel Wi-Fi 6E AX211（CNVi，`8086:7A70`） | ForbiddenItlwm 路线，WiFi/AirDrop 已验证 |
| 蓝牙 | AX211 Bluetooth（USB `8087:0033`，地址尾号 …:61，完整值已脱敏） | IntelBluetoothFirmware 2.5.3 + IntelBTPatcher 2.5.3 + BlueToolFixup 2.7.6 热修复 |
| 声卡 | Realtek ALC897（`10EC:0897`，PCH HD Audio `8086:7A50`） | NullMoth `NMXAudio`（非 AppleALC），前后模拟口与蓝牙耳机 HFP 均正常 |
| 存储 | NVMe SSD（SM2267XT）+ SATA 硬盘；U 盘 1401（Kingston 124GB FAT32）为安装/救援盘 | macOS APFS 与 Windows 双系统；新 disk 400GB 数据卷（E:） |
| USB | B760 PCH USB + ITE 控制器 | HW-03 已启用同款板参考 UTBMap（v1.1，SS/HS 全端口实测枚举）；睡眠待 HW-04 |

### BIOS 设置（实测基线）

```
Above 4G Decoding      = Enabled
CSM                    = Disabled
Secure Boot            = Disabled
Initial Display Output = PCIe 1 Slot
Internal Graphics      = Disabled
Re-Size BAR            = Disabled / 无此项（RTX 2070 不支持，属正常）
```

## 软件栈

| 组件 | 版本/说明 |
|---|---|
| macOS | 26.7.3（Build 25G342，Tahoe）+ Windows 双系统 |
| Bootloader | OpenCore（1401 工具内置版本），SMBIOS = `MacPro7,1` |
| 显卡驱动 | **NullMoth 3.4.1**（1401 构建）：以 NVIDIA Linux 620.70.06 开源内核模块为基础移植到 XNU，GSP 固件 `gsp_tu10x.bin`/`gsp_ga10x.bin` 等四个文件，驱动 kext 装在系统 `/Library/Extensions` 并打进 AuxiliaryKernelExtensions.kc（不在 OC 的 Kexts 里） |
| SIP | 自定义 `csr-active-config = 0x0A43`（NullMoth 安装脚本要求） |
| 必需 boot-args（NullMoth `install.sh` 明示，缺一不可） | `nvfb=1 nvaccel=1 amfi_get_out_of_my_way=0x1 amfi=0x80`，外加 `gfxrst=4`（撕裂修复）；2026-12-26 起 ESP 测试版 NVRM 另加 `-nvrmflip256`（默认 copy path） |

## 当前配置速览（HW-03 + GPU-2/GPU-3 + 跑码主版）

本地 config 为 65097 字节 / SHA256 `FF5C5399…A48C93`（跑码主版：含 GPU-2 的 `nvrmsettle=10000`、GPU-3 的 IONDRVSupport 屏蔽、CPU-02 默认拓扑模式——`CpuTopologyRebuild` + 3 条 `force HT` 补丁 Enabled、boot-args 无 `ctrsmt=full`；`-v` 跑码、`Target=67` 落盘日志）。按定版规则：**U 盘与 E: 的主 config 默认「跑码 + 写日志」**，**硬盘 ESP 的 config 为无日志变体**（同主版仅少 `-v`、`Target=1`、`AppleDebug=false` 三处，65094B / `67D4D77B…`，不跑码不落盘、`ApplePanic=true` 仅 panic 留诊断文件）。**真实 config 不公开**（含本机 SMBIOS），仓库里只有脱敏模板 `OC/config.plist.template`（四码已置 REDACTED/零值，不可直接启动），复现时须按下面「从零复现要点」生成自己的 SMBIOS 后再改名启用。（2026-12-26 更新：本地归档与 U 盘 EFI 的 main config 已追加 `-nvrmflip256` → 65110B / `4A8502DE…`；ESP 无日志变体为 65107B / `05569E4B…`；E: config 仍为旧 65097B 待 Windows 同步；详见已知问题与台账 0.3。）

当前 boot-args：

```
-v debug=0x100 keepsyms=1 -wegnoigpu revpatch=sbvmm amfi_get_out_of_my_way=0x1
ipc_control_port_options=0 npci=0x2000 nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4
nvfbheads=4 -btlfxallowanyaddr -btleadv nvrmsettle=10000
```

关键项：

| 项 | 当前值 | 说明 |
|---|---|---|
| `UEFI → Output → Resolution` | `1920x1080` | EXP-19 直开 1920；**禁止在系统内低→高切换分辨率**（会花到不可用，须强制重启） |
| `Booter → Quirks → ResizeAppleGpuBars` | `-1` | **本机最关键的修复项**，见下文 EXP-17 |
| `UEFI → Quirks → ResizeGpuBars` | `-1` | 保持默认 |
| `UEFI → Quirks → ReconnectGraphicsOnConnect` | `false` | **永远不要打开**（实测制造 GOP 模式数量崩溃） |
| `Kernel → Block`（IONDRVSupport Exclude） | Enabled | **GPU-3 修复项**：屏蔽苹果固件帧缓冲驱动认领显示设备（`firmware framebuffer would take display index 0 from NVRMFB`），Dock 花屏由此修复 |
| `Kernel → Add` CpuTopologyRebuild + `Kernel → Patch` 3×`force HT` | 全部 Enabled；boot-args 无 `ctrsmt=full` | **CPU-02 默认拓扑模式**（CPU-01 恢复该栈）：把 13600K 的 E 核伪装为 P 核 SMT 线程以改善调度，系统信息显示 6 核 20 线程；另配 `ProvideCurrentCpuInfo=true` |
| `Misc → Debug → Target` | `67`（主版）/ `1`（ESP 变体） | 定版规则（0.2 第 7 条）：主版跑码+写日志（0x43=上屏+落盘）；ESP 无日志变体 `Target=1`（无上屏 0x02、无落盘 0x40）且 `AppleDebug=false`、boot-args 无 `-v`，仅 `ApplePanic=true` 时写 panic 文件 |
| SIP / SecureBootModel | `0x0A43` / `Disabled` | 配合 NullMoth 与自签 kext |

启用的 kext（OC 侧，加载顺序不可乱改）：

| Kext | 作用 |
|---|---|
| Lilu 1.7.3 | 补丁引擎（必须第一个） |
| AMFIPass 1.4.1 | 与两个 AMFI boot-arg 配套（不是二选一，实测删参数即坏） |
| CpuTopologyRebuild 2.0.2 | 大小核拓扑伪装（配合 3 条 `force HT` 补丁，CPU-02 默认模式，boot-args 不传 `ctrsmt=full`） |
| VirtualSMC 1.3.9 + SMCProcessor + SMCSuperIO | SMC 仿真与传感器 |
| NVMeFix 1.1.4 | NVMe 电源状态（双系统共用同一盘时保持开启） |
| RestrictEvents 1.1.7 | 屏蔽升级提示等 |
| RTL812xLucy 1.1.1 | 2.5GbE 有线网卡（en0） |
| USBToolBox 1.2.0 + UTBMap v1.1 | HW-03 起改用定制映射（SS 口可枚举的关键修复，已验证）；UTBDefault 文件夹保留作回滚；UTBMap 来源为同款板参考 EFI，按仓库约定只存本地、不随仓库分发 |
| IntelBluetoothFirmware 2.5.3 | AX211 蓝牙固件加载 |
| BlueToolFixup 2.7.6（热修复版） | Tahoe 蓝牙修复，配 `-btlfxallowanyaddr` |
| BTLEAdvFixup 0.9.15 | 接管 IntelBTPatcher 的同函数钩子，配 `-btleadv`；双开会 panic，二者只能留一；2026-12-26 随 ForbiddenItlwm 0.8.0-alpha.2 升级 |
| ForbiddenItlwm 0.8.0-alpha.2 | AX211 无线 + AWDL（AirDrop），Tahoe 专用构建，取代旧 itlwm 条目；2026-12-26 升级修复开机固件启动等待/重试（开机无脚本自动连接已验证 PASS）；旧版保留 `OC/Kexts/*.bak_*` 与 `tools/wifi-alpha2-rollback/` |

保持禁用的：WhateverGreen（与 NullMoth 路线不合，EXP-07 已洗清其嫌疑）、WhateverXe（核显注入残留）、IntelBTPatcher 2.5.3（HW-02 起被 BTLEAdvFixup 接管同函数钩子，双开会 panic）、NMHDA（旧声卡驱动，内核范围不含 25）、旧 itlwm（被 ForbiddenItlwm 条目替换，文件夹未删）、XHCI-unsupported。另：`AppleMCEReporterDisabler.kext` 与 `UTBDefault.kext` 仅文件夹留存、不在 `Kernel→Add` 列表中（不加载）；UTBDefault 作 HW-03 端口映射回滚素材。

> CPU 拓扑说明：`CpuTopologyRebuild` v2.0.2 与 3 条 `force HT` 补丁在早期卡 Logo 阶段（EXP-04）曾保持禁用，2026-12-17 的 CPU-01/02 实验为性能目的重新启用并保留；上游 README 注明该栈在 verbose（`-v`）下可能偶发随机启动失败，遇早期卡死先回滚到 `ctrsmt=full` 备份（65109B）再排查。

## 功能状态

| 功能 | 状态 | 说明 |
|---|---|---|
| 安装与启动 | ✅ | 恢复安装、OC 引导、双系统切换均验证过 |
| 登录 / 桌面 | ✅（EXP-16 起） | 1920 直开后主画面干净 |
| 图形加速 | 🟡 | NullMoth 硬件加速在跑；Dock 花屏已由 GPU-3 修复、主画面与 Dock 均干净。剩余长尾：BAR1 预算饱和仍在（约 6 分钟桌面活动后拒绝计数达数千、mapped 209MB/218MB，饱和后走拷贝路径、WindowServer CPU 可达约 45%，呈现正常）、硬件 vblank 不锁存（运动撕裂未正式量化） |
| 蓝牙 | ✅（HW-01） | 可开关、可配对；EDIFIER 耳机默认输入输出 + HFP 麦克风正常 |
| WiFi / AirDrop | ✅（HW-02；2026-12-26 方案 B 升级验证 PASS） | en1 可连可重连、隔空投送与接力可用；ForbiddenItlwm 0.8.0-alpha.2 + BTLEAdvFixup 0.9.15（Tahoe 构建）已修复开机 Wi-Fi 不自动连接（固件 ALIVE 等待 1s→3s + 失败最多再重试 2 次，另有扫描 20s 超时）；2026-12-26 01:21 无脚本重启验证 PASS（airportd +3.6s 发现 en1、+13.8s 关联、LinkQuality 100、网关 0% 丢包、无 `driver not available`）。旧登录延时自动 toggle 脚本已禁用（plist 改 `.disabled`，脚本/plist 仅存档于 `tools/wifi-autofix-silent/`），回滚 kit 在 `tools/wifi-alpha2-rollback/`（详见台账 HW-02 与 DEV-0130） |
| 有线网络 | ✅ | en0 正常 |
| 音频 | ✅ | ALC897 模拟口 + 蓝牙耳机均正常（NullMoth NMXAudio） |
| 双系统时钟 | 🟡 | Windows 侧已修（`RealTimeIsUniversal=1` + W32Time 自动对时）；macOS 侧待来回切换验证 |
| 睡眠/唤醒 | ❓ 未正式验证 | 当前以 `pmset -a sleep 0 displaysleep 0 disksleep 0 powernap 0` 禁自动休眠运行（用户决定暂缓，拟 HW-04）；同款板案例注记只能唤醒一次，手动睡眠菜单未测 |
| USB 端口映射 | ✅（HW-03） | UTBMap 已启用并回归通过（Kingston 后置5 SS 5Gbps、DT101 II HS、蓝牙内接口等基线设备全保留）；睡眠仍未正式测（当前 `pmset sleep 0` 等禁自动休眠，见台账 HW-03 条） |
| 系统更新 | ⚠️ 需谨慎 | 更新前须先以无 `-btleadv`（或禁用 BTLEAdvFixup）启动一次，并核对新 build 是否在支持列表；BlueToolFixup 与增量 OTA 有已知冲突，优先用完整安装包更新 |

## 从零复现要点

1. **BIOS**：按上表设置；显示输出走独显第一槽。
2. **生成 SMBIOS**：SMBIOS 选 `MacPro7,1`，用 1401 app / GenSMBIOS 生成本机四码，填进由 `OC/config.plist.template` 复制出的 `OC/config.plist`。**不要**把模板直接改名当成品（四码是 REDACTED），也不要把自己生成的真实 SMBIOS 推到任何公开仓库。
3. **校验**：`plutil -lint OC/config.plist`（macOS）/ `ocvalidate`，改完先在 U 盘验证能进系统，再按台账 0.4 同步到硬盘 ESP（只增 `OC`、替换 `BOOT\BOOTx64.efi`，**绝不覆盖 `Microsoft`** 目录）。
4. **装系统阶段**：先用 VESA 基线进恢复与安装（boot-args 含 `nv_disable=1`，见台账第 3 节安装阶段基线）；装好后按 NullMoth 的 `install.sh` 要求改 SIP 与 boot-args（删 `nv_disable=1`），其间每改 NVRAM 键值只 Reset NVRAM 一次，之后以 OC 日志 `#[EB|MBA:NV]` 行核对参数真的生效。
5. **图形、启动外观与可选微优化**：boot-args 加 `nvrmsettle=10000`（Turing 卡固件上电等待，见 GPU-2）；`Kernel → Block` 加一条 Exclude `com.apple.iokit.IONDRVSupport`（GPU-3，Dock 花屏修复项，屏蔽后无苹果后备显示驱动，务必先备份能启动的 config）；**启动外观规则**：U 盘/E: 主版默认「跑码+写日志」（`-v`、Target=67、AppleDebug=true），ESP 版由主版生成无日志变体（去 `-v`、Target=1、AppleDebug=false，ApplePanic=true 仅 panic 留诊断），主版每次变更后变体须按同一规则重新生成。可选微优化：`NVRM_EVENT_WAIT=1` 不是 boot-arg，而是写进 `/Library/GPUBundles/nvmtl/nvrm610.conf` 的键（普通应用等 GPU 由轮询改事件等待，重启/重开应用后生效、可逆，删该行即回默认）。CPU 拓扑：启用 `CpuTopologyRebuild` + 3 条 `force HT` 补丁并保持默认模式（boot-args 不传 `ctrsmt=full`）可改善 13600K 的大小核调度，见排错历程 CPU-01/02。
6. **双系统时钟**：Windows 管理员 PowerShell 执行 `reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f` 并让 W32Time 自动对时，避免 macOS/Windows 互改 RTC 差 8 小时（细节见台账节点 16）。

## 关键排错历程（浓缩版，完整证据见 `hackintosh.md` 第 7 节台账）

1. **撕裂定格（EXP-03→06）**：删掉残留的 `nv_disable=1` 后独显接管但撕裂；补齐 NullMoth 明示参数组 `nvfb=1 nvaccel=1 amfi=0x80 gfxrst=4` 并恢复 `amfi_get_out_of_my_way=0x1` 后撕裂消除——`gfxrst=4` 绕过了显示打开时的 panic。
2. **卡 Logo（EXP-06b→09）**：撕裂没了但停在 Logo。用恢复终端只读核查（脚本见 `tools/exp09-audit.sh`、结果 `tools/exp09b-result.log`）：固件/kext/KC/权限全对、无 panic、无 WindowServer 崩溃报告，bootguard 的“桌面已起来”只是进程存活 45 秒而非肉眼验收。安全模式能正常登录（EXP-10），证明基座清白、故障在呈现层。
3. **BAR1 预算耗尽（EXP-11）**：安全模式翻统一日志（`tools/exp11-safemode-harvest.sh`）发现：模式设置成功，但随后 8MiB 显存分配被 `BAR1 budget spent` 无限拒绝（两分钟内逾万次）、硬件 vblank 被拒，画面停在开机帧缓冲。
4. **转折点（EXP-16→17）**：降开机分辨率到 1024x768 后**首次登录成功**；OC 日志随即给出真凶——`RBAR … sizing 0 results setting from 8 to 6`：固件 BAR1 本是 256MB（档位 8），是 `ResizeAppleGpuBars=0` 把它缩到了最低档 64MB。改 `-1` 后 BAR1 恢复 256MB、预算扩至 218MB、该次启动零拒绝。这是本机最关键的一行配置差异，注脚：节点 10「0 = 缩到 256MB」的旧结论只适用于 BIOS 已开 ReBAR 的场景，本机无此选项时该 quirk 是在**主动缩小**。
5. **收尾、洗清与外设（EXP-18/19/14/12 → GPU-2/3、HW-01/02/03）**：删 `-nvkmsnosmooth` 无改善（洗清）；`-nvrmsmallbar` 对最终 BAR1/预算无任何影响（洗清）；单用户抓日志路线因环境不可用放弃。1920 直开后主画面干净但 Dock 仍花，直到 GPU-3 在 `Kernel → Block` 屏蔽 `com.apple.iokit.IONDRVSupport`（固件帧缓冲驱动与 NVRMFB 抢占设备）后 Dock 修复；GPU-2 的 `nvrmsettle=10000` 让接管等待从 85 秒倒计时变成明确 10 秒。其后转外设：HW-01 蓝牙、HW-02 无线、HW-03 USB 映射（UTBMap 修复 SS 口不枚举）均验证通过；HW-02 的开机 WiFi 扫描竞态已定性（早期扫描被拒、airportd 放弃，手动开关等于复位驱动），由登录延时自动 toggle 脚本绕行并验证，根因待上游。启动外观曾试静默主版（删 `-v`、Target=65）并已按定版规则回切：**U 盘/E: 主版跑码+写日志，ESP 则不跑码不落盘**（静默仅保留在 ESP 变体上）；另应用了系统内可逆优化 `NVRM_EVENT_WAIT=1`（`nvrm610.conf` 键，降等 GPU 的普通应用 CPU）。
6. **CPU 大小核拓扑调优（CPU-01/02）**：macOS 默认把 i5-13600K 的 20 线程当 20 个等价标准核（`hw.physicalcpu=20`），单核 Geekbench 6 偏低。恢复 `CpuTopologyRebuild` v2.0.2 + 3 条 `force HT` 补丁并加 `ctrsmt=full` 后单核/多核从 **1517/12744 → 1683/13338**（+10.9%/+4.7%）；再去掉 `ctrsmt=full` 试默认模式得 **1568/13991**（多核最高、单核 −6.8%）。当前保留**默认模式**为基线（`Kernel → Add`/`Patch` 全开、boot-args 无 `ctrsmt=full`），`ctrsmt=full` 版本备份可回滚（见台账 CPU-02）。
7. **间歇启动故障（2026-12-16 定性）**：偶发一次在 `final mappings` 后 GSP 固件初始化竞态 assert（`GPPut < WATCHDOG_GPFIFO_ENTRIES`）导致无显示定格，同配置重启（slide 变化）即恢复，判为间歇竞态非回归。再遇此定格先等满 3 分钟确认无进展，首次强制重启**不要** Reset NVRAM（让 bootguard 计数；连续 2 次显示失败会自关驱动回 VESA 桌面反而能进系统采日志）；反复 Reset 会清掉计数与证据。

## 仓库结构

```
BOOT/            OpenCore 的 BOOTx64.efi（ESP 上对应 EFI\BOOT，同步时只替换这一个文件）
OC/              OpenCore 主目录：config.plist.template（脱敏模板）、ACPI/Drivers/Kexts/Resources
tools/           历次诊断脚本与结果日志（exp09–exp15）、wifi-autofix-silent/（旧 WiFi 开机自动 toggle 脚本与 LaunchAgent plist 存档，2026-12-26 起已禁用）、wifi-alpha2-rollback/（ForbiddenItlwm 0.8.0-alpha.2 + BTLEAdvFixup 0.9.15 的 ROLLBACK.txt、回滚/部署/诊断脚本；1401 U 盘另见 NullMothRollback/wifi-alpha2/）、flip256-test/（2026-12-26 256MB zero-copy flip `-nvrmflip256` 测试的回滚脚本、ROLLBACK.txt 与对比报告）、nullmoth-installed.sha256（已装载荷校验清单）、system-profile.json（同款板 ref 参考文件夹只存本地、不在仓库内）
hackintosh.md    权威台账：节点记录、基线、黑名单、实验台账（EXP-01 起）、同步规程（0.5 节为 ESP/远端分发清单）；同目录 hackintosh.md.bakup_* 为历次同步前快照（不参与启动，仅作留证）
```

本地磁盘另有 `archive-1401usb/` 全量存档（F: 盘 OC 日志、NullMoth 安装包与恢复镜像等），**不进本仓库**：大文件超 GitHub 单文件 100MB 上限，且日志副本含已脱敏的机器标识；版本与固件指纹都在 `tools/nullmoth-installed.sha256` 和 pkgroot 的 `SHA256SUMS`/`fw_fetch.sh` 中，可复现下载。真实 `config.plist`（含本机 SMBIOS）同样只存本地。

## 已知问题与注意事项

- **显卡（2026-12-26 更新：256MB zero-copy flip 测试启用）**：Dock 花屏已由 GPU-3（`Kernel → Block` 屏蔽 `IONDRVSupport`）修复；2026-12-26 03:42 起 ESP 安装测试版 NVRM（`build/pkgroot-phase3c12-lease-default-flip256`，源码分支 `dev/bar1-v341-flip256` @ `9a9baed`，仅 NVRM 改为 opt-in `-nvrmflip256`，哈希 `1792017c…`），ESP config 65107B/`05569e4b…` 的 boot-args 追加 `-nvrmflip256`（2026-12-26 04:20 同步后本地归档与 U 盘 EFI config 也追加该参数 → 65110B/`4a8502de…`，原 65097B/`ff5c5399…` 备份为 U 盘 `EFI/OC/config.plist.bakup_before_flip256_20261226`，可恢复作无参数兜底；E: config 仍为 65097B 待 Windows 同步）。重启后 `nvrm-flip="on"`、`debug.nvaccel_iop_flip=1`、`iop_flips` 持续增长；IINA boot-flip 60.06 presents/s、stdev 2.14ms（copy path 为 7.55ms），0 missed/skipped/timeouts/refused；用户确认撕裂消失且更流畅；`bootguard` 03:43:37 good、无新 panic；运行 8 分钟 `iop_fail/refused/timeouts` 全 0。已合并入 `main`（`ab58c27`，`dev/bar1-v341-flip256` @ `9a9baed`；不传 `-nvrmflip256` 仍 copy path）。旧 lease-default 驱动 + 65094B config 可由 `tools/flip256-test/ROLLBACK.txt` 回滚（安装备份 `/Library/NullMoth/backup-20261226-033858.BWW8qn`）。历史 copy path 的 BAR1 饱和/待机说明见台账 0.3/DEV-0131。**禁止低→高切换分辨率试错**（切上去必花、须强制重启）。
- **实验性驱动警告**：NullMoth 与 ForbiddenItlwm/BTLEAdvFixup 均为实验性质（ForbiddenItlwm 当前为 0.8.0-alpha.2、BTLEAdvFixup 0.9.15），alpha/beta 驱动可能 panic 或丢网络/蓝牙；改 EFI 前先备份当前能启动的那一份并核对哈希，失败按台账回滚，不要连改第二处。
- **黑名单（实测踩过，详见台账第 4 节）**：不要开 `ReconnectGraphicsOnConnect`；不要给独显加 `-wegnoegpu`（会隐藏唯一输出）；不要套用 AMD 的 `agdpmod=pikera`；不要手动写死 `slide=`；不要整包覆盖来路不明的完整 config；不要删除任一 AMFI 参数。
- **ESP 无日志变体待拔盘验收（2026-12-17 晚）**：ESP 上已是 65094B/`67D4D77B…`（Target=1、无 `-v`、AppleDebug=false）；12-17 曾观测到一次 ESP 启动实际加载了 65097 主版（盘上变体前后都在、二进制一致、无第二入口，判为启动窗口内被额外整包拷贝覆盖后又换回）。同步 ESP 务必严格按 0.2 第 7 条：整包 robocopy 后**最后**覆盖变体并复核哈希。同日因拔盘后 F12 菜单丢失 OpenCore 入口，已用 `bcdedit /copy {bootmgr}` 恢复到 `\EFI\OC\OpenCore.efi`（新 GUID `{3fdb0820-…}`，`{fwbootmgr}` 顺序 Windows → OpenCore），待 F12 验收新 “OpenCore” 入口：进选择器、不跑码、ESP 根目录不新增 `opencore-*.txt`；若仍跑码先挂载复核 ESP config 哈希。
- **重置 NVRAM 的分寸**：改 boot-args 等 NVRAM 键值时 Reset 一次即可；每次开机都 Reset 会清掉 NullMoth boot guard 的计数并掩盖故障证据。
- 本仓库仅为个人机器的排错存档，不隶属 Apple/NVIDIA/NullMoth/OpenCore 任何一方；SMBIOS 与序列号类标识一律不公开。

## 来源与许可

- **本仓库原创内容**（仓库作者编写的 README、`hackintosh.md` 台账、`tools/` 脚本、配置模板、脱敏说明等原创文档/说明）：采用 **MITNC-1.0（MIT + NO CLAUDE License）**，SPDX 标识 `LicenseRef-MITNC-1.0`，完整文本见根目录 [`LICENSE`](LICENSE)。该协议是 **source-available**，不是 OSI 开源许可证；它排除 Anthropic, PBC、其关联方及 Claude 品牌系统。MITNC-1.0 不覆盖、不替代第三方组件或任何带有自身许可证的文件。
- Bootloader：[OpenCore](https://github.com/acidanthera/OpenCorePkg)（Acidanthera）
- 独显驱动：[NullMoth](https://github.com/NullMoth) 1401 构建（NVIDIA 开源 GPU 内核模块的 macOS 移植，非官方驱动）
- 蓝牙组合依据：OpenIntelWireless `IntelBluetoothFirmware` issue #505 实测组合与 kgp-macPro 的 Tahoe 热修复构建（BlueToolFixup 2.7.6 hotfix；非官方发布版，使用前请核对来源哈希）
- 无线驱动：[retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm)（0.8.0-alpha.2 当前使用，测试于 AX211 + macOS 26.7.x；0.7.0-beta.4 旧版保留作回滚）
- 同款主板参考 EFI（仅对照驱动选型，未整包采用）：[Jonnnnnah/Hackintosh-Gigabyte-B760M-Aorus-Elite-AX-13600K-6600xt](https://github.com/Jonnnnnah/Hackintosh-Gigabyte-B760M-Aorus-Elite-AX-13600K-6600xt)
- 其余 kext、OpenCore 驱动/资源见台账与 `OC/Kexts/`、`OC/Drivers/` 内各自的 Info.plist/README（Lilu 生态系及第三方项目遵循各项目原许可；本仓库不重新许可这些第三方文件）

如需照着这台机器复现，请以 `hackintosh.md` 台账为准逐步验证，不要跳步合并变量——这份记录里的大部分弯路，都是合并变量或凭旧结论猜测造成的时间成本。
