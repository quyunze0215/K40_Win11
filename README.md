# K40_Win11 · 红米 K40 刷入 Windows 11

红米 K40（代号 **alioth**，骁龙 870 / SM8250）跑 Windows on ARM 的**可刷产物仓**：镜像、驱动实验、刷机脚本与踩坑记录都收在这里。

底包来自 [zhishixuebao-0791/K40_Win11](https://github.com/zhishixuebao-0791/K40_Win11)——Mu-Silicium 的 alioth UEFI + 自编译 ACPI/DSDT。本仓库只做三件事：**收纳产物、固化流程、记录版本差异**。

## 一、现在真实到哪一步

| 环节 | 状态 | 说明 |
| --- | --- | --- |
| UEFI 引导 | ✅ | `Mu-alioth-*.img` 可直接 `fastboot boot`，可持久化到 boot_a |
| Windows 启动 | ✅ | 可部署、可进桌面、可长期使用 |
| 存储（Mass Storage） | ✅ | UFS 以 USB 磁盘方式暴露给 PC，可分区、DISM 部署 |
| 显示 / USB 键鼠 / USB 网卡 | ✅ | 可用 |
| 音频 / 相机 / 传感器 | ❌ | 卡在 PEP0 桩驱动的 `0x7B`，详见 [docs/05](docs/05-项目断点与剩余工作.md) |

> 2026-10-23 Phase19a/19b 连续 6 次启动全部 `0x7B`（`0xC0000034`），之后项目就停在那里。每条待办具体卡在哪、哪些必须实机，见 [docs/05-项目断点与剩余工作.md](docs/05-项目断点与剩余工作.md)。

## 二、仓库结构

```
├── artifacts/            产物清单与校验值（二进制走 Release，不进 git）
├── docs/01-刷机流程.md
├── docs/02-系统与驱动准备.md
├── docs/03-镜像阶段对照.md
├── docs/04-风险与回滚.md
├── docs/05-项目断点与剩余工作.md
├── docs/06-诊断实验-Start3.md
├── scripts/              拉取、刷写、恢复、诊断脚本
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
| [docs/05-项目断点与剩余工作.md](docs/05-项目断点与剩余工作.md) | 停在哪、为什么停、三条路线 |
| [docs/06-诊断实验-Start3.md](docs/06-诊断实验-Start3.md) | 20 分钟判别实验：pep0stub 改按需启动 |

## 六、免责声明

刷机有风险：解锁会清空数据、可能失去保修，分区或 boot 写错可能变砖。仓库内容仅供个人测试，动手前先读 [docs/04-风险与回滚.md](docs/04-风险与回滚.md) 并做好备份。
