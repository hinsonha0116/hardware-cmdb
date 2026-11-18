# Hardware CMDB (Dataverse)

Moving the hardware CMDB out of an Excel workbook (Power Query and macros) and into a Dataverse model-driven app, with a scheduled Dataflow that refreshes it from the source exports. Once it's live, change requests in the Change Request Portal can link to the CIs they affect.

## Contents

| File | Purpose |
|---|---|
| [CMDB-Migration-Plan.md](CMDB-Migration-Plan.md) | The full plan: checks before starting, workbook fixes, tables and column ownership, Dataflow, first load, data cleanup, app, flows, reports, relationships, parallel run and cutover, macro-by-macro mapping, timeline and risks |

## Handling

The source workbook holds CUI. Nothing from it goes in this repository: no asset records, counts, program or system names, or file names. Keep exports, mapping sheets and anything else built from the data in the restricted SharePoint library, not here.
