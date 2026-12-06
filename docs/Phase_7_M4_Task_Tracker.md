# Phase 7 M4 Task Tracker

Updated: 2026-11-30.

**M4 is complete. All 6 tasks passed their completion checks. M5 is next.**

M4 makes town preparation playable through gear trading at The Pwn Shop, potion trading and run upgrades at Potions & Curios, and potion use in Adventure combat. The [milestone tracker](Phase_7_Milestone_Tracker.md#milestones) owns phase progress. The [project plan](Phase_7_Project_Plan.md#town-services) owns the rules. [Game Scope](Game_Scope.md) describes what already works.

## Tasks and completion checkpoints

| ID | Task | Status | Depends on | Completion checkpoint |
| --- | --- | --- | --- | --- |
| M4-T1 | Finalize the rules | Complete | M3 complete | Confirm storefront and relic roles, potion resale, discount coverage, and the reset of pre-M4 Adventure saves. Record approved rules and a provisional pricing approach. |
| M4-T2 | Stock and save foundation | Complete | T1 | Gear, potions, and upgrade offers have independent records. Save & Quit and Resume preserve exact offers, sold-out slots, upgrade allowances, and reroll pricing. Contract completion refreshes all three sets once. Paid rerolls replace only gear stock. Apply the agreed existing-save transition. |
| M4-T3 | The two storefronts | Complete | T2 | Fresh Adventures begin with three gear offers at The Pwn Shop. Move existing potion cards to Potions & Curios, enable potion purchases and agreed resale, and store potions in the Potion Belt. Show actual prices and feedback for insufficient gold or capacity. Verify existing gear trades and rerolls. |
| M4-T4 | Relics and life services | Complete | T2, T3 | Offer up to three distinct eligible upgrade or restoration types separately from potion stock. Deliver Bag of Holding, the other capacity and discount upgrades, maximum lives, and life restoration. Each gear expansion fills three new slots immediately and preserves existing offers and sold-out slots. Verify finite allowances, ordered levels, and exactly-once purchases. |
| M4-T5 | Potions in combat | Complete | T2, T3, T4 | Use carried potions through Inventory before a fight. Use consumes the exact copy and applies its effect. Fight starts the timers. Verify catalog effects, stacking, expiry on Flee or resolution, fresh potions for retries, and Training exclusion. |
| M4-T6 | Integrated verification and closeout | Complete | T2–T5 | Verify buying and using a potion, contract completion and stock refresh, relic purchase, and exact Save & Quit/Resume state. Check abandonment, repeated confirmations, and both supported layouts including nine gear and three potion offers. Reconcile Game Scope and tracker status with the evidence. |

## T1 decisions

The Pwn Shop sells gear. Potions & Curios sells potions and presents permanent run upgrades as ancient relics, with Bag of Holding granting the existing +3 Backpack capacity. Gear stock starts at three for a fresh Adventure and expands to six, then nine. Each expansion fills only the new slots. See the [capacity rules](Phase_7_Project_Plan.md#capacity-and-offer-upgrades).

Approved 2026-11-29:

1. **Potion resale:** Potions & Curios buys back carried potions at a provisional 50% of undiscounted base price, rounded down. Selling frees the belt slot and preserves existing offers. M7 tunes the ratio.
2. **Purchase discounts:** Keep the existing purchase discount on gear at The Pwn Shop and potions at Potions & Curios. Relics and life restoration use their own prices. The separate gear reroll discount still applies to gear rerolls.
3. **Existing Adventure saves:** Retire all pre-M4 Adventure saves and their recovery copies at the M4 release boundary. New Adventures start with three gear offers. Preserve separate Practice saves and settings.
4. **Relic purchase behavior:** Apply each permanent upgrade immediately for the current run. Keep life restoration in the same rotating pool as a service. Use the agreed level-price relationships and provisional prices for M4, with final tuning in M7.

## T2 delivery and verification — 2026-11-29

T2 is complete. Fresh Adventures materialize three gear offers, three distinct potion offers, and up to three distinct eligible relic/life-service types. Separate records retain stable identities, sold-out entries, ordered levels, restoration allowances, and reroll escalation. Contract completion refreshes all three sets once; paid rerolls affect gear only. Detached capacity helpers append gear slots to six/nine and potion slots to four/five while retaining existing payloads and sold-out slots. T4 owns the purchase transactions that invoke those helpers.

Adventure envelope version 7 (`grimstroke.phase7.m4`) preserves these records through explicit Save & Quit and consuming Resume. Validation rejects inconsistent stock counts/identities, duplicate potion types, invalid upgrade levels/allowances, and incorrect reroll fees without publishing partial state. The M4 release marker retires recognized pre-M4 Adventure generations, protects valid M4 generations during missing/corrupt marker repair, and preserves unidentified/future evidence. Confirmed New Adventure retains its primary until release bookkeeping succeeds. Practice/settings remain separate.

Final isolated report: `project/reports/p7_m4_t2_final/summary.json` — **457 passing checks across four serial engine executions**:

- `p7_m4_t2_stock_test`: 166 checks for initial/partial stock, exact suspension/Resume, sold-out retention, stale buys/rerolls, capacity append/idempotence, expanded rerolls, invalid live candidates and untrusted snapshots, five distinct potion types, exhausted catalogs and ordered allowances.
- `p7_m4_t2_boundary_test`: 67 checks for read-only probes, active/ended/pending old saves, recovery companions, preflight protection, interrupted deletion/marker writing, current-generation protection, confirmed replacement retry, and Practice/settings isolation.
- `p7_explicit_suspend_test`: 127 current persistence regression checks, including failed writes, consuming Resume, unknown evidence and memory-only gameplay.
- `p7_memory_gameplay_test`: 97 connected tutorial/contract/build checks, including unchanged tutorial stock, all-set contract refresh and duplicate-completion rejection. Contract outcomes use controlled results through production transactions; this is not balance evidence.

All tests used a fresh disposable copy, redirected APPDATA/LOCALAPPDATA and verified user-data roots. No real player profiles were read or reset. The final source manifest matches the delivered implementation. Initial reports caught two GDScript type-inference errors, corrected before acceptance. The final import needed the runner's documented second pass after first-import font/theme errors; existing certificate-store and shutdown resource diagnostics remain. These are focused behavioral/persistence checks, not rendered layout or export acceptance. T3–T6 retain storefront presentation, real potion/relic purchases, combat effects and integrated layout verification.

## T3 delivery and verification — 2026-11-30

T3 is complete. The Pwn Shop now presents gear only. Potions & Curios presents three purchasable potion cards with actual prices, intended-effect tooltips, sold-out slots and an open Inventory drawer. Potion Belt storage starts at one slot; each carried copy has its own stable identity and ordered slot. Buying charges and transfers once, while full-belt, insufficient-gold, stale and duplicate actions preserve state. Clicking or right-clicking a carried potion at Potions & Curios opens a confirmed sale; cancellation retains it, and successful sale frees its slot without replenishing offers. Gear buying, confirmed selling and paid rerolls remain functional. Relic purchases and combat use remain T4/T5.

Provisional potion prices are 20/40/80/160 gold for Basic/Master/Epic/Legendary. Gear and potion purchases share the additive build/run discount and one-gold floor. Potion resale is 50% of undiscounted base price, rounded down. These values are recorded in the plan and remain subject to M7 tuning.

Explicit suspension preserves exact carried copies and sold-out stock. M4-T2 snapshots without the new ownership field restore an empty belt without a new reset. Invalid type/rarity, duplicate or foreign identities, gear/potion identity collisions, excess capacity and unknown potion fields are rejected before publication. Trading remains unavailable during expeditions; no combat potion effects were added.

Final report: `project/reports/p7_m4_t3_final/summary.json` — **568 passing checks across six serial engine executions**:

- `p7_m4_t3_trading_test`: 48 checks covering purchases, capacity, resale, duplicate/stale actions, shared discounts, distinct duplicate copies, ordered full-belt restoration, invalid ownership and T2 compatibility.
- `p7_m4_t3_storefront_ui_test`: 63 checks with pointer-driven gear/potion purchases and gear rerolls, confirmed gear/potion selling, cancellation/repeated confirmation, location restrictions, affordability feedback and saved potion restoration. Native sale consequences use actual confirmation/cancellation signals after pointer opening.
- `p7_m4_t2_stock_test`: 166 stock foundation regression checks.
- `p7_m4_t2_boundary_test`: 67 release-boundary regression checks.
- `p7_explicit_suspend_test`: 127 suspension/failure/consumption checks.
- `p7_memory_gameplay_test`: 97 connected tutorial/contract/build checks with controlled combat outcomes; not economic balance evidence.

Inspected all ten final storefront captures: The Pwn Shop, Potions & Curios, full belt, sale confirmation and insufficient gold at both 1280×720 and 960×540. Source/test hashes match the final manifest. Tests ran in a disposable project with redirected and verified user-data roots; no real player profiles were accessed. The documented first-import font/theme retry was required, and certificate-store/shutdown resource diagnostics remain in the logs. Passing checks are not a blanket engine-health or export claim. The earlier `p7_m4_t3_a` run passed before the final tooltip/gear-feedback refinements; the final report is the acceptance evidence.

## Shop presentation follow-up — 2026-11-30

Complete. The gear panel is centered low over the Shop background. Its bottom remains fixed as six/nine-offer rows are prepended above the original row, including retained sold-out slots. Inventory auto-opens when stock is revealed, while its arrow and normal close/reopen behavior remain usable; the panel does not move with the drawer. Skip is a standalone labeled toggle below the panel. The reroll die is larger and extends outside its button background. Shop bottom status text is hidden, and Leave remains clear of the open drawer.

The first visit uses the two exact user-provided merchandise/McSwindle story beats, each with Proceed. Stock and Inventory appear only after the second beat. Partial/completed introduction progress survives Save & Quit/Resume; completed stories do not repeat. Older M4 snapshots without the field start at the first beat. A shared fade-helper fix detaches an expiring input shield before a callback starts another fade on the same control.

Final isolated report: `project/reports/p7_shop_story_final/summary.json` — **348 passing checks**: Shop story/layout 81, storefront regression 63, Dojo story regression 77, explicit suspension 127. Inspected all twelve final Shop captures at 1280×720 and 960×540, including both story beats, open/closed Inventory and three/six/nine stock layouts. Expansion fixtures use the existing detached capacity helper; actual upgrade purchases remain T4. Seven changed source/test hashes match the final manifest. Real player profiles were not accessed.

The initial visual run exposed Leave behind the newly toggleable drawer; the corrected footer reserves clear space and has explicit coverage. The next run exposed the same-control fade's queued-shield callback diagnostic; final Shop and Dojo logs contain no such diagnostic or script errors. First-import font/theme retry, certificate-store and shutdown resource diagnostics remain documented engine limitations. The final report supersedes `p7_shop_story_a` and `p7_shop_story_b` for acceptance. M4 remains 3 of 6 tasks complete; T4 is next.

## Alchemist presentation follow-up — 2026-11-30

Complete. Potions & Curios uses mirrored artwork, 88px potion cards centered low on screen, and a larger 112×128px row for its exact rotating run-upgrade stock. The upper cards use existing item icons and names with preview tooltips; purchases remain T4. Bottom status/guidance text is removed from view. Inventory auto-opens when the store appears, retains an enabled toggle, and closing it does not move the cards or force it to reopen. Three exact user-provided Min Max beats precede the store, each with Proceed; partial/completed progress survives explicit suspension and consuming Resume. Older M4 snapshots default to the first beat.

Evidence: `project/reports/p7_alchemist_layout_final/summary.json` covers Alchemist story/layout (70 checks) and the updated storefront regression (63 checks). The unchanged runtime also passed Shop story/layout (81) and explicit suspension (127) in `project/reports/p7_alchemist_layout_a/summary.json`. All twelve final Alchemist captures were inspected at 1280×720 and 960×540, including all story beats, open/closed Inventory and synthetic five-potion stock. Five source/test hashes match the final manifest. The initial Alchemist fixture clicked before a Resume-triggered deferred refresh settled; waiting for that refresh corrected the fixture without a runtime change. Real player profiles were not accessed. First-import font/theme retry, certificate-store and shutdown resource diagnostics remain; no lambda-capture diagnostics were found. M4 remains 3 of 6 tasks complete, with T4 next.

## T4 delivery, relic presentation and story correction — 2026-11-30

Complete. Separate framed relic/potion windows sit near the center, with larger relic cards above three smaller potion cards. All eleven supplied icons were copied unchanged and mapped to the exact approved names and levels. Potion-stock upgrades are removed; the pool now contains seven relic types. Bag of Holding opens all six Backpack slots; both named belts open two/three Potion Belt slots; Guild Coins append gear offers to six/nine while retaining old and sold slots. Shopping/reroll discounts, two Eagle Feathers and four Blood Rubies use the original immediate-effect and finite-allowance rules. Each purchase atomically charges, applies the effect, marks its exact offer sold and updates owned-relic order. Later levels wait for a stock refresh. Restoration at full lives, stale/duplicate purchases, insufficient gold, zero-life/ended Adventures and Practice cannot purchase.

The bottom-left owned display persists across Adventure screens. Higher-level upgrades remove the older icon and appear at the newest position. Feather/Ruby entries retain their first-purchase position and increment their `× count` labels. Exact levels/order/counters survive explicit suspension and consuming Resume. These are current-Adventure upgrades, not cross-Adventure unlocks. Provisional base fees are 50 gold per type (100 at second levels), with a fixed 50 per Ruby; M7 owns tuning. Existing pre-purchase M4 snapshots remain readable: only the retired potion-stock offer is replaced, without rerolling other stock. Its reserved zero-level state field remains for compatibility.

The new wizard story now belongs to the Alchemist. The earlier dwarf/Min Max story has moved to the Blacksmith, with an independent saved introduction and Forge/Inventory reveal. Both preserve the user's exact text and three Proceed beats; completed introductions do not repeat. Forge transactions remain M5.

Verification reports:

- `project/reports/p7_relics_final/summary.json`: relic transactions 76, stock foundation 166, memory gameplay 97, explicit suspension 127. The final focused run covers the six-item Backpack limit, zero-life/Practice rejection and exhausted legacy-pool normalization as well as all relic effects and persistence.
- `project/reports/p7_relics_b/summary.json`: pointer-driven relic layout/purchases 36, corrected Alchemist story/layout 60, Blacksmith story 36, Forge preview regression 21, plus stock/persistence checks. Reviewed supplied art, separate windows, owned-order/counter displays, all six story beats and Forge reveal at both 1280×720 and 960×540. Subsequent source edits only tightened zero-life rejection and the exhausted legacy-stock normalization branch, rechecked in the final focused run.
- `project/reports/p7_relics_a/summary.json`: potion trading 48, storefront regression 63, Shop story/layout 81, plus initial relic/Alchemist/persistence checks. This run preceded the corrected story assignment and final rejection checks; the later reports own those changes.

All runs used disposable copies with redirected, verified data roots; real player profiles were not accessed. Supplied-icon byte comparisons passed for all eleven assets. First-import font/theme retries, certificate-store errors and shutdown resource diagnostics remain visible in the reports; passing checks are not blanket engine-health or export acceptance. Earlier five-potion evidence is historical and superseded by the fixed-three-stock amendment.

**Relic icon follow-up (2026-11-30).** The storefront and owned relic display can now read the supplied PNGs when Godot import files are missing. The isolated visual regression reproduced missing import metadata and missing generated textures for Silver Guild Coin, Burnt Sage and Sneezing Power. All 46 checks passed at 1280×720 and 960×540, including purchasing and showing a recovered icon in the owned display. Report: `project/reports/p7_relic_icon_import_final/summary.json`.

## T5 delivery and verification — 2026-11-30

Select exact carried potion copies in Inventory before an Adventure fight. Selections display a checkmark and warnings for wasted effects. Selections survive explicit Save & Quit/Resume and spend nothing in preparation. A valid fight commits the exact potion batch, outcome, life and theft changes together. Failed or repeated commits do not spend again. Effects are local to that attempt, and a retry uses a fresh selection. Training continues to hide the belt and excludes potion effects.

The resolver applies opening health removal and initial stacks before the first action. It uses the approved stacking, cleansing and duration rules, including the restoration of enemy defenses after Tears while potion reductions stay active. An opening Death Potion victory spends the whole batch and skips fight playback. Victory saves its Midas and Gambler contributions until reward claim. Midas applies to victory gold, while each eligible Gambler roll creates a separate gear decision that can be claimed or declined and survives suspension.

The final isolated report is `project/reports/p7_t5_final/summary.json`. It includes 55 focused T5 checks with rendered Inventory selection, an actual Fight click for opening victory, saved preparation and pending reward round trips, and Trading, combat playback, Training and persistence regressions. Known import and shutdown diagnostics remain in the report. Test runs did not use player profiles.

**Purchase playtesting (2026-11-30).** New Adventures start with 1,000 gold for manual purchase checks. The isolated `p7_starting_gold` report passed 225 checks, including the starting wallet and exact wallet restoration on Resume.

**Shop and Tavern playtest follow-up (2026-11-30).** The Skip label stays fixed while the switch changes. The combat screen uses the established resolver signature for ordinary fights and checks the separate potion entry point before using selected potions. The reported Tavern handoff had failed when the combat screen loaded against a resolver that accepted six arguments. The isolated `p7_shop_tavern_final` report passed 140 checks, including both Skip layouts, gear and relic purchases followed by both Tavern story buttons, and a subsequent potion-assisted victory. A disposable copy using the original six-argument resolver passed seven more checks. It reached the first encounter, kept selected potions when the newer potion entry point was unavailable, and ran an ordinary fight.

**Potion resolver registration follow-up (2026-11-30).** Godot had registered a prototype under the live combat resolver name because generated reports were in its scan. The reports folder now has a Godot ignore marker. The local generated registration points to the live script, and the temporary relaunch message was removed. The isolated Forward+ report `p7_potion_resolver_registration` used a conflicting prototype in reports and passed all 57 checks, including selecting a potion, clicking Fight and spending the selected batch once.

**Potion preparation menu (2026-11-30).** Right-click a carried potion in fight preparation to use it or remove it from the next fight. The belt marks prepared copies and lists their effects. Fight alone spends the batch. The isolated `p7_potion_use_menu` report passed 124 checks across combat potions and storefronts, including the pointer-opened menu, preparation and removal actions, visible preview, Resume and potion sales.

**Immediate potion use and zero-health fights (2026-11-30).** This replaces the earlier preparation and removal menu. Right-click any carried potion for Use and Sell. Use is enabled in an entered Adventure encounter before Fight. It consumes the exact copy, applies encounter effects, and retains the macro lock. Sell is enabled only in Potions & Curios and still requires confirmation. The belt has no status text below it. The combat HUD reflects applied effects and Fight starts their timers. Save & Quit preserves applied effects, while Flee forfeits them without a refund. Old unspent selections remain carried. Death Potion clamps enemy health at zero and the full rotation can still earn theft and overkill gold. The isolated `p7_potion_apply_verified` report covers the menu, HP and timer presentation, consumption, flee, persistence and reward behavior.

**Potion defense indicators (2026-11-30).** Smoke Bomb and Shatter Bomb reveal Absorb and Block even at zero or negative values. The mechanic row stays clear of open Inventory, and the potion-adjusted values carry into playback. The isolated `p7_potion_defense_visible` report verified a rendered -25 Absorb icon before Fight and during playback, plus the Cleanse HUD regression.

**Potion animation playtest (2026-11-30).** Use now plays a flask arc, splash and short impact sound for thrown potions, or a flask lift, ring and gulp for drinks. Smoke Bomb highlights Absorb and Chrono highlights the fight clock. The timed combat rules still begin on Fight. Temporarily include both test types in fresh and refreshed Alchemist stock. Existing stock fills missing test types where unsold slots permit. The `p7_potion_cues_final` report passed 77 checks and rendered both cues. Stock and storefront regressions in `p7_potion_cues` passed another 233 checks. The automated runs use dummy audio output.

**Catalog animation coverage (2026-11-30).** Seven enemy-targeted potions use the throw cue and nine use the drink cue. Each uses its catalog icon and an effect color. The corresponding HUD indicator pulses when the cue lands. The isolated `p7_potion_cues_catalog` regression passed 93 checks, including cue and icon coverage for all 16 types and rendered Smoke Bomb and Chrono use from the belt. The test used dummy audio output.

**Random potion stock restored (2026-11-30).** New Adventures and completed contracts draw three distinct potion types from the catalog using the existing rarity weights. Opening Potions & Curios preserves existing offers, including sold slots. The `p7_restore_random_potion_stock` report passed the stock, memory gameplay, and rendered combat potion suites. T6 remains next.

**Relic and backpack readability.** Relic offers use square icon-and-price cards with names in hover tooltips. Available empty backpack slots share the Potion Belt’s gray fill. The `p7_relic_cards_and_backpack_slots` report passed 66 checks and verified both layouts at 1280×720 and 960×540.

## T6 integrated verification and closeout

The journey bought naturally offered Chrono and a second potion, Silver Guild Coin, Demonhide Sash, and later Golden Guild Coin. Both gear expansions preserved earlier cells and sales. A paid reroll replaced gear only. Tutorial completion and repeated pre-entry abandonment confirmation preserved the exact three stock sets and reroll fee. A generated contract completion refreshed all three sets once, reset the reroll fee, and kept relic allowances.

The purchased Chrono played its drink cue and extended the stationary fight timer before Fight. The actual Fight click started playback and retired the applied effect while preserving the second potion. Scripted wins advanced the other encounters to exercise the normal reward, route, and completion transactions reproducibly. Three mounted Save & Quit/Resume round trips compared the exact trading state, including carried and applied potions before combat, and verified that Resume consumed the parked save.

The isolated `p7_m4_t6_verified` report passed 158 checks. Rendered captures at 1280×720 and 960×540 showed nine gear cells including a sold slot, three potion offers, square relic cards, and clearance for the open drawer and store controls. The storefront, relic transaction, potion combat, and explicit suspension suites contributed another 364 passing checks in `p7_m4_t6_integration`. No real player saves were used.

Liquid Luck still grants 50 percentage points of critical chance while its requested tooltip reads “+50% crit damage.” The combat effect remains the approved catalog behavior. Prices and the 1,000-gold starting allowance are provisional. M5 Blacksmith and Cathedral is next.

2026-12-02 — Belt of the Giants now uses the supplied `Armor/Belts/34.png`. The copied asset matches the source. The isolated relic layout suite passed 66 checks, with the offer and owned display verified at both supported sizes in `project/reports/p7_belt_of_giants_icon`.

2026-12-02 — **Combat icon placement:** Inventory covers enemy defense icons in place. Applied potions appear at their original scale in the player buff area, below the left end of the health bar. They persist during playback and clear after it. The potion and combat flow suites passed 224 checks in `project/reports/p7_combat_icons_fixed_a`. Run B repeated all 106 potion checks with the final icon sizing, verified the same defense rectangles before and after opening Inventory, and rendered both supported sizes.

2026-12-02 — **Recessed inventory and Alchemist rerolls.** Empty Backpack and Potion Belt slots use an inward bevel. The die beside the potion window replaces its three offers for five times the current gear Shop reroll fee. Its stock and generation sequence persist independently, including when a stale or unaffordable action is rejected. Five isolated suites passed 656 checks in `project/reports/p7_alchemist_reroll_a` with rendered review at both sizes. Run B repeated the 60 Alchemist story/layout checks after removing a second opacity multiplier on the potion window.

2026-12-02 — **Potion reroll reveal and Magic Find.** Paid potion rerolls use the shared Shop reveal, rarity effects and Skip preference. The outcome commits before presentation, and Skip settles the exact result. Current Magic Find increases cumulative rarity odds during stock generation while keeping the zero-Magic-Find odds. Four isolated suites passed 397 checks in `project/reports/p7_potion_reveal_a`, including both-size storefront review, normal/Skip paths and a deterministic rarity check over 100 seeds.

2026-12-02 — Empty Backpack and Potion Belt slots use the recolored `equip_empty.png` art already in the paper-doll set, with the paper-doll face color and preserved inset shadows. The 87 storefront checks passed in `project/reports/p7_slot_art_palette`, with both-size rendered review.

2026-12-03 — **Shop and Alchemist upgrade audio.** Completed stock reveals let their last Magic Find chime finish after the cards settle. Refreshing settled stock or starting the next reveal lets that chime finish too. Skip and leaving the storefront still cancel in-progress audio. The isolated audio regression passed in `project/reports/p7_shop_upgrade_audio_verified`, and the Shop story and layout suite passed 83 checks in `project/reports/p7_shop_upgrade_audio_tail`.
