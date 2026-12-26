# 256MB zero-copy flip 运行时对比（copy path vs flip=1）

日期：2026-12-26 02:12–02:22 CST
方法：运行时 `sysctl -w debug.nvaccel_iop_flip=1`，采样器 `iop-pacing-sample.py` 30s；全程只读驱动计数；每次自动/手动恢复 `debug.nvaccel_iop_flip=0`。未改驱动文件/EFI/配置。

## 探针（自动 20s，两次）
- `probe-20261226-021259.txt`：`debug.nvaccel_iop_flip 0->1`，20s 内 `iop_flips +1229`、`async_flips +1230`、`async_refused=0`、`flip_refused=0`、`flip_novram/stale/unwritten/lock=0`、`flip_latch_timeouts=0`、`flip_latch_late=0`、`copy_skip/blank/fail/late +0`；present stats 600/602 flips per 10s，0 missed, 0 skipped，max wait 16.89ms；结束自动恢复 0
- `probe-20261226-021540.txt`：20s 内 `iop_flips` 1334->2496（+1162），flip_refused=0；present stats 538/598 flips per 10s，0 missed/skipped，max wait 14.0ms；结束自动恢复 0
- 用户观感：撕裂消失

## 30s 对比（均用户确认播放中）
| 指标 | IINA copy path (01:52:57) | IINA flip=1 (02:19:50) | 抖音 copy path (01:57:41) | 抖音 flip=1 (02:21:55) |
|---|---:|---:|---:|---:|
| presents/s (iop_ok_h0) | 59.23 (1777) | 42.20 (1266) | 59.53 (1786) | 59.97 (1799) |
| zero-copy flips (iop_flips) | 0 | 1267 | 0 | 1800 |
| flip refused / async refused | - | 0 / 0 | - | 0 / 0 |
| surface_gpu timeouts | +0 | +0 | +0 | +0 |
| iop_fail / copy_skip | 0 / +3 | 0 / +0 | 0 / +0 | 0 / +0 |
| flip_latch waits / timeouts / late | 1 / 0 / 0 | +1266 / 0 / 0 | 1 / 0 / 0 | +1800 / 0 / 0 |
| flip latch max | - | within 16.7ms (present stats max 16.54ms) | - | max 16.92ms; stats max 16.92ms |
| present stats (kernel) | (copy path: none) | 422/426/422 flips per 10s, 0 missed, 0 skipped | (copy path: none) | 600/601/601 flips per 10s, 0 missed, 0 skipped |
| interval mean / median | 16.84 / 16.82 ms | 23.78 / 19.40 ms | 16.74 / 16.67 ms | 16.54 / 16.90 ms |
| interval stdev | 7.55 ms | 8.67 ms | 2.92 ms | 2.06 ms |
| p95 / p99 / max | 26.76 / 32.68 / 62.72 ms | 34.70 / 41.84 / 44.54 ms | 19.27 / 27.79 / 48.16 ms | 19.55 / 20.06 / 34.12 ms |
| intervals >25ms | 299 (17.4%) | 521 (42.0%, clustered 32-34ms) | 37 (2.1%) | 4 (0.23%) |
| >35ms | 5 | 36 | 5 | 0 |
| WindowServer CPU avg | ~30% | ~25% | ~18% | ~29% |
| IINA/抖音 CPU | ~15% | ~14.5% | ~30% | ~30% |
| GPU util (sample start) | 56% | 39% | 22% | 44% |
| vm_live (end) | live=51 181.9MB | live=94 269.5MB | live=90 231.2MB | live=93 261.1MB |
| refused_budget/frag/rm | 0 | 0 | 0 | 0 |

注：
- 抖音 flip=1 节奏指标优于 copy path（stdev 2.92→2.06ms、max 48.2→34.1ms、>25ms 37→4 次、0 timeout/skip）；WindowServer CPU 读数反而更高（~18→29%），可能含内容/采样波动，不能据此认定 flip 降 CPU。
- IINA flip=1 下 presents 降至 42/s、间隔呈 16ms/33ms 两簇；驱动 present stats 显示每次请求的 flip 都按时上屏（0 missed/skipped），不是驱动丢帧；可能与 IINA/mpv 的提交节奏、当时 IINA 新进程 5030 或后台抖音仍有 4-5% CPU 活动有关，待复测确认。
- 全部 flip 计数成功、0 refused/timeout/late；运行时开关每次结束均恢复 0；重启后默认 copy path。

## Boot-time opt-in 验证（-nvrmflip256，2026-12-26 03:42:43 重启）
- 测试 NVRM：`1792017c6afc239cb922e082d702493502436d8188586a9cf2ae11cbfdb0ac6d`（UUID 6CB0933C-D42B-3AF8-B61E-ED7A3DA4C428），源码分支 `dev/bar1-v341-flip256` @ `78ff003`
- ESP config：65107 B / `05569e4b…bdc8f0`（boot-args 追加 `-nvrmflip256`）；备份 `build/flip256-test/esp-config-before-flip256-20261226-034034.plist`
- 安装备份：`/Library/NullMoth/backup-20261226-033858.BWW8qn`
- 启动：03:42:43；bootguard 03:43:37 good；无新 panic；nvrm-flip="on"；debug.nvaccel_iop_flip=1；flip_refused/async_refused/timeouts=0
- IINA 30s（iina-bootflip-20261226-034459）：60.06 presents/s，stdev 2.14ms，p95 18.62ms，p99 20.43ms，max 36.5ms，>25ms 5（0.29%），0 missed/skipped，flips +1802
- 抖音 30s（douyin-bootflip-20261226-034649）：41.4 presents/s，stdev 9.58ms，p95 35.36ms，max 63.1ms，>25ms 542，0 missed/skipped/timeouts/refused，flips +1242；WindowServer CPU 8.2%（低）、抖音进程 CPU 54.4%（本段内容更重/不同），present 频率随内容提交变化
- IINA boot-flip 相较 copy path：stdev 7.55→2.14ms、p95 26.76→18.62ms、>25ms 17.4%→0.29%，用户确认撕裂消失、更流畅
