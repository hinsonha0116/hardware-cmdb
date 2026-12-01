# CMDB scripted build guide: Dataverse for Teams

*Written 1 Dec 2026. A shorter route through [CMDB-Build-Guide.md](CMDB-Build-Guide.md) (the "main guide") that uses the scripts in this repository wherever Dataverse for Teams allows them.*

This guide follows the same order as the main guide. Where a script does the work, the steps are here. Where it can't, this guide sends you to the right part of the main guide, so keep both open.

> **Handling:** the source workbook holds CUI. Keep the source exports and the filled-in mapping workbook in the restricted SharePoint library only: not on your Desktop, in Documents, in a synced personal OneDrive, or in this repository. The scripts never contain data; you type names and people on the command line.

## What's scripted and what isn't

Dataverse for Teams gives scripts no API access, so the tables can't be created by script in the team's environment. Everything around them can:

| Step | How | Time |
|---|---|---|
| 1. Your PC and the PnP sign-in | By hand, once | 15–30 min (plus admin approval if needed) |
| 2. Team checks and the two tests | By hand (main guide Parts 1–2) | 45 min |
| 3. CMDB channel, restricted library, folders, mapping workbook | **Scripts** | 10 min |
| 4. Tables | By hand (main guide Part 4) | 1½–2 hours |
| 5. Load the data | By hand (main guide Part 5) | 2–4 days |
| 6. First load and overrides | By hand (main guide Part 6) | 1–2 days |
| 7. The app | **Paste each screen**, then finish by hand | ½–1 day, then testing |
| 8. Flows | By hand (main guide Part 8) | 1–2 days |
| 9. Publish, test, parallel run, cut over | By hand (main guide Part 9) | 2–3 weeks elapsed |

> **Dataverse for Teams is being retired.** Environments that haven't been upgraded to full Dataverse are suspended on **15 Sep 2027** and deleted on 30 Oct 2027. Before you load real data, agree with your admins who will upgrade the team's environment and pay for the licences that follows. See [scripts/README.md](scripts/README.md). After the upgrade, `scripts/Provision-CmdbTables.ps1` can build the tables in any other environment in minutes.

---

## Step 1: Set up your PC (once)

### 1.1 Install PowerShell 7

The scripts need PowerShell 7.4 or later. Windows only comes with 5.1.

1. Open **Windows PowerShell** from the Start menu.
2. Run:
   ```powershell
   winget install Microsoft.PowerShell
   ```
3. Close it. From now on, open **PowerShell 7** (search Start for `pwsh`). Every command in this guide runs there.
4. Allow local scripts to run (once):
   ```powershell
   Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
   ```

If `winget` isn't allowed on your PC, ask IT to install PowerShell 7.

### 1.2 Get the scripts

1. Download this repository: on GitHub, **Code** › **Download ZIP**, or `git clone` it.
2. Unzip it to a folder of your choice, for example `C:\CMDB-scripts`. The repository holds no data, so any folder is fine.
3. If you downloaded the ZIP, unblock the scripts (once):
   ```powershell
   Get-ChildItem C:\CMDB-scripts -Recurse -Filter *.ps1 | Unblock-File
   ```

### 1.3 Get a PnP sign-in (client ID)

The SharePoint script signs in through an app registration in your tenant's Entra ID. You need its **client ID**, a GUID.

- **If the change request portal was set up with `Provision-ChangeRequestLists.ps1`**, reuse its client ID. That app registration already has SharePoint rights.
- **Otherwise,** register one:
  ```powershell
  Install-Module PnP.PowerShell -Scope CurrentUser
  Register-PnPEntraIDAppForInteractiveLogin -ApplicationName "PnP CMDB" -Tenant <yourtenant>.onmicrosoft.com -Interactive
  ```
  Add `-AzureEnvironment USGovernmentHigh` (GCC High) or `USGovernmentDoD` if your tenant is in a US government cloud. Copy the **client ID** it prints.

  If you aren't allowed to register apps, or the registration needs **admin consent**, ask your Entra ID admin. It needs delegated permissions: SharePoint `AllSites.FullControl`, and Microsoft Graph `Group.ReadWrite.All` and `Channel.Create` (for the channel).

### 1.4 Collect what the scripts ask for

Write these down. Keep the note somewhere private, not in the repository:

| Value | Where to find it |
|---|---|
| **Team site address** | In the Configuration Management team: **Files** tab › **Open in SharePoint**. Copy the address up to and including `/sites/<name>`, for example `https://contoso.sharepoint.com/sites/ConfigurationManagement` |
| **Cloud** | `Commercial` unless your tenant is GCC, GCC High or DoD. Your SharePoint address ends in `.sharepoint.us` for GCC High and DoD |
| **Source folder names** | The six folders under the workbook's **CMDB Sources** folder |
| **CMDB editors** | Sign-in names (email-style UPNs) of the people who may see the raw exports |

---

## Step 2: Team checks and the two tests (by hand)

Do these in the main guide:

1. **Part 1.1 Check the team.** Members, guests and owners. Don't skip this: everyone in the team can read the CMDB.
2. **Parts 1.3 and 1.4.** Open Power Apps in Teams and check the environment exists.
3. **Part 2 Two quick tests.** These tell you whether you can use a Dataflow (route 5A or 5B), whether keys work, and whether **Autonumber** is available. Write the results down.

Skip **Part 1.2**: the script creates the channel.

---

## Step 3: Channel, library and mapping workbook (scripts)

### 3.1 Make the empty mapping workbook

In PowerShell 7:

```powershell
cd C:\CMDB-scripts\scripts
./New-CmdbMappingsWorkbook.ps1 -Path "C:\CMDB-scripts\CMDB Mappings.xlsx"
```

This creates `CMDB Mappings.xlsx` with four empty named tables (TypeMap, TypeInfo, MfrMap, LocationMap). It holds no data yet, so it's fine on your PC for now. The next script uploads it, and you fill it in **in SharePoint** (3.4), never in this local copy.

### 3.2 Preview the SharePoint changes

Run the script with `-WhatIf` first. It shows what it would do without changing anything:

```powershell
./Provision-CmdbSharePoint.ps1 `
    -SiteUrl "<team site address>" `
    -ClientId "<client ID>" `
    -TeamName "Configuration Management" `
    -SourceFolders "<folder 1>","<folder 2>","<folder 3>","<folder 4>","<folder 5>","<folder 6>" `
    -CmdbEditors "<editor 1 UPN>","<editor 2 UPN>" `
    -MappingsWorkbook "C:\CMDB-scripts\CMDB Mappings.xlsx" `
    -Cloud Commercial `
    -WhatIf
```

A browser window opens for you to sign in. Read the **What if:** lines it prints: one channel, one library, its permissions, the editors, eight folders and one upload.

### 3.3 Run it for real

Press the up arrow, delete `` -WhatIf`` from the end, and press Enter. When it finishes it prints `Done` and what's left to do by hand.

| If you see | Do this |
|---|---|
| An error mentioning the channel, or `Forbidden` on `Add-PnPTeamsChannel` | Your sign-in can't create channels. Create the **CMDB** channel by hand (main guide 1.2), then run the script again with `-SkipChannel` added |
| `Access denied` on the library | You aren't an owner of the team site. Ask a team owner to run it |
| `Team ... not found` | Check `-TeamName` is spelled exactly as in Teams |

The script is safe to run again: it only adds what's missing. To give someone else access later, run it again with just their name in `-CmdbEditors`.

### 3.4 Check the library and fill in the mappings

1. Open the team site in the browser. In **Site contents** you'll see **CMDB Sources**.
2. Open it › **Settings** (gear) › **Library settings** › **Permissions for this document library**. You should see the site **Owners** group and your CMDB editors, and **not** the Members or Visitors groups. If they're there, remove them.
3. Move the six source exports into their folders in **CMDB Sources**. Use the **Move to** command from wherever they are now; don't download and re-upload copies.
4. Open **CMDB Mappings** › `CMDB Mappings.xlsx` with **Open in Desktop App** and fill the four tables from the old workbook's **Calculations** and **Pivot_Worker** sheets, as described in main guide **Part 3.2**, step 3. Save and close.
5. Delete the empty local copy: `Remove-Item "C:\CMDB-scripts\CMDB Mappings.xlsx"`.

---

## Step 4: Create the tables (by hand)

Dataverse for Teams doesn't allow scripts to create tables, so follow the main guide **Part 4**:

- **4.1** shows the routine for adding a table and its columns.
- **4.2–4.6** list every table and column.
- **4.7** sets the permissions.

To go faster:

- The full list is also in [scripts/cmdb-schema.json](scripts/cmdb-schema.json), in the same order. Keep it open next to the table designer and work down it.
- Spell display names exactly as listed: the app screens you'll paste in Step 7 use them. The plural names Power Apps fills in must be **Configuration Items**, **Device Types**, **Decommission Logs**, **CI Histories** and **Settings**; correct them if they come out differently.
- Use **Autonumber** for **CI number** if Test 2 found it.
- Add the two **Setting** rows (4.6) while you're there.

Then note the table's logical name prefix: open any column › **Edit column** › **Advanced options**. The logical name starts with something like `cr8a1_`. The flows in Step 8 need it.

---

## Step 5: Load the data (by hand)

Follow the main guide **Part 5**: route **5A** (Dataflow) if Test 1 passed, otherwise **5B** (Excel import).

- When 5A.2 asks for the site address, use the team site address from Step 1.4. The source folders are now in the **CMDB Sources** library.
- When 5A.4 asks for the mapping file, it's `CMDB Sources/CMDB Mappings/CMDB Mappings.xlsx`.

---

## Step 6: First load and overrides (by hand)

Follow the main guide **Part 6** (6.1 to 6.4). For **6.1 Fill Device Type**, import the **TypeInfo** table from the mapping workbook in the library.

---

## Step 7: Build the app (paste the screens)

The five screens are in the [app](app/README.md) folder as code: every control, its position and its formula. You create five empty screens and paste one file into each.

### 7.1 Create the app and connect the tables

1. In Teams: **Power Apps** › **Build** › **Configuration Management** › **New** › **App**. Name it `CMDB` and click **Save**. The designer opens.
2. Click the **Data** icon (cylinder, left) › **Add data**, and add **Configuration Items**, **Device Types**, **Decommission Logs**, **CI Histories** and **Settings**.
3. **Settings** (gear, top) › **General** › **Data row limit** › `2000`.

### 7.2 Create the five empty screens

1. In the **Tree view**, double-click **Screen1** and rename it `scrBrowse`.
2. **New screen** › **Blank**. Rename it `scrDetail`.
3. Repeat for `scrBatch`, `scrDashboard` and `scrDecom`.

Create all five before pasting anything, because the screens refer to each other. Spell the names exactly.

### 7.3 Paste each screen

For each screen, in this order: `scrBrowse`, `scrDetail`, `scrBatch`, `scrDashboard`, `scrDecom`.

1. In PowerShell 7:
   ```powershell
   cd C:\CMDB-scripts\app
   ./Copy-CmdbScreen.ps1 scrBrowse
   ```
   It copies the screen's controls to the clipboard.
2. In the designer, click the **scrBrowse** screen in the Tree view (the screen itself, not a control on it).
3. Press **Ctrl+V**. The first time, the browser asks to allow clipboard access: click **Allow**.
4. The controls appear on the screen and in the Tree view, already named.

Some formulas will show red errors until every screen is pasted; that's expected.

**If the paste fails,** see [app/README.md](app/README.md), *If a paste is refused*. In short:
- **A message about a control version:** insert one control of that type by hand, right-click it › **Copy code**, and copy its `Control:` line into the YAML file.
- **The gallery won't paste:** insert a blank vertical gallery with that name and paste only its child controls into it.
- **There's no paste option at all:** your version of Power Apps in Teams doesn't support it. Build the screen by hand from main guide Part 7, copying each formula from the `.yaml` file instead of typing it.

### 7.4 Finish the detail screen

These can't be pasted:

1. **Screen property.** Select `scrDetail` in the Tree view, choose **OnVisible** in the property drop-down, and type:
   ```
   Set(gblOriginal, gblCI)
   ```
2. **Form fields.** Select `frmCI` › **Properties** panel › **Edit fields** › **Add field**, and add the fields in this order:
   - Identification: CI number, Name, Device type, Manufacturer, Model, Part number, Serial number, Asset ID
   - Location: Location, Room, Rack, Rack position
   - Lifecycle: Manufacture year, Refresh year, Date acquired, Last inventory, Warranty end (source), Warranty end (override), End of life (source), End of life (override), End of support (source), End of support (override)
   - Status: Record status, Operational status, Project, Classification system, Directorate
   - Finance: Property account, Acquisition cost, Funding code, Contract (source), Contract (override), CLIN, CAGE code
   - Network: IP address, MAC address, Last user
   - Sources: Sources, Last seen in sources, Match key
3. **Read-only cards.** Expand `frmCI` in the Tree view. For each card below, select it and set **DisplayMode** to `DisplayMode.View`. If a property is locked, click **Unlock to change properties** in the **Advanced** tab first.
   CI number, Name, Device type, Manufacturer, Model, Part number, Serial number, Asset ID, Location, Room, Rack, Manufacture year, Refresh year, Date acquired, Last inventory, Warranty end (source), End of life (source), End of support (source), Property account, Acquisition cost, Funding code, Contract (source), CAGE code, IP address, MAC address, Last user, Sources, Last seen in sources, Match key.
   
   Tip: select the first card, hold **Ctrl** and click the rest, then set **DisplayMode** once for all of them.

### 7.5 Finish the other screens

1. **scrDecom:** select `frmDecom` › **Edit fields** › add **From**, **To** and **Remarks** (and anything else people should fill in).
2. **No Autonumber** (from Test 2)? Add the two formulas in main guide **Part 7.6**: the extra lines at the start of `frmCI`'s **OnSuccess**, and the **Number all CIs** button on `scrBrowse`.

### 7.6 Check and save

1. Look through the Tree view for **red errors** and **yellow triangles**. The usual cause is a name that's spelled slightly differently in your tables: click into the formula, retype the name, and pick Power Apps' suggestion. Main guide Part 10 lists the common ones.
2. **Save** (Ctrl+S), then press **F5** and try each screen as in main guide **7.10**.
3. If you had to fix anything in a pasted screen, select its controls, right-click › **Copy code**, and paste the result over the matching `.yaml` file. The next build will then paste cleanly. That file goes in the repository, so check it contains only formulas, no data.

---

## Step 8: Build the flows (by hand)

Follow the main guide **Part 8**: *Mark missing assets*, *Monthly export* and *Health audit*.

- Replace `cr8a1_` in the filters with the prefix you noted in Step 4.
- The `CMDB Exports` folder already exists in the **CMDB Sources** library; the script created it.
- The **CMDB** channel already exists for the *Mark missing* message.

---

## Step 9: Publish, test and cut over (by hand)

Follow the main guide **Part 9**: publish the app to the **CMDB** channel (9.1), work through the test checklist with a colleague (9.2), run Excel and the app side by side for two weeks (9.3), then cut over (9.4).

---

## Checklist

| ✓ | Step | Done when |
|---|---|---|
| ☐ | 1 PC setup | `pwsh` opens; you have a client ID |
| ☐ | 2 Team checks and tests | Members reviewed; test results written down |
| ☐ | 3 Scripts | Library shows only owners and editors; mapping workbook filled in SharePoint |
| ☐ | 4 Tables | Five tables with the plural names above; permissions set |
| ☐ | 5–6 Load | One CI per distinct serial; overrides imported; locations mapped |
| ☐ | 7 App | Five screens pasted; detail form finished; no red errors or yellow triangles |
| ☐ | 8 Flows | All three tested once |
| ☐ | 9 Go-live | Test checklist passed; two clean weekly reconciliations; workbook archived |
