# Hardware CMDB (Dataverse)

Moving the hardware CMDB out of an Excel workbook (Power Query and macros) and into Dataverse for Teams: tables in the CM team's environment, a canvas app published as a Teams tab, and Power Automate flows for the jobs the macros did. No premium licences needed; the plan also covers upgrading to full Dataverse later.

## Contents

| File | Purpose |
|---|---|
| [CMDB-Migration-Plan.md](CMDB-Migration-Plan.md) | The full plan: checks and proof tests before starting, workbook fixes, tables and column ownership, loading (Dataflow or Excel import), first load, data cleanup, canvas app, flows, reports, relationships, parallel run and cutover, macro-by-macro mapping, timeline, risks and upgrading to full Dataverse |
| [CMDB-Build-Guide.md](CMDB-Build-Guide.md) | Click-by-click build for someone new to Power Apps: team and environment, tests, mapping file, tables, loading the data, the canvas app with every formula, flows, publishing, testing, cutover and troubleshooting |
| [CMDB-Scripted-Build-Guide.md](CMDB-Scripted-Build-Guide.md) | The shorter route through the build guide for Dataverse for Teams: PC setup, the SharePoint and mapping scripts, pasting the app screens, and which parts of the main guide are still done by hand |
| [app/](app/README.md) | The five app screens as Power Apps YAML, with every control and formula, to paste into Studio instead of building Part 7 by hand |
| [scripts/](scripts/README.md) | PowerShell that does the repeatable setup: the CMDB channel, the restricted library and folders, an empty mapping workbook, and the tables, columns, choices and keys (full Dataverse only). Also the Dataverse for Teams retirement dates |

## Handling

The source workbook holds CUI. Nothing from it goes in this repository: no asset records, counts, program or system names, or file names. Keep exports, mapping sheets and anything else built from the data in the restricted SharePoint library, not here.
