param(
    [Parameter(Mandatory = $true)][string]$WindowsDrive
)

# 网卡专项诊断（只读，不改任何东西）：
#   手机进 Mass Storage 后在电脑管理员 PowerShell 里跑，回答一个问题：
#   Windows 到底有没有在 PCIe 上枚举到 WCN685x（17CB:1103）？
#   枚举到了 -> 装 qcwlan8280 驱动就能单独修网卡
#   没枚举到 -> Wi-Fi 只能等 PEP0 / MMU0 修好（它挂在 AMSS 下面，_DEP 写着 PEP0 + MMU0）

$ErrorActionPreference = "Stop"

function Log([string]$m) {
    Write-Host $m
    Add-Content -LiteralPath $script:log -Value $m -Encoding UTF8
}

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "必须用管理员 PowerShell 跑。"
}

$drive = $WindowsDrive.TrimEnd(':', '\')
$hive = "${drive}:\Windows\System32\Config\SYSTEM"
if (-not (Test-Path -LiteralPath $hive)) { throw "找不到 $hive，盘符对吗？" }

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$logDir = Join-Path $root "logs"
if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
$script:log = Join-Path $logDir ("wlan-state-{0}.txt" -f (Get-Date -Format "yyyyMMdd-HHmmss"))

Log ("K40 网卡诊断  {0}  分区 {1}:" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $drive)

$name = "ALIOTH_WLAN_$PID"
& reg.exe load "HKLM\$name" $hive | Out-Null
if ($LASTEXITCODE -ne 0) { throw "reg load 失败。" }

try {
    $sets = Get-ChildItem "Registry::HKEY_LOCAL_MACHINE\$name" |
        Where-Object { $_.PSChildName -like 'ControlSet*' } |
        ForEach-Object { $_.PSChildName }
    if (-not $sets) { throw "hive 里没有 ControlSet*。" }

    foreach ($cs in $sets) {
        $base = "Registry::HKEY_LOCAL_MACHINE\$name\$cs"

        Log ""
        Log "===== [$cs] PCI 上的高通设备（VEN_17CB） ====="
        $pciPath = "$base\Enum\PCI"
        if (-not (Test-Path -LiteralPath $pciPath)) {
            Log "  Enum\PCI 不存在（这台机器从没枚举过 PCI 设备？）"
        } else {
            $hits = @(Get-ChildItem -LiteralPath $pciPath -ErrorAction SilentlyContinue |
                Where-Object { $_.PSChildName -like 'VEN_17CB*' -or $_.PSChildName -like '*DEV_1103*' })
            if ($hits.Count -eq 0) {
                Log "  ◆ 没有 VEN_17CB / DEV_1103 的任何 PCI 实例 —— 无线网卡在 PCIe 上没枚举出来"
            } else {
                foreach ($h in $hits) {
                    Log ("  → {0}" -f $h.PSChildName)
                    foreach ($inst in Get-ChildItem -LiteralPath $h.PSPath) {
                        $desc = $inst.GetValue('DeviceDesc')
                        $svc = $inst.GetValue('Service')
                        $drv = $inst.GetValue('Driver')
                        $cfg = $inst.GetValue('ConfigFlags')
                        Log ("     实例 {0}: Service={1} Driver={2} ConfigFlags={3}" -f $inst.PSChildName, $svc, $drv, $cfg)
                        Log ("       DeviceDesc={0}" -f $desc)
                        $inst.Close()
                    }
                    $h.Close()
                }
            }
        }

        Log ""
        Log "===== [$cs] AMSS / QWLN（无线的 ACPI 父节点） ====="
        $amss = "$base\Enum\ACPI\QCOM051E"
        if (-not (Test-Path -LiteralPath $amss)) {
            Log "  Enum\ACPI\QCOM051E 不存在（AMSS 没被枚举）"
        } else {
            foreach ($inst in Get-ChildItem -LiteralPath $amss) {
                Log ("  AMSS 实例 {0}: Service={1} Driver={2}" -f $inst.PSChildName, $inst.GetValue('Service'), $inst.GetValue('Driver'))
                $inst.Close()
            }
        }
        foreach ($id in @("QCOM0509", "QCOM0519")) {
            $p = "$base\Enum\ACPI\$id"
            if (-not (Test-Path -LiteralPath $p)) { Log "  $id：没有实例"; continue }
            foreach ($inst in Get-ChildItem -LiteralPath $p) {
                Log ("  {0}\{1}: Service={2}" -f $id, $inst.PSChildName, $inst.GetValue('Service'))
                $inst.Close()
            }
        }

        Log ""
        Log "===== [$cs] 无线相关服务 ====="
        $svcRoot = "$base\Services"
        $wlanSvc = @(Get-ChildItem -LiteralPath $svcRoot -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like 'qcwlan*' -or $_.PSChildName -like '*wlan*' })
        if ($wlanSvc.Count -eq 0) {
            Log "  没有任何 qcwlan / wlan 服务 —— 驱动从没装过"
        } else {
            foreach ($s in $wlanSvc) {
                Log ("  {0}: Start={1} ImagePath={2}" -f $s.PSChildName, $s.GetValue('Start'), $s.GetValue('ImagePath'))
                $s.Close()
            }
        }
        Log ("  WlanSvc(系统服务): Start={0}" -f (Get-ItemProperty -LiteralPath "$svcRoot\WlanSvc" -Name Start -ErrorAction SilentlyContinue).Start)

        Log ""
        Log "===== [$cs] 其它 17CB 可能性：USB / SD 总线 ====="
        foreach ($bus in @("USB", "SD")) {
            $bp = "$base\Enum\$bus"
            if (-not (Test-Path -LiteralPath $bp)) { continue }
            $found = @(Get-ChildItem -LiteralPath $bp -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like '*17CB*' -or $_.PSChildName -like '*1103*' })
            if ($found.Count -gt 0) { $found | ForEach-Object { Log ("  {0}\{1}" -f $bus, $_.PSChildName); $_.Close() } }
        }
    }
}
finally {
    for ($i = 1; $i -le 8; $i++) {
        [gc]::Collect(); [gc]::WaitForPendingFinalizers(); Start-Sleep -Milliseconds (250 * $i)
        & reg.exe unload "HKLM\$name" | Out-Null
        if ($LASTEXITCODE -eq 0) { break }
        if ($i -eq 8) { Write-Warning "hive 卸载失败：关闭 regedit 后手动 reg unload HKLM\$name" }
    }
}

Log ""
Log "结论怎么读："
Log "  · 看到 VEN_17CB&DEV_1103 实例 -> PCIe 通了，下一步装 qcwlan8280 驱动"
Log "  · 只有 QCOM051E/QCOM0509、没有 17CB -> 无线被 AMSS 挡着，必须先修 PEP0/MMU0"
Log ("日志：{0}" -f $script:log)
