# CMDB app screens as code

The five screens from the build guide's Part 7, with every control, position and formula, written in the YAML that Power Apps Studio accepts when you paste controls. Instead of inserting and renaming 56 controls and typing each formula, you create five empty screens and paste one file into each.

| File | Screen | Guide part |
|---|---|---|
| [scrBrowse.yaml](scrBrowse.yaml) | Views, search, gallery with status lights, count, New CI, navigation | 7.3 |
| [scrDetail.yaml](scrDetail.yaml) | Form with History logging, calculated values, Retire, History and decommission lists | 7.4, 7.5 |
| [scrBatch.yaml](scrBatch.yaml) | Paste serials, search, results | 7.7 |
| [scrDashboard.yaml](scrDashboard.yaml) | Four headline numbers and assets by type (as bars) | 7.8 |
| [scrDecom.yaml](scrDecom.yaml) | Decommission log with an edit form | 7.9 |

## Steps

1. **Tables first.** Create them by hand (guide Part 4) or with `scripts/Provision-CmdbTables.ps1` on full Dataverse. The display names must match the guide, because the formulas use them.
2. **New app:** **Build** › the team › **New** › **App**, name it `CMDB`, and save. Then (guide 7.2):
   - **Data** › **Add data** › add **Configuration Items**, **Device Types**, **Decommission Logs**, **CI Histories** and **Settings**.
   - **Settings** › **General** › **Data row limit**: `2000`.
3. **Five empty screens.** Rename **Screen1** to `scrBrowse`. Add four **Blank** screens named `scrDetail`, `scrBatch`, `scrDashboard` and `scrDecom`. Create all five before pasting, because the screens refer to each other.
4. **Paste each screen.** In PowerShell, from this folder:
   ```powershell
   ./Copy-CmdbScreen.ps1 scrBrowse
   ```
   In Studio, select the **scrBrowse** screen in the Tree view and press **Ctrl+V**. Allow clipboard access if the browser asks. Repeat for the other four. Opening the `.yaml` file and copying everything below the comment lines works just as well.
5. **Finish by hand.** These parts can't be pasted:
   - **scrDetail**:
     - Set the screen's **OnVisible** to `Set(gblOriginal, gblCI)`.
     - In `frmCI`, add the fields with **Edit fields**.
     - Set **DisplayMode** to `DisplayMode.View` on the load-owned cards (guide 7.4 steps 4–5).
   - **scrDecom:** add the fields to `frmDecom` (From, To, Remarks and any others you want).
   - **No Autonumber?** Add the formulas from guide 7.6.
6. **Check for problems.** Look for red errors and yellow triangles in the Tree view (guide Part 10), then save and press F5.

## If a paste is refused

The YAML matches Microsoft's published schema and uses classic controls, the kind Power Apps in Teams offers. It hasn't been pasted into your tenant yet, though, so expect to adjust a few things the first time:

- **Error naming a control version** (such as `Label@2.5.1`): Studio's versions move on. Insert one control of that type by hand, right-click it › **Copy code**, paste it into Notepad, and copy its `Control:` line into the YAML.
- **Gallery won't paste:** insert a blank vertical gallery by hand with the same name, then paste only its **Children** controls into it, and copy its **Items** formula across.
- **No Paste code at all:** your Studio version may not have code view, which is possible in Power Apps for Teams. Build from guide Part 7 by hand, copying each formula out of these files.
- **A formula is underlined in red:** it's usually a choice or column name that Studio spells slightly differently. Accept its suggestion (guide 7.3 has the details).

Copy the working version back into these files, so the next build pastes cleanly.
