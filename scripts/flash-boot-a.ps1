<#
.SYNOPSIS
  把 UEFI 镜像刷到 boot_a 并固定 A 槽。
.DESCRIPTION
  默认演练模式，只读设备信息不写分区；确认后加 -Force 才真正刷写。
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\flash-boot-a.ps1 -Image artifacts\uefi\Mu-alioth-1.img -Force
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Image,
    [string]$Fastboot = 'fastboot',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Image)) { throw "镜像不存在: $Image" }

$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Image).Hash
Write-Host ("镜像: {0}" -f (Resolve-Path $Image))
Write-Host ("SHA256: {0}" -f $hash)

& $Fastboot devices
$slot = & $Fastboot getvar current-slot 2>&1
Write-Host ($slot -join "`n")

if (-not $Force) {
    Write-Host '演练模式：未写入任何分区。确认无误后加 -Force 重跑。' -ForegroundColor Yellow
    return
}

& $Fastboot flash boot_a $Image
if ($LASTEXITCODE -ne 0) { throw '刷写 boot_a 失败，先别重启，检查 USB 与镜像' }

& $Fastboot set_active a
if ($LASTEXITCODE -ne 0) { Write-Warning 'set_active a 失败，可在 fastboot 里手动执行' }

& $Fastboot reboot
Write-Host '已刷入 boot_a 并重启。' -ForegroundColor Green
