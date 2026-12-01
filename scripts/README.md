# Provisioning scripts

These scripts do the setup work in the build guide that's the same every time: the channel, the restricted library and its folders, the mapping workbook, and the tables. The parts that need judgement are still done by hand: the Power Query, data cleanup, the app and the flows.

| Script | Replaces in the guide | Time saved (rough) |
|---|---|---|
| [Provision-CmdbSharePoint.ps1](Provision-CmdbSharePoint.ps1) | 1.2 CMDB channel; 3.1 step 4 restricted library, permissions, folders; 3.2 upload | 30–45 min |
| [New-CmdbMappingsWorkbook.ps1](New-CmdbMappingsWorkbook.ps1) | 3.2 steps 2–3: the workbook with its four named tables (empty) | 15 min |
| [Provision-CmdbTables.ps1](Provision-CmdbTables.ps1) + [cmdb-schema.json](cmdb-schema.json) | 4.2–4.6: five tables, 54 columns, choices, lookups and keys; the Setting rows; 6.1 Device Type rows | 2–3 hours, and no typos in display names |

All three are safe to run again and accept `-WhatIf` (except the workbook script, which refuses to overwrite without `-Force`). They need PowerShell 7.4 or later: install it with `winget install Microsoft.PowerShell`, then run them from `pwsh`, not Windows PowerShell 5.1.

## Before you start: Dataverse for Teams is being retired

Microsoft has deprecated Dataverse for Teams:

| Date | What happens |
|---|---|
| 15 Nov 2026 | No new Dataverse for Teams environments can be created. Existing ones, like the Configuration Management team's, keep working |
| 15 Sep 2027 | Environments that haven't been upgraded to full Dataverse are suspended |
| 30 Oct 2027 | They're decommissioned, with their apps, flows and data |

So a CMDB built in the team's Teams environment must be upgraded to full Dataverse (by a tenant admin, in the Power Platform admin center) before September 2027, or exported as a solution and imported into a full environment. The upgrade needs enough Dataverse capacity in the tenant, and users of the upgraded environment will usually need premium Power Apps licences. Settle that with the admins and whoever pays for licences **before** loading data. See the plan's section 16.

## Which environment the tables script can reach

Microsoft provides **no API access** to Dataverse for Teams environments: only apps and flows inside Teams can reach them. `Provision-CmdbTables.ps1` uses the Dataverse Web API, so:

- **Full Dataverse environment** (including a Teams environment after it's upgraded): run it.
- **Dataverse for Teams environment:** it will normally be refused (401/403). Build the tables by hand from Part 4 instead. Don't try to get around the refusal.

A third route is to run it against a full Dataverse environment, export the `HardwareCMDB` solution it creates, and import that into the team's environment (Power Apps in Teams › **Build** › the team › **See all** › **Import**, where offered). Test it on a scratch team first: Teams environments only accept some solution components.

## Run order

```powershell
# 1. Empty mapping workbook. Fill it from the old workbook, then upload it in step 2.
#    It holds CMDB data once filled: keep it out of this repo and out of synced personal folders.
./New-CmdbMappingsWorkbook.ps1 -Path "$HOME\Documents\CMDB Mappings.xlsx"

# 2. Channel, restricted library, folders, upload. You must be a team owner.
./Provision-CmdbSharePoint.ps1 -SiteUrl <team site address> -ClientId <PnP app id> `
    -TeamName "Configuration Management" `
    -SourceFolders <source folder names> -CmdbEditors <UPNs> `
    -MappingsWorkbook "$HOME\Documents\CMDB Mappings.xlsx"

# 3. Tables (full Dataverse only, see above). Try it with -WhatIf first.
./Provision-CmdbTables.ps1 -EnvironmentUrl <environment URL> `
    -ProjectNames <project names> `
    -MappingsWorkbook "$HOME\Documents\CMDB Mappings.xlsx"
```

Add `-Cloud GCC`, `-Cloud GCCHigh` or `-Cloud DoD` to steps 2 and 3 if the tenant is in a US government cloud.

**Type project names, source folder names and people on the command line.** Don't save them in these scripts or in `cmdb-schema.json`: this repository has a GitHub remote, and those values come from the CUI workbook.

## Notes

- **Names.** Display names match the guide exactly, so the app formulas work unchanged. Logical names are the prefix (default `cmdb`) plus the display name with spaces and punctuation removed: `Contract (source)` becomes `cmdb_contractsource`. Where the guide shows `cr8a1_`, use your prefix.
- **CI number** is created as Autonumber (`HW-{SEQNUM:6}`). If you want the app to number CIs instead (Part 7.6), change its type in the designer.
- **Choices.** `-OperationalStatuses` defaults to Ordered, Received, In Build, In Stock and In Use. Pass the full list to add the rest. Running again with more `-ProjectNames` or statuses adds the new options and keeps the old ones.
- **Not automated:** table permissions (4.7), the dataflow or Excel import (Part 5), cleanup (Part 6.2–6.5) and the flows (Part 8). The app's screens are in [../app](../app/README.md), ready to paste.
- **Tested** for syntax, and the table definitions were generated offline. The scripts haven't yet been run against a real tenant, so do the first run with `-WhatIf`, then against a test team or environment.
