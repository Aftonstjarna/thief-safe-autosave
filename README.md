# Safe Autosave (`ae_sas.kpf`)

**Author:** Aftonstjarna

Periodically autosaves while you are alive, above your configured health
threshold, and not spotted or hunted by an active hostile enemy. Also saves once
shortly after mission start if safe, and retries every second whenever a
scheduled save is delayed by low health or danger.

Uses the last Save/Load menu slot (**File 15**) by default (with an optional
**One Mission per Slot** mode via `autosave_per_mission 1` that assigns each
campaign mission its own static slot `File 1`–`File 15` in play order, skipping
the tutorial and Blooper Reel), keeps **3** rotating hidden backup files
(`game0100.sav`–`game0102.sav`) in your `saves/` folder that do not appear in
the Save/Load menu, and can optionally show a brief HUD notice when an autosave
completes.

## Included Files

- `mods/ae_sas.kpf`
- `local/menu/sim_map.rml`

## Installation

1. Open your *Thief: The Dark Project Remastered* install folder
   (In Steam: right-click the game → **Manage** → **Browse local files**).
2. Extract `ae_sas-<version>.zip` directly into your install folder so
   `mods/ae_sas.kpf` goes into `mods/` and `local/menu/sim_map.rml`
   goes into `local/menu/`.
3. **Add the `-local` launch option** (required so the game loads the menu override in `local/`):
   - **Steam:** Right-click **Thief: The Dark Project Remastered** → **Properties** → **General** → **Launch Options** and add `-local`.
   - **GOG Galaxy:** Select the game → **Configure** (slider icon) → enable **Custom executables / arguments** → add `-local` to **Arguments** on `Thief1Remastered.exe`.
   - **Standalone GOG (Windows shortcut):** Right-click `Launch Thief - The Dark Project Remastered` → **Properties** → append `-local` to **Target** (outside the closing quote, e.g. `"...\Thief1Remastered.exe" -local`).
   - **Heroic (Linux / SteamOS):** Open game **Settings** → **Advanced** → add `-local` under **Game Arguments**.
4. Launch the game, open **Extras** → **Mods**, enable **Safe Autosave**, and
   click **Apply**. *(Alternatively, add `kpf:/mods/ae_sas` to `mod_path`
   in `cam_user.cfg`.)*

### Example installed folder layout

Extracting `ae_sas-<version>.zip` into the root of your game install folder
places `local/` alongside the base `menu/` folder (multiple `-local` mods share
`local/menu/`) and `ae_sas.kpf` inside `mods/`:

```text
Thief The Dark Project Remastered/
├── local/
│   └── menu/
│       └── sim_map.rml
└── mods/
    └── ae_sas.kpf
```

## Configuration (Optional)

If you have **[Mod Configuration Menu (MCM)](https://github.com/Aftonstjarna/thief-mcm)**
installed, all settings below appear automatically under **Extras** →
**Mod Config** → **Safe Autosave** (no extra files needed).

You can also configure them manually in `cam_user.cfg` or `user.cfg` inside your
Saved Games config folder (one per line, space-separated):

- **Windows:**
  ```text
  %USERPROFILE%\Saved Games\Nightdive Studios\Thief Remastered\
  ```
- **Linux / SteamOS (Proton):**
  ```text
  ~/.local/share/Steam/steamapps/compatdata/4200960/pfx/drive_c/users/steamuser/Saved Games/Nightdive Studios/Thief Remastered/
  ```

Available settings:

| Setting | Default | Description |
|---|---|---|
| `autosave_interval <seconds>` | `300` | Seconds between periodic autosaves (minimum `10`). Set to `0` to disable. |
| `autosave_on_start <0\|1>` | `1` | `1` = Perform an initial autosave shortly after starting a mission<br>`0` = Wait one full `autosave_interval` before the first autosave |
| `autosave_slot <0..15>` | `15` | Target slot for Single Slot mode (`1..15` = Save/Load menu slot `File 1` through `File 15`, `0` = Quicksave `quick.sav`). In One Mission per Slot mode, `1..15` is overridden by campaign play order (`0` still uses `quick.sav`). |
| `autosave_per_mission <0\|1>` | `0` | `0` = Always write to `autosave_slot`<br>`1` = One Mission per Slot: assigns each mission a fixed slot (`File 1`–`File 15`) in campaign play order (`File 1` = Lord Bafford's Manor through `File 15` = Into The Maw of Chaos, skipping `A Keeper's Training` and `Blooper Reel`; Fan Missions follow `MISSFLAG.STR` play order) |
| `autosave_backups <0..10>` | `3` | Number of rotating hidden backup files (`game0100.sav`–`game0109.sav`) written alongside `File 1-15` in your `saves/` folder without appearing in the Save/Load menu (`0` disables backups). Ignored when `autosave_slot` is `0`. |
| `autosave_notify <0\|1>` | `1` | `1` = Show an `Autosaved (<slot>)` HUD notification when saving<br>`0` = Save without showing an on-screen message |
| `qs_min_hp_pct <0..100>` | `50` | Delays autosaving when HP is below this percentage of your difficulty's max HP (`16` Normal, `13` Hard, `10` Expert). Set to `0` to allow autosaving at any living HP. Shared with Commitment Issues if both mods are enabled. |
| `qs_block_alert_level <0\|1\|2\|3>` | `2` | Minimum enemy threat level that delays autosaving (shared with Commitment Issues if both mods are enabled):<br>`0` = Disabled (no enemy alert/combat restriction)<br>`1` = Suspicious with line of sight, actively searching, or in combat<br>`2` = Actively searching with weapon raised or in combat<br>`3` = Active combat or max-alert searching only |

To restore a hidden backup, copy one of `game0100.sav`–`game0102.sav` from your
`saves/` folder over a regular slot such as `game0014.sav` (File 15) and load it
from the Save/Load menu.

Example `.cfg` snippet:

```text
autosave_interval 300
autosave_on_start 1
autosave_slot 15
autosave_per_mission 0
autosave_backups 3
autosave_notify 1
qs_min_hp_pct 50
qs_block_alert_level 2
```

## Changelog

### v1.1.1
- Fixed an RmlUi crash hazard in `local/menu/sim_map.rml` by avoiding `thief_goals` updates mid-`animationend` before `pop_sim()`.
- Shortened the archive filename to `ae_sas.kpf` and packaged releases as a single root-extract `ae_sas-1.1.1.zip`.
- Added `-local` launch option setup instructions for GOG Galaxy, standalone GOG shortcuts, and Heroic.

### v1.1.0
- Added **One Mission per Slot** mode (`autosave_per_mission 1`), assigning each
  campaign mission a fixed slot (`File 1`–`File 15`) in play order (skipping
  `A Keeper's Training` and `Blooper Reel`, and following `MISSFLAG.STR` order
  for Fan Missions) so replaying an earlier mission does not overwrite another
  mission's autosave.
- Added rotating hidden backup saves (`autosave_backups`, default `3`, range
  `0`–`10`) written to `game0100.sav`–`game0109.sav` in your `saves/` folder
  alongside `File 1`–`File 15` without appearing in the in-game Save/Load menu.
- Added optional **[Mod Configuration Menu (MCM)](https://github.com/Aftonstjarna/thief-mcm)**
  integration to configure all Safe Autosave options in-game under **Extras** →
  **Mod Config** → **Safe Autosave**.
- Confirmed slot saves from `sim_map.rml` before showing the `Autosaved (File <N>)`
  HUD notification or advancing the backup rotation index.
- Converted README to Markdown with full `-local` Steam launch option setup
  instructions and folder layout example.

### v1.0.1
- Fixed slot autosaves (`File 1-15`) failing to save when opening the automap
  bridge because the sim template overrode `sim_map.rml`'s `onshow` handler;
  moved autosave initialization to `onload`, updated the 1-frame transparent
  trigger animation, and added error logging if `thief.save_game` fails.

### v1.0.0
- Initial release: mission-start and periodic autosaving when alive and within
  configured HP and enemy threat thresholds, defaulting to Save/Load menu slot
  `File 15` with configurable slot and optional HUD notification.

## AI Notice

This mod and its documentation were created with AI assistance.
