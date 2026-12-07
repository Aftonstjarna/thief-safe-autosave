// Safe Autosave mod (safe_autosave.kpf)
// Periodically autosaves starting from mission start whenever the player is alive,
// meets qs_min_hp_pct, and is below qs_block_alert_level.
// Uses the configurable save menu slot (default File 15, or 0 for Quicksave),
// optionally assigns each campaign mission its own static slot (File 1-15, skipping the tutorial)
// via autosave_per_mission, keeps hidden rotating backup files (game0100.sav+) via
// autosave_backups, and optionally displays a HUD notification via autosave_notify.

if ("g_SafeAutosaveOverlay" in getroottable() && g_SafeAutosaveOverlay != null) {
	try {
		DarkOverlay.RemoveHandler(g_SafeAutosaveOverlay);
	} catch (e) {
	}
	g_SafeAutosaveOverlay = null;
}

g_SafeAutosaveState <- {
	initialized = false,
	lastPlayer = 0,
	lastSimTime = -1,
	lastSaveSimTime = 0,
	lastCheckSimTime = -1,
	pendingStartSave = false,
	loggedDeferred = false,
	waitingSlotSave = false,
	lastSaveLabel = "",
	pendingBackupNextIdx = -1,
	loggedSkippedMission = false
};

class SafeAutosaveOverlay extends IDarkOverlayHandler {
	function GetConfigInt(name, defaultVal) {
		if (Engine.ConfigIsDefined(name)) {
			local v = int_ref();
			Engine.ConfigGetInt(name, v);
			return v.tointeger();
		}
		return defaultVal;
	}

	function GetIntervalMs() {
		local sec = GetConfigInt("autosave_interval", 300);
		if (sec <= 0) {
			return 0;
		}
		if (sec < 10) {
			sec = 10;
		}
		return sec * 1000;
	}

	function IsBaseCampaign() {
		try {
			local fm = string();
			Version.GetCurrentFM(fm);
			return fm.tostring() == "";
		} catch (e) {
			return false;
		}
	}

	function GetCampaignMissionOrder() {
		if (IsBaseCampaign()) {
			// Exact Thief Gold campaign play order excluding Tutorial (1) and Blooper Reel (18).
			return [2, 3, 4, 5, 15, 6, 7, 16, 9, 17, 10, 11, 12, 13, 14];
		}

		local order = [];
		local visited = {};
		local m = 1;
		for (local step = 0; step < 64; step++) {
			if (m <= 0 || (m in visited)) {
				break;
			}
			visited[m] <- true;

			local flags = Data.GetString("missflag", "miss_" + m, "", "strings").tolower();
			local isSkip = (flags.find("skip") != null);
			local isEnd = (flags.find("end") != null);
			if (!isSkip) {
				local titleStr = Data.GetString("titles", "title_" + m, "", "strings");
				local shortStr = Data.GetString("titles", "short_" + m, "", "strings");
				if (titleStr.len() == 0 && shortStr.len() == 0) {
					break;
				}
				order.push(m);
			}
			if (isEnd && !isSkip) {
				break;
			}

			local nextStr = Data.GetString("missflag", "miss_" + m + "_next", "", "strings");
			local nextM = m + 1;
			if (nextStr.len() > 0) {
				try {
					local nxt = nextStr.tointeger();
					if (nxt > 0) {
						nextM = nxt;
					}
				} catch (e) {
				}
			}
			m = nextM;
		}
		return order;
	}

	function GetPerMissionFileSlot() {
		try {
			local curMis = DarkGame.GetCurrentMission();
			local order = GetCampaignMissionOrder();
			for (local i = 0; i < order.len() && i < 15; i++) {
				if (order[i] == curMis) {
					return i + 1;
				}
			}
		} catch (e) {
			print("[SafeAutosave] Failed to resolve per-mission slot: " + e);
		}
		return 0;
	}

	function HasMetaPropSafe(obj, name) {
		local mp = Object.Named(name);
		if (mp == 0) {
			return false;
		}
		return Object.HasMetaProperty(obj, mp);
	}

	function IsActiveHostileAI(ai, player) {
		if (ai <= 0 || ai == player || !Object.Exists(ai)) {
			return false;
		}
		if (HasMetaPropSafe(ai, "M-KnockedOut") || HasMetaPropSafe(ai, "M-AI-Stasis")) {
			return false;
		}
		if (Property.Possessed(ai, "AI_Mode")) {
			local mode = Property.Get(ai, "AI_Mode");
			// 0 = Asleep, 5 = Dead
			if (mode == 0 || mode == 5) {
				return false;
			}
		}
		if (Property.Possessed(ai, "HitPoints") && Property.Get(ai, "HitPoints") <= 0) {
			return false;
		}
		if (Property.Possessed(ai, "AI_Team")) {
			// 0 = Good (player team), 1 = Neutral
			if (Property.Get(ai, "AI_Team") <= 1) {
				return false;
			}
		}
		if (Property.Possessed(ai, "NoStatDetect") && Property.Get(ai, "NoStatDetect")) {
			return false;
		}
		return true;
	}

	function IsLivingRivalAI(ai, dest, player) {
		if (dest == player || dest <= 0 || !Object.Exists(dest)) {
			return false;
		}
		if (!Property.Possessed(dest, "AI_Team")) {
			return false;
		}
		local aiTeam = Property.Possessed(ai, "AI_Team") ? Property.Get(ai, "AI_Team") : 2;
		local destTeam = Property.Get(dest, "AI_Team");
		if (destTeam <= 1 || destTeam == aiTeam) {
			return false;
		}
		if (HasMetaPropSafe(dest, "M-KnockedOut")) {
			return false;
		}
		if (Property.Possessed(dest, "AI_Mode") && Property.Get(dest, "AI_Mode") == 5) {
			return false;
		}
		return true;
	}

	function HasExclusiveOtherAttack(ai, player) {
		local hasPlayerAttack = false;
		local hasOtherAttack = false;
		foreach (l in Link.GetAll("AIAttack", ai, 0)) {
			if (sLink(l).dest == player) {
				hasPlayerAttack = true;
			} else {
				hasOtherAttack = true;
			}
		}
		return (hasOtherAttack && !hasPlayerAttack);
	}

	function GetUnsafeReason(player) {
		local hp = Property.Possessed(player, "HitPoints") ? Property.Get(player, "HitPoints") : 0;
		if (hp <= 0) {
			return "dead";
		}

		local maxHp = Property.Possessed(player, "MAX_HP") ? Property.Get(player, "MAX_HP") : 0;
		if (maxHp <= 0) {
			local diff = Quest.Exists("difficulty") ? Quest.Get("difficulty") : 2;
			if (diff == 0) {
				maxHp = 16;
			} else if (diff == 1) {
				maxHp = 13;
			} else {
				maxHp = 10;
			}
		}

		local minHpPct = GetConfigInt("qs_min_hp_pct", 50);
		if (minHpPct < 0) {
			minHpPct = 0;
		} else if (minHpPct > 100) {
			minHpPct = 100;
		}
		local blockAlertLvl = GetConfigInt("qs_block_alert_level", 2);
		local lowHealth = (minHpPct > 0) && (hp * 100 < maxHp * minHpPct);

		local inCombat = false;
		local isSearching = false;

		if (blockAlertLvl >= 1 && blockAlertLvl <= 3) {
			foreach (l in Link.GetAll("AIAttack", 0, player)) {
				if (IsActiveHostileAI(sLink(l).source, player)) {
					inCombat = true;
					break;
				}
			}

			if (!inCombat) {
				foreach (l in Link.GetAll("AITarget", 0, player)) {
					if (IsActiveHostileAI(sLink(l).source, player)) {
						inCombat = true;
						break;
					}
				}
			}

			if (!inCombat) {
				local checked = {};
				local roots = ["Creature"];
				if (Object.Named("Robot") != 0) {
					roots.push("Robot");
				}
				foreach (root in roots) {
					foreach (ai in Object.GetDescendants(root)) {
						if (ai <= 0 || (ai in checked)) {
							continue;
						}
						checked[ai] <- true;
						if (!IsActiveHostileAI(ai, player)) {
							continue;
						}
						local aiMode = Property.Possessed(ai, "AI_Mode") ? Property.Get(ai, "AI_Mode") : 0;
						if (aiMode == 4 && !HasExclusiveOtherAttack(ai, player)) {
							inCombat = true;
							break;
						}
					}
					if (inCombat) {
						break;
					}
				}
			}

			if (!inCombat) {
				foreach (l in Link.GetAll("AIInvest", 0, 0)) {
					local ai = sLink(l).source;
					local dest = sLink(l).dest;
					if (!IsActiveHostileAI(ai, player)) {
						continue;
					}
					if (IsLivingRivalAI(ai, dest, player)) {
						continue;
					}
					if (AI.GetAlertLevel(ai) >= blockAlertLvl) {
						isSearching = true;
						break;
					}
				}
			}

			if (!inCombat && !isSearching && blockAlertLvl == 1) {
				foreach (l in Link.GetAll("AIAwareness", 0, player)) {
					local ai = sLink(l).source;
					if (!IsActiveHostileAI(ai, player)) {
						continue;
					}
					local linkLvl = LinkTools.LinkGetData(l, "Level");
					local linkFlags = LinkTools.LinkGetData(l, "Flags");
					if (linkLvl < 1 || (linkFlags & 0x8) == 0) {
						continue;
					}
					if (AI.GetAlertLevel(ai) >= 1) {
						isSearching = true;
						break;
					}
				}
			}
		}

		if (!lowHealth && !inCombat && !isSearching) {
			return null;
		}

		local reasons = [];
		if (lowHealth) {
			reasons.push("HP below " + minHpPct + "%");
		}
		if (inCombat) {
			reasons.push("[DANGER]");
		} else if (isSearching) {
			reasons.push("[CAUTION]");
		}

		local msg = reasons[0];
		for (local i = 1; i < reasons.len(); i++) {
			msg += ", " + reasons[i];
		}
		return msg;
	}

	function DrawHUD() {
		try {
			local player = Object.Named("Player");
			if (!player || !Object.Exists(player)) {
				return;
			}

			local st = g_SafeAutosaveState;
			local simTime = Engine.SimTime();
			local prevPlayer = st.lastPlayer;
			local prevSimTime = st.lastSimTime;
			local reloaded = (
				!st.initialized ||
				player != prevPlayer ||
				simTime < prevSimTime ||
				(prevSimTime >= 0 && simTime - prevSimTime > 5000)
			);
			st.lastPlayer = player;
			st.lastSimTime = simTime;

			if (reloaded) {
				st.initialized = true;
				st.lastSaveSimTime = simTime;
				st.lastCheckSimTime = -1;
				st.loggedDeferred = false;
				st.waitingSlotSave = false;
				st.pendingBackupNextIdx = -1;
				st.loggedSkippedMission = false;
				Quest.Set("SafeAutoPending", 0);
				if (Engine.ConfigIsDefined("safeauto_last_slot")) {
					Debug.Command("unset", "safeauto_last_slot");
				}
				if (!(Quest.Exists("SafeAutoStarted") && Quest.Get("SafeAutoStarted") != 0)) {
					if (simTime < 15000) {
						st.pendingStartSave = true;
					} else {
						Quest.Set("SafeAutoStarted", 1);
						st.pendingStartSave = false;
					}
				} else {
					st.pendingStartSave = false;
				}
				return;
			}

			if (st.waitingSlotSave) {
				st.waitingSlotSave = false;
				Quest.Set("SafeAutoPending", 0);
				local savedFile = 0;
				if (Engine.ConfigIsDefined("safeauto_last_slot")) {
					savedFile = GetConfigInt("safeauto_last_slot", 0);
					Debug.Command("unset", "safeauto_last_slot");
				}
				if (savedFile >= 1 && savedFile <= 15) {
					if (st.pendingBackupNextIdx >= 0) {
						Debug.Command("set", "safeauto_backup_idx " + st.pendingBackupNextIdx);
					}
					local savedLabel = "File " + savedFile;
					print("[SafeAutosave] Autosave completed (" + savedLabel + ").");
					if (GetConfigInt("autosave_notify", 1) != 0) {
						DarkUI.TextMessage("Autosaved (" + savedLabel + ")", 2500);
					}
				} else {
					print("[SafeAutosave] Autosave did not confirm completion (is local/menu/sim_map.rml installed?).");
				}
				st.pendingBackupNextIdx = -1;
			}

			if (simTime == prevSimTime) {
				return;
			}

			local intervalMs = GetIntervalMs();
			if (intervalMs <= 0) {
				return;
			}

			local onStart = GetConfigInt("autosave_on_start", 1) != 0;
			local dueStart = (st.pendingStartSave && onStart && simTime >= 2000);
			local duePeriodic = (simTime - st.lastSaveSimTime >= intervalMs);
			if (!dueStart && !duePeriodic) {
				return;
			}

			if (st.lastCheckSimTime >= 0 && simTime - st.lastCheckSimTime < 1000) {
				return;
			}
			st.lastCheckSimTime = simTime;

			local unsafe = GetUnsafeReason(player);
			if (unsafe != null) {
				if (!st.loggedDeferred) {
					st.loggedDeferred = true;
					print("[SafeAutosave] Autosave deferred (" + unsafe + ").");
				}
				return;
			}

			local slotCfg = GetConfigInt("autosave_slot", 15);
			if (slotCfg < 0) {
				slotCfg = 0;
			} else if (slotCfg > 15) {
				slotCfg = 15;
			}
			local reasonTag = dueStart ? "mission start" : "periodic";

			Quest.Set("SafeAutoStarted", 1);
			st.lastSaveSimTime = simTime;
			st.pendingStartSave = false;
			st.loggedDeferred = false;

			if (slotCfg == 0) {
				Debug.Command("quick_save");
				if (GetConfigInt("autosave_notify", 1) != 0) {
					DarkUI.TextMessage("Autosaved (Quicksave)", 2500);
				}
				print("[SafeAutosave] Autosaved (Quicksave, " + reasonTag + ") at simTime=" + simTime + "ms.");
			} else {
				local perMission = (GetConfigInt("autosave_per_mission", 0) != 0);
				local targetFile = slotCfg;
				if (perMission) {
					targetFile = GetPerMissionFileSlot();
					if (targetFile < 1 || targetFile > 15) {
						if (!st.loggedSkippedMission) {
							st.loggedSkippedMission = true;
							print("[SafeAutosave] Per-mission mode: skipping mission " + DarkGame.GetCurrentMission() + " (no assigned campaign slot).");
						}
						return;
					}
				}
				local slotIndex = targetFile - 1;
				local backups = GetConfigInt("autosave_backups", 3);
				if (backups < 0) {
					backups = 0;
				} else if (backups > 10) {
					backups = 10;
				}
				local backupSlot = 0;
				if (backups > 0) {
					local backupIdx = 0;
					if (Engine.ConfigIsDefined("safeauto_backup_idx")) {
						backupIdx = GetConfigInt("safeauto_backup_idx", 0) % backups;
					} else if (Quest.Exists("SafeAutoBackupIdx")) {
						backupIdx = Quest.Get("SafeAutoBackupIdx") % backups;
					}
					if (backupIdx < 0) {
						backupIdx = 0;
					}
					backupSlot = 100 + backupIdx;
					local nextIdx = (backupIdx + 1) % backups;
					Quest.Set("SafeAutoBackupIdx", nextIdx);
					st.pendingBackupNextIdx = nextIdx;
				} else {
					st.pendingBackupNextIdx = -1;
				}
				Quest.Set("SafeAutoSlot", slotIndex);
				Quest.Set("SafeAutoBackupSlot", backupSlot);
				Quest.Set("SafeAutoPending", 1);
				if (Engine.ConfigIsDefined("safeauto_last_slot")) {
					Debug.Command("unset", "safeauto_last_slot");
				}
				st.waitingSlotSave = true;
				st.lastSaveLabel = "File " + targetFile;
				local backupTag = (backupSlot >= 100) ? (", backup=game0" + backupSlot + ".sav") : "";
				local modeTag = perMission ? ", mode=per-mission" : "";
				print("[SafeAutosave] Triggering autosave (File " + targetFile + backupTag + modeTag + ", " + reasonTag + ") at simTime=" + simTime + "ms.");
				Debug.Command("automap");
			}
		} catch (e) {
			print("[SafeAutosave] Error in DrawHUD: " + e);
		}
	}
}

g_SafeAutosaveOverlay <- SafeAutosaveOverlay();
DarkOverlay.AddHandler(g_SafeAutosaveOverlay);
print("[SafeAutosave] Safe Autosave v1.0.1 registered.");
