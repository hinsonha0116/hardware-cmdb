<#
.SYNOPSIS
    Puts one screen's controls on the clipboard, ready to paste into Power Apps Studio.

.EXAMPLE
    ./Copy-CmdbScreen.ps1 scrBrowse
    # then in Studio: select the empty scrBrowse screen in the Tree view and press Ctrl+V
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('scrBrowse', 'scrDetail', 'scrBatch', 'scrDashboard', 'scrDecom')]
    [string] $Screen
)

$path  = Join-Path $PSScriptRoot "$Screen.yaml"
$lines = Get-Content $path -Encoding UTF8 | Where-Object { $_ -notmatch '^\s*#' }
Set-Clipboard -Value ($lines -join "`n")
Write-Host "$Screen is on the clipboard. In Power Apps Studio, select the empty $Screen screen in the Tree view and press Ctrl+V."
Get-Content $path -Encoding UTF8 | Where-Object { $_ -match '^# Afterwards' -or $_ -match '^# then' } | ForEach-Object { Write-Host ($_ -replace '^# ', '') }
