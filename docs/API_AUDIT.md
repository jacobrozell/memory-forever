# API audit

Memory Forever, by Jacob Rozell, compared with Adriano Castro's Memory 1.6.0 ([github.com/adrianocastro189/memory](https://github.com/adrianocastro189/memory)).

Verdicts: ✅ works as-is · 🔁 swapped to a modern API · 🧱 redesigned · ❌ dropped · 🛡 kept behind a guard.

"Verified" means verified in the stubbed-client tests (`tests/`). Load, reload, logout, zones, return pop-ups, open-world loot, item tooltips, vendors, fights, deaths, and the options panel were also checked on the live Forever client. Dungeons are not confirmed yet.

## Events

| Event | Upstream use | Verdict | Memory Forever |
|---|---|---|---|
| `PLAYER_LOGIN` | Bootstrap (via the library) | ✅ | `Init.lua`. Binds the character and enables trackers. |
| `ADDON_LOADED` | – | ✅ new | SavedVariables init and migrations |
| `PLAYER_STARTED_MOVING` / `PLAYER_STOPPED_MOVING` | Zone visit check | 🔁 | `STOPPED_MOVING` only, as a fallback trigger |
| `ZONE_CHANGED` | Visit check / NPC list reset | ✅ | Zone tracker trigger |
| `ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED_INDOORS`, `PLAYER_ENTERING_WORLD`, `PLAYER_CONTROL_GAINED` | – | ✅ new | Zone tracker triggers. The check runs 0.5 s later because zone text lags the event. |
| `PLAYER_DEAD` | Death memory | ✅ | Total plus per-place death count, with a pop-up on repeat deaths. No killer. |
| `PLAYER_LEVEL_UP` | Level memory + screenshot | ✅ | Uses the event's level argument, since `UnitLevel` can lag |
| `ACHIEVEMENT_EARNED` | Screenshot | 🛡 | Gated: tracker disabled if the event or `GetAchievementInfo` is missing. **Unconfirmed on Forever.** |
| `GOSSIP_SHOW`, `QUEST_GREETING`, `QUEST_DETAIL`, `QUEST_COMPLETE` | Talk | 🔁 | NPC from the `npc` unit instead of matching the target's name against frame titles |
| `QUEST_PROGRESS`, `QUEST_TURNED_IN` | – | ✅ new | Quest turn-in memory, which fixes the upstream known issue |
| `MERCHANT_SHOW`, `MERCHANT_CLOSED`, `PLAYER_MONEY` | Business | ✅ | Same logic, using the `npc` unit |
| `COMBAT_LOG_EVENT`, `COMBAT_LOG_EVENT_UNFILTERED` | Fights | ❌ | Closed to addons. **Never registered.** A test asserts this. |
| `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED`, `PLAYER_TARGET_CHANGED`, `PLAYER_FOCUS_CHANGED` | – | 🧱 new | Fight redesign: attackable target and focus NPCs seen during combat are recorded when combat ends |
| `CHAT_MSG_LOOT` | Loot | 🔁 | Open world only. Text is checked with `issecretvalue` (secret in instances). Patterns are escaped and the name comes from the link. |
| `CHAT_MSG_TEXT_EMOTE`, `CHAT_MSG_EMOTE` | – | ✅ new | Own slash/custom emotes and emotes aimed at the player (`Trackers/Emotes.lua`). |
| `LOOT_OPENED`, `LOOT_CLOSED` | – | ✅ new | Instance loot: the bag-count delta of items that were in the loot window |
| `GROUP_ROSTER_UPDATE` | Party | ✅ | Deferred to `PLAYER_REGEN_ENABLED` when it fires in combat |
| `TOOLTIP_UNIT_SHOWN` / `TOOLTIP_ITEM_SHOWN` | Library pseudo-events | 🔁 | `TooltipDataProcessor.AddTooltipPostCall` |

## APIs

| API | Upstream use | Verdict | Memory Forever |
|---|---|---|---|
| `GetZoneText`, `GetSubZoneText` | Location | ✅ | Through `Safe.api`. A secret value is treated as unknown. |
| `GetMinimapZoneText` | Subzone fallback | ❌ | Not needed |
| `HasFullControl`, `UnitOnTaxi`, `IsFlying` | Skip visits while not in control | ✅ | Same. `UnitOnTaxi` also drives flight-path counts (`Trackers/Flights.lua`). |
| `GetMoney` | – | ✅ new | Copper spent while a merchant is open (`Trackers/Npcs.lua`). |
| `DoEmote` + `hooksecurefunc` | – | 🛡 new | Optional emote token for slash emotes; falls back to parsing `You <verb>`. |
| `UnitGUID`, `UnitName` | NPC, player and target identity | 🛡 | `Safe.unitGUID` / `Safe.unitName`. Secret values become `nil` and the memory is skipped. |
| `UnitLevel('player')` | Level in memory strings | ✅ | Player data isn't secret |
| `UnitCanAttack` | – | 🛡 new | Fight filter |
| `UnitIsUnit`, `IsInRaid`, `GetNumGroupMembers`, `GetNumSubgroupMembers` | Group | ✅ | Proper raid/party unit iteration. Upstream mixed `raidN` and `partyN`. |
| `GetRealmName` | Character key, player realm | 🧱 | Forever's 2026-11-20 hotfix returns `""`. Characters bind by GUID under the existing realm key, or under `Forever` when new. Other players use name only when realm is blank. |
| `InCombatLockdown` | Zone change NPC reset | ✅ | Group deferral |
| `IsInInstance` | – | ✅ new | Picks the chat or loot-window loot path |
| `CombatLogGetCurrentEventInfo` | Fights | ❌ | Closed |
| `GetItemInfo` | Loot name | 🔁 | Name parsed from the hyperlink. Falls back to `C_Item.GetItemInfo`, then to `GetItemInfo`. |
| `C_Item.GetItemCount` | – | 🔁 new | Instance loot (falls back to `GetItemCount`) |
| `C_Item.GetItemNameByID` | – | 🔁 new | Item tooltip fallback |
| `GetNumLootItems`, `GetLootSlotLink` | – | ✅ new | Instance loot |
| `LOOT_ITEM_SELF`, `LOOT_ITEM_SELF_MULTIPLE` | Loot patterns | ✅ | Converted with `Util.formatToPattern`, which escapes magic characters |
| `GossipFrameNpcNameText`, `QuestFrameNpcNameText` | Talk sanity check | ❌ | Replaced by the `npc` unit |
| `GameTooltip:HookScript('OnTooltipSetUnit'/'OnTooltipSetItem')` | Library (Classic path) | ❌ / 🛡 | Used only if `TooltipDataProcessor` is missing **and** the script exists |
| `TooltipDataProcessor`, `Enum.TooltipDataType` | Library (Retail path) | ✅ | Primary tooltip hook. The unit comes from `tooltip:GetUnit()`, so the target frame works too. |
| `Screenshot`, `RaidWarningUtil.AddMessage`, `RaidNotice_AddMessage` | Screenshots | 🔁 | Prefers `RaidWarningUtil.AddMessage`; falls back to `RaidNotice_AddMessage`. Caption waits 2 seconds before the shot. |
| `Frame:StartMoving` / `StopMovingOrSizing`, `GetLeft` / `GetBottom` | Story pop-up | ✅ | `View/Toast.lua` drag-to-move; offsets stored in settings. |
| `date`, `time` | Dates | ✅ | DST-safe whole-day math |
| `CreateFrame('Frame')` + `OnUpdate` wait helper | Delays | 🔁 | `C_Timer.After` |
| `issecretvalue` | – | ✅ new | `Safe.isSecret`. If the function is missing, nothing is treated as secret. |
| `C_EventUtils.IsEventValid` | – | ✅ new | Event gating, plus a `pcall` around `RegisterEvent` |
| `C_AddOns.GetAddOnMetadata` | – | 🔁 new | Version (falls back to `GetAddOnMetadata`) |
| `GetBuildInfo` | – | ✅ new | Login note when the Forever build or interface changes. `/mem status` shows the build. |
| `Settings.RegisterCanvasLayoutCategory`, `Settings.RegisterAddOnCategory` | – | ✅ new | Thin Options > AddOns bridge that opens the settings window. Falls back to `InterfaceOptions_AddCategory`. |
| `SlashCmdList` | Library command system | 🔁 | Direct: `/mem`, `/memoryforever` |
| `DEFAULT_CHAT_FRAME:AddMessage` | Output | ✅ | Same |

## Memory types

| Memory type | Expected (handoff) | Result |
|---|---|---|
| Zone / subzone visits | ✅ | ✅ Works, with the upstream bug fixed: zone-level visits are now stored. 5-minute re-entry debounce. |
| Deaths | ✅ | ✅ Total and per place. No killer. |
| Level-up + screenshot | ✅ | ✅ |
| NPC interactions | ✅/🔁 | 🔁 `npc` unit. Quest turn-ins added. |
| Loot | 🔁 | 🔁 Chat in the open world, loot window plus bag count in instances |
| Grouping | ✅/🔁 | ✅ Names read only out of combat |
| Tooltips | 🔁 | 🔁 `TooltipDataProcessor`, returns silently on secret values |
| Fights | 🧱 | 🧱 Target and focus during combat. Approximate. |
| Achievements | ❓ | 🛡 Gated. Disabled automatically if the client lacks them. **Check in game.** |
| Moments | ✅ | ✅ |

## Still to confirm in the live client

- [ ] The client picks up `MemoryForever_Camelot.toc`, and the install folder is `_classic_beta_` or something else.
- [ ] `ACHIEVEMENT_EARNED` and `GetAchievementInfo` exist (`/mem status` shows it).
- [ ] The `npc` unit is set during gossip, quest and merchant windows on Forever.
- [ ] `CHAT_MSG_LOOT` text is plain in the open world and secret in dungeons, as assumed.
- [ ] `Settings.RegisterCanvasLayoutCategory` exists. Otherwise the panel falls back to `InterfaceOptions_AddCategory`.
- [ ] The beta SavedVariables load bug is fixed. The init repairs data either way.
