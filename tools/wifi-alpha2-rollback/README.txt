NullMoth — Wi-Fi 驱动升级（方案 B：官方 ForbiddenItlwm 0.8.0-alpha.2 + BTLEAdvFixup 0.9.15）

一、来源与校验（2026-12-26 下载）
- 仓库：https://github.com/retropineaple/ForbiddenItlwm
- Release：v0.8.0-alpha.2（2026-12-23）
- ForbiddenItlwm-0.8.0-alpha.2-Tahoe.zip
  SHA256 7c50b2612448f011b51ac1bdccc149c731b49a45c36af2d30d20c57783e7757a
  二进制（ForbiddenItlwm 0.8.0 / forbidden-0.8.0-alpha.2）
  SHA256 e3837702665406cc9725c483ee27e1833a8177cc61d9f948a28325bf744813f3
- BTLEAdvFixup-0.9.15-Tahoe.zip
  SHA256 bc47004756fb289946c460a5d3ee9dfbc0f8b10a484fc10c3b041ed849e6268c
  二进制 SHA256 a0a3a495699a504fc020c64b1bcd7bb64bdb18a8f0261021d22ed26034b4dc2e
- 与官方发布目录 SHA256SUMS.txt 一致；zip 完整性测试通过；x86_64 未签名 kext（OpenCore 注入，和旧版相同）。

二、修复内容（对应本机历史开机 Wi-Fi 问题）
- PR #194 + commit ed63b72a：固件启动 ALIVE 等待 1000ms → 3000ms，失败后最多再重试两次（共 3 次）；新增 ItlwmFirmwareStartFailures / ItlwmFirmwareStartError。
- #170：旧卡扫描卡死 20s 超时（ItlwmScanStuck）。
- 其他 0.8.0-alpha.2 变更：Tahoe/Sequoia Wi-Fi 6/6E 默认开启 WPA3（如遇网络无法加入可加 boot-arg `-itlwmnowpa3` 回退 WPA2）；BTLEAdvFixup 0.9.15 修复蓝牙耳机需多次点击连接、-btleadvswirk 等。
- 本机系统 macOS 26.7.3（25G342）在官方 INSTALL 支持列表内；依赖 Lilu 1.7.3 / IntelBluetoothFirmware 2.5.3 / BlueToolFixup 2.7.6 均已满足；boot-args 已含 `-btleadv`，IntelBTPatcher 已禁用。

三、改动范围
- 只替换内置硬盘 ESP（/dev/disk0s1，卷标 NO NAME，209.7MB）中的：
  EFI/OC/Kexts/ForbiddenItlwm.kext（0.7.0-beta.4 → 0.8.0-alpha.2）
  EFI/OC/Kexts/BTLEAdvFixup.kext（0.9.13 → 0.9.15）
- 不改 config.plist，不改 EFI/Microsoft，不改 BOOT，不 Reset NVRAM。
- 旧版二进制：
  ForbiddenItlwm 5a39e88aa9ae14c3de60e950735dc83cbdd022126f02d603e3704252b9d21451
  BTLEAdvFixup  6b51add393c1bc7714af52ffc98890681d47f6b4ca28ff4ead7935b89cfd1a86

四、使用
1) 部署（需要输入开机密码）：
   sudo bash "/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/stage/deploy-esp.sh"
   - 脚本先确认 ESP 卷标/大小、当前旧版哈希，再本地备份旧 kext+config 到 stage/backup-<时间>/，复制新版到临时目录校验后原子切换，最后再校验并卸载 ESP。
   - 输出结果保存为 stage/deploy-result-<时间>.txt。
2) 重启（先确认手头有事已保存，重启需用户执行）。
3) 进系统后验证：Wi-Fi 应自动连上（不依赖 wifi-autofix 脚本）；蓝牙正常。
   记录：ioreg 中 ItlwmAWDLInterfaceBuild = forbidden-0.8.0-alpha.2；kmutil showloaded 版本；ItlwmFirmwareStartFailures；日志。
4) 验证通过后再: 同步 /Users/will/Applications/Mac/EFI 与 /Volumes/new disk/Mac/EFI 归档（git 提交）、更新文档、卸载 wifi-autofix LaunchAgent。

五、回滚
   sudo bash "/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/stage/rollback-esp.sh"
   脚本把 ESP 换回 0.7.0-beta.4 + 0.9.13 并校验哈希；旧 kext 另存于 stage/rollback/Kexts/ 与 stage/backup-*/。
   若新版导致无法进系统：进 Windows/恢复环境，用 ESP 里/其他备份恢复旧 kext；或仍可启动时运行上面回滚脚本后重启。
   本机已重启验证 PASS（2026-12-26 01:21:15 启动，报告 reports/wifi-boot-check/20261226-012230/）；ESP、本地归档与 1401 U盘已同步新版（旧版保留 .bak_*），E:（NTFS 只读）待 Windows 同步；1401 U盘另有自包含回滚 kit：NullMothRollback/wifi-alpha2/。

六、wifi-autofix 启动脚本与开机验证
- 2026-12-26：LaunchAgent com.will.wifi-autofix 已 bootout 并改名为
  ~/Library/LaunchAgents/com.will.wifi-autofix.plist.disabled，下次登录不会自动运行；
  脚本备份在 stage/wifi-autofix-disabled-20261226/（2026-12-26 01:21 重启验证无脚本自动连上 Wi-Fi，保持禁用）。
- 只读诊断脚本：/Users/will/Applications/NullMoth ARM/build/wifi-0.8.0-alpha.2/wifi-boot-check.sh
  （快捷方式 ~/Library/Scripts/wifi-boot-check.sh）。重启后运行：
  bash ~/Library/Scripts/wifi-boot-check.sh
  它会抓取：驱动版本/Itlwm 属性/固件启动失败计数/扫描统计/LinkQuality/IP/网关 ping、
  开机后 180 秒 airportd 与 kernel 关键日志、wifi-autofix 是否未运行，并给出 PASS/CHECK。
  报告写入 /Users/will/Applications/NullMoth ARM/reports/wifi-boot-check/<时间戳>/。
  脚本只读，不开关 Wi-Fi、不改系统、不需要 sudo。
