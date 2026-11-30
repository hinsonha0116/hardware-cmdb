# CMDB migration plan: Excel workbook to Dataverse for Teams

*Written 18 Nov 2026 from a review of the hardware CMDB workbook. Rewritten the same day for Dataverse for Teams; the full-Dataverse version is in this repository's history.*

The hardware CMDB lives in an Excel workbook today. Power Query merges six source folders into one asset list, and macros standardise it, add lifecycle values and build reports. This plan moves it into **Dataverse for Teams**: tables in a Teams environment, a canvas app published as a tab in a **CMDB** channel of the Configuration Management team (the team that has Dataverse for Teams), and Power Automate flows for the jobs the macros did.

Dataverse for Teams comes with your Microsoft 365 licences, so nobody needs a premium Power Apps licence. In return, the app and data only open inside Teams, there's no model-driven app, and a few features may be missing. Section 1.3 lists four 30-minute tests that settle which parts of this plan you'll use.

**Estimate:** about 6–9 weeks of work for one person, plus 2 weeks running Excel and Dataverse side by side. The range depends on the section 1.3 tests.

> **Naming:** *property account* means the workbook's account column, and *Sources A–F* are the six source folders (section 4).
>
> **Handling:** the source workbook holds CUI. This plan is written to contain none of it: no asset data, counts, program names, system names or file names. Where you need those, they're in the workbook itself. Check against your marking guidance before sharing.

## Contents

1. [Before you start](#1-before-you-start)
2. [Fix or freeze the workbook](#2-fix-or-freeze-the-workbook)
3. [Data model](#3-data-model)
4. [Move the source files to SharePoint](#4-move-the-source-files-to-sharepoint)
5. [Loading the data](#5-loading-the-data)
6. [First load](#6-first-load)
7. [Data cleanup](#7-data-cleanup)
8. [Canvas app in Teams](#8-canvas-app-in-teams)
9. [Flows](#9-flows)
10. [Reports and dashboards](#10-reports-and-dashboards)
11. [Relationships and the change portal (phase 2)](#11-relationships-and-the-change-portal-phase-2)
12. [Parallel run and cutover](#12-parallel-run-and-cutover)
13. [Macro-by-macro mapping](#13-macro-by-macro-mapping)
14. [Timeline](#14-timeline)
15. [Risks](#15-risks)
16. [Upgrading to full Dataverse later](#16-upgrading-to-full-dataverse-later)

---

## 1. Before you start

### 1.1 Checks

| # | Check | Who | Why |
|---|---|---|---|
| 1 | Power Apps in Teams is approved for CUI in your tenant | Tenant admin / security | The data is CUI. A Teams environment stays in your tenant, but confirm it's covered by your approvals |
| 2 | Everyone in the Configuration Management team may see the CMDB; owners are few; guests are blocked from CMDB tables (3.5) | CM lead | In Dataverse for Teams, team membership *is* the access control. The database belongs to the whole team, not to a channel, so every member can open the data |
| 3 | Your tenant's **inactivity and deletion rules** for Teams environments are known | Tenant admin | Teams environments can be disabled after long inactivity, and **deleting the team deletes the environment and all its data** |
| 4 | A named owner decides each mapping: device types, manufacturers, locations, property accounts | CM lead | Section 7 can't finish without these decisions |

### 1.2 Set up the environment

1. In Teams, open the **Power Apps** app (left bar, or **Apps** › search "Power Apps").
2. In the Configuration Management team, add a **standard** channel called `CMDB` (team **…** › **Add channel**). It holds the app tab and flow messages; it doesn't restrict access.
3. **Build** tab › **Configuration Management**. If you see **See all**, the environment already exists. If you see **Create**, click it to create the environment (a few minutes), then cancel the "create your first app" prompt.

Teams environments don't have separate Dev and Prod. If you want somewhere to experiment, a small private team called **CMDB Sandbox** gets its own environment, if your tenant allows another Teams environment.

### 1.3 Proof tests

Do these in the sandbox (or the real team) before building anything else. Each one has a fallback, so a failure changes the plan but doesn't stop it.

| # | Test | How | If it works | If it doesn't |
|---|---|---|---|---|
| T1 | **Dataflows** | **Build** › **See all** › look for **Dataflows**. Create one that reads a test file from the SharePoint source library and loads it into a test table. Then look for a **refresh schedule** | Section 5, plan A: a scheduled Dataflow | Section 5, plan B: Excel stays the merge engine and you import the result |
| T2 | **Upsert on a key** | On a test table, add a **key** (table › **Keys** › **New key**) on a text column. Load the same rows twice with the Dataflow or **Import** › **Import data**, matching on the key | Each load updates rows instead of duplicating them | Load into an empty table each time, then delete the old rows in a flow (5.4) |
| T3 | **Formula columns** | Add a column of type **Formula** with `Year(UTCToday()) - 'Manufacture year'` | Section 3.2 as written | The app calculates these values on screen (8.6) |
| T4 | **Power BI** | Power BI Desktop › **Get data** › **Dataverse**, sign in, and look for the team's environment | Section 10, plan A: Power BI | Section 10, plan B: a dashboard screen in the app plus CSV exports |

Also check whether you can add an **Autonumber** column. If not, the app assigns CI numbers (3.2).

Write the results at the top of this file before you start section 3.

---

## 2. Fix or freeze the workbook

The workbook keeps running until cutover, so it needs to be trustworthy during the parallel run. The review found these bugs:

| Bug | Where | Effect today |
|---|---|---|
| **A. CI numbers are random** | `SYNC` › `DuplicateTableAndStandardize`, the `GetRandomAlphanumeric` loop | Every sync gives every asset a new `HW-XXX-?????` number. No asset in **Previous Master** kept its number, so the Decommission Log and anything else that quotes a CI number goes stale |
| **B. Registry values never applied** | Same macro. The CI number is written into `lookupKey`, which is then used to look up the Registries table (keyed by serial) | Warranty, End of Life, End of Support, Operational Status, Classification, Project, CLIN and Contract overrides never reach Asset Master. Every registry row is marked *Missing from Scan (Retired?)* |
| **C. Archive reads the wrong column** | `arciveretiredassets` › `ArchiveDecommissionedAssets` checks column 9 (Project ID) and copies column 8 into Remarks | It never archives anything. **Fixing only the column would archive every asset, because of bug B** |
| **D. Project from source name never set** | Same sync macro. It looks for a `Source` / `Source.Name` column that Asset Master doesn't have | The fallback that sets the project from the source file name never fires, so the project filter buttons show nothing |
| **E. Activity log never runs** | `Activtylog` module | `Workbook_Open` and `Workbook_BeforeSave` only fire from **ThisWorkbook**, and there's no **ActivityLog** sheet |

Do one of these:

- **Fix A and B** (recommended if the parallel run is more than a few weeks away). Use a separate variable for the CI number, build it from the serial as **Previous Master** did (`HW-` + abbreviation + last 5 of serial), then fix C.
- **Freeze.** Stop running **Sync & Standardize** and **Archive**. Treat the Registries table as the master copy of the override values until the first load (section 6).

**About CI numbers.** The current numbers mean nothing, because they change on every sync. Dataverse gives every CI a new, permanent number on first load, so you don't need an old-to-new mapping. Previous Master's `HW-<type>-<last 5 of serial>` style can be kept as a **Legacy CI number** column if people know assets by it.

---

## 3. Data model

Create the tables in the Power Apps app in Teams: **Build** › your team › **See all** › **Tables** › **New table**. The design is the same as it would be in full Dataverse, so an upgrade later (section 16) keeps everything.

### 3.1 Reference tables

| Table | Columns | Replaces | Seed from |
|---|---|---|---|
| **Device Type** | Name (standard type), Abbreviation (3 letters), Refresh years (whole number) | Standard types in `Typetable` + `tbl_Refresh_Rates` | `Calculations` cols F–H and `Pivot_Worker` `tbl_Refresh_Rates` |
| **Device Type Alias** | Raw value (text, key), Device Type (lookup) | Raw → standard mapping in `Typetable` | `Calculations` cols E and G |
| **Manufacturer** | Name | Standard names in `manufacturetable` | `Calculations` col K (distinct) |
| **Manufacturer Alias** | Raw value (text, key), Manufacturer (lookup) | `manufacturetable` | `Calculations` cols J–K |
| **Location** | Site, Building, Name = "Site, Bldg N" | Free-text Site / Building | Built during cleanup (section 7) |
| **Property Account** | Code, Description, Account owner (text or email) | Free-text property account | Distinct valid codes from Asset Master |
| **Project** | Name, Description | Free-text Project ID | The project names behind the workbook's project filter buttons, plus values in the Registries table |
| **Setting** | Name, Value | Constants buried in the macros | Renewal factor `1.1`, inventory amber/red days `335` / `365`, inventory due days `275`, missing grace days `7` |

Give each Device Type a real abbreviation. Some types map to `?` today, which produces CI numbers like `HW-?-…`.

### 3.2 Configuration Item table

One row per asset. **Owner** says who sets the value:

- **Load:** written by the Dataflow or import (section 5). Read-only in the app; edits would be overwritten.
- **Manual:** typed by people in the app, never touched by the load.
- **Formula:** calculated (by a formula column if T3 passed, otherwise by the app, 8.6).

| Workbook column | Dataverse column | Type | Owner | Notes |
|---|---|---|---|---|
| CI No. | **CI number** | Autonumber `HW-{SEQNUM:6}` | System | If Autonumber isn't available: a text column the app fills on create (8.4). Permanent either way. Add **Legacy CI number** (text) if needed |
| — | **Name** (primary) | Text | Load | Device name if there is one, otherwise the serial number |
| — | **Match key** | Text, **key** | Load | Serial number with spaces removed, upper case. For virtual machines (type VM or serial "virtual"), the device name. Same rule as the macro |
| Asset ID | Asset ID | Text | Load | |
| Device Name | Device name | Text | Load | |
| Serial Number | Serial number | Text | Load | |
| Type | Device type | Lookup › Device Type | Load | Through Device Type Alias |
| Manufacturer | Manufacturer | Lookup › Manufacturer | Load | Through Manufacturer Alias |
| Model | Model | Text | Load | |
| Part No | Part number | Text | Load | |
| Site, Building | Location | Lookup › Location | Load | Through the location mapping (section 7) |
| Room | Room | Text | Load | |
| Rack | Rack | Text | Load | |
| Position / Elevation | Rack position | Text | Manual | Empty in every row today |
| Property account | Property account | Lookup › Property Account | Load | Some rows hold a location instead of an account (section 7) |
| Mfr Yr | Manufacture year | Whole number | Load | |
| Date Acquired | Date acquired | Date only | Load | |
| Cage | CAGE code | Text | Load | |
| CLIN | CLIN | Text | Manual | |
| Contract No | Contract (source) / Contract (override) / **Contract** | Text, text, formula | Load / Manual / Formula | See 3.3 |
| Wty Exp | Warranty end (source) / (override) / **Warranty end** | Date, date, formula | Load / Manual / Formula | See 3.3 |
| Wty Remaining | Warranty days left | Whole number | Formula | `DateDiff(UTCToday(), 'Warranty end')`. Blank if no date |
| Asset Age | Asset age (years) | Whole number | Formula | `Year(UTCToday()) - 'Manufacture year'` |
| Acq Cost | Acquisition cost | Currency | Load | Blank for virtual machines |
| Est Renewal Cost | Estimated renewal cost | Currency | Formula | `'Acquisition cost' * 1.1` |
| Funding Code | Funding code | Text | Load | |
| IP Address | IP address | Text | Load | |
| MAC Address | MAC address | Text | Load | |
| Last Inventory | Last inventory | Date only | Load | |
| Inv Status | Inventory status | Text | Formula | Green 0–335 days, amber 336–365, red otherwise or blank |
| EOL / Refresh | Refresh years | Whole number | Formula | From the Device Type lookup |
| — | Refresh year | Whole number | Formula | `'Manufacture year' + 'Refresh years'` |
| Refresh Status | Refresh status | Text | Formula | Due (age ≥ refresh years), OK, or Unknown |
| End of Life | End of life (source) / (override) / **End of life** | Date ×2, formula | Load / Manual / Formula | See 3.3 |
| End of Support | End of support (source) / (override) / **End of support** | Date ×2, formula | Load / Manual / Formula | See 3.3 |
| Operational Status | Operational status | Choice | Manual | Ordered, Received, In Build, In Stock, In Use, and the rest of the list on `Pivot_Worker` |
| Classification System | Classification system | Choice or text | Manual | |
| Project ID | Project | Lookup › Project | Manual | Set on first load from the source file name (the sync macro's rule), then edited by people |
| — | Directorate | Text | Manual | Only in the Registries table today |
| Last User | Last user | Text | Load | Already cleaned by the query |
| — | Sources | Text | Load | Which of Sources A–F the asset appeared in, for example `A, B, D` |
| — | Last seen in sources | Date only | Load | Set to the load date on every load. Drives the missing check in section 9 |
| Active Status (registry) | Record status | Choice | Flow / Manual | Active, Missing from sources, Retired |

**If formula columns aren't available (T3),** create the formula rows above as plain columns anyway only where you need to filter or sort on them, and let the app calculate the rest for display. The views in 8.3 filter on the underlying dates, so they work either way.

### 3.3 Why some columns are split into source and override

The Registries table overrides values that also come from sources: warranty end, End of Life, End of Support and contract. If the load wrote straight into one column, every refresh would wipe people's corrections. So each has a **(source)** column written by the load, an **(override)** column typed by people, and a plain column that shows `Coalesce(override, source)`. Without formula columns (T3), the app shows the coalesced value and filters use both columns.

### 3.4 Decommission Log and History tables

**Decommission Log:** Configuration item (lookup), Date of action, Action (choice: Removed from sources, Disposed, Transferred, Returned to vendor), From, To, Reason, Remarks / ticket number, Change request (text).

**CI History:** Configuration item (lookup), Changed on (date and time), Changed by (text), Change (multi-line text). Dataverse for Teams doesn't offer the full audit log, so the app writes one History row on every save (8.4), the same pattern as the portal's History list.

### 3.5 Table permissions

For each table, open it and choose **Manage permissions**:

| Table | Members | Guests |
|---|---|---|
| Configuration Item, Decommission Log, CI History | **Collaborate** (can add and edit) | **None** |
| Reference tables (Device Type, aliases, Manufacturer, Location, Property Account, Project, Setting) | **Reference** (read-only); owners edit them | **None** |

Owners always have full access. Keep the owner list short.

---

## 4. Move the source files to SharePoint

The queries read from a folder in one person's synced OneDrive (`Folder.Files("C:\Users\…\OneDrive - …\CMDB Sources\…")`). Neither a Dataflow nor a flow can read a local path.

1. Confirm that the **CMDB Sources** folder sits in your team's SharePoint library. Your sync path suggests it does.
2. Keep the six source sub-folders and their names as they are. The workbook's queries reference them by name.

   In the rest of this plan, **Sources A–F** mean these six folders in the order the merge query (`Asset_Master_Table`) joins them. **Source F** is the hand-made sheets.
3. Restrict the library to the people working on the CMDB. The team's Documents library and channel folders are open to every team member, so use a separate library with its own permissions. These are the raw CUI exports.
4. Write down the site URL (for example `https://<your-sharepoint-host>/sites/<site>`).

---

## 5. Loading the data

Use **plan A** if T1 (Dataflows with a schedule) passed, otherwise **plan B**.

### 5.1 Plan A: scheduled Dataflow

Create it in the Power Apps app in Teams: **Build** › your team › **See all** › **Dataflows** › **New**. Name it **CMDB – Source merge**.

**Port the queries.** The M code moves across almost unchanged. For each of the six source queries:

1. Paste the query from the workbook (**Data › Queries & Connections**, right-click › **Advanced editor**).
2. Replace the `Folder.Files("C:\…\<folder>")` line with:
   ```
   Source = Table.SelectRows(
       SharePoint.Files("https://<your-sharepoint-host>/sites/<site>", [ApiVersion = 15]),
       each Text.Contains([Folder Path], "/CMDB Sources/<folder>/")
   ),
   ```
3. One source query reads a single named workbook instead of a folder. Filter on `[Name] = "<that file name>"` and use `Excel.Workbook([Content], null, true)`.
4. Bring across the **Sample File / Transform File** helpers that each folder query uses, or rebuild them with **Combine files**.

**Fix the duplicates before the merge.** The merge query joins all six sources on Serial Number. If a source has the same serial twice, the join repeats the row. Two sources do this: Source D and the hand-made sheets (Source F). At the end of those two source queries:

1. Trim and upper-case **Serial Number**.
2. Sort by **Source.Name** descending (newest file first), or by **Last Inventory** descending for Source F.
3. **Remove duplicates** on Serial Number.

Also trim and upper-case the distinct serial list in the merge query. The workbook's `Table.Distinct` treats `abc123` and `ABC123` as different.

**Keep the priority rules.** The `Master_…` custom columns in `Asset_Master_Table` decide which source wins for each field (for example, building comes from Source A, then B, then C, and so on down to F). Keep them. Then add:

1. **Match key:** `if [Master_Type] = "Virtual Machine" or Text.Lower([Serial Number]) = "virtual" then [Master_Device Name] else Text.Upper(Text.Remove([Serial Number], " "))`.
2. **Type and manufacturer:** merge with **Device Type Alias** and **Manufacturer Alias** (read them with the Dataverse connector, or keep the workbook's mapping tables as a SharePoint file).
3. **Location:** merge with the location mapping (section 7).
4. **Sources:** text listing which of the `P1…P6` joins matched.
5. **Last seen in sources:** `DateTime.Date(DateTime.LocalNow())`.
6. **Project:** the sync macro's rule that sets the project from the source file name. Keep `Source.Name` through the merge. Map it **on the first load only** (section 6), then unmap it.
7. Replace the `"-"` and `"null"` placeholders with real nulls.
8. Drop the empty placeholder columns the query adds (`Wty Remaining`, `Asset Age`, `Inv Status`, the EOL / Refresh column, `Refresh Status`, `End of Life`, `End of Support`, `Operational Status`, `Classification System`, `Project ID`, `Est Renewal Cost`). Use the names exactly as they appear in the query.

**Map and schedule.**

1. **Load to existing table** › Configuration Item, using **Match key** as the key (T2).
2. Map only the columns marked **Load** in 3.2. Leave every Manual and override column unmapped.
3. Leave **Delete rows that no longer exist** off. The flow in section 9 handles missing assets.
4. Schedule a daily refresh, plus manual refreshes when new files arrive.

### 5.2 Plan B: Excel stays the merge engine

If Dataflows aren't available, keep using the workbook's Power Query to merge the sources, and import its output table (`Asset_Master_Table`). The sync macro isn't needed: Dataverse does its job.

1. Add the steps from 5.1 to the workbook's queries: dedupe, Match key, Sources, Last seen, placeholder clean-up.
2. Save the workbook in the restricted SharePoint library.
3. On a schedule (weekly is realistic), someone opens it in Excel desktop, clicks **Refresh All**, and saves.
4. Then, in the Power Apps app in Teams: open **Configuration Item** › **Import** › **Import data**, pick the workbook, choose `Asset_Master_Table`, and map columns as in 5.1, with Match key as the key (T2).

This is a manual step, but it's one click-through a week instead of the current Refresh, Sync and Archive buttons.

**Import data** may itself use Power Query behind the scenes. If it isn't offered in your environment either, use the staging approach in 5.3 with the import done in small batches, or reconsider SharePoint lists for the CMDB.

**Why not a flow?** A Power Automate flow could read the workbook table and upsert each row, but with Microsoft 365 licences each user has a daily limit on flow actions (6,000 Power Platform requests per 24 hours at the time of writing). One action per asset per run uses most of that. Use flows for small jobs (section 9), not the full load.

### 5.3 If upsert on a key isn't available (T2 fails)

Load into an empty **CI Staging** table each time, then run a flow that updates Configuration Item rows from staging only where values changed, and clears staging. This keeps flow actions low because most rows don't change between loads. Expect about a week more work.

---

## 6. First load

1. Load the reference tables (3.1) with **Import** › **Import data** from a sheet you build from the `Calculations` and `Pivot_Worker` tables.
2. Run the load (plan A or B) once. Check that the row count equals the number of distinct serials. It's lower than Asset Master's row count because duplicates are gone.
3. **Import the overrides.** Export the Registries table (`tbl_Warranty_Registry`) to a sheet and import it into Configuration Item, matching on **Match key** (serial number, or device name for VMs):

   | Registry column | Dataverse column |
   |---|---|
   | Warranty End Date | Warranty end (override). Leave `UNVERIFIED` and `EXPIRED` blank |
   | End of Life | End of life (override) |
   | End of Support | End of support (override) |
   | Operational Status | Operational status |
   | Classification System | Classification system |
   | Project ID | Project |
   | Directorate | Directorate |
   | CLIN | CLIN |
   | Contract No | Contract (override) |

   Registry rows that don't match a CI are the real "missing from scan" candidates. Review them by hand.
4. Import `tbl_Decommission_Log` into the Decommission Log table. Rows with a placeholder serial such as `XXXXXXXXXXXX` need someone to look them up or drop them.
5. Set **Record status = Active** on every loaded CI (a filtered bulk edit in the table view, or a one-off flow).
6. If Autonumber isn't available, fill **CI number** for every row in one pass with a one-off flow or the app's admin screen (8.4).

---

## 7. Data cleanup

Run this alongside sections 5–6. Fix things in the load (Dataflow or workbook queries) or in mapping tables, **not** by editing the Excel sources, which are replaced by the next export.

| # | Problem | Size | Fix | Owner |
|---|---|---|---|---|
| 1 | Duplicate serials from Sources D and F | Several hundred extra rows | Dedupe step in 5.1 | Builder |
| 2 | **Building** mixes numbers, "BLDG", base names and full addresses | Over a hundred distinct values | A **Location mapping** sheet: raw Site + Building → Location, used by the load | CM lead |
| 3 | **Site** blank | A large share of rows | Usually follows from Building through the mapping; the rest are manual | CM lead |
| 4 | **Property account** holds a location | Several hundred rows | A fallback in the merge query's account column puts a location there. Move it to Location and leave the account blank | CM lead + property custodians |
| 5 | **Property account** blank | Several hundred rows | Data-quality view (8.3). Fix at source over time | Account owners |
| 6 | **Type = Unknown** | A few hundred rows | Add the missing raw values to Device Type Alias | CM lead |
| 7 | Types with abbreviation `?` | A few dozen CIs | Give each Device Type a real abbreviation | CM lead |
| 8 | Manufacturer variants | Dozens of standard names | Already mapped by `manufacturetable`. Add new raw values as they appear | Builder |
| 9 | Placeholders `-`, `null`, `N/A`, `UNVERIFIED` | Every column | Convert to blanks in the load | Builder |
| 10 | Rack position, CLIN | Blank in every row | Manual columns, filled as people work | — |

---

## 8. Canvas app in Teams

Create it in the Power Apps app in Teams: **Build** › your team › **New** › **App**, named **CMDB**. Choose **Use existing data** › **Configuration Items** to get a starting gallery and form, then shape it into the screens below.

### 8.1 Delegation: the rule that shapes every formula

A canvas app only pulls the first 500 rows (raise it to 2,000 in **Settings** › **General** › **Data row limit**) unless the query is **delegated** to Dataverse. The CMDB has more rows than that, so every gallery and count must use delegable functions:

- **Delegable with Dataverse:** `Filter` with `=`, `<>`, `<`, `>`, `<=`, `>=`, `&&`, `||`, `IsBlank`, `StartsWith`; `Search`; `LookUp`; `Sort` / `SortByColumns` on a column; `CountRows`, `Sum`, `Min`, `Max`, `Average` on a delegated filter.
- **Not delegable:** `in` against a list of values, `GroupBy`, `AddColumns` before filtering, `Len`, `Left`/`Mid`, calculations on columns inside a filter.

Power Apps marks non-delegable formulas with a yellow triangle. Treat every triangle as a bug.

### 8.2 Screens

| Screen | Contents | Replaces |
|---|---|---|
| **Browse** | View drop-down (8.3), search box, gallery of CIs (CI number, name, type, location, status lights), **New** button | `Asset Master` sheet and the filter buttons |
| **CI detail** | Edit form in sections: Identification, Location, Lifecycle (with an **Overrides** group), Finance, Network, Sources (read-only). Decommission and History lists for the CI. **Save** and **Retire** buttons | Editing rows in the sheet and Registries table |
| **Batch search** | Multi-line box for pasted serials, results gallery, **Export** button | `BatchFilterMasterSerialNumbers`, `FilterRegistryByBatch` |
| **Dashboard** | Totals and charts (plan B in section 10), or the embedded Power BI report (plan A) | `Dashboard`, `Pivot_Worker` |
| **Decommission log** | Gallery and form for the Decommission Log table | `Decommission_Log` sheet |
| **Settings** (owners only) | Galleries for Device Types, aliases, Manufacturers, Locations, Projects, Property Accounts, Settings | `Calculations` sheet |

Show the Settings button only to owners, for example with a Setting row listing owner emails and `Visible: User().Email in Split(LookUp(Settings, Name = "Owners").Value, ";").Value` (that `in` runs against a small local list, not the CI table, so it's fine).

### 8.3 Views

The view drop-down `drpView` holds the view names. The gallery's **Items** picks the filter for the selected view. Every branch is delegable:

```
With(
    {
        today: Today(),
        dueDays: 275,
        overdueDays: 365
    },
    Sort(
        Search(
            Switch(
                drpView.Selected.Value,
                "Active",                Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.Active),
                "Project",               Filter('Configuration Items', Project.Project = drpProject.Selected.Project),
                "Expired warranties",    Filter('Configuration Items', 'Warranty end' <= today),
                "Inventory due (90 days)", Filter('Configuration Items', IsBlank('Last inventory') || 'Last inventory' <= DateAdd(today, -dueDays, TimeUnit.Days)),
                "Inventory overdue",     Filter('Configuration Items', IsBlank('Last inventory') || 'Last inventory' <= DateAdd(today, -overdueDays, TimeUnit.Days)),
                "Refresh due",           Filter('Configuration Items', 'Refresh year' <= Year(today)),
                "Refresh in 180 days",   Filter('Configuration Items', 'Refresh year' = If(DateDiff(today, Date(Year(today), 12, 31)) <= 180, Year(today), -1)),
                "Missing from sources",  Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.'Missing from sources'),
                "No property account",   Filter('Configuration Items', IsBlank('Property account')),
                "No location",           Filter('Configuration Items', IsBlank(Location)),
                "No serial",             Filter('Configuration Items', IsBlank('Serial number') && 'Device type'.Name <> "Virtual Machine"),
                'Configuration Items'
            ),
            txtSearch.Text,
            Name, 'Serial number', 'Asset ID'
        ),
        'CI number'
    )
)
```

The choice-value syntax (`'Record status (Configuration Items)'.Active`) is what Power Apps suggests as you type; use its suggestion if your names differ. Older versions of Power Apps want the `Search` columns as logical names in quotes (for example `"cr123_serialnumber"`, shown under each column's **Advanced options**); use that form if the formula bar rejects the plain names.

"Refresh in 180 days" follows the macro: an asset's refresh date is 31 December of its refresh year, so only this year's refreshes can fall in the next 180 days, and only from early July.

How the old buttons map:

| View | Replaces macro |
|---|---|
| Project (with a project drop-down `drpProject`) | The nine `Show<project>` filter macros |
| Expired warranties | `ShowExpiredWarranties` |
| Inventory due (90 days) | `ShowInventoryDue` and `ShowInventoryDue90Days` (both use the same 275-day cut-off) |
| Inventory overdue *(new)* | — |
| Refresh due | `ShowRefreshDue` |
| Refresh in 180 days | `ShowRefreshUpcoming_PureVBA` |
| Missing from sources, No property account, No location, No serial | Registry *Missing from Scan*; health audit rules A–C |

If **Warranty end** and **Refresh year** aren't real columns (T3 failed), filter on the source and override columns instead, for example `'Warranty end (override)' <= today || (IsBlank('Warranty end (override)') && 'Warranty end (source)' <= today)`.

### 8.4 CI detail form

- **Load-owned columns read-only:** on each of those data cards set **DisplayMode** to `DisplayMode.View`, so nobody edits a value the next load would overwrite.
- **Save button:**
  ```
  SubmitForm(frmCI)
  ```
  and in the form's **OnSuccess**, write a History row:
  ```
  Patch(
      'CI Histories',
      Defaults('CI Histories'),
      {
          'Configuration item': frmCI.LastSubmit,
          'Changed on': Now(),
          'Changed by': User().FullName,
          Change: If(frmCI.Mode = FormMode.New, "Created", "Edited")
      }
  );
  Notify("Saved", NotificationType.Success)
  ```
  To record which fields changed, compare the cards' values with `gblOriginal` (set in the gallery's **OnSelect** with `Set(gblOriginal, ThisItem)`) and build the `Change` text from the differences, as the portal's detail screen does.
- **CI number without Autonumber:** in the form's **OnSuccess**, when it was a new record, patch a number built from a running counter in the Setting table:
  ```
  If(
      frmCI.Mode = FormMode.New && IsBlank(frmCI.LastSubmit.'CI number'),
      With(
          { next: Value(LookUp(Settings, Name = "Next CI number").Value) },
          Patch('Configuration Items', frmCI.LastSubmit, { 'CI number': "HW-" & Text(next, "000000") });
          Patch(Settings, LookUp(Settings, Name = "Next CI number"), { Value: Text(next + 1) })
      )
  )
  ```
  This can clash if two people create CIs at the same second. That's acceptable for a small team; Autonumber avoids it.

### 8.5 Batch search

`in` isn't delegable, so look each serial up one at a time. The **Search** button:

```
ClearCollect(
    colBatch,
    Filter(
        ForAll(
            Filter(Split(txtSerials.Text, Char(10)), !IsBlank(Trim(Value))),
            LookUp('Configuration Items', 'Match key' = Upper(Substitute(Trim(ThisRecord.Value), " ", "")))
        ),
        !IsBlank('Match key')
    )
)
```

Set the results gallery's **Items** to `colBatch`. Each `LookUp` is delegated, so it works however many CIs there are. Keep pasted lists to a few hundred serials.

**Export** runs the *CMDB – Export* flow (section 9) with the matched CI numbers joined by `;`.

### 8.6 Calculated values when formula columns aren't available

Show them with labels on the gallery and form:

| Value | Label **Text** |
|---|---|
| Asset age | `If(IsBlank(ThisItem.'Manufacture year'), "", Text(Year(Today()) - ThisItem.'Manufacture year') & " years")` |
| Warranty end | `Coalesce(ThisItem.'Warranty end (override)', ThisItem.'Warranty end (source)')` |
| Warranty days left | `With({w: Coalesce(ThisItem.'Warranty end (override)', ThisItem.'Warranty end (source)')}, If(IsBlank(w), "", If(w < Today(), "Expired", Text(DateDiff(Today(), w)) & " days")))` |
| Inventory light | `With({d: DateDiff(ThisItem.'Last inventory', Today())}, If(IsBlank(ThisItem.'Last inventory') \|\| d > 365, "Red", d > 335, "Amber", "Green"))` |
| Renewal cost | `Text(ThisItem.'Acquisition cost' * 1.1, "$#,##0.00")` |

For the views that need **Refresh year**, keep it as a real whole-number column and set it during the load (manufacture year + refresh years from the Device Type mapping).

---

## 9. Flows

Build them from the Power Apps app in Teams (**Build** › your team › **See all** › **Cloud flows**) or the Power Automate app in Teams, so they use the team's environment. Keep each one small: with Microsoft 365 licences, flow actions count against a per-user daily limit (5.2).

| Flow | Trigger | What it does | Replaces |
|---|---|---|---|
| **CMDB – Mark missing assets** | Daily, after the load | **List rows** where Record status = Active and Last seen in sources is older than 7 days; set each to *Missing from sources*; post the list to the CMDB channel | Sync's "Missing from Scan" reconciliation |
| **CMDB – Retire asset** | **Retire** button in the app (add the flow under **Power Automate** in the designer, then call its `.Run(...)` with the CI and the details entered) | Set Record status = Retired; add a Decommission Log row with the action, reason and remarks entered in the app | `ArchiveDecommissionedAssets` |
| **CMDB – Monthly health audit** | Monthly | For each property account, **List rows** failing the health rules, **Create HTML table**, email the account owner | `GenerateCMDBHealthAudit` |
| **CMDB – Export** | Button in the app | Takes the CI numbers or view name, **List rows**, **Create CSV table**, saves the file to the restricted SharePoint library and returns a link | Report workbooks the macros created |

**Health rules,** from `GenerateCMDBHealthAudit`: A, serial missing (ignoring VMs); B, property account missing; C, location missing; D, last inventory more than 30 days old. Rule D uses 30 days in the audit but 335/365 days everywhere else. Confirm which one is meant before rebuilding it.

Don't auto-retire missing assets. A file left out of one export would retire real equipment. People retire assets; the flow only flags them.

---

## 10. Reports and dashboards

### 10.1 Plan A: Power BI (T4 passed)

Build these in Power BI on the team's environment, publish to a workspace in the same cloud, and add the report as a tab in the CMDB channel:

| Report | Contents | Replaces |
|---|---|---|
| **CMDB overview** | Totals: total assets, portfolio value, expired warranties, due for refresh. Charts: assets by type, cost by type, assets per property account, operational status. Slicers: project, location | `Dashboard`, `Pivot_Worker` |
| **Executive refresh report** (one page per property account) | Header: account, asset count, total estimated renewal. Grid: the 12 fields in `ExportFilteredToExecutiveReport`, sorted by Asset ID | `ExportFilteredToExecutiveReport` |
| **Health audit** | The section 9 rules by account, with drill-through to CIs | `GenerateCMDBHealthAudit` |

### 10.2 Plan B: in the app (T4 failed)

**Dashboard screen.** Use delegable counts and sums:

```
Total assets:        CountRows(Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.Active))
Portfolio value:     Sum(Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.Active), 'Acquisition cost')
Expired warranties:  CountRows(Filter('Configuration Items', 'Warranty end' <= Today()))
Due for refresh:     CountRows(Filter('Configuration Items', 'Refresh year' <= Year(Today())))
```

For **assets by type**, build the chart's data from the Device Type table so each count is its own delegated query:

```
ForAll(
    'Device Types',
    {
        Type: ThisRecord.Name,
        Count: CountRows(Filter('Configuration Items', 'Device type'.'Device Type' = ThisRecord.'Device Type'))
    }
)
```

Use the same pattern for property accounts and operational status. Put the result in a **Column chart**.

**Executive refresh report.** The *CMDB – Export* flow, run once per property account, writes a CSV per account to the restricted library. Open them in Excel for the leadership version. If people want the formatted banner pages, keep a small Excel template that reads the CSV.

---

## 11. Relationships and the change portal (phase 2)

**Relationships.** Every virtual machine shows as *Orphaned VM* in the workbook, so there are no dependencies to migrate. After cutover:

1. Create **Relationship Type** (Name, Reverse name) and **CI Relationship** (Parent CI, Child CI, Type) tables.
2. Seed the types: *Runs on / Hosts*, *Depends on / Used by*, *Connected to*.
3. Load *VM runs on host* pairs from the hypervisor inventory.
4. Add a **Related CIs** section to the CI detail screen: two galleries, filtered `'Child CI' = ThisItem` and `'Parent CI' = ThisItem`.

**The change portal.** The portal is a canvas app on SharePoint lists, outside Teams. It **can't connect to a Teams environment**, so the *Affected CIs* link from the earlier design isn't possible as it stands. Options, in order of effort:

| Option | How | Trade-off |
|---|---|---|
| Free text | Requesters type CI numbers in the existing *Affected systems* field | No validation |
| Read-only CI list in SharePoint | A weekly flow copies CI number, name, type and location of active CIs to a SharePoint list the portal can use as a choice source | Flow action limits (5.2): copy only new and changed rows |
| Move the portal into Teams | Rebuild the portal's lists as tables in the same Teams environment | Large job; only worth it if the portal is being reworked anyway |
| Upgrade (section 16) | Both apps use full Dataverse | Premium licences for every portal user |

---

## 12. Parallel run and cutover

1. **Publish the app to Teams:** in the app designer, **Publish to Teams** › **Next** › **+** next to the **CMDB** channel. Everyone in the team can use it.
2. **First load** (section 6), using a fresh export of the Registries table.
3. **Run both for two weeks.** Keep the workbook for reference only; make every manual edit in the app.
4. **Reconcile weekly.** These should match between Excel and Dataverse:
   - Asset count per device type. Dataverse will be lower because of the dedupe; check the difference is only duplicates.
   - Asset count per property account.
   - Total acquisition cost (**Portfolio Value** on `Pivot_Worker`).
   - Expired warranty count. Expect Dataverse to be **much higher**, because the workbook never applied the registry dates (bug B).
5. **Cut over.**
   - Plan A: remove the macro buttons, protect every sheet, and save the workbook as `…_ARCHIVE_<date>.xlsx` without macros, with the CUI marking, in the restricted library.
   - Plan B: the workbook stays as the merge engine. Remove every macro button except **Refresh All**, delete the Asset Master, Registries and dashboard sheets so nobody edits them, and keep only the queries and their output table `Asset_Master_Table`.
6. **Back up monthly:** the *CMDB – Export* flow writes a full CSV of every table to the restricted library. A deleted team takes its environment with it, so this is your recovery copy.

---

## 13. Macro-by-macro mapping

| Module | Procedure | Lines | Becomes | Section |
|---|---|---|---|---|
| SYNC | `DuplicateTableAndStandardize` | 845 | Load (Dataflow or workbook queries), mapping tables, Autonumber or app numbering, formula columns or app labels, override columns | 3, 5, 8.6 |
| REFRESHSOURCEDATA | `RefreshAllSourceData` | 31 | Scheduled Dataflow (plan A) or the weekly Refresh All (plan B) | 5 |
| arciveretiredassets | `ArchiveDecommissionedAssets` | 82 | Mark-missing flow, Retire flow, Decommission Log | 9 |
| Module1 | `GenerateCMDBHealthAudit` | 380 | Data-quality views, monthly flow, health report or dashboard | 8.3, 9, 10 |
| REFRESHREPORT | `ExportFilteredToExecutiveReport` | 391 | Power BI report (plan A) or per-account CSV export (plan B) | 10 |
| BatchFilter | `BatchFilterMasterSerialNumbers` | 66 | Batch search screen | 8.5 |
| filterregistry | `FilterRegistryByBatch` | 71 | Batch search screen | 8.5 |
| Nine project modules | `Show<project>` | ~27 each | Project view | 8.3 |
| warrantydue | `ShowExpiredWarranties` | 23 | View | 8.3 |
| inventorydue | `ShowInventoryDue` | 33 | View | 8.3 |
| INVDAYSWINIETY | `ShowInventoryDue90Days` | 37 | View | 8.3 |
| Refreshdue | `ShowRefreshDue` | 24 | View | 8.3 |
| refresh180d | `ShowRefreshUpcoming_PureVBA` | 92 | View | 8.3 |
| Activtylog | `Workbook_Open`, `Workbook_BeforeSave`, `LogActivity` | 19 | CI History table written by the app | 3.4, 8.4 |

The formatting code in these macros (fonts, number formats, traffic-light icons, column widths) isn't migrated. The app and reports handle display.

---

## 14. Timeline

| Week | Work | Done when |
|---|---|---|
| 0 | Section 1 checks, environment and proof tests; fix or freeze the workbook (2) | Test results written at the top of this file |
| 1 | Reference tables, Configuration Item, Decommission Log and History tables, permissions (3); sources in SharePoint (4) | Tables exist in the team |
| 2 | Load: Dataflow port (plan A) or workbook query changes and import (plan B), dedupe, mapping (5) | Load produces one CI per distinct serial with no errors |
| 2–3 | First load and override import (6); cleanup mappings begin (7) | Overrides visible on CIs; unmatched registry rows reviewed |
| 3–5 | Canvas app: Browse with views, CI detail with History, batch search, decommission, settings (8) | Every old filter button has a view; no delegation warnings |
| 5 | Flows (9) | Retire and Mark missing tested |
| 5–6 | Reports: Power BI (plan A) or dashboard screen and exports (plan B) (10) | Totals match the workbook apart from known fixes |
| 6–9 | Cleanup continues; parallel run (12) | Two weekly reconciliations clean |
| 9 | Cutover | Workbook archived (plan A) or reduced to queries (plan B) |
| Later | Relationships and the portal link (11) | — |

Plan B, or a failed T2, adds about a week. Plan A with all four tests passing lands nearer 6 weeks.

---

## 15. Risks

| Risk | Effect | Mitigation |
|---|---|---|
| A proof test fails | Some sections switch to their fallback | Tests come first (1.3); every test has a fallback in this plan |
| The team is deleted, or its environment is cleaned up for inactivity | All CMDB data is lost | Few owners; nobody deletes the team; monthly CSV backup (12.6); confirm the inactivity policy (1.1) |
| Someone unsuitable is in, or added to, the Configuration Management team | They can read CUI | Check members before building (1.1); guests set to None on CMDB tables; owners approve membership; review members quarterly |
| Delegation mistakes in the app | Galleries and counts silently stop at 500 or 2,000 rows | Follow 8.1; treat every yellow triangle as a bug; test views against Excel counts |
| Flow action limits | Flows fail partway through | No full-table flows (5.2); flows only touch rows that need changing |
| A source export changes its columns | Load fails | Dataflow failure email (plan A); keep source column names fixed |
| Location and property-account decisions drag on | Cleanup overruns | Name owners in week 0; go live with blanks and data-quality views rather than wait |
| People edit load-owned columns | Edits lost on the next load | Those cards are read-only in the app; overrides have their own columns |
| A missing source file flags many assets as missing | Noise, or wrong retirements | 7-day grace period; the flow only flags; retiring is manual |

---

## 16. Upgrading to full Dataverse later

An admin can upgrade the team's environment to full Dataverse from the Power Platform admin center (**Environments** › the team's environment › **Upgrade**). After that, everyone using it needs a premium Power Apps licence.

What you gain:

- A **model-driven app** over the same tables: views and forms instead of the canvas Browse and detail screens.
- **Auditing**, which replaces the CI History table.
- Access from **outside Teams**, including the change portal's *Affected CIs* link (section 11).
- **Power BI**, Dataflows and keys if any of them were missing.
- **Solutions** and separate Dev and Prod environments.

Because the tables in section 3 follow the full-Dataverse design, the data and table structure carry over unchanged. The canvas app keeps working and can stay alongside the model-driven app.
