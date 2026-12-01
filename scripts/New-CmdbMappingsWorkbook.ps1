<#
.SYNOPSIS
    Creates an empty "CMDB Mappings.xlsx" with the four named tables the load
    reads (build guide Part 3.2).

.DESCRIPTION
    Sheets and Excel tables: TypeMap, TypeInfo, MfrMap and LocationMap, each
    with its header row and no data. Fill them from the old workbook's
    Calculations and Pivot_Worker sheets, then upload the file to the
    restricted library's "CMDB Mappings" folder (Provision-CmdbSharePoint.ps1
    -MappingsWorkbook does that).

    Once filled, the workbook holds data from the CMDB. Keep it out of this
    repository (.gitignore already excludes *.xlsx) and out of synced
    personal folders.

    Requires the ImportExcel module (installed for the current user if missing).
    Excel itself isn't needed.

.EXAMPLE
    ./New-CmdbMappingsWorkbook.ps1 -Path "$HOME\Documents\CMDB Mappings.xlsx"
#>
#Requires -Version 7.2
param(
    [string] $Path = (Join-Path (Get-Location) 'CMDB Mappings.xlsx'),
    [switch] $Force
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Module -ListAvailable -Name ImportExcel)) {
    Install-Module ImportExcel -Scope CurrentUser -Force
}
Import-Module ImportExcel

if ((Test-Path $Path) -and -not $Force) {
    throw "$Path already exists. Use -Force to replace it (this deletes anything typed into it)."
}
Remove-Item $Path -ErrorAction SilentlyContinue

$tables = [ordered]@{
    TypeMap     = 'Raw type', 'Standard type'
    TypeInfo    = 'Standard type', 'Abbreviation', 'Refresh years'
    MfrMap      = 'Raw manufacturer', 'Standard manufacturer'
    LocationMap = 'Raw site', 'Raw building', 'Location'
}

$package = Open-ExcelPackage -Path $Path -Create
foreach ($name in $tables.Keys) {
    $sheet   = Add-Worksheet -ExcelPackage $package -WorksheetName $name
    $headers = $tables[$name]
    for ($i = 0; $i -lt $headers.Count; $i++) {
        $sheet.Cells[1, $i + 1].Value = $headers[$i]
        $sheet.Column($i + 1).Width = 28
    }
    # An Excel table needs at least one body row; it's left blank
    $lastColumn = [OfficeOpenXml.ExcelCellAddress]::new(1, $headers.Count).Address -replace '\d', ''
    Add-ExcelTable -Range $sheet.Cells["A1:${lastColumn}2"] -TableName $name -TableStyle Medium2 | Out-Null
    $sheet.View.FreezePanes(2, 1)
}
Close-ExcelPackage $package

Write-Host "Created $Path with tables: $($tables.Keys -join ', ')"
Write-Host 'Fill it in, then upload it to the restricted library (not to this repository).'
