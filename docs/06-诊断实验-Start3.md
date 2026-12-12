# 20 分钟诊断实验：pep0stub 改按需启动

## 要回答的问题

Phase19a 的桩驱动已经把 PEP0 绑上了（kd 里能看到 `ACPI\QCOM0519\2&daba3ff&0`，`ServiceName = pep0stub`），但开机仍然是 `0x7B` / `0xC0000034`。两种可能：

1. **开机阶段绑定就坏**：PEP0 一有驱动，UFS 的 `_DEP` 得到满足，`storufs` 提前启动，但桩没能力供电 → 7B
2. **桩的资源不对**：绑定顺序没问题，是 `RegisterResources` 返回 SUCCESS 却没真注册资源 → 7B

把 `Start` 从 0（开机启动）改成 3（按需启动）就能区分：情况 1 会消失，情况 2 依旧。

## 前置

- 手机能进 **Mass Storage**，电脑管理员 PowerShell
- 仓库在电脑上，例如 `C:\K40_Win11`
- 已经跑过 `Apply-Pep0Stub-Offline-Admin.ps1`（pep0stub 服务存在）

## 步骤

**1. 手机进 Mass Storage，确认盘符**

```powershell
Get-Volume | Where-Object FileSystemLabel -in @('Windows','WIN') | Format-Table DriveLetter,FileSystemLabel,Size
```

下文按 `D:` 举例，实际盘符自己换。

**2. 只改启动类型**

```powershell
powershell -ExecutionPolicy Bypass -File C:\K40_Win11\scripts\phase19a\Set-Pep0StubStart-Offline-Admin.ps1 -WindowsDrive D -Start 3
```

脚本会打印旧值、新值、以及 `Enum\ACPI\QCOM0519` 当前的 `Service` / `Driver`，并把日志写到 `logs\set-pep0stub-start-*.log`。

**3. 起 kd 监听（另开一个窗口）**

```powershell
python C:\K40_Win11\tools\kd_bridge.py "C:\kd\amd64\kd.exe" C:\K40_Win11\logs\kd-phase19a2
```

`kd.exe` 要从 WinDbg 包里复制出来，不能直接跑 WindowsApps 里的。

**4. 临时启动镜像（不写分区）**

```powershell
fastboot boot C:\K40_Win11\UEFI-Images\Mu-alioth-1-acpi-hid-phase17g-base-dbg2-20261022-151745.img
```

## 判读

| 现象 | 含义 | 下一步 |
| --- | --- | --- |
| 进了系统 | 开机阶段绑定是主因，桩本身能活 | 走 A 路线：给桩补真实资源 / 调整 `_DEP` 顺序 |
| 还是 0x7B | 桩必须真供电，UFS 启动阶段就要 PEP0 资源 | A 路线成本高，建议转 B（可用成品） |
| 卡在别的 bugcheck | 新信息 | 把 `kd.log` 发回来 |

## 回滚

```powershell
powershell -ExecutionPolicy Bypass -File C:\K40_Win11\scripts\phase19a\Set-Pep0StubStart-Offline-Admin.ps1 -WindowsDrive D -Start 0
```

彻底不要桩驱动：

```powershell
powershell -ExecutionPolicy Bypass -File C:\K40_Win11\tools\Disable-Pep0Stub-Offline-Admin.ps1 -WindowsDrive D
```

## 要回收的东西

- `logs\set-pep0stub-start-*.log`
- `logs\kd-phase19a2\kd.log`（含完整 bugcheck 和栈）

两个文件就能决定后面走哪条路。
