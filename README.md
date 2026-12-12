# K40_Win11 · 红米 K40 刷入 Windows 11

红米 K40（代号 **alioth**，骁龙 870 / SM8250）跑 Windows on ARM 的**可刷产物仓**：镜像、驱动实验、刷机脚本与踩坑记录都收在这里。

底包来自 [zhishixuebao-0791/K40_Win11](https://github.com/zhishixuebao-0791/K40_Win11)——Mu-Silicium 的 alioth UEFI + 自编译 ACPI/DSDT。本仓库只做三件事：**收纳产物、固化流程、记录版本差异**。

## 一、现在能到哪一步

| 环节 | 状态 | 说明 |
| --- | --- | --- |
| UEFI 引导 | ✅ | `Mu-alioth-*.img` 可直接 `fastboot boot` |
| Windows 启动 | ✅ | 需 UEFI + 分区 + BCD 三件套，上游记录中已多次进到桌面 |
| 存储（Mass Storage） | ✅ | UFS 以 USB 磁盘方式暴露给 PC，可在 PC 上分区、DISM 部署 |
| 显示 / 触摸 | ✅ 基本可用 | |
| 音频 / 摄像头 / 传感器 | ❌ | 仍在 ACPI（PEP / IORT / DBG2）与驱动实验阶段 |

> 上表是上游 2026 年构建与实机记录的综合结论，你的机器固件版本、分区表不同，结果可能不同。

## 二、仓库结构

```
├── artifacts/            产物清单与校验值（二进制走 Release，不进 git）
├── docs/01-刷机流程.md    fastboot → UEFI → 分区 → DISM → BCD
├── docs/02-系统与驱动准备.md
├── docs/03-镜像阶段对照.md
├── docs/04-风险与回滚.md
├── scripts/              拉取、刷写、恢复脚本
└── .github/workflows/    CI：自动镜像上游 alioth 镜像到 Release
```

## 三、5 分钟上手（最安全路径）

1. **备份 boot_a**（TWRP 全盘备份或已 root 的 boot dump）——这一步别跳过。
2. `fastboot devices` 确认设备在线，`fastboot getvar product` 应为 `alioth`。
3. 先临时启动，不写分区：
   ```
   fastboot boot Mu-alioth-1-acpi-hid-phase18a-iort-dbg2-20261023-095921.img
   ```
4. 确认能进 UEFI 菜单、能进 Windows 之后，再持久化：
   ```
   fastboot flash boot_a <img>
   fastboot set_active a
   fastboot reboot
   ```

完整步骤见 [docs/01-刷机流程.md](docs/01-刷机流程.md)。

## 四、产物从哪拿

- **Release `uefi-images`**：CI 自动打包的 `alioth-uefi-images.zip`（全部 alioth 镜像 + SHA256 清单）
- **上游 raw**：`bash scripts/fetch-artifacts.sh` 一键拉取并校验
- **自己构建**：见上游 `Alioth-Engineering/` 与 `tools/build-acpi-hid-*.sh`

校验：

```
sha256sum -c artifacts/SHA256SUMS.txt
```

## 五、文档索引

| 文档 | 内容 |
| --- | --- |
| [docs/01-刷机流程.md](docs/01-刷机流程.md) | 从解锁到进桌面的完整命令 |
| [docs/02-系统与驱动准备.md](docs/02-系统与驱动准备.md) | Windows ARM64 镜像、驱动两层结构、离线注入 |
| [docs/03-镜像阶段对照.md](docs/03-镜像阶段对照.md) | 27 个 alioth 镜像分别改了什么 |
| [docs/04-风险与回滚.md](docs/04-风险与回滚.md) | 变砖救法、槽位切换、备份 |

## 六、免责声明

刷机有风险：解锁会清空数据、可能失去保修，分区或 boot 写错可能变砖。仓库内容仅供个人测试，动手前先读 [docs/04-风险与回滚.md](docs/04-风险与回滚.md) 并做好备份。
