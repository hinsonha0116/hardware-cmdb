# CMDB build guide: Dataverse for Teams, step by step

*Written 18 Nov 2026. Companion to [CMDB-Migration-Plan.md](CMDB-Migration-Plan.md), which explains the reasons behind each step.*

This guide assumes you've **never used Power Apps**. It walks through every click, from an empty Teams channel to a working CMDB app with automatic loading, flows and a dashboard. Work through it in order; each part builds on the one before.

> **Menus move.** Microsoft renames buttons often. If a label in this guide doesn't match your screen exactly, look for the closest match nearby, or hover over icons to see their names.
>
> **Handling:** the source workbook holds CUI. Build everything in the Configuration Management team and keep source files in the restricted SharePoint library (Part 3). Don't paste data into chats, emails or this repository.
>
> **Shortcuts and a deadline:** the [scripted build guide](CMDB-Scripted-Build-Guide.md) takes you through this guide using the [scripts](scripts/README.md) and the pasteable [app screens](app/README.md). They do Parts 1.2, 3 and most of 7 for you, and in full Dataverse also 4 and 6.1. Read that page first as well: Microsoft is retiring Dataverse for Teams, and environments that haven't been upgraded are suspended on 15 Sep 2027.

## Contents

- [Part 0: Words you'll see](#part-0-words-youll-see)
- [Part 1: Set up the team and environment](#part-1-set-up-the-team-and-environment)
- [Part 2: Two quick tests](#part-2-two-quick-tests)
- [Part 3: Prepare SharePoint and the mapping file](#part-3-prepare-sharepoint-and-the-mapping-file)
- [Part 4: Create the tables](#part-4-create-the-tables)
- [Part 5: Load the data](#part-5-load-the-data)
- [Part 6: First load and the registry overrides](#part-6-first-load-and-the-registry-overrides)
- [Part 7: Build the app](#part-7-build-the-app)
- [Part 8: Build the flows](#part-8-build-the-flows)
- [Part 9: Publish, test and cut over](#part-9-publish-test-and-cut-over)
- [Part 10: Troubleshooting](#part-10-troubleshooting)

**Time:** roughly 6–9 weeks part-time, as in the plan. Parts 1–4 take a few days; Part 7 (the app) is the biggest.

> **Simpler than the plan.** To keep this first build manageable, the guide stores device type, manufacturer, location, property account and project as plain text or choice columns, standardised by a mapping file in SharePoint, and retiring a CI is done by the app itself rather than a flow. The plan's lookup tables can be added later without reloading anything.

---

## Part 0: Words you'll see

| Word | What it means here |
|---|---|
| **Power Apps** | Microsoft's tool for building apps without much code. In Teams it's an app you open from the left bar |
| **Dataverse for Teams** | A database that lives inside one Teams team. Only members of that team can use it |
| **Environment** | The container for one team's database, apps and flows. Created the first time you build something in a team |
| **Table** | Like an Excel sheet with fixed columns. Each **row** is one record, such as one asset |
| **Column** | One field in a table, with a **type**: text, number, date, choice (a fixed list of options), lookup (a link to a row in another table) |
| **Key** | A column (or columns) whose value must be unique, such as the serial number. Used to match incoming data to existing rows |
| **Canvas app** | An app you design screen by screen, like PowerPoint slides with buttons and lists |
| **Control** | Anything you put on a screen: label, text box, button, gallery, form |
| **Property** | A setting on a control, such as its **Text**, **Color** or **OnSelect** (what happens when it's clicked). Properties hold **formulas** |
| **Formula bar** | The box at the top of the app designer where you type a property's formula, like Excel's formula bar |
| **Gallery** | A control that shows a scrolling list of rows |
| **Edit form** | A control that shows one row's fields for viewing or editing |
| **Flow** | An automation in Power Automate, such as "every night, find missing assets and mark them" |
| **Dataflow** | A scheduled Power Query job that loads data into a table. Same Power Query you use in Excel |
| **Delegation** | Whether Dataverse does the filtering (good, works for any number of rows) or the app downloads rows and filters them itself (stops at 2,000 rows) |

---

## Part 1: Set up the team and environment

You'll build the CMDB in the **Configuration Management** team, because that team already has Dataverse for Teams. A new **CMDB** channel gives the app and its messages a home there.

> **Access is team-wide, not per channel.** The Dataverse database belongs to the whole team. Everyone in the Configuration Management team can open the CMDB tables, whichever channel they use. A channel organises things; it doesn't restrict who sees the data.

### 1.1 Check the team

Before building anything, check these with the team's owners:

1. **Members.** Open the team's **…** › **Manage team** › **Members and guests**. Everyone listed will be able to read the CMDB, which holds CUI. If anyone shouldn't, raise it now: either they leave the team, or the CMDB needs a separate team with its own Dataverse environment.
2. **Guests.** Note whether there are any guests. You'll block them from every CMDB table in Part 4.7.
3. **Owners.** Owners can change or delete any table, and can delete the team itself. **Deleting the Configuration Management team deletes the CMDB database with it**, along with anything else built there. Keep the owner list short and make sure every owner knows this.

### 1.2 Create the CMDB channel

1. In the Teams left bar, find **Configuration Management**. Click **…** next to its name › **Add channel**.
2. **Channel name:** `CMDB`. **Description:** `Hardware CMDB app, load alerts and exports`.
3. **Privacy:** choose **Standard**. Power Apps publishes apps to standard channels; a private channel wouldn't keep the data separate anyway.
4. Click **Create**.

If **Add channel** isn't offered, ask a team owner to create it, or to allow members to add channels (**Manage team** › **Settings** › **Member permissions**).

### 1.3 Open Power Apps in Teams

1. In the Teams left bar, click **…** (More added apps), search for **Power Apps**, and open it.
2. Right-click its icon in the left bar and choose **Pin**, so it's always there.
3. Click the **Build** tab at the top.
4. On the left you'll see your teams. Click **Configuration Management**.

### 1.4 Check the environment

The team already has Dataverse, so its environment probably exists.

- **If you see Installed apps and a See all link,** the environment is there. Click **See all** › **Tables** to see what's already in it. Other apps' tables can live alongside the CMDB without any problem; just give the CMDB tables exactly the names in Part 4 so they're easy to tell apart. Skip to Part 2.
- **If you see Create (or Start now) instead,** the environment hasn't been made yet:
  1. Click **Create**. If asked, confirm the team. Power Apps creates the team's Dataverse environment. **This can take several minutes**; leave the window open.
  2. When the app designer opens and asks you to name an app, type `Test`, click **Save**, and then close the designer with the **Back** arrow (top left). You'll build the real app later.

From here on, **"the team"** in this guide means the Configuration Management team, and **Build › Configuration Management** is where every table, app, dataflow and flow is created.

---

## Part 2: Two quick tests

These decide how the data gets loaded. They take about 30 minutes. Write the results down; you'll need them in Part 5.

### 2.1 Test 1: Can you create a Dataflow?

1. **Build** tab › **Configuration Management** › **See all**.
2. Look at the list on the left: **Tables**, **Apps**, **Cloud flows**, and maybe **Dataflows**.
3. If you see **Dataflows**, click it, then **New** › **Start from blank** (or similar). If the Power Query editor opens, **Test 1 passes**. Close it without saving.
4. Also look for a **Refresh** or **Schedule** option when you save a dataflow. If you can schedule it, write *"Dataflows: yes, with schedule"*.

If there's no **Dataflows** entry, **Test 1 fails**. You'll use the Excel import route in Part 5.

### 2.2 Test 2: Can a table have a key?

1. **See all** › **Tables** › **New table** › **New table** (or **Create a table**).
2. Name it `Key Test` and click **Create** (or **Save**).
3. The table opens like a spreadsheet with one column, **Name**. Type `ABC1` in the first row, then `ABC2` in the next.
4. Now look for **Keys**: try the **…** menu next to the table name, the table's **Settings** or **Advanced**, or a **Keys** tab. Click **New key**, give it the name `Name key`, tick the **Name** column, and save.
5. Wait a minute, then try typing `ABC1` again in a new row. If Power Apps refuses it as a duplicate, **Test 2 passes**.

Also, while you're here, click **+ Add column** (the **+** at the right of the column headers) and open the **Data type** list. Note whether **Autonumber** is one of the types.

Delete the **Key Test** table afterwards (**…** › **Delete table**).

**Results to write down:**

| Test | Result | What it means |
|---|---|---|
| 1. Dataflows | Yes / No | Yes: Part 5A. No: Part 5B |
| 2. Keys | Yes / No | Yes: carry on. No: stop and read the plan's section 5.3 before continuing |
| Autonumber type | Yes / No | Yes: Part 4.2 uses it. No: the app numbers CIs (Part 7.6) |

---

## Part 3: Prepare SharePoint and the mapping file

### 3.1 Check the source folders

The workbook's Power Query reads six folders under a **CMDB Sources** folder in your synced OneDrive. A Dataflow can't read from your computer, so it needs the SharePoint address of those folders.

1. In File Explorer, right-click the **CMDB Sources** folder › **View online** (or **OneDrive** › **View online**). It opens in your browser.
2. Check that the address starts with your organisation's SharePoint site, not your personal OneDrive (`…/personal/…`). If it's personal, move it into the Configuration Management team's SharePoint site first.
3. Copy the **site address**: everything up to and including the site name, for example `https://<your-sharepoint-host>/sites/<site>`. Keep it in a note.
4. Check who can see it. Every member of the Configuration Management team can see the team's normal **Documents** library and the CMDB channel's **Files** folder, so neither is restricted enough for raw CUI exports. If **CMDB Sources** is in one of those, a team owner should:
   1. Create a separate library: on the team's SharePoint site, **New** › **Document library**, named `CMDB Sources`.
   2. Open its **Settings** gear › **Library settings** › **Permissions for this document library** › **Stop Inheriting Permissions**.
   3. Remove the team's **Members** and **Visitors** groups, and grant access only to the people working on the CMDB.
   4. Move the six source folders into it, and put the `CMDB Mappings` and `CMDB Exports` folders (Parts 3.2 and 8.2) there too.

   Use this library's address everywhere the guide says "the restricted library".

### 3.2 Create the mapping file

The workbook keeps its translation tables on the **Calculations** sheet: raw device type → standard type → 3-letter abbreviation, raw manufacturer → standard name, and refresh years per type on **Pivot_Worker**. You'll move these into one small workbook that the load reads.

1. In the same SharePoint library, create a folder called `CMDB Mappings`.
2. In it, create a new Excel workbook called `CMDB Mappings.xlsx`.
3. Create four sheets, each with a header row, then turn each into an Excel table (**Insert** › **Table** › *My table has headers*) and name the table in **Table Design** › **Table Name**:

| Sheet / table name | Columns | Fill it from |
|---|---|---|
| `TypeMap` | Raw type, Standard type | **Calculations**, the *Raw Source Data Type* and *Standardized Types* columns |
| `TypeInfo` | Standard type, Abbreviation, Refresh years | **Calculations** *CI Abbreviation* column, and the refresh-rate table on **Pivot_Worker**. One row per standard type. Replace any `?` abbreviation with a real 3-letter code |
| `MfrMap` | Raw manufacturer, Standard manufacturer | **Calculations**, the two manufacturer columns |
| `LocationMap` | Raw site, Raw building, Location | Start empty. You'll fill it during cleanup (Part 6.4) |

4. Save. From now on, when a new raw value turns up, someone adds a row here; nobody edits the source exports.

---

## Part 4: Create the tables

### 4.1 How to create a table and add columns

You'll do this five times, so here's the routine once:

1. **Build** › **Configuration Management** › **See all** › **Tables** › **New table** › **New table**.
2. Type the table's **display name** (singular, for example `Configuration Item`). Power Apps fills in the plural (`Configuration Items`) automatically; that's the name formulas use.
3. Click **Create** (or **Save**). The table opens with a **Name** column already in it. That's the *primary column*; every table has one.
4. To add a column: click **+ Add column** (the **+** to the right of the column headers). A panel opens.
   - **Display name:** type it exactly as shown in the tables below.
   - **Data type:** pick from the list (*Text*, *Whole number*, *Currency*, *Date only*, *Choice*, *Lookup*, *Multiline text*, *Autonumber*).
   - For **Choice**, a box appears for the options: type each one and press **Enter**.
   - For **Lookup**, pick the **Related table**.
   - Click **Save** (or **Done**).
5. To change a column later: click the column header › **Edit column**.

> **Tip:** spell display names exactly as below. The formulas in Part 7 use them.

### 4.2 Configuration Item

Display name `Configuration Item`. Leave the built-in **Name** column as it is; the load fills it with the device name, or the serial if there's no name. Then add:

| Display name | Data type | Notes |
|---|---|---|
| CI number | Autonumber, format `HW-{SEQNUM:6}` | If Autonumber isn't available (Test 2), use **Text** instead |
| Match key | Text | The serial number used for matching (filled by the load) |
| Asset ID | Text | |
| Device name | Text | |
| Serial number | Text | |
| Device type | Text | Standard type, from the mapping file |
| Manufacturer | Text | Standard name, from the mapping file |
| Model | Text | |
| Part number | Text | |
| Location | Text | From the location mapping |
| Room | Text | |
| Rack | Text | |
| Rack position | Text | Typed by people |
| Property account | Text | |
| Manufacture year | Whole number | |
| Refresh year | Whole number | Manufacture year + refresh years (filled by the load) |
| Date acquired | Date only | |
| CAGE code | Text | |
| CLIN | Text | Typed by people |
| Contract (source) | Text | |
| Contract (override) | Text | Typed by people |
| Warranty end (source) | Date only | |
| Warranty end (override) | Date only | Typed by people |
| End of life (source) | Date only | |
| End of life (override) | Date only | Typed by people |
| End of support (source) | Date only | |
| End of support (override) | Date only | Typed by people |
| Acquisition cost | Currency | |
| Funding code | Text | |
| IP address | Text | |
| MAC address | Text | |
| Last inventory | Date only | |
| Last user | Text | |
| Operational status | Choice | Options: Ordered, Received, In Build, In Stock, In Use, plus the rest of the list on the workbook's **Pivot_Worker** sheet |
| Classification system | Text | Typed by people |
| Project | Choice | Options: your project names (the workbook's project filter buttons and Registries values), plus `None` |
| Directorate | Text | Typed by people |
| Sources | Text | Which source folders the asset appeared in (filled by the load) |
| Last seen in sources | Date only | Filled by the load |
| Record status | Choice | Options: Active, Missing from sources, Retired. Set the **default** to Active |

**Add the key:** using the same steps as Test 2, create a key called `Match key` on the **Match key** column.

**Why the (source) and (override) pairs?** The load rewrites the *(source)* column every time. People type corrections in *(override)*, which the load never touches. The app shows the override if there is one, otherwise the source.

### 4.3 Device Type

Display name `Device Type`. The **Name** column holds the standard type. Add:

| Display name | Data type |
|---|---|
| Abbreviation | Text |
| Refresh years | Whole number |

Add a key on **Name**. You'll fill this table from the `TypeInfo` sheet in Part 6.1. The app uses it for the dashboard.

### 4.4 Decommission Log

Display name `Decommission Log`. The **Name** column will hold a short summary. Add:

| Display name | Data type | Notes |
|---|---|---|
| Configuration item | Lookup | Related table: **Configuration Items** |
| Date of action | Date only | |
| Action | Choice | Removed from sources, Disposed, Transferred, Returned to vendor |
| From | Text | |
| To | Text | |
| Reason | Multiline text | |
| Remarks | Multiline text | Ticket numbers go here |

### 4.5 CI History

Display name `CI History`. Add:

| Display name | Data type |
|---|---|
| Configuration item | Lookup › **Configuration Items** |
| Changed on | Date and time |
| Changed by | Text |
| Change | Multiline text |

### 4.6 Setting

Display name `Setting`. The **Name** column holds the setting's name. Add **Value** (Text). Then type these rows directly in the table:

| Name | Value |
|---|---|
| Next CI number | `1` (only needed if Autonumber wasn't available) |
| Missing grace days | `7` |

### 4.7 Set permissions

For each table, open it and click **Manage permissions** (in the **…** menu or the toolbar):

| Table | Members | Guests |
|---|---|---|
| Configuration Item, Decommission Log, CI History | **Collaborate** | **None** |
| Device Type, Setting | **Reference** (read-only) | **None** |

Owners always keep full access.

---

## Part 5: Load the data

Do **5A** if Test 1 passed (Dataflows available), otherwise **5B**. Both start the same way: getting the workbook's queries ready.

### 5.0 What the load must produce

Whichever route you take, the final query must have one row per asset with these columns, named exactly like this so they line up with the table:

`Match key`, `Name`, `Asset ID`, `Device name`, `Serial number`, `Device type`, `Manufacturer`, `Model`, `Part number`, `Location`, `Room`, `Rack`, `Property account`, `Manufacture year`, `Refresh year`, `Date acquired`, `CAGE code`, `Contract (source)`, `Warranty end (source)`, `End of life (source)`, `End of support (source)`, `Acquisition cost`, `Funding code`, `IP address`, `MAC address`, `Last inventory`, `Last user`, `Sources`, `Last seen in sources`.

The merge query in the workbook (`Asset_Master_Table`) already produces most of these under names starting `Master_`. The steps below add the rest and rename everything.

### 5A. Dataflow route

#### 5A.1 Create the dataflow and copy the queries in

1. Open the CMDB workbook in **Excel desktop**. **Data** › **Queries & Connections**, then double-click any query to open the **Power Query Editor**.
2. In the **Queries** list on the left, click the first query, hold **Shift**, and click the last, so all are selected. Press **Ctrl+C**.
3. In Teams: **Power Apps** › **Build** › **Configuration Management** › **See all** › **Dataflows** › **New** › **Start from blank**. Name it `CMDB – Source merge`.
4. The Power Query editor opens in your browser. Click in the **Queries** pane on the left and press **Ctrl+V**. All the queries appear, probably with warning icons, because they still point at your computer.

#### 5A.2 Point the queries at SharePoint

Every query that starts with `Folder.Files("C:\…")` needs changing. That's each source query and each **Sample File** query.

1. Click the query, then **Home** › **Advanced editor**.
2. Find the line starting `Source = Folder.Files(`. Note the folder name at the end of the path (the part after `CMDB Sources\`).
3. Replace that whole line with this, putting in your site address from Part 3.1 and the folder name:
   ```
   Source = Table.SelectRows(
       SharePoint.Files("https://<your-sharepoint-host>/sites/<site>", [ApiVersion = 15]),
       each Text.Contains([Folder Path], "/CMDB Sources/<folder name>/")
   ),
   ```
4. Click **OK**. If asked to sign in, choose **Organizational account** › **Sign in**, and use your normal work account.
5. One source query reads a single named workbook with `File.Contents("C:\…\<file>.xlsx")`. Replace its `Source` line with the SharePoint line above for its folder, then add a step after it:
   ```
   File = Table.SelectRows(Source, each [Name] = "<file name>.xlsx"){0}[Content],
   ```
   and change the next step to read `Excel.Workbook(File, null, true)` instead of `Excel.Workbook(File.Contents(…), null, true)`.
6. Repeat for every query with a warning icon until none are left. Click through the steps on the right (**Applied steps**) of each source query to check data appears.

#### 5A.3 Remove duplicate serials in two sources

Two source queries repeat serial numbers, which makes the merge repeat rows: the fourth one joined in the merge query and the hand-made sheets (the sixth). For each of those two queries:

1. Select the query. Right-click the **Serial Number** column header › **Transform** › **Trim**, then **Transform** › **UPPERCASE**.
2. Click the **Source.Name** column header's filter arrow › **Sort descending** (newest file first). For the hand-made query, sort **Last Inventory** descending instead.
3. Right-click **Serial Number** › **Remove duplicates**.

#### 5A.4 Add the mapping file

1. Get the mapping file's link: in SharePoint, open `CMDB Mappings.xlsx` in Excel desktop (**Open in app**), then **File** › **Info** › **Copy path**. Delete anything from `?` onwards at the end of the link.
2. In the dataflow editor: **Home** › **Get data** › **Excel workbook**. Paste the link into **File path or URL**, sign in with your **Organizational account** if asked, and click **Next**.
3. Tick the four tables `TypeMap`, `TypeInfo`, `MfrMap`, `LocationMap` and click **Create**. Four new queries appear.
4. In each new query, trim and upper-case the raw columns (**Transform** › **Trim**, **UPPERCASE**) so matching isn't thrown by spaces or capitals.

#### 5A.5 Finish the merge query

Select `Asset_Master_Table`. You'll add steps at the end. For each **custom column**: **Add column** › **Custom column**, type the name and formula, **OK**.

1. **Match key** (custom column):
   ```
   if [Master_Type] = "Virtual Machine" or Text.Lower(Text.From([Serial Number])) = "virtual"
   then Text.Upper(Text.Trim(Text.From([Master_Device Name])))
   else Text.Upper(Text.Remove(Text.From([Serial Number]), " "))
   ```
2. **Raw type key** (custom column): `Text.Upper(Text.Trim(Text.From([Master_Type])))`
3. **Standard type:** **Home** › **Merge queries**. Second table: `TypeMap`. Click **Raw type key** in the top table and **Raw type** in the bottom one. Join kind: **Left outer**. **OK**. Click the expand icon on the new column, tick only **Standard type**, untick *Use original column name as prefix*, **OK**.
4. **Refresh years:** merge again, this time with `TypeInfo`, matching **Standard type** to **Standard type**. Expand **Refresh years** only.
5. **Manufacturer:** add **Raw mfr key** = `Text.Upper(Text.Trim(Text.From([Master_Manufacturer])))`, merge with `MfrMap` on **Raw mfr key** = **Raw manufacturer**, expand **Standard manufacturer**.
6. **Location:** add **Raw site key** = `Text.Upper(Text.Trim(Text.From([Master_Site])))` and **Raw building key** = `Text.Upper(Text.Trim(Text.From([Master_Building])))`. Merge with `LocationMap` selecting **both** columns in the same order on each side (hold **Ctrl**), expand **Location**.
7. **Refresh year** (custom column):
   ```
   try Number.From([Master_Mfr Yr]) + [Refresh years] otherwise null
   ```
8. **Sources** (custom column). The merge query renames each source's columns with prefixes `P1.` to `P6.`. Use one column from each that's always filled when there's a match, for example the serial number column of each. Check the exact column names in the step list before the `Removed Columns1` step, then:
   ```
   Text.Combine(List.RemoveNulls({
       if [P1.Serial Number] <> null then "A" else null,
       if [P2.Serial Number] <> null then "B" else null,
       if [P3.Serial Number] <> null then "C" else null,
       if [P4.Serial Number] <> null then "D" else null,
       if [P5.Serial Number] <> null then "E" else null,
       if [P6.Serial Number] <> null then "F" else null
   }), ", ")
   ```
   If those `P…` columns were already removed by an earlier step, click that **Removed Columns** step's gear icon and untick them, then remove them again at the very end.
9. **Last seen in sources** (custom column): `DateTime.Date(DateTime.LocalNow())`
10. **Name** (custom column):
    ```
    if [Master_Device Name] <> null and [Master_Device Name] <> "-" then [Master_Device Name] else Text.From([Serial Number])
    ```
11. **Clear the placeholders:** select every column, then **Transform** › **Replace values**: find `-`, replace with nothing, under **Advanced options** tick **Match entire cell contents**. Repeat for `null` and `N/A`. Then on the date and number columns, **Replace errors** with nothing.
12. **Rename** each column to the names in 5.0 (double-click a column header to rename). The main ones:

| Rename this | To |
|---|---|
| `Master_Asset ID` | Asset ID |
| `Master_Device Name` | Device name |
| `Serial Number` | Serial number |
| `Standard type` | Device type |
| `Standard manufacturer` | Manufacturer |
| `Master_Model` | Model |
| `Master_Part No` | Part number |
| `Master_Room` | Room |
| `Master_Rack` | Rack |
| the account column (`Master_…Account`) | Property account |
| `Master_Mfr Yr` | Manufacture year |
| `Master_Date Acquired` | Date acquired |
| `Master_Cage` | CAGE code |
| `Master_Contract No` | Contract (source) |
| `Master_Wty Exp` | Warranty end (source) |
| `Master_Acq Cost` | Acquisition cost |
| `Funding Code` | Funding code |
| `Master_IP Address` | IP address |
| `Master_MAC Address` | MAC address |
| `Master_Last Inventory` | Last inventory |
| `Master_Last_User` | Last user |

The merge doesn't produce End of life / End of support columns yet. If the hand-made sheets carry them (`P6.End of Life`, `P6.End of Support`), keep those and rename them to **End of life (source)** and **End of support (source)**.

13. **Set types:** click the icon at the left of each column header and choose **Date** for the date columns, **Whole number** for Manufacture year and Refresh year, **Currency** (or **Decimal number**) for Acquisition cost, **Text** for the rest.
14. **Remove other columns:** select the columns listed in 5.0 (hold **Ctrl**), right-click one › **Remove other columns**.
15. **Remove rows with no Match key:** filter arrow on **Match key** › untick *(null)* and *(blank)*.

#### 5A.6 Send it to the table

1. Right-click every query **except** `Asset_Master_Table` › untick **Enable load**. Only the final query should load.
2. Click **Next** (bottom right).
3. Choose **Load to existing table** › **Configuration Items**.
4. Under **Select key**, choose **Match key**.
5. In the column mapping list, check each source column is matched to the column with the same name. Leave **CI number**, every **(override)** column, **Rack position**, **CLIN**, **Operational status**, **Classification system**, **Project**, **Directorate** and **Record status** set to **(none)**.
6. Leave **Delete rows that no longer exist in the query output** unticked.
7. Click **Publish** (or **Create**). The first refresh starts.
8. When it's done, set the schedule: **Dataflows** › **…** next to the dataflow › **Edit refresh settings** (or **Settings**) › **Refresh automatically**, daily at an early hour. Tick **Send refresh failure notification to the dataflow owner**.

Skip to Part 6.

### 5B. Excel import route

Use this if you couldn't create a Dataflow. The workbook's Power Query does the merge; you import its result into the table.

1. Open the workbook in **Excel desktop**. **Data** › **Queries & Connections** › right-click `Asset_Master_Table` › **Edit**.
2. Follow **5A.3, 5A.4 and 5A.5** in this editor. Excel's Power Query has the same menus. For 5A.4, use **Home** › **New Source** › **File** › **SharePoint folder**, or open the mapping file from your synced OneDrive with **From Workbook**.
3. **Home** › **Close & Load**. The **Asset_Master_Table** sheet now has the finished columns.
4. Save the workbook into the restricted SharePoint library.
5. In Teams: **Power Apps** › **Build** › **Configuration Management** › **See all** › **Tables** › **Configuration Items** › **Import** › **Import data** (or **Import data from Excel**).
6. Pick the workbook, then the `Asset_Master_Table` table. Map columns as in 5A.6 steps 4–6, with **Match key** as the key. Click **Import**.

**Every week from now on:** open the workbook in Excel desktop, **Data** › **Refresh All**, save, then repeat steps 5–6. Don't run the old **Sync** or **Archive** macros.

---

## Part 6: First load and the registry overrides

### 6.1 Fill Device Type

1. **See all** › **Tables** › **Device Types** › **Import** › **Import data**.
2. Pick `CMDB Mappings.xlsx` › `TypeInfo`. Map **Standard type** → **Name**, **Abbreviation** → **Abbreviation**, **Refresh years** → **Refresh years**. Key: **Name**. **Import**.

### 6.2 Check the first load

1. Open **Configuration Items**. Scroll to the bottom; the row count shows there (or in the table's details).
2. It should equal the number of distinct serials in the workbook, which is lower than the Asset Master row count because duplicates are gone. To check: in Excel, copy the Asset Master **Serial Number** column to a new sheet, **Data** › **Remove Duplicates**, and compare.
3. Spot-check five assets you know: open each row and compare the fields with Excel.

### 6.3 Import the registry overrides

The workbook's **Registries** sheet holds corrections people typed: warranty dates, End of life, operational status and so on. Bring them across once.

1. In Excel, copy the Registries table (`tbl_Warranty_Registry`) to a new workbook. Add a **Match key** column with the formula
   `=UPPER(SUBSTITUTE(TRIM(A2)," ",""))`
   (column A is Serial Number). For virtual machines, use the device name instead.
2. Clear any cell that says `UNVERIFIED` or `EXPIRED` in the date columns.
3. Save it in the restricted library as `Registry overrides.xlsx` and make the data an Excel table.
4. **Configuration Items** › **Import** › **Import data** › that file. Key: **Match key**. Map:

| Registry column | Table column |
|---|---|
| Warranty End Date | Warranty end (override) |
| End of Life | End of life (override) |
| End of Support | End of support (override) |
| Operational Status | Operational status |
| Classification System | Classification system |
| Project ID | Project |
| Directorate | Directorate |
| CLIN | CLIN |
| Contract No | Contract (override) |

   Map nothing else. Choice values (Operational status, Project) must match the options you typed exactly; fix spellings in the file if the import complains.
5. The import reports rows it couldn't match. **Save that list**: these are assets in the registry but not in any source, the real "missing" candidates. Review them by hand.

### 6.4 Clean up locations

1. Open **Configuration Items** and look at **Location**: rows with no location had no match in `LocationMap`.
2. In Excel, list the distinct Site + Building pairs from Asset Master (copy both columns, **Remove Duplicates**).
3. With the CM lead, fill `LocationMap`: for each raw pair, a clean location such as `<Base>, Bldg <number>`. Values in the account column that are really locations should be mapped here too, and left out of **Property account**.
4. Refresh the dataflow (5A) or redo the import (5B). Repeat until **Location** is filled for everything you can map.

### 6.5 Fill CI numbers (only if you had no Autonumber)

You'll do this from the app once it's built (Part 7.6, *Number all CIs* button).

---

## Part 7: Build the app

> **Shortcut:** every screen below is also in [app/](app/README.md) as code. Do 7.1 and 7.2, create the five empty screens, then paste each one in. The steps below are still the reference for what each control does, and the fallback if pasting doesn't work in your version.

### 7.1 A five-minute tour of the designer

1. **Build** › **Configuration Management** › **New** › **App**. Name it `CMDB`, click **Save**. The designer opens.
2. What you see:
   - **Left:** the **Tree view** (every screen and control, like a table of contents). Other icons there: **Insert** (+), **Data** (cylinder), **Power Automate**.
   - **Middle:** the screen you're designing.
   - **Right:** the **Properties** panel for whatever is selected.
   - **Top:** the **property drop-down** (left) and the **formula bar** (right). Pick a property in the drop-down, type its formula in the bar.
   - **Top right:** **Preview** (▷, or press **F5**) to try the app; **Esc** returns to designing. **Save** and **Publish to Teams**.
3. **Rename things as you go.** In the Tree view, double-click a control to rename it. This guide uses names like `galCIs` and `frmCI`, and the formulas rely on them.

### 7.2 Connect the tables and raise the row limit

1. Click the **Data** icon (cylinder) › **Add data** › tick **Configuration Items**, **Device Types**, **Decommission Logs**, **CI Histories**, **Settings**.
2. **Settings** (gear, top) › **General** › **Data row limit** › set to `2000`.

**About delegation.** The CMDB has more rows than the app will download. So every list and count must be worked out by Dataverse, not the app. The formulas below are written that way. If you ever see a **yellow warning triangle** on a control, the formula isn't delegable and will quietly miss rows; fix it before moving on.

### 7.3 The Browse screen

1. In the Tree view, rename **Screen1** to `scrBrowse`.
2. **Insert** › **Text label**. Rename it `lblTitle`, set **Text** to `"Hardware CMDB"`, drag it to the top left.
3. **Insert** › **Drop down**. Rename it `drpView`. Set **Items** to:
   ```
   ["Active", "Project", "Expired warranties", "Inventory due (90 days)", "Inventory overdue",
    "Refresh due", "Refresh in 180 days", "Missing from sources", "Retired",
    "No property account", "No location", "No serial", "All"]
   ```
4. **Insert** › **Drop down** again. Rename it `drpProject`. Set **Items** to `Choices('Project (Configuration Items)')` and **Visible** to `drpView.Selected.Value = "Project"`.
   (When you type `Choices(`, Power Apps suggests the exact name of the Project choice. Use its suggestion if it differs.)
5. **Insert** › **Text input**. Rename it `txtSearch`. Set **HintText** to `"Search name, serial or asset ID"`.
6. **Insert** › **Vertical gallery** (choose a layout with **Title and subtitle**). Rename it `galCIs` and size it to fill most of the screen. Set its **Items** to:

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
                "Active",
                    Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.Active),
                "Project",
                    Filter('Configuration Items', Project = drpProject.Selected.Value),
                "Expired warranties",
                    Filter('Configuration Items',
                        'Warranty end (override)' <= today ||
                        (IsBlank('Warranty end (override)') && 'Warranty end (source)' <= today)),
                "Inventory due (90 days)",
                    Filter('Configuration Items', IsBlank('Last inventory') || 'Last inventory' <= DateAdd(today, -dueDays, TimeUnit.Days)),
                "Inventory overdue",
                    Filter('Configuration Items', IsBlank('Last inventory') || 'Last inventory' <= DateAdd(today, -overdueDays, TimeUnit.Days)),
                "Refresh due",
                    Filter('Configuration Items', 'Refresh year' <= Year(today)),
                "Refresh in 180 days",
                    Filter('Configuration Items',
                        'Refresh year' = If(DateDiff(today, Date(Year(today), 12, 31)) <= 180, Year(today), -1)),
                "Missing from sources",
                    Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.'Missing from sources'),
                "Retired",
                    Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.Retired),
                "No property account",
                    Filter('Configuration Items', IsBlank('Property account')),
                "No location",
                    Filter('Configuration Items', IsBlank(Location)),
                "No serial",
                    Filter('Configuration Items', IsBlank('Serial number') && 'Device type' <> "Virtual Machine"),
                'Configuration Items'
            ),
            txtSearch.Text,
            Name, 'Serial number', 'Asset ID'
        ),
        'CI number'
    )
)
```

   > If the formula bar underlines `Name, 'Serial number', 'Asset ID'` in red, your version wants quoted internal names instead. Open the table in Teams, click each column header › **Edit column** › **Advanced options**, copy its **Logical name** (something like `cr8a1_serialnumber`), and use `"cr8a1_serialnumber"` with quotes.

7. Inside the gallery, click the first row's **Title** label and set **Text** to `ThisItem.'CI number' & "  " & ThisItem.Name`. Set the **Subtitle** label's **Text** to:
   ```
   ThisItem.'Device type' & " · " & ThisItem.Location & " · " & ThisItem.'Serial number'
   ```
8. **Status lights.** With the gallery's first row selected, **Insert** › **Icons** › **Circle**. Rename it `icoInv`, place it at the right of the row, and set **Color** to:
   ```
   With(
       { d: DateDiff(ThisItem.'Last inventory', Today()) },
       If(IsBlank(ThisItem.'Last inventory') || d > 365, Color.Red, d > 335, Color.Orange, Color.Green)
   )
   ```
   Add a second circle `icoRefresh` with **Color**:
   ```
   If(IsBlank(ThisItem.'Refresh year'), Color.Gray, ThisItem.'Refresh year' <= Year(Today()), Color.Red, Color.Green)
   ```
   Add a small label above them reading `Inv  Refresh` so people know which is which.
9. **Count label:** **Insert** › **Text label**, rename `lblCount`, **Text**:
   ```
   CountRows(galCIs.AllItems) & If(CountRows(galCIs.AllItems) >= 100, "+", "") & " shown"
   ```
   (The gallery loads rows in pages as you scroll, so this is "at least" that many. Exact totals are on the dashboard.)
10. **New button:** **Insert** › **Button**, rename `btnNew`, **Text** `"New CI"`, **OnSelect**:
    ```
    Set(gblCI, Blank()); NewForm(frmCI); Navigate(scrDetail)
    ```
11. **Open a CI:** select the gallery and set its **OnSelect** to:
    ```
    Set(gblCI, ThisItem); EditForm(frmCI); Navigate(scrDetail)
    ```
12. **Navigation buttons** at the top: three buttons with **Text** `"Batch search"`, `"Dashboard"`, `"Decommission log"` and **OnSelect** `Navigate(scrBatch)`, `Navigate(scrDashboard)`, `Navigate(scrDecom)`. (They'll show errors until you create those screens; that's fine.)

### 7.4 The CI detail screen

1. **New screen** (top toolbar or right-click in the Tree view) › **Blank**. Rename it `scrDetail`.
2. **Back button:** **Insert** › **Icons** › **Back arrow**, **OnSelect** `Back()`.
3. **Insert** › **Edit form**. Rename it `frmCI`. Set:
   - **DataSource:** `'Configuration Items'`
   - **Item:** `gblCI`
   - **Columns:** `2`
4. In the **Properties** panel, click **Edit fields** › **Add field**, and add the fields in this order (drag to reorder):
   - Identification: CI number, Name, Device type, Manufacturer, Model, Part number, Serial number, Asset ID
   - Location: Location, Room, Rack, Rack position
   - Lifecycle: Manufacture year, Refresh year, Date acquired, Last inventory, Warranty end (source), Warranty end (override), End of life (source), End of life (override), End of support (source), End of support (override)
   - Status: Record status, Operational status, Project, Classification system, Directorate
   - Finance: Property account, Acquisition cost, Funding code, Contract (source), Contract (override), CLIN, CAGE code
   - Network: IP address, MAC address, Last user
   - Sources: Sources, Last seen in sources, Match key
5. **Make load fields read-only.** In the Tree view, expand `frmCI`. For each of these cards, select the card and set **DisplayMode** to `DisplayMode.View`:
   CI number, Name, Device type, Manufacturer, Model, Part number, Serial number, Asset ID, Location, Room, Rack, Manufacture year, Refresh year, Date acquired, Last inventory, all three **(source)** cards, Property account, Acquisition cost, Funding code, Contract (source), CAGE code, IP address, MAC address, Last user, Sources, Last seen in sources, Match key.
   (If a card's property is locked, click **Unlock to change properties** in the Properties panel's **Advanced** tab first.)
   > **New CIs created by hand** need some of these filled. If you want people to add CIs manually, change those cards' **DisplayMode** to `If(frmCI.Mode = FormMode.New, DisplayMode.Edit, DisplayMode.View)`, and set **Match key** to the serial number when they do.
6. **Calculated values.** Add a **Text label** to the right of the form, rename `lblCalc`, and set **Text** to:
   ```
   With(
       {
           w: Coalesce(gblCI.'Warranty end (override)', gblCI.'Warranty end (source)'),
           e: Coalesce(gblCI.'End of life (override)', gblCI.'End of life (source)'),
           s: Coalesce(gblCI.'End of support (override)', gblCI.'End of support (source)')
       },
       "Asset age: " & If(IsBlank(gblCI.'Manufacture year'), "unknown", Text(Year(Today()) - gblCI.'Manufacture year') & " years") & Char(10) &
       "Warranty: " & If(IsBlank(w), "unknown", If(w < Today(), "expired " & Text(w, "dd mmm yyyy"), Text(DateDiff(Today(), w)) & " days left")) & Char(10) &
       "End of life: " & If(IsBlank(e), "—", Text(e, "dd mmm yyyy")) & Char(10) &
       "End of support: " & If(IsBlank(s), "—", Text(s, "dd mmm yyyy")) & Char(10) &
       "Contract: " & Coalesce(gblCI.'Contract (override)', gblCI.'Contract (source)', "—") & Char(10) &
       "Est. renewal cost: " & If(IsBlank(gblCI.'Acquisition cost'), "—", Text(gblCI.'Acquisition cost' * 1.1, "$#,##0.00"))
   )
   ```
7. **Remember the original values** so you can log what changed. Select `scrDetail` and set its **OnVisible** to:
   ```
   Set(gblOriginal, gblCI)
   ```
8. **Save button:** **Insert** › **Button**, rename `btnSave`, **Text** `"Save"`, **OnSelect** `SubmitForm(frmCI)`.
9. **After saving, write History.** Select `frmCI` and set **OnSuccess** to:
   ```
   With(
       {
           saved: frmCI.LastSubmit,
           changes: Concat(
               Filter(
                   Table(
                       { f: "Rack position",            o: gblOriginal.'Rack position',            n: frmCI.LastSubmit.'Rack position' },
                       { f: "CLIN",                     o: gblOriginal.CLIN,                       n: frmCI.LastSubmit.CLIN },
                       { f: "Contract (override)",      o: gblOriginal.'Contract (override)',      n: frmCI.LastSubmit.'Contract (override)' },
                       { f: "Classification system",    o: gblOriginal.'Classification system',    n: frmCI.LastSubmit.'Classification system' },
                       { f: "Directorate",              o: gblOriginal.Directorate,                n: frmCI.LastSubmit.Directorate },
                       { f: "Warranty end (override)",  o: Text(gblOriginal.'Warranty end (override)', "yyyy-mm-dd"),  n: Text(frmCI.LastSubmit.'Warranty end (override)', "yyyy-mm-dd") },
                       { f: "End of life (override)",   o: Text(gblOriginal.'End of life (override)', "yyyy-mm-dd"),   n: Text(frmCI.LastSubmit.'End of life (override)', "yyyy-mm-dd") },
                       { f: "End of support (override)",o: Text(gblOriginal.'End of support (override)', "yyyy-mm-dd"),n: Text(frmCI.LastSubmit.'End of support (override)', "yyyy-mm-dd") },
                       { f: "Operational status",       o: Text(gblOriginal.'Operational status'), n: Text(frmCI.LastSubmit.'Operational status') },
                       { f: "Project",                  o: Text(gblOriginal.Project),              n: Text(frmCI.LastSubmit.Project) },
                       { f: "Record status",            o: Text(gblOriginal.'Record status'),      n: Text(frmCI.LastSubmit.'Record status') }
                   ),
                   Coalesce(o, "") <> Coalesce(n, "")
               ),
               f & ": " & Coalesce(o, "(blank)") & " → " & Coalesce(n, "(blank)"),
               "; "
           )
       },
       If(
           IsBlank(gblOriginal) || !IsBlank(changes),
           Patch(
               'CI Histories',
               Defaults('CI Histories'),
               {
                   'Configuration item': saved,
                   'Changed on': Now(),
                   'Changed by': User().FullName,
                   Change: If(IsBlank(gblOriginal), "Created", changes)
               }
           )
       );
       Set(gblCI, saved);
       Set(gblOriginal, saved);
       Notify("Saved", NotificationType.Success)
   )
   ```
   This only lists the fields people edit; load fields can't change in the app.
10. **History list.** **Insert** › **Vertical gallery** (layout **Title and subtitle**), below the form. Rename `galHistory`. **Items**:
    ```
    Sort(Filter('CI Histories', 'Configuration item'.'Configuration Item' = gblCI.'Configuration Item'), 'Changed on', SortOrder.Descending)
    ```
    Title **Text** `Text(ThisItem.'Changed on', "dd mmm yyyy hh:mm") & " · " & ThisItem.'Changed by'`, subtitle **Text** `ThisItem.Change`. Set **Visible** to `!IsBlank(gblCI)`.
    > `'Configuration item'.'Configuration Item'` compares the lookup's row ID with this CI's row ID. If Power Apps suggests a different name for the ID, use its suggestion.
11. **Decommission list** for this CI: same as step 10 with **Items**
    `Filter('Decommission Logs', 'Configuration item'.'Configuration Item' = gblCI.'Configuration Item')`, title `Text(ThisItem.'Date of action', "dd mmm yyyy") & " · " & Text(ThisItem.Action)`, subtitle `ThisItem.Reason`.

### 7.5 The Retire button

1. On `scrDetail`, **Insert** › **Drop down**, rename `drpRetireAction`, **Items** `Choices('Action (Decommission Logs)')`.
2. **Insert** › **Text input**, rename `txtRetireReason`, **Mode** `TextMode.MultiLine`, **HintText** `"Reason and ticket number"`.
3. **Insert** › **Button**, rename `btnRetire`, **Text** `"Retire CI"`, **Visible** `!IsBlank(gblCI) && gblCI.'Record status' <> 'Record status (Configuration Items)'.Retired`.
4. Set its **OnSelect** to:
   ```
   If(
       IsBlank(drpRetireAction.Selected) || IsBlank(Trim(txtRetireReason.Text)),
       Notify("Choose an action and enter a reason first", NotificationType.Error),
       Patch('Configuration Items', gblCI, { 'Record status': 'Record status (Configuration Items)'.Retired });
       Patch('Decommission Logs', Defaults('Decommission Logs'), {
           Name: "Retired " & gblCI.'CI number',
           'Configuration item': gblCI,
           'Date of action': Today(),
           Action: drpRetireAction.Selected.Value,
           Reason: txtRetireReason.Text
       });
       Patch('CI Histories', Defaults('CI Histories'), {
           'Configuration item': gblCI,
           'Changed on': Now(),
           'Changed by': User().FullName,
           Change: "Retired: " & drpRetireAction.Selected.Value & " — " & txtRetireReason.Text
       });
       Set(gblCI, LookUp('Configuration Items', 'Configuration Item' = gblCI.'Configuration Item'));
       Set(gblOriginal, gblCI);
       Reset(txtRetireReason);
       Notify("Retired", NotificationType.Success)
   )
   ```
   Retiring never deletes the row, so the asset stays searchable in the **Retired** view.

### 7.6 CI numbers without Autonumber

Skip this section if your **CI number** column is Autonumber.

1. **New CIs.** At the very start of `frmCI`'s **OnSuccess** (before `With(`), add:
   ```
   If(
       IsBlank(frmCI.LastSubmit.'CI number'),
       With(
           { setting: LookUp(Settings, Name = "Next CI number") },
           Patch('Configuration Items', frmCI.LastSubmit, { 'CI number': "HW-" & Text(Value(setting.Value), "000000") });
           Patch(Settings, setting, { Value: Text(Value(setting.Value) + 1) })
       )
   );
   ```
2. **Rows that came from the load.** Add a button on `scrBrowse` named `btnNumberAll`, **Text** `"Number all CIs"`, visible only to you (for example **Visible** `User().Email = "<your email>"`). **OnSelect**:
   ```
   With(
       {
           rows: Filter('Configuration Items', IsBlank('CI number')),
           setting: LookUp(Settings, Name = "Next CI number")
       },
       With(
           { start: Value(setting.Value), n: CountRows(rows) },
           ForAll(
               Sequence(n),
               Patch('Configuration Items', Index(rows, Value), { 'CI number': "HW-" & Text(start + Value - 1, "000000") })
           );
           Patch(Settings, setting, { Value: Text(start + n) });
           Notify(n & " CIs numbered", NotificationType.Success)
       )
   )
   ```
   The starting number is read once and each row gets the next one in sequence, so no two rows can get the same number.
   Press it, wait, and press it again until the browse list has no blank CI numbers (each press handles up to 2,000 rows). Then press it after each load to number new assets, or hide it once the flow in Part 8.1 is running and numbering there.

### 7.7 The Batch search screen

1. **New screen** › **Blank**, rename `scrBatch`. Add a back arrow (`Back()`).
2. **Insert** › **Text input**, rename `txtSerials`, **Mode** `TextMode.MultiLine`, make it tall, **HintText** `"Paste serial numbers, one per line"`.
3. **Insert** › **Button**, rename `btnBatch`, **Text** `"Search"`, **OnSelect**:
   ```
   ClearCollect(
       colBatch,
       Filter(
           ForAll(
               Filter(Split(txtSerials.Text, Char(10)), !IsBlank(Trim(Value))),
               LookUp('Configuration Items', 'Match key' = Upper(Substitute(Substitute(Trim(ThisRecord.Value), " ", ""), Char(13), "")))
           ),
           !IsBlank('Match key')
       )
   );
   Set(gblBatchAsked, CountRows(Filter(Split(txtSerials.Text, Char(10)), !IsBlank(Trim(Value)))))
   ```
4. **Insert** › **Vertical gallery**, rename `galBatch`, **Items** `colBatch`, with the same title and subtitle as `galCIs`. **OnSelect** `Set(gblCI, ThisItem); EditForm(frmCI); Navigate(scrDetail)`.
5. **Insert** › **Text label**, **Text** `CountRows(colBatch) & " of " & gblBatchAsked & " found"`.

### 7.8 The Dashboard screen

1. **New screen** › **Blank**, rename `scrDashboard`, add a back arrow.
2. Add four **Text labels** for the headline numbers, with these **Text** formulas:

| Label | Text |
|---|---|
| `lblTotal` | `"Active assets: " & CountRows(Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.Active))` |
| `lblValue` | `"Portfolio value: " & Text(Sum(Filter('Configuration Items', 'Record status' = 'Record status (Configuration Items)'.Active), 'Acquisition cost'), "$#,##0")` |
| `lblExpired` | `"Expired warranties: " & CountRows(Filter('Configuration Items', 'Warranty end (override)' <= Today() \|\| (IsBlank('Warranty end (override)') && 'Warranty end (source)' <= Today())))` |
| `lblRefresh` | `"Due for refresh: " & CountRows(Filter('Configuration Items', 'Refresh year' <= Year(Today())))` |

   (Type `||`, not `\|\|`; the backslashes are only there so this table displays.)
3. **Assets by type chart.** **Insert** › **Charts** › **Column chart**. Select the chart itself (inside the group) and set **Items** to:
   ```
   Sort(
       ForAll(
           'Device Types',
           {
               Type: ThisRecord.Name,
               Count: CountRows(Filter('Configuration Items', 'Device type' = ThisRecord.Name))
           }
       ),
       Count,
       SortOrder.Descending
   )
   ```
   Set **Labels** to `Type` and **Series1** to `Count` if they don't pick them up automatically.
4. Want more charts (by property account, by status)? Copy the pattern: a list of values, and one `CountRows(Filter(...))` per value.

> **Power BI** gives much better reports if it can connect to your team's environment (plan, section 1.3, test T4). It's optional; this screen covers the basics.

### 7.9 The Decommission log screen

1. **New screen** › **Blank**, rename `scrDecom`, add a back arrow.
2. **Insert** › **Vertical gallery**, rename `galDecom`, **Items**:
   ```
   Sort('Decommission Logs', 'Date of action', SortOrder.Descending)
   ```
   Title `Text(ThisItem.'Date of action', "dd mmm yyyy") & " · " & ThisItem.'Configuration item'.'CI number' & " · " & Text(ThisItem.Action)`, subtitle `ThisItem.Reason`.
3. Optionally add an **Edit form** for `'Decommission Logs'` with **Item** `galDecom.Selected`, so people can fill in From, To and Remarks.

### 7.10 Save and preview

1. **Save** (top right, or **Ctrl+S**).
2. Press **F5** to preview. Try every view, open a CI, change an override, save, and check a History line appears. Press **Esc** to return.
3. Look over the Tree view for **yellow triangles** or red errors and fix them before going on (Part 10 lists the usual causes).

---

## Part 8: Build the flows

### 8.1 Mark missing assets (daily)

1. In Teams: **Power Apps** › **Build** › **Configuration Management** › **See all** › **Cloud flows** › **New** › **Scheduled cloud flow** (or open **Power Automate** in Teams and create it there, choosing the **Configuration Management** environment).
2. Name: `CMDB – Mark missing assets`. Repeat every **1 Day**, at a time after the dataflow refresh. **Create**.
3. **+ New step** › search **Dataverse** › **List rows**.
   - **Table name:** Configuration Items.
   - Click **Show advanced options**. In **Filter rows**, type the filter below, using your columns' **logical names** (table › column › **Edit column** › **Advanced options**) and the **value** of the *Active* choice (shown next to each option when you edit the Record status column):
     ```
     cr8a1_recordstatus eq <Active value> and cr8a1_lastseeninsources lt @{formatDateTime(addDays(utcNow(), -7), 'yyyy-MM-dd')}
     ```
     To insert the `@{…}` part, click in the box where it goes, choose **Expression**, paste `formatDateTime(addDays(utcNow(), -7), 'yyyy-MM-dd')`, and click **OK**.
4. **+ New step** › **Dataverse** › **Update a row**. **Table name:** Configuration Items. **Row ID:** pick **Configuration Item** (the unique identifier) from the **Dynamic content** list under *List rows*. Power Automate wraps the step in **Apply to each** automatically. Set **Record status** to **Missing from sources**.
5. After the loop (outside **Apply to each**), **+ New step** › **Microsoft Teams** › **Post message in a chat or channel**. Post as **Flow bot**, in **Channel**, team **Configuration Management**, channel **CMDB**. Message:
   `Assets newly marked "Missing from sources": @{length(outputs('List_rows')?['body/value'])}. Open the CMDB app › Missing from sources to review.`
   (Use **Expression** for the `length(...)` part.)
6. **Save**, then **Test** › **Manually** › **Test** to try it once.

**On the Excel import route (5B)**, the load only runs weekly, so change `-7` to `-14` in the filter. Otherwise assets would be flagged missing just because the import is a day late.

**If Autonumber wasn't available,** add a second **List rows** to this flow for rows where `cr8a1_cinumber eq null`, and number them in a loop the same way the *Number all CIs* button does, reading and updating the *Next CI number* setting each time. Or keep pressing the button after each load.

### 8.2 Monthly export and backup

This replaces the macros' report workbooks and doubles as your backup.

1. **Cloud flows** › **New** › **Scheduled cloud flow**. Name `CMDB – Monthly export`, every **1 Month**.
2. **Dataverse** › **List rows**, table **Configuration Items**. Open the step's **…** › **Settings** › turn on **Pagination**, threshold `10000`. **Done**.
3. **+ New step** › **Data Operation** › **Create CSV table**. **From:** **value** (from *List rows*). Columns: **Automatic**.
4. **+ New step** › **SharePoint** › **Create file**. Site: your site. Folder: a `CMDB Exports` folder in the restricted library. File name: expression `concat('Configuration Items ', formatDateTime(utcNow(), 'yyyy-MM-dd'), '.csv')`. File content: **Output** of *Create CSV table*.
5. Repeat steps 2–4 in the same flow for **Decommission Logs** and **CI Histories**.
6. **Save** and **Test**.

### 8.3 Monthly health audit

1. **Cloud flows** › **New** › **Scheduled cloud flow**, `CMDB – Health audit`, every **1 Month**.
2. **Dataverse** › **List rows**, Configuration Items, **Filter rows**:
   ```
   cr8a1_recordstatus eq <Active value> and (cr8a1_propertyaccount eq null or cr8a1_location eq null or (cr8a1_serialnumber eq null and cr8a1_devicetype ne 'Virtual Machine') or cr8a1_lastinventory eq null or cr8a1_lastinventory lt @{formatDateTime(addDays(utcNow(), -365), 'yyyy-MM-dd')})
   ```
   Turn on pagination as in 8.2.
3. **Create CSV table** from the result, choosing **Custom** columns: CI number, Name, Serial number, Property account, Location, Last inventory.
4. **Office 365 Outlook** › **Send an email (V2)** to the CM lead, subject `CMDB health audit`, with the CSV attached (**Attachments Name** `Health audit.csv`, **Content** the CSV output).

> The workbook's audit flagged last inventory older than **30** days, while every other check uses 335/365 days. This flow uses 365. Confirm which one is meant and change the `-365` if needed.

---

## Part 9: Publish, test and cut over

### 9.1 Publish to Teams

1. In the app designer: **Save**, then **Publish to Teams** (top right) › **Next**.
2. Find **Configuration Management** in the list, expand it, and click **+** next to the **CMDB** channel. **Save and close**.
3. In Teams, go to the **CMDB** channel: the app is a tab at the top. Everyone in the team can use it.

After any change to the app later: **Save** › **Publish to Teams** again. People see the new version next time they open the tab.

### 9.2 Test checklist

Go through this with a colleague before the parallel run:

| # | Test | Expected |
|---|---|---|
| 1 | Each view in the drop-down | A sensible list; no yellow triangles |
| 2 | Search for a serial you know | The asset appears |
| 3 | Open a CI, change **Warranty end (override)**, save | Saved message; History line shows the change; warranty in the summary updates |
| 4 | Try to edit **Serial number** | It's read-only |
| 5 | Batch search with 10 serials, one of them made up | "9 of 10 found" |
| 6 | Retire a test CI | Status Retired; a Decommission Log row; a History line |
| 7 | Run the dataflow (or import) again | No duplicate rows; your override from test 3 is still there |
| 8 | Run *Mark missing assets* | Only assets not seen for 7+ days are flagged |
| 9 | Run *Monthly export* | CSV files appear in the exports folder |
| 10 | A member who isn't an owner opens the tab | Can browse and edit CIs; can't edit Device Types or Settings |

### 9.3 Parallel run (2 weeks)

1. Everyone keeps using Excel **for reading only**. All edits happen in the app.
2. Each week, compare:
   - Count per device type (dashboard chart vs Excel pivot). Dataverse is lower because duplicates are gone; check the difference is only duplicates.
   - Total acquisition cost vs **Portfolio Value** on `Pivot_Worker`.
   - Expired warranties. Dataverse will be **much higher**, because the workbook never applied the registry's warranty dates. That's expected.

### 9.4 Cut over

- **Dataflow route:** remove the macro buttons from the workbook, protect every sheet, save it as `…_ARCHIVE_<date>.xlsx` (no macros) in the restricted library with its CUI marking.
- **Excel import route:** the workbook stays as the merge step. Delete the Asset Master, Registries and dashboard sheets, keep the queries and `Asset_Master_Table`, remove every macro button, and keep doing the weekly refresh and import (Part 5B).
- Tell the team the app is now the CMDB.

---

## Part 10: Troubleshooting

| Problem | Likely cause | Fix |
|---|---|---|
| Yellow triangle on a gallery or label | The formula isn't delegable | Look for `in`, `Len`, `Left`, `GroupBy`, maths on a column inside `Filter`, or a choice compared with text. Rewrite with the patterns in Part 7 |
| A view shows fewer rows than Excel | Delegation, or the load skipped rows | Check for triangles; then compare Match keys between Excel and the table |
| Red error "Name isn't valid" in a formula | A table, column or control name differs from the guide | Retype the name and pick Power Apps' suggestion from the list |
| `Choices('Project (Configuration Items)')` errors | The choice has a different internal name | Type `Choices(` and pick the suggestion that mentions Project |
| Dataflow refresh failed | A source file changed columns, or sign-in expired | Open the dataflow, look at the failing query's steps; re-enter credentials under **Manage connections** |
| Import says "duplicate key" | Two rows in the file have the same Match key | Remove duplicates in Power Query (5A.3) or in the file |
| Import won't map a choice column | A value doesn't match an option exactly | Fix spellings in the file, or add the missing option to the column |
| Flow "List rows" filter error | Wrong logical name or choice value | Copy names from **Edit column** › **Advanced options**; choice values are numbers, not text |
| Flow only returns 5,000 rows | Pagination is off | Step **…** › **Settings** › **Pagination** on |
| Flow fails with "rate limit" or "too many requests" | Daily flow action limit | Don't loop over every asset; filter first so only rows needing a change are processed |
| A member can't open the app | They're not in the team, or the app wasn't published | Add them to the team; **Publish to Teams** again |
| Someone can edit Device Types | Table permission set to Collaborate | Table › **Manage permissions** › Members: **Reference** |
| Changes in the app don't show for others | They have an old version open | Close and reopen the tab |

If you're stuck on a step, note the step number and the exact error text, and check the matching section of [CMDB-Migration-Plan.md](CMDB-Migration-Plan.md) for the reasoning behind it.
