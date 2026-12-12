param(
    [Parameter(Mandatory = $true)][string]$WindowsDrive,
    [ValidateSet(0, 1, 2, 3, 4)][int]$Start = 3
)

# Phase19a-2 诊断实验（电脑端管理员 PowerShell，手机处于 Mass Storage）：
#   只改 pep0stub 服务的 Start 值，不碰 Enum、不碰证书、不碰其它服务。
#   Start=0 开机启动（Phase19a 原始状态，boot4/5/6 全部 0x7B）
#   Start=3 按需启动（本实验）：如果这样能进系统，说明 0x7B 是"开机阶段绑定 PEP0 就坏"，
#           而不是"桩本身提供了错误资源"；如果不能，说明 UFS 在启动阶段真的需要 PEP0 的资源。
#   回滚：-Start 0

$ErrorActionPreference = "Stop"

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "必须在管理员 PowerShell 窗口中运行本脚本。"
}

$drive = $WindowsDrive.TrimEnd(':', '\')
if ($drive -ieq $env:SystemDrive.TrimEnd(':', '\')) { throw "拒绝操作本机系统盘 ${drive}:。" }

$hive = "${drive}:\Windows\System32\Config\SYSTEM"
if (-not (Test-Path -LiteralPath $hive)) { throw "${drive}: 不是 Windows 分区，找不到 $hive" }
if (-not (Test-Path -LiteralPath "${drive}:\Windows\System32\Drivers\Alioth\ADSP")) {
    Write-Warning "${drive}: 没有 Drivers\Alioth\ADSP，可能不是这台手机的 Windows 分区，继续前请再确认。"
}

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$logDir = Join-Path (Split-Path -Parent (Split-Path -Parent $here)) "logs"
if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
$log = Join-Path $logDir ("set-pep0stub-start-{0}.log" -f (Get-Date -Format "yyyyMMdd-HHmmss"))

function Log([string]$m) {
    $line = "[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $m
    Write-Host $line
    Add-Content -LiteralPath $log -Value $line -Encoding UTF8
}

Log ("目标分区 {0}:  目标 Start={1}  日志 {2}" -f $drive, $Start, $log)

$name = "ALIOTH_P19A2_$PID"
& reg.exe load "HKLM\$name" $hive | Out-Null
if ($LASTEXITCODE -ne 0) { throw "reg load 失败（hive 可能被占用，或不是管理员）。" }

try {
    $sets = Get-ChildItem "Registry::HKEY_LOCAL_MACHINE\$name" |
        Where-Object { $_.PSChildName -like 'ControlSet*' } |
        ForEach-Object { $_.PSChildName }
    if (-not $sets) { throw "加载后的 hive 里没有 ControlSet*，路径不对。" }

    $found = $false
    foreach ($cs in $sets) {
        $svcPath = "Registry::HKEY_LOCAL_MACHINE\$name\$cs\Services\pep0stub"
        if (-not (Test-Path -LiteralPath $svcPath)) { Log "$cs\Services\pep0stub 不存在"; continue }
        $found = $true

        $old = (Get-ItemProperty -LiteralPath $svcPath -Name Start -ErrorAction SilentlyContinue).Start
        $img = (Get-ItemProperty -LiteralPath $svcPath -Name ImagePath -ErrorAction SilentlyContinue).ImagePath
        $grp = (Get-ItemProperty -LiteralPath $svcPath -Name Group -ErrorAction SilentlyContinue).Group
        Log ("{0}: 旧 Start={1}  ImagePath={2}  Group={3}" -f $cs, $old, $img, $grp)

        Set-ItemProperty -LiteralPath $svcPath -Name Start -Value $Start -Type DWord
        $now = (Get-ItemProperty -LiteralPath $svcPath -Name Start).Start
        Log ("{0}: 新 Start={1}" -f $cs, $now)
        if ($now -ne $Start) { throw "写入未生效：$cs\Services\pep0stub Start=$now" }
    }
    if (-not $found) { throw "没有找到 pep0stub 服务，请先跑过 Apply-Pep0Stub-Offline-Admin.ps1。" }

    foreach ($cs in $sets) {
        $enumPath = "Registry::HKEY_LOCAL_MACHINE\$name\$cs\Enum\ACPI\QCOM0519"
        if (-not (Test-Path -LiteralPath $enumPath)) { continue }
        foreach ($inst in Get-ChildItem -LiteralPath $enumPath) {
            $svc = $inst.GetValue('Service')
            $drv = $inst.GetValue('Driver')
            Log ("{0}\Enum\ACPI\QCOM0519\{1}: Service={2} Driver={3}" -f $cs, $inst.PSChildName, $svc, $drv)
            $inst.Close()
        }
    }
}
finally {
    for ($i = 1; $i -le 8; $i++) {
        [gc]::Collect(); [gc]::WaitForPendingFinalizers(); Start-Sleep -Milliseconds (250 * $i)
        & reg.exe unload "HKLM\$name" | Out-Null
        if ($LASTEXITCODE -eq 0) { Log "hive 已卸载。"; break }
        if ($i -eq 8) { throw "hive 卸载失败！关闭 regedit 后手动 reg unload HKLM\$name ，卸载前不要断开手机。" }
    }
}

if ($Start -eq 3) {
    Log "完成。下一步：kd 起监听 → fastboot boot phase17g-base 镜像 → 看能否进系统。"
} else {
    Log "完成。已恢复 Start=$Start。"
}
Log "把上面的日志和 kd.log 一起发回来。"
