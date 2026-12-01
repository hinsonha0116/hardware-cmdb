<#
.SYNOPSIS
    Creates the Teams channel and the restricted SharePoint library for the CMDB
    (build guide Parts 1.2 and 3.1-3.2).

.DESCRIPTION
    In the team's SharePoint site:
      - adds a standard "CMDB" channel to the team (skipped with -SkipChannel)
      - creates the "CMDB Sources" document library with its own permissions:
        inheritance broken, the team's Members and Visitors removed, the site
        owners kept, and only the people in -CmdbEditors given Contribute
      - creates a folder for each name in -SourceFolders, plus "CMDB Mappings"
        and "CMDB Exports"
      - uploads the mapping workbook if -MappingsWorkbook is given
        (make it with New-CmdbMappingsWorkbook.ps1)

    Safe to run again: anything that already exists is left alone, and new
    editors or folders are added.

    Requires PowerShell 7.4+, PnP.PowerShell 3.x and an Entra ID app
    registration for PnP with SharePoint AllSites.FullControl and Microsoft
    Graph Group.ReadWrite.All / Channel.Create delegated permissions
    (https://pnp.github.io/powershell/articles/registerapplication.html).
    You must be an owner of the team.

    Nothing about the data goes in this script. Pass the real source folder
    names on the command line; don't save them in the repository.

.EXAMPLE
    ./Provision-CmdbSharePoint.ps1 -SiteUrl https://contoso.sharepoint.com/sites/ConfigurationManagement `
        -ClientId 00000000-0000-0000-0000-000000000000 `
        -TeamName "Configuration Management" `
        -SourceFolders "Source A","Source B" `
        -CmdbEditors alex@contoso.com,sam@contoso.com `
        -MappingsWorkbook "$HOME\Documents\CMDB Mappings.xlsx"

.EXAMPLE
    # See what it would do without changing anything
    ./Provision-CmdbSharePoint.ps1 -SiteUrl ... -ClientId ... -TeamName ... -WhatIf
#>
#Requires -Version 7.4
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [string]   $SiteUrl,
    [Parameter(Mandatory)] [string]   $ClientId,
    [Parameter(Mandatory)] [string]   $TeamName,
    [string]   $ChannelName   = 'CMDB',
    [string]   $LibraryTitle  = 'CMDB Sources',
    [string]   $LibraryUrl    = 'CMDBSources',
    [string[]] $SourceFolders = @(),
    [string[]] $CmdbEditors   = @(),
    [string]   $MappingsWorkbook,
    [ValidateSet('Commercial', 'GCC', 'GCCHigh', 'DoD')]
    [string]   $Cloud = 'Commercial',
    [switch]   $SkipChannel
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Module -ListAvailable -Name PnP.PowerShell)) {
    Install-Module PnP.PowerShell -Scope CurrentUser -Force
}

$azureEnvironment = @{
    Commercial = 'Production'
    GCC        = 'Production'        # GCC Moderate uses the commercial endpoints
    GCCHigh    = 'USGovernmentHigh'
    DoD        = 'USGovernmentDoD'
}[$Cloud]

Connect-PnPOnline -Url $SiteUrl -ClientId $ClientId -Interactive -AzureEnvironment $azureEnvironment

# --- 1. CMDB channel (Part 1.2) ---------------------------------------------
if (-not $SkipChannel) {
    $team = Get-PnPTeamsTeam -Identity $TeamName
    if (-not $team) { throw "Team '$TeamName' not found, or you can't see it." }

    $channel = Get-PnPTeamsChannel -Team $team.GroupId -ErrorAction SilentlyContinue |
        Where-Object DisplayName -eq $ChannelName
    if ($channel) {
        Write-Host "Channel '$ChannelName' already exists"
    } elseif ($PSCmdlet.ShouldProcess("$TeamName", "Add standard channel '$ChannelName'")) {
        Add-PnPTeamsChannel -Team $team.GroupId -DisplayName $ChannelName `
            -Description 'Hardware CMDB app, load alerts and exports' | Out-Null
        Write-Host "Created channel '$ChannelName'"
    }
}

# --- 2. Restricted library (Part 3.1 step 4) ---------------------------------
$library = Get-PnPList -Identity $LibraryTitle -ErrorAction SilentlyContinue
if (-not $library -and $PSCmdlet.ShouldProcess($SiteUrl, "Create library '$LibraryTitle'")) {
    $library = New-PnPList -Title $LibraryTitle -Url $LibraryUrl -Template DocumentLibrary
    Write-Host "Created library '$LibraryTitle'"
} elseif ($library) {
    Write-Host "Library '$LibraryTitle' already exists"
}

if ($library) {
    $library = Get-PnPList -Identity $LibraryTitle -Includes HasUniqueRoleAssignments, RootFolder
    if (-not $library.HasUniqueRoleAssignments -and
        $PSCmdlet.ShouldProcess($LibraryTitle, 'Stop inheriting permissions; keep only the site owners')) {
        # Not copying the site's permissions drops the team's Members and Visitors
        # groups in one go; the owners group is then added back.
        Set-PnPList -Identity $LibraryTitle -BreakRoleInheritance -CopyRoleAssignments:$false
        Set-PnPListPermission -Identity $LibraryTitle -Group (Get-PnPGroup -AssociatedOwnerGroup) -AddRole 'Full Control'
        Write-Host "Library permissions are now separate from the team's: owners only"
    }

    foreach ($editor in $CmdbEditors) {
        if ($PSCmdlet.ShouldProcess($LibraryTitle, "Give $editor Contribute")) {
            Set-PnPListPermission -Identity $LibraryTitle -User $editor -AddRole 'Contribute'
            Write-Host "  + $editor (Contribute)"
        }
    }

    # --- 3. Folders (Parts 3.1, 3.2 and 8.2) ---------------------------------
    $libraryPath = $library.RootFolder.ServerRelativeUrl.Substring((Get-PnPWeb).ServerRelativeUrl.TrimEnd('/').Length).TrimStart('/')
    foreach ($folder in @($SourceFolders) + 'CMDB Mappings', 'CMDB Exports') {
        if ($PSCmdlet.ShouldProcess("$LibraryTitle/$folder", 'Create folder if missing')) {
            Resolve-PnPFolder -SiteRelativePath "$libraryPath/$folder" | Out-Null
            Write-Host "  folder: $folder"
        }
    }

    # --- 4. Mapping workbook (Part 3.2) ---------------------------------------
    if ($MappingsWorkbook) {
        if (-not (Test-Path $MappingsWorkbook)) { throw "Mapping workbook not found: $MappingsWorkbook" }
        if ($PSCmdlet.ShouldProcess("$LibraryTitle/CMDB Mappings", "Upload $(Split-Path $MappingsWorkbook -Leaf)")) {
            Add-PnPFile -Path $MappingsWorkbook -Folder "$libraryPath/CMDB Mappings" | Out-Null
            Write-Host "Uploaded the mapping workbook"
        }
    }
}

Write-Host ''
Write-Host 'Done. Still to do by hand:'
Write-Host "  - Move the source exports into the '$LibraryTitle' folders (not into the team's Documents library)."
Write-Host "  - Check the library's permissions page: only owners and the CMDB editors should be listed."
Write-Host "  - Use this site address in the Dataflow (guide Part 5A.2): $SiteUrl"
