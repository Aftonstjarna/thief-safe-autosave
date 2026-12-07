if mcm_registry and mcm_registry.register then
    mcm_registry.register({
        id = "safe_autosave",
        title = "Safe Autosave",
        subtitle = "Periodic autosave when alive, healthy, and out of danger",
        items = {
            { type = "header", label = "Booleans (cam_user.cfg)" },
            {
                type = "bool",
                var = "autosave_on_start",
                label = "Autosave on Mission Start",
                default = 1,
                desc = "Perform an initial autosave shortly after starting a mission."
            },
            {
                type = "bool",
                var = "autosave_notify",
                label = "Autosave HUD Notification",
                default = 1,
                desc = "Show an 'Autosaved (<slot>)' HUD message when an autosave completes."
            },

            { type = "header", label = "Schedule & Slot (cam_user.cfg)" },
            {
                type = "enum",
                var = "autosave_interval",
                label = "Autosave Interval",
                default = 300,
                options = {
                    { 0, "Disabled" },
                    { 30, "30 sec" },
                    { 60, "1 min" },
                    { 120, "2 min" },
                    { 180, "3 min" },
                    { 300, "5 min" },
                    { 600, "10 min" },
                    { 900, "15 min" }
                },
                desc = "Seconds between periodic safe autosaves."
            },
            {
                type = "enum",
                var = "autosave_per_mission",
                label = "Slot Mode",
                default = 0,
                options = {
                    { 0, "Single Slot" },
                    { 1, "One Mission per Slot" }
                },
                desc = "Single Slot always writes to Autosave Slot; One Mission per Slot gives each campaign mission a static slot (File 1-15) in play order, skipping the tutorial."
            },
            {
                type = "int",
                var = "autosave_slot",
                label = "Autosave Slot (Single)",
                default = 15,
                min = 0,
                max = 15,
                step = 1,
                prefix = "File ",
                zero_label = "Quicksave (0)",
                desc = "Target slot for Single Slot mode (1-15 = File 1-15, 0 = quick.sav). In One Mission per Slot mode, 1-15 is overridden by campaign play order (0 still uses quick.sav)."
            },
            {
                type = "int",
                var = "autosave_backups",
                label = "Hidden Backups",
                default = 3,
                min = 0,
                max = 10,
                step = 1,
                zero_label = "Off (0)",
                desc = "Rotating hidden backup files (game0100.sav+) saved alongside File 1-15, invisible in the Save/Load menu."
            },

            { type = "header", label = "Shared Safety Thresholds (cam_user.cfg)" },
            {
                type = "int",
                var = "qs_min_hp_pct",
                label = "Min HP % (Shared)",
                default = 50,
                min = 0,
                max = 100,
                step = 5,
                suffix = "%",
                zero_label = "Disabled (0%)",
                desc = "Delays autosaving below this % of difficulty max HP. Shared with Commitment Issues."
            },
            {
                type = "enum",
                var = "qs_block_alert_level",
                label = "Alert Threshold (Shared)",
                default = 2,
                options = {
                    { 0, "Off" },
                    { 1, "1: Suspicious" },
                    { 2, "2: Searching" },
                    { 3, "3: Combat Only" }
                },
                desc = "Minimum enemy threat level that delays autosaving. Shared with Commitment Issues."
            }
        }
    })
end
