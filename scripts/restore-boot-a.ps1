<#
.SYNOPSIS
  把备份的原厂 boot 刷回 boot_a（救砖 / 回 Android）。
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\restore-boot-a.ps1 -Image D:\backup\boot_a.img -Force
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Image,
    [string]$Fastboot = 'fastboot',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Image)) { throw "备份镜像不存在: $Image" }

$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Image).Hash
Write-Host ("恢复镜像: {0}" -f (Resolve-Path $Image))
Write-Host ("SHA256: {0}" -f $hash)

& $Fastboot devices

if (-not $Force) {
    Write-Host '演练模式：未写入。确认后加 -Force。' -ForegroundColor Yellow
    return
}

& $Fastboot flash boot_a $Image
if ($LASTEXITCODE -ne 0) { throw '恢复失败' }
& $Fastboot set_active a
& $Fastboot reboot
Write-Host '已恢复原厂 boot_a 并重启。' -ForegroundColor Green
