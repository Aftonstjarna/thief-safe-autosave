// Safe Autosave mod (safe_autosave.kpf)
// Periodically autosaves starting from mission start whenever the player is alive,
// meets qs_min_hp_pct, and is below qs_block_alert_level.
// Uses the configurable save menu slot (default File 15, or 0 for Quicksave) and
// optionally displays a HUD notification via autosave_notify.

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
	lastSaveLabel = ""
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
				Quest.Set("SafeAutoPending", 0);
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
				if (GetConfigInt("autosave_notify", 1) != 0) {
					DarkUI.TextMessage("Autosaved (" + st.lastSaveLabel + ")", 2500);
				}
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
				local slotIndex = slotCfg - 1;
				Quest.Set("SafeAutoSlot", slotIndex);
				Quest.Set("SafeAutoPending", 1);
				st.waitingSlotSave = true;
				st.lastSaveLabel = "File " + slotCfg;
				print("[SafeAutosave] Triggering autosave (File " + slotCfg + ", " + reasonTag + ") at simTime=" + simTime + "ms.");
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
