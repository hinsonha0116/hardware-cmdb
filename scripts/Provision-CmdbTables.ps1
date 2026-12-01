<#
.SYNOPSIS
    Creates the CMDB tables, columns, choices, lookups and keys in a Dataverse
    environment from cmdb-schema.json (build guide Parts 4.2-4.6 and 6.1).

.DESCRIPTION
    Uses the Dataverse Web API. Everything is created inside an unmanaged
    solution ("HardwareCMDB" by default) with its own publisher, so the whole
    schema can later be exported and imported somewhere else as one file.

    It also:
      - adds the Setting rows (Next CI number, Missing grace days)
      - fills Device Type from the TypeInfo table of the mapping workbook, if
        -MappingsWorkbook is given (replaces Part 6.1)
      - adds any new options passed in -ProjectNames or -OperationalStatuses
        to choice columns that already exist

    Safe to run again: existing tables, columns, keys and rows are left as they
    are, and only what's missing is added. Use -WhatIf to see what it would do.

    IMPORTANT: Microsoft doesn't provide API access to Dataverse for Teams
    environments. This script is for a full Dataverse environment, which is
    what a Teams environment becomes after it's upgraded (scripts/README.md).
    If you point it at a Teams environment and get 401/403, build the tables by
    hand from the guide's Part 4 instead.

    Table permissions (Part 4.7) aren't set here: in Dataverse for Teams they're
    set in the Teams app, and in full Dataverse they're security roles.

.EXAMPLE
    ./Provision-CmdbTables.ps1 -EnvironmentUrl https://contoso.crm.dynamics.com `
        -ProjectNames "Project A","Project B" `
        -MappingsWorkbook "$HOME\Documents\CMDB Mappings.xlsx"

.EXAMPLE
    ./Provision-CmdbTables.ps1 -EnvironmentUrl https://contoso.crm.microsoftdynamics.us -Cloud GCCHigh -WhatIf
#>
#Requires -Version 7.2
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string] $EnvironmentUrl,
    [string]   $SchemaPath        = (Join-Path $PSScriptRoot 'cmdb-schema.json'),
    [ValidatePattern('^[a-z][a-z0-9]{1,7}$')]
    [string]   $Prefix            = 'cmdb',
    [ValidateRange(10000, 99999)]
    [int]      $OptionValuePrefix = 72710,
    [string]   $SolutionName      = 'HardwareCMDB',
    [string[]] $ProjectNames      = @(),
    [string[]] $OperationalStatuses = @('Ordered', 'Received', 'In Build', 'In Stock', 'In Use'),
    [string]   $MappingsWorkbook,
    [ValidateSet('Commercial', 'GCC', 'GCCHigh', 'DoD')]
    [string]   $Cloud = 'Commercial'
)

$ErrorActionPreference = 'Stop'
$EnvironmentUrl = $EnvironmentUrl.TrimEnd('/')
$api = "$EnvironmentUrl/api/data/v9.2"

# --- Sign in -------------------------------------------------------------------
if (-not (Get-Module -ListAvailable -Name Az.Accounts)) {
    Install-Module Az.Accounts -Scope CurrentUser -Force
}
$azEnvironment = if ($Cloud -in 'GCCHigh', 'DoD') { 'AzureUSGovernment' } else { 'AzureCloud' }
if (-not (Get-AzContext -ErrorAction SilentlyContinue) -or (Get-AzContext).Environment.Name -ne $azEnvironment) {
    Connect-AzAccount -Environment $azEnvironment | Out-Null
}
$accessToken = Get-AzAccessToken -ResourceUrl $EnvironmentUrl
$token = if ($accessToken.Token -is [securestring]) {
    [Net.NetworkCredential]::new('', $accessToken.Token).Password
} else { $accessToken.Token }

function Invoke-Dataverse {
    param([string] $Method, [string] $Path, $Body, [switch] $AllowNotFound)
    $headers = @{
        Authorization              = "Bearer $token"
        'OData-Version'            = '4.0'
        'OData-MaxVersion'         = '4.0'
        Accept                     = 'application/json'
        'MSCRM.SolutionUniqueName' = $SolutionName
    }
    $request = @{ Method = $Method; Uri = "$api/$Path"; Headers = $headers }
    if ($null -ne $Body) {
        $request.Body        = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 20))
        $request.ContentType = 'application/json; charset=utf-8'
    }
    try {
        Invoke-RestMethod @request
    } catch {
        $status = [int]$_.Exception.Response.StatusCode
        if ($AllowNotFound -and $status -eq 404) { return $null }
        if ($status -in 401, 403) {
            throw "Dataverse refused access ($status). If this is a Dataverse for Teams environment, it has no API access: build the tables by hand (guide Part 4) or upgrade the environment first. Details: $($_.ErrorDetails.Message)"
        }
        throw "$Method $Path failed ($status): $($_.ErrorDetails.Message)"
    }
}

function New-Label([string] $Text) {
    @{
        '@odata.type'   = 'Microsoft.Dynamics.CRM.Label'
        LocalizedLabels = @(@{ '@odata.type' = 'Microsoft.Dynamics.CRM.LocalizedLabel'; Label = $Text; LanguageCode = 1033 })
    }
}

# 'Contract (source)' -> 'cmdb_contractsource'
function Get-LogicalName([string] $DisplayName) { "${Prefix}_" + ($DisplayName -replace '[^A-Za-z0-9]', '').ToLower() }
function Get-SchemaName([string] $DisplayName)  { "${Prefix}_" + ((Get-Culture).TextInfo.ToTitleCase($DisplayName) -replace '[^A-Za-z0-9]', '') }

function Get-OptionList([object] $Column) {
    $options = @($Column.options | Where-Object { $_ })
    if ($Column.optionsParameter) {
        $options += @(Get-Variable -Name $Column.optionsParameter -ValueOnly)
    }
    $options | Select-Object -Unique
}

# --- Publisher and solution ----------------------------------------------------
Write-Host "Environment: $EnvironmentUrl"
$publisher = (Invoke-Dataverse GET "publishers?`$select=publisherid,customizationoptionvalueprefix&`$filter=customizationprefix eq '$Prefix'").value | Select-Object -First 1
if (-not $publisher -and $PSCmdlet.ShouldProcess($Prefix, 'Create publisher')) {
    Invoke-Dataverse POST 'publishers' @{
        uniquename                     = "${Prefix}publisher"
        friendlyname                   = 'Hardware CMDB'
        customizationprefix            = $Prefix
        customizationoptionvalueprefix = $OptionValuePrefix
    } | Out-Null
    $publisher = (Invoke-Dataverse GET "publishers?`$select=publisherid,customizationoptionvalueprefix&`$filter=customizationprefix eq '$Prefix'").value | Select-Object -First 1
    Write-Host "Created publisher '$Prefix'"
}
if ($publisher) { $OptionValuePrefix = $publisher.customizationoptionvalueprefix }

$solution = (Invoke-Dataverse GET "solutions?`$select=solutionid&`$filter=uniquename eq '$SolutionName'").value | Select-Object -First 1
if (-not $solution -and $publisher -and $PSCmdlet.ShouldProcess($SolutionName, 'Create solution')) {
    Invoke-Dataverse POST 'solutions' @{
        uniquename               = $SolutionName
        friendlyname             = 'Hardware CMDB'
        version                  = '1.0.0.0'
        'publisherid@odata.bind' = "/publishers($($publisher.publisherid))"
    } | Out-Null
    Write-Host "Created solution '$SolutionName'"
}

# --- Column definitions --------------------------------------------------------
function New-ColumnDefinition([object] $Column) {
    $base = @{
        SchemaName    = Get-SchemaName $Column.name
        DisplayName   = New-Label $Column.name
        RequiredLevel = @{ Value = 'None' }
    }
    switch ($Column.type) {
        'Text' {
            $base + @{ '@odata.type' = 'Microsoft.Dynamics.CRM.StringAttributeMetadata'; MaxLength = 200; FormatName = @{ Value = 'Text' } }
        }
        'Autonumber' {
            $base + @{ '@odata.type' = 'Microsoft.Dynamics.CRM.StringAttributeMetadata'; MaxLength = 100; FormatName = @{ Value = 'Text' }; AutoNumberFormat = $Column.format }
        }
        'Multiline' {
            $base + @{ '@odata.type' = 'Microsoft.Dynamics.CRM.MemoAttributeMetadata'; MaxLength = 4000; Format = 'TextArea' }
        }
        'WholeNumber' {
            $base + @{ '@odata.type' = 'Microsoft.Dynamics.CRM.IntegerAttributeMetadata'; Format = 'None'; MinValue = -2147483648; MaxValue = 2147483647 }
        }
        'Currency' {
            $base + @{ '@odata.type' = 'Microsoft.Dynamics.CRM.MoneyAttributeMetadata'; PrecisionSource = 2; MinValue = 0; MaxValue = 1000000000 }
        }
        'DateOnly' {
            $base + @{ '@odata.type' = 'Microsoft.Dynamics.CRM.DateTimeAttributeMetadata'; Format = 'DateOnly'; DateTimeBehavior = @{ Value = 'DateOnly' } }
        }
        'DateTime' {
            $base + @{ '@odata.type' = 'Microsoft.Dynamics.CRM.DateTimeAttributeMetadata'; Format = 'DateAndTime'; DateTimeBehavior = @{ Value = 'UserLocal' } }
        }
        'Choice' {
            $labels  = @(Get-OptionList $Column)
            $options = for ($i = 0; $i -lt $labels.Count; $i++) {
                @{ Value = $OptionValuePrefix * 10000 + $i; Label = New-Label $labels[$i] }
            }
            $definition = $base + @{
                '@odata.type' = 'Microsoft.Dynamics.CRM.PicklistAttributeMetadata'
                OptionSet     = @{
                    '@odata.type' = 'Microsoft.Dynamics.CRM.OptionSetMetadata'
                    IsGlobal      = $false
                    OptionSetType = 'Picklist'
                    Options       = @($options)
                }
            }
            if ($Column.default) {
                $definition.DefaultFormValue = $OptionValuePrefix * 10000 + [array]::IndexOf($labels, $Column.default)
            }
            $definition
        }
        default { throw "Unknown column type '$($Column.type)' for '$($Column.name)'" }
    }
}

# Adds options typed on the command line to a choice column that already exists
function Add-MissingOptions([string] $Table, [object] $Column) {
    $attribute = Get-LogicalName $Column.name
    $existing  = Invoke-Dataverse GET "EntityDefinitions(LogicalName='$Table')/Attributes(LogicalName='$attribute')/Microsoft.Dynamics.CRM.PicklistAttributeMetadata?`$select=LogicalName&`$expand=OptionSet(`$select=Options)"
    $labels    = @($existing.OptionSet.Options | ForEach-Object { $_.Label.UserLocalizedLabel.Label })
    $values    = @($existing.OptionSet.Options | ForEach-Object { $_.Value })
    $next      = if ($values) { ($values | Measure-Object -Maximum).Maximum + 1 } else { $OptionValuePrefix * 10000 }
    foreach ($label in Get-OptionList $Column) {
        if ($label -in $labels) { continue }
        if ($PSCmdlet.ShouldProcess("$Table.$attribute", "Add option '$label'")) {
            Invoke-Dataverse POST 'InsertOptionValue' @{
                EntityLogicalName    = $Table
                AttributeLogicalName = $attribute
                Value                = $next
                Label                = New-Label $label
            } | Out-Null
            Write-Host "    + option '$label' on $($Column.name)"
            $next++
        }
    }
}

# --- Tables and columns ----------------------------------------------------------
$schema = Get-Content $SchemaPath -Raw | ConvertFrom-Json
$entitySets = @{}

foreach ($table in $schema.tables) {
    $logical = Get-LogicalName $table.name
    $found   = Invoke-Dataverse GET "EntityDefinitions(LogicalName='$logical')?`$select=LogicalName,EntitySetName" -AllowNotFound

    if (-not $found -and $PSCmdlet.ShouldProcess($table.name, 'Create table')) {
        Invoke-Dataverse POST 'EntityDefinitions' @{
            '@odata.type'         = 'Microsoft.Dynamics.CRM.EntityMetadata'
            SchemaName            = Get-SchemaName $table.name
            DisplayName           = New-Label $table.name
            DisplayCollectionName = New-Label $table.plural
            Description           = New-Label $table.description
            OwnershipType         = 'UserOwned'
            IsActivity            = $false
            HasActivities         = $false
            HasNotes              = $false
            Attributes            = @(@{
                '@odata.type'     = 'Microsoft.Dynamics.CRM.StringAttributeMetadata'
                AttributeType     = 'String'
                AttributeTypeName = @{ Value = 'StringType' }
                SchemaName        = "${Prefix}_Name"
                IsPrimaryName     = $true
                RequiredLevel     = @{ Value = 'None' }
                MaxLength         = 200
                FormatName        = @{ Value = 'Text' }
                DisplayName       = New-Label 'Name'
            })
        } | Out-Null
        $found = Invoke-Dataverse GET "EntityDefinitions(LogicalName='$logical')?`$select=LogicalName,EntitySetName"
        Write-Host "Created table '$($table.name)'"
    } elseif ($found) {
        Write-Host "Table '$($table.name)' already exists"
    }
    if (-not $found) { continue }    # -WhatIf on a new table: nothing more to check
    $entitySets[$table.name] = $found.EntitySetName

    foreach ($column in $table.columns) {
        $attribute = Get-LogicalName $column.name
        $exists = Invoke-Dataverse GET "EntityDefinitions(LogicalName='$logical')/Attributes(LogicalName='$attribute')?`$select=LogicalName" -AllowNotFound
        if ($exists) {
            if ($column.type -eq 'Choice') { Add-MissingOptions $logical $column }
            continue
        }
        if (-not $PSCmdlet.ShouldProcess("$($table.name).$($column.name)", "Create $($column.type) column")) { continue }

        if ($column.type -eq 'Lookup') {
            $target = Get-LogicalName $column.target
            Invoke-Dataverse POST 'RelationshipDefinitions' @{
                '@odata.type'        = 'Microsoft.Dynamics.CRM.OneToManyRelationshipMetadata'
                SchemaName           = "${Prefix}_" + ($column.target -replace '\W', '').ToLower() + '_' + ($table.name -replace '\W', '').ToLower()
                ReferencedEntity     = $target
                ReferencedAttribute  = "${target}id"
                ReferencingEntity    = $logical
                CascadeConfiguration = @{
                    Assign = 'NoCascade'; Delete = 'RemoveLink'; Merge = 'NoCascade'
                    Reparent = 'NoCascade'; Share = 'NoCascade'; Unshare = 'NoCascade'
                }
                Lookup               = @{
                    '@odata.type'     = 'Microsoft.Dynamics.CRM.LookupAttributeMetadata'
                    AttributeType     = 'Lookup'
                    AttributeTypeName = @{ Value = 'LookupType' }
                    SchemaName        = Get-SchemaName $column.name
                    DisplayName       = New-Label $column.name
                    RequiredLevel     = @{ Value = 'None' }
                }
            } | Out-Null
        } else {
            Invoke-Dataverse POST "EntityDefinitions(LogicalName='$logical')/Attributes" (New-ColumnDefinition $column) | Out-Null
        }
        Write-Host "  + $($column.name) ($($column.type))"
    }

    foreach ($key in $table.keys) {
        $keyName = "${Prefix}_" + ($key.name -replace '\W', '').ToLower() + 'key'
        $keys = (Invoke-Dataverse GET "EntityDefinitions(LogicalName='$logical')/Keys?`$select=LogicalName").value
        if ($keys.LogicalName -contains $keyName) { continue }
        if ($PSCmdlet.ShouldProcess("$($table.name)", "Create key '$($key.name)'")) {
            Invoke-Dataverse POST "EntityDefinitions(LogicalName='$logical')/Keys" @{
                SchemaName    = $keyName
                DisplayName   = New-Label $key.name
                KeyAttributes = @($key.columns | ForEach-Object { if ($_ -eq 'Name') { "${Prefix}_name" } else { Get-LogicalName $_ } })
            } | Out-Null
            Write-Host "  + key '$($key.name)' (Dataverse builds it in the background; it can take a few minutes)"
        }
    }
}

if ($PSCmdlet.ShouldProcess($EnvironmentUrl, 'Publish customizations')) {
    Invoke-Dataverse POST 'PublishAllXml' @{} | Out-Null
    Write-Host 'Published customizations'
}

# --- Rows -----------------------------------------------------------------------
function Add-RowIfMissing([string] $Table, [hashtable] $Row) {
    $set = $entitySets[$Table]
    if (-not $set) { return }
    $name = $Row.Name -replace "'", "''"
    $existing = (Invoke-Dataverse GET "$set`?`$select=${Prefix}_name&`$filter=${Prefix}_name eq '$name'").value
    if ($existing) { return }
    if ($PSCmdlet.ShouldProcess("$Table '$($Row.Name)'", 'Add row')) {
        $body = @{}
        foreach ($field in $Row.Keys) {
            $value = $Row[$field]
            if ($null -ne $value -and "$value" -ne '') { $body[(Get-LogicalName $field)] = $value }
        }
        Invoke-Dataverse POST $set $body | Out-Null
        Write-Host "  + $Table row '$($Row.Name)'"
    }
}

foreach ($table in $schema.tables | Where-Object rows) {
    foreach ($row in $table.rows) {
        $hash = @{}
        $row.PSObject.Properties | ForEach-Object { $hash[$_.Name] = $_.Value }
        Add-RowIfMissing $table.name $hash
    }
}

if ($MappingsWorkbook) {
    if (-not (Get-Module -ListAvailable -Name ImportExcel)) { Install-Module ImportExcel -Scope CurrentUser -Force }
    Import-Module ImportExcel
    $typeInfo = Import-Excel -Path $MappingsWorkbook -WorksheetName TypeInfo | Where-Object { $_.'Standard type' }
    Write-Host "Device Type: $(@($typeInfo).Count) rows in the mapping workbook"
    foreach ($type in $typeInfo) {
        $years = if ("$($type.'Refresh years')" -match '^\d+$') { [int]$type.'Refresh years' } else { $null }
        Add-RowIfMissing 'Device Type' @{
            Name             = "$($type.'Standard type')".Trim()
            Abbreviation     = "$($type.Abbreviation)".Trim()
            'Refresh years'  = $years
        }
    }
}

Write-Host ''
Write-Host 'Done. Still to do by hand:'
Write-Host '  - Table permissions (guide Part 4.7, or security roles in full Dataverse).'
Write-Host "  - If CI number shouldn't be Autonumber, change it in the table designer."
Write-Host "  - Logical names use the prefix '$Prefix'. Where the guide shows cr8a1_, use ${Prefix}_ instead."
