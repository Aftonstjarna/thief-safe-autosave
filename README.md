# Safe Autosave (`safe_autosave.kpf`)

**Author:** Aftonstjarna

Periodically autosaves while you are alive, above your configured health
threshold, and not spotted or hunted by an active hostile enemy. Also saves once
shortly after mission start if safe, and retries every second whenever a
scheduled save is delayed by low health or danger.

Uses the last Save/Load menu slot (**File 15**) by default and can optionally
show a brief HUD notice when an autosave completes.

## Included Files

- `mods/safe_autosave.kpf`
- `local/menu/sim_map.rml`

## Installation

1. Open your *Thief: The Dark Project Remastered* install folder
   (In Steam: right-click the game → **Manage** → **Browse local files**).
2. Copy `safe_autosave.kpf` into `mods/` and extract/copy the `local/` folder
   into your install folder so `sim_map.rml` sits under `local/menu/` (create
   `local/menu/` if it does not exist).
3. **Add the `-local` launch option in Steam** (required so the game loads the
   menu override in `local/`):
   - In Steam, right-click **Thief: The Dark Project Remastered** → **Properties**
     → **General** → **Launch Options** and add `-local`.
   - *(If launching outside Steam, pass `-local` to `Thief1Remastered.exe`.)*
4. Launch the game, open **Extras** → **Mods**, enable **Safe Autosave**, and
   click **Apply**. *(Alternatively, add `kpf:/mods/safe_autosave` to `mod_path`
   in `cam_user.cfg`.)*

### Example `local/` folder layout

Place `local/` in the root of your game install folder (alongside the base
`menu/` folder; multiple `-local` mods share `local/menu/`):

```text
Thief The Dark Project Remastered/
└── local/
    └── menu/
        └── sim_map.rml
```

![Example local folder layout](docs/local-folder-layout.jpg)

## Configuration (Optional)

Add any of these optional lines to `cam_user.cfg` or `user.cfg` in your Saved
Games config folder (one per line, space-separated):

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
| `autosave_slot <0..15>` | `15` | Which save slot to write to:<br>`1..15` = Save/Load menu slot `File 1` through `File 15` (`15` is the last slot in the menu)<br>`0` = Quicksave slot (`quick.sav`) |
| `autosave_notify <0\|1>` | `1` | `1` = Show an `Autosaved (<slot>)` HUD notification when saving<br>`0` = Save without showing an on-screen message |
| `qs_min_hp_pct <0..100>` | `50` | Delays autosaving when HP is below this percentage of your difficulty's max HP (`16` Normal, `13` Hard, `10` Expert). Set to `0` to allow autosaving at any living HP. Shared with Commitment Issues if both mods are enabled. |
| `qs_block_alert_level <0\|1\|2\|3>` | `2` | Minimum enemy threat level that delays autosaving (shared with Commitment Issues if both mods are enabled):<br>`0` = Disabled (no enemy alert/combat restriction)<br>`1` = Suspicious with line of sight, actively searching, or in combat<br>`2` = Actively searching with weapon raised or in combat<br>`3` = Active combat or max-alert searching only |

Example `.cfg` snippet:

```text
autosave_interval 300
autosave_on_start 1
autosave_slot 15
autosave_notify 1
qs_min_hp_pct 50
qs_block_alert_level 2
```

## Changelog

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
