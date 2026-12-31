# Changelog

## [v1.7.0] - 2026-12-31

### Added
- **Water-zone potion recommendations**: When **AH/Craft Prep** is enabled, routes entering water-heavy zones now include an optional pre-trip step recommending **Elixir of Water Walking** and/or **Elixir of Water Breathing** before leaving town (without forcing an AH detour or adding ETA time). Automatically skips potions already in your bags, notes when they are in your bank, checks off independently via `prep:waterPrep`, and appears in **Copy Route** exports.
  - **Water Walking & Water Breathing**: Arathi Highlands, Ashenvale, Darkshore, Desolace, Redridge Mountains, Stranglethorn Vale, Swamp of Sorrows, Wetlands.
  - **Water Walking only**: Azshara, Dustwallow Marsh, Feralas, The Hinterlands.

## [v1.6.2] - 2026-12-31

### Added
- **Ruins of Eldarath approach waypoint**: When routing from inside the Ruins of Eldarath basin in Azshara to pick up *The Legashi Threat* (Ekkal), the route now inserts an intermediary step at `(33.0, 54.0)` guiding you up the path to the plateau before heading east. Approach waypoints now support optional step-kind and starting-region filters.

### Fixed
- **Boat/zeppelin arrival & zone-change rerouting**: Boat and zeppelin steps now store destination coordinates and automatically complete once you arrive in the destination zone or continent (outside open sea), and `hearth`/`teleport` steps complete upon reaching their destination map. Added a `ZONE_CHANGED_NEW_AREA` listener so travel legs immediately refresh after docking or crossing zones without reshuffling pinned tasks.
- **Dock pin clearing while waiting or sailing**: Walking within 20 yards of a boat/zeppelin dock pin (or departing into transit / open sea) now hides the map pin, map circle, and floating arrow while keeping the boat/zeppelin step active in the Route Guide until you arrive. Walking 45+ yards back onto land without boarding restores the pin.
- **Dungeon/raid chain filtering & Sunken Temple quest**: Tightened instance-quest filtering so dungeon/raid follow-up quests are not auto-pulled into open-world chains or incomplete objective routes, tagged chain follow-ups with `isDungeon`/`isRaid`, and added quest `4143` to Sunken Temple.

## [v1.6.1] - 2026-12-28

### Fixed
- **Local flight-point pickup before leaving a zone**: Allows an unknown flight point in your current zone (such as Marshal's Refuge in Un'Goro Crater) to be scheduled right before departing for another zone, even when a route is already running or only one task remains, while still keeping out-of-zone detours from interrupting your active step.

## [v1.6.0] - 2026-12-27

### Added
- **Bag-space-aware routing**: Counts real free bag slots in general-purpose bags (excluding reagent and specialty bags) and automatically prioritizes nearby slot-freeing turn-ins when projected free space drops below your threshold (default `10`). Includes a color-coded `Bags:N` header badge with tooltip and `/qrp bags [N]` command (`0` to disable).

### Changed
- **Smarter cross-zone travel weighting**: Increased the long-ride terrain multiplier (`1.35x`) and raised the minimum time savings required to burn long-cooldown Hearthstones (`120s`) or detour for unknown flight points (`60s`), favoring local flight masters and active-step stability.
- **Complete step removal on check-off**: Clicking the checkbox next to any route step (including Hearthstone, teleports, flight pickups, town prep, travel steps, or quest steps) now removes it completely and replans around it across recomputes and `/reload`.

### Fixed
- **Town-prep AH/craft pruning**: Town-prep steps now only request items needed by quests actually scheduled in the current route, preventing deeper unscheduled chain follow-ups (such as *Fragments of the Past*) from injecting unneeded Auction House purchases.
- **Mid-flight and open-sea stability**: Persists active flight destinations across `/reload` (with a route fallback) and anchors routing while riding boats/zeppelins over open water so the planner never tells you to Hearthstone mid-flight or mid-voyage.
- **Route stability & manual step keys**: Filtered `BAG_UPDATE_DELAYED` recomputes to route-relevant item/bag changes, preserved multi-step pinning when an objective finishes, and removed stale numeric indices from `manualSteps` that could falsely check off unrelated steps.
- **World Map target circle**: Applied additive blending (`ADD`) to remove the solid black square behind the ring and shrunk the circle (`24 px` for point steps, `26–52 px` for objectives) so it no longer obscures map details.

## [v1.5.2] - 2026-12-27

### Added
- **World Map target circle**: Draws a temporary cyan target circle on the World Map for your current route step (with the target mob level range when applicable) without intercepting map clicks.
- **Level-aware mob spawn selection**: Directs lower-level players to level-appropriate monster spawn areas (such as level 49–50 Tar Beasts for *Super Sticky* instead of level 53–54 Tar Lords), while higher-level players route to whichever spawn pool is closest.

### Changed
- **Active-step stability**: Pins your current next step while you are traveling so background bag/quest-log updates don't flip your destination mid-trip, while allowing nearby unlocked pickups, turn-ins, books, and focused objectives (like *Alien Ecology* and the Un'Goro Pylons) to preempt a distant step when you're right next to them.
- **2-opt route optimization**: Added a dependency-safe segment reversal pass to uncross circular zone loops for cleaner routing.
- **Smarter Un'Goro Crater routing**: Waits to send you into Marshal's Refuge cave for *Crystals of Power* until you have 7 of each crystal color in your bags, defers naturally collected items (*Dinosaur Bone*, *Bloodpetal*, *Webbed Diemetradon Scale*, *Webbed Pterrordax Scale*) behind active zone tasks, and schedules the Ringo escort (*Lost!* / *A Little Help From My Friends*) last.
- **Faster travel graph caching**: Cached temporary flight-path graphs and used squared-distance checks in `GetAccessNodes` to reduce route recompute overhead.

## [v1.5.1] - 2026-12-23

### Fixed
- **Completed `[Done]` steps no longer detour your route**: With **Fresh Preview** unchecked, already-completed quests are now skipped from route tasks so they no longer generate unnecessary travel steps or shift the planner's route starting point (e.g., routing Ironforge → Wetlands → Theramore instead of detouring through Stranglethorn Vale and Booty Bay). Check **Fresh Preview** to see all steps as a fresh character.
- **No travel legs for reference steps**: Optional and opposite-faction reference tasks no longer emit travel steps or advance the planner's simulated position.

## [v1.5.0] - 2026-12-21

### Added
- **Direct Library Book routing**: Route directly to one or more Library Books even with no quests selected, with public API methods `PlanForBook(bookID)` (clears the current plan, computes the optimal route, and starts the Route Guide) and `AddManualBook(bookID)` (adds a book to the current route for batching or combining with quests).
- **Search & add Library Books**: Search for Library Books by name, alias, or ID directly in the Planner window search box and click any match to add it to your route.

### Fixed
- **Nil player position guard**: Fixed a Lua error during route optimization and flight-point insertion when the player's starting position is temporarily unavailable.

## [v1.4.0] - 2026-12-21

### Added
- **Fresh Preview mode**: Toggle `Fresh Preview` in the Planner window (or run `/qrp fresh`) to preview any zone or dungeon from scratch—starting at your faction capital Auction House (**Stormwind** for Alliance, **Orgrimmar** for Horde) with faction flight paths assumed known, while ignoring completed quests, quest log, bags/bank, known recipes, Library Books, and player level.
- **Copy Route export**: Added a **Copy Route** button in the Planner window that opens a selectable text popup with your pre-trip shopping list and numbered route steps with coordinates for easy sharing.

### Changed
- **Target-zone Library Books**: When using Zone Plan, Library Books are now limited to the target zone instead of including books from transit or breadcrumb zones.

### Fixed
- **Multi-line step layout**: Dynamically sized rows in the Planner window so wrapped multi-line steps (such as long pre-trip `AH Buy` lists) no longer overflow into adjacent rows.

## [v1.3.0] - 2026-12-21

### Added
- **Manual quest search & add**: Search quests outside your quest log in the Planner window or via `/qrp add <quest name>` (requires Questie) and add them directly to your route.
- **In-flight route planning**: Detects when you are currently on a flight path and plans the route starting from your flight destination with the remaining flight time included.
- **Cross-zone optional chain surfacing**: Surfaces unselected quest-log quests whose follow-up chains lead into one of your active route zones as `[Optional]` steps (showing the unlocked follow-up quest and zone).
- **CurseForge integration**: Added `X-Curse-Project-ID` metadata (`1892323`) for automated CurseForge releases.

### Changed
- **Renamed to Quest Route Planner**: Renamed the addon from *Forever Quest Route Planner* to **Quest Route Planner** (`Quest Route Planner.toc`), updated slash commands to `/qrp` (aliases `/qroute`, `/questroute`), and updated SavedVariables to `QuestRoutePlannerDB` / `QuestRoutePlannerCharDB`.
- **Smarter cross-zone chain deferral**: Follow-up quests that target another active zone in your route are deferred into the main task queue so they are routed cleanly without backtracking.
- **Pause Route Guide on edit**: Modifying quest selections or adding manual quests pauses the active Route Guide until you click **Start Route** again.

### Fixed
- Fixed dungeon exclusion filtering when building quest lists and routes.

## [v1.2.0] - 2026-12-20

### Added
- **WoW: Forever custom dungeons**: Added all 9 new WoW: Forever dungeons to the Dungeons dropdown with their quests and prerequisite chains: **Hall of Thanes** (13–20), **Ruins of Lordaeron** (15–22), **Excavation Site: Wetlands** (26–33), **City of Dalaran** (28–35), **The Drowned City** (35–42), **Krol'dok Stronghold** (40–47), **Alcaz Prison** (48–55), **Blackmaw Hold** (55–60), and **Shaper's Terrace** (58–60).
- **Bank-aware town prep**: Pre-trip prep now checks your bank in addition to your bags, emitting a **`Grab from Bank:`** step for quest items you already own in the bank (and subtracting banked items from Craft / AH Buy quantities).
- **Dalaran subzone location label**: Steps located in Dalaran (`Alterac Mountains`) now display as **`Alterac Mountains - Dalaran`** with coordinates.
- Added `/fqrp diag` diagnostic command for inspecting dungeon quest scanning.

### Fixed
- **Item-started & post-dungeon prerequisites**: Resolved item-started quest drops (`qo.Starts.Item`) and gated follow-ups that require uncompleted inside-dungeon quests or drops (e.g. *Krol'dok Moulding* before *Key Ingredients*, and *Twilight Mementos* before *Lingering Essence* / *Curios of Curiosity*).
- **Duplicate dungeon quest entries**: Deduplicated `preQuests` and `dungeonPickups` so a quest cannot unlock its turn-in step before pickup.
- **Exact required item & kill counts**: Unaccepted quests and follow-up chains now parse exact item/kill quantities from quest objective text (e.g. `4 Thick Leather` and `12 Iron Bars` for *Key Ingredients*) instead of defaulting to `1`, and Trade Goods (like leathers and cloths) are properly included in pre-trip AH/bank prep.
- **First-click Planner open**: Fixed the minimap button and Route Guide's "Open Quest Selector" button requiring two left-clicks on first load.

## [v1.1.0] - 2026-12-18

### Added
- **Zone Plan dropdown**: Added a two-column continent-grouped zone picker (**Eastern Kingdoms** and **Kalimdor**) in the Planner window that automatically selects quests, direct lead-in breadcrumbs (e.g. Loch Modan → Badlands), and focused pickup quests for the chosen zone.
- **Dungeons dropdown**: Added a dedicated dungeon picker listing all WoW: Forever dungeons (with **Dire Maul** split into East/West/North and **Stratholme** split into Live/Undead), finding all quests and uncompleted prerequisite chains via QuestieDB.
- **Pre-trip Craft & Auction House prep**: Before leaving town, the route now identifies non-farmable quest items across selected quests and follow-up chains (e.g. *Frost Oil*, *Gyrochronatom*), directing you to craft them if you know the recipe or buy them from a faction capital Auction House. Items farmable inside the target zone (e.g. *Buzzard Wings*) are excluded.
- **Optional Multi-Zone Chains toggle**: Added a checkbox to include/exclude long multi-zone chains (e.g. *Pearl Diving*, *Myzrael*) while keeping direct lead-ins by default.
- **Faction-only tags**: Quest log, available quests, planned route, Route Guide, and the dungeon menu now label faction-locked quests and dungeons with blue `(Alliance only)` or orange `(Horde only)` tags (including Forever Skyborne races).
- **Dungeon previews & completed checklists**: Selecting any dungeon now previews quests above your level (`[Lv XX+]`), keeps completed quests/pre-quests visible grayed out as `[Done]`, and marks long solo pre-quest chains (e.g. Tirion Fordring / *In Dreams*) as `[Optional]`.

### Changed
- **Smart faction capital AH selection**: Always uses faction capital Auction Houses (never the neutral Booty Bay AH). Prefers the capital you are already in, then any capital you can Hearthstone or Mage-teleport to right now, then the capital closest to your target zone/dungeon.
- **Compact, taller Planner layout**: Moved `Zone Plan...` and `Dungeons...` buttons below the title with dynamic widths, split the summary bar onto two lines so `Speed:` sits cleanly on its own line, and resized tabs/buttons to prevent clipping.
- **Start Route gating**: The Route Guide HUD, minimap left-click, and `/fqrp` now keep the Planner window as default until you explicitly click **Start Route**.
- **Performance**: Cached `zoneOrSort` QuestieDB index and dungeon scan results, and skipped redundant flight-point detour simulation on large dungeon routes.

### Fixed
- Filtered available quests and chain follow-ups strictly through Questie's Forever eligibility rules (`hiddenQuests`, `autoBlacklist`, repeatable, PvP, SoD rune, and Tier 0.5 / Dungeon Set 2 exclusions).
- Fixed unrelated world-drop quests (*A Donation of Mageweave*) and multi-zone scavenger hunts (*Sweet Amber*) from being pulled into zone routes.
- Fixed craftable limited-supply items like *Gyrochronatom* triggering mid-zone vendor flights instead of town AH/craft prep.
- Fixed opposite-faction dungeons (*Shadowfang Keep*, *Ragefire Chasm*, *The Stockade*) so they display from the appropriate faction perspective without suggesting enemy Hearthstones or flights.
- Fixed cross-dungeon prerequisite leakage (e.g. Scholomance quests inside Stratholme) and missing `zoneOrSort` IDs for **Sunken Temple**, **Uldaman**, **Gnomeregan**, and **Razorfen Kraul**.
- Fixed Horde Hearthstone resolution for neutral hubs (*Booty Bay*, *Gadgetzan*, *Everlook*, *Light's Hope Chapel*) and added missing faction inns.
- Removed debug/status chat prints during routine zone and dungeon planning.
