# Phase 7 M5 Task Tracker

Updated: 2026-12-03.

**M5 is complete. All 7 tasks are complete. M6 Mountain Road and victory is next.**

M5 makes the Blacksmith and Cathedral usable town services. The [milestone tracker](Phase_7_Milestone_Tracker.md#milestones) owns phase progress and acceptance. The project plan owns the [Blacksmith rules](Phase_7_Project_Plan.md#blacksmith), [Cathedral rules](Phase_7_Project_Plan.md#cathedral), and [save contract](Phase_7_Project_Plan.md#state-ownership-and-save-contract). [Game Scope](Game_Scope.md) describes the implemented baseline.

## Tasks and completion checkpoints

| ID | Task | Status | Depends on | Completion checkpoint |
| --- | --- | --- | --- | --- |
| M5-T1 | Audit and settle implementation decisions | Complete | M4 complete | Check existing item, town, combat, and save support against the plan. Record provisional fees and forge bonus ranges and settle how to handle existing M4 Adventure suspensions. |
| M5-T2 | Add item modification state and persistence | Complete | T1 | Preserve stable item and stat slot identities, original rolls, separate forge bonuses, reroll slot and count, and the forge lock. Verify the chosen save compatibility policy and round trip item state through Save & Quit and Resume. |
| M5-T3 | Deliver the Blacksmith | Complete | T2 | Enable reroll and forge on eligible carried and equipped gear. Show costs, targeting odds, harmful-result risk where applicable, and the permanent forge lock before confirmation. Verify one charge and outcome per action, per-item reroll fee doubling, category restrictions, and immediate build updates for equipped gear. |
| M5-T4 | Deliver Cathedral rituals and item rewards | Complete | T2 | Confirm the exact sacrifice and tithe, then resolve one outcome from the approved tables. Verify that rarity determines the block, the tithe changes odds within that block, and invalid outcomes become duds. Preserve identity and Blacksmith history on returned gear. Persist exact overflow rewards and block another ritual or departure until they are claimed or declined. |
| M5-T5 | Apply blessings to the run | Complete | T4 | Apply approved run-long and temporary bonuses and life restoration through the build, Shop, combat, and rewards as appropriate. Persist active blessings and independent attempt counters. Verify one charge per actual fight attempt, including immediate potion victories, zero charges in Training, and the approved potion interactions. |
| M5-T6 | Integrate Legendary inheritance and extra retriggers | Complete | T5 | Support all 20 Legendary effects, preserve granted skills and existing interactions, and apply a matching inherited and equipped effect once. Verify extra retriggers for skill casts and Poison ticks, with no further retriggers from the bonus execution. |
| M5-T7 | Verify both services together and close M5 | Complete | T3–T6 | Forge an item, return it through a Cathedral transformation with its history and lock intact, preserve service state through Save & Quit and Resume, and take a blessing into combat. Review both services at supported sizes and reconcile the milestone tracker and Game Scope with the evidence. |

## Verification and scope

- Use focused checks for rejected or repeated confirmations, exact committed outcomes, and save validation. Verify equipped and carried gear, full reward storage, and release compatibility under the agreed policy.
- Run engine checks in disposable copies with redirected `APPDATA` and `LOCALAPPDATA` and verified user-data paths. Review rendered service screens at 1280×720 and 960×540.
- M8 owns final fees, forge bonus ranges, and blessing balance. The Crude hidden interaction remains deferred until its design is agreed.

## T1 audit — 2026-11-30

Static inspection only. No production changes, engine runs, player-profile access, or Phase 6 history retrieval. Findings below describe source support, not newly passing runtime evidence. Existing pending onboarding/tracker edits were preserved.

| Area | Existing support and gap | Implementation owner |
| --- | --- | --- |
| Item identity and components | [GearItem](../project/scripts/resources/gear_item.gd) already stores instance/definition identity, selected reroll slot, count, forged slot and lock. [StatModifier](../project/scripts/resources/stat_modifier.gd) already stores slot token, original roll, forge component and range metadata. [Phase7AdventureState](../project/scripts/systems/phase7_adventure_state.gd) assigns detached identities and retains removed-slot history tokens. Extend this foundation rather than introduce a competing item model. | T2 |
| Validation and serialization | [SaveSystem](../project/scripts/systems/save_system.gd) serializes exact components/history and restores mutable authored instances over cloned definitions. Current validation checks finite components and token ownership, but does not establish component-total agreement, legal range references, reroll-count/selected-slot consistency, or forge-component/forged-slot/lock consistency. Range IDs currently default to `baseline`; no separate forge-range catalog exists. Add semantic validation and explicit authored/generated range mappings without rerolling saved values against current generation pools. | T2 |
| Generation and transformations | [GearGenerator](../project/scripts/systems/gear_generator.gd) and [StatCatalog](../project/scripts/systems/stat_catalog.gd) supply slot/category pools, weights, rarity/depth/value scaling and precision. Non-Chaos generation excludes duplicate stat IDs; Chaos allows them. Code category `RARE` maps to the design's Master stat category. `max_rolled_value_for_stat_id()` selects the largest harmful magnitude for drawbacks: Cathedral must instead choose the least harmful endpoint. It must handle original and forge components separately, sign conversion, purification tombstones, and rarity-regeneration slot mappings. | T2, T3, T4 |
| Authored items | The Crude Dagger has no affixes; do not manufacture a modifiable slot. Lucky Coin and tutorial Hood/Doublet have numeric Basic affixes. Legendary normal affixes can exceed procedural maxima or use categories absent from a slot's procedural pool (for example Arctic Mittens' Basic cooldown reduction and buff duration). Wyvern also carries a compatibility Poison-interval affix representing its signature. Explicitly distinguish normal numeric affixes from signature/compatibility payloads; procedural-pool membership alone cannot define forge eligibility. | T2, T3, T4 |
| Transactions | `SaveSystem.detached_candidate()` / `commit_candidate()` already support detached mutation, revision/action guards, once-only receipts and in-memory publication. Dojo respec supplies a guarded price/confirmation precedent. No Blacksmith or Cathedral transaction exists. New actions must validate exact item, slot, quote and destination before spending; checked price escalation must not overflow into a cheap purchase. | T3, T4 |
| Service UI | [Forge panel](../project/scripts/ui/forge_panel.gd) selects carried/equipped Resources without transferring them; actions are disabled. [Town screen](../project/scenes/town/town_screen.gd) has the saved dwarf introduction, artwork and fixed-open Inventory; Cathedral is a placeholder. Use instance IDs to keep selections meaningful across detached commits, and validate again on confirmation. Add stat targeting, fees, odds/lock/Chaos-risk disclosure and ritual consumption/tithe confirmation. | T3, T4 |
| Pending rewards and navigation | [BuildState](../project/scripts/autoload/build_state.gd) has combat gear-choice/Gambler groups and tutorial overflow, but no town ritual reward queue for independently claimable gear and potions. `can_visit_town()` currently rejects pending combat gear choices. Do not reuse that gate unchanged: Cathedral overflow must block rituals/departure while still allowing inventory management and town selling. Extend ownership, serialization and identity traversal to the new queue. | T2, T4 |
| Blessing state and attempts | No authoritative blessing collection or timer exists. `commit_fight_result()` already consumes applied potion effects and freezes Midas/Gambler reward data with the result. Add validated permanent grants, distinct inherited IDs, binary flags and independently timed temporary instances. Resolve from a pre-decrement attempt snapshot, then commit charges with the result; retain last-charge reward multipliers. Invalid/repeated attempts spend nothing. Training uses a separate resolution path: apply relevant active bonuses without spending charges. | T5 |
| Build/economy integration | `current_player_stats()`, `current_shop_discount()`, `current_magic_find()` and reward calculation are the consumers. Permanent numeric buffs must use existing stat semantics, not accidentally inherit Crown self-buff amplification or gear-only modifiers. Preserve negative Block/Absorb benefits, independent timers, the approved Midas/blessing multiplication and separate Wyvern/rate-blessing factors. | T5 |
| Legendary inheritance | [BuildResolver](../project/scripts/systems/build_resolver.gd) already unions equipped effects with optional Legendary flags, but the ranked-build path does not forward inherited flags; skill unlocks and some trigger payloads still come from equipped items. [LegendaryCatalog](../project/scripts/systems/legendary_catalog.gd) lists all 20 effects. Add an effect-only catalog/path for flags, granted skills and required payloads, deduplicated against equipment; do not inject sacrificed gear's ordinary stats or weapon damage. Death's Door already has the global-life formula and wording. | T6 |
| Extra retriggers | [CombatResolver](../project/scripts/systems/combat_resolver.gd) has cast roots, event origins, depth/candidate guards and a separate recursive Poison-repeat path. It has no Cathedral once-per-skill-per-root bonus or per-original-tick bonus. Add chain-local eligibility and explicit bonus-origin suppression covering indirect repeat generation while retaining normal hit/crit/resource/status processing and qualifying Samurai Meditation. Existing depth limits alone do not implement the rule. | T6 |
| Release compatibility | Adventure currently uses envelope 7, ruleset `grimstroke.phase7.m4`, Phase7 schema 2 and item schema 1. [Release boundary](../project/scripts/systems/phase7_adventure_boundary.gd) retires recognized pre-M4 data and protects current M4 generations. Changing version constants alone is insufficient: recognition, detached validation, consume ordering and marker repair must agree with the chosen policy. | T2 |

### Provisional fees and forge ranges — accepted 2026-11-30

The user approved the provisional fee/range package and requested T1 completion. The plan now owns the exact [service fees](Phase_7_Project_Plan.md#m5-t1-provisional-service-fees--accepted-2026-11-30) and [forge ranges](Phase_7_Project_Plan.md#m5-t1-provisional-forge-ranges--accepted-2026-11-30), including Cathedral base tithes, separate unscaled bonuses, authored singleton original ranges and beneficial-only preferred Chaos targets. M8 retains final economic tuning. The static enumeration of 20 authored Legendary definitions informs the required T2 catalog coverage checks; it does not constitute runtime verification.

### M5 release reset — accepted 2026-11-30

The user chose reset: **“Yes reset any save.”** In the context of the M4 Adventure compatibility decision, this authorizes retiring pre-M5 Adventure saves, including M4 suspensions and their known recovery companions, when the M5 format is introduced. Do not migrate old run progress. Practice/settings remain separate under the offered reset policy. This supersedes the migration recommendation.

- T2 owns the Adventure-only release boundary and new format. Recognize old Adventure data before bounded cleanup; retain existing protections for malformed/unidentified and future evidence. Ordinary title probes remain read-only.
- Complete retirement before marking the release initialized or starting a new Adventure. Interrupted cleanup/marker writes must be retryable. Missing or corrupt bookkeeping must never erase a valid new M5 generation.
- Keep explicit Save & Quit and consuming Resume for new M5 Adventures; preserve Practice/setup/core files, settings and unrelated data. Verify with disposable synthetic profiles and separate sentinel paths.
- This records release policy only. No real player saves were read or deleted during T1, and no reset implementation is delivered yet.

### Focused verification plan and dependencies

No runtime pass count is claimed for T1. Inspected existing assertions in `p7_explicit_suspend_test`, `p7_m4_t2_boundary_test`, `p7_m4_t5_potions_test`, `p7_forge_interface_test` and `p7_blacksmith_story_test` identify reusable coverage for consumption failures, release-marker repair, exact spent-potion/reward persistence, preview ownership and saved introductions. The old `p7_m2_t2_foundation_test` contains useful modified-authored/Legendary round-trip cases but expects gameplay commits to save; adapt the cases to explicit suspension instead of running it unchanged as current acceptance.

| Task | Required focused evidence |
| --- | --- |
| T2 | All seven equipment slots plus carried/stock/pending ownership; generated/tutorial/authored Legendary range mappings; component/history invariants and malformed snapshots; removed-slot tombstones; detached mutation leaves catalogs unchanged; exact Save & Quit/consuming Resume and chosen M4 compatibility policy, including failures and Practice/settings sentinels. |
| T3 | Eligibility by rarity/category/sign, legal weighted reroll pool with duplicate exclusion, same-stat results allowed, selected-slot permanence, per-item doubling and overflow rejection, 80/20 or sole-slot 100% targeting, negative Chaos accident, one charge/bonus/lock, stale confirmations and immediate equipped-build updates. Inspect actual UI at both supported sizes. |
| T4 | Approved two-stage probability tables, tithe only changing within-block weights, invalid results as duds, all transformations preserving identity/history, authored originals and separate max-roll components, exact gear/potion overflow claims/declines, selling to make space with ritual/departure locks, no redraw on Resume. |
| T5 | Independent temporary counters through win/loss/retry and zero-HP Death Potion attempts; no Training charge; last-charge effects retained for rewards; permanent stacks/caps; negative defenses preserved; Midas/rate/Poison-cap combinations and restoration without Alchemist allowance use. |
| T6 | Every Legendary effect inherited alone and with its equipped duplicate, granted-skill deduplication and current-weapon behavior; cast-root and Poison-tick-root bonus resets, normal effect processing, Samurai Meditation, and suppression of direct/indirect bonus-generated repeats. |
| T7 | Connected forge → Cathedral transformation → explicit suspension/Resume → blessed combat journey, full-storage recovery, both service layouts at 1280×720 and 960×540, then evidence-based documentation closeout. |

Use fresh disposable project copies, redirected `APPDATA`/`LOCALAPPDATA`, verified user-data roots and distinct synthetic save paths for later engine work. Read the current runner sections before selecting suites; historical autosave fixtures are not current acceptance. T1 documentation requires local-link and consistency checks, not a game regression run.

### T1 completion and next action — 2026-11-30

**T1 complete with explicit user approval.** The focused audit records existing support, implementation gaps, dependencies and verification boundaries. The user accepted the pre-M5 Adventure release reset and then approved the provisional fee/range package, including its authored-range and Chaos-target semantics. The plan owns these accepted rules. No T1 decisions remain open; the separately deferred Crude interaction and M8 balancing retain their owners.

Documentation checks verified local link targets and status consistency; `git diff --check` passed. This was static audit/design work: no engine tests, production edits or player-save access. Game Scope remains unchanged because implemented behavior is unchanged.

T1 handed off the accepted item-state and release-boundary work to T2; its delivery is recorded below.


## T2 delivery and verification — 2026-11-30

**Complete.** The existing item model now has monotonic affix allocation and explicit retired-slot records. [ItemModificationCatalog](../project/scripts/systems/item_modification_catalog.gd) supplies revisioned original and separate forge ranges, fixed tutorial/authored singletons, the accepted stat/slot/category bonus values, regenerated Lucky Coin ranges and sign-converted Chaos ranges. [ItemModificationState](../project/scripts/systems/item_modification_state.gd) validates exact components, canonical stat identities, rarity layouts, authored Legendary payloads, reroll-slot/count consistency, one-time forge locks and active/retired slot ownership. It rejects duplicate stats where prohibited, missing Legendary affixes, unsupported ranges, inconsistent totals, and resource-path shortcuts that could discard instance history or inject another item's effects.

Adventure now writes envelope 8 / `grimstroke.phase7.m5` / item schema 2. [SaveSystem](../project/scripts/systems/save_system.gd) preserves all existing equipment, carried, shop and pending-reward item locations through explicit suspension/consuming Resume. Shared decoding keeps schema-1 compatibility for Practice; [PracticeSaveSystem](../project/scripts/systems/practice_save_system.gd) deliberately retains its prior item encoding. Catalog Resources remain unchanged by detached modifications. The [M5 release boundary](../project/scripts/systems/phase7_adventure_boundary.gd) uses epoch 3, retires recognized earlier Adventure generations, retries interrupted cleanup/marker writes and protects valid M5 and unknown/future evidence. Practice/setup/core/settings remain separate. No real player profile was accessed or reset during this work.

### Accepted evidence

Final ignored report: `project/reports/p7_m5_t2_d/summary.json`. **765 passing checks across seven isolated engine executions**, with a fresh disposable project, redirected `APPDATA`/`LOCALAPPDATA`, verified actual user-data roots and distinct synthetic profile/marker paths. The report's complete GDScript source manifest matches the final working source.

| Suite | Passing checks | Evidence |
| --- | ---: | --- |
| `p7_m5_t2_items_test` | 123 | All seven equipped slots, carried/stock/pending payloads, forged Legendary, regenerated Master Coin retaining instance/history, selected-curse tombstone, monotonic new slots, failed write/flush/replacement retry, consuming Resume, malformed data preservation, cached-definition isolation and unchanged Practice item format. |
| `p7_m5_t2_ranges_test` | 102 | All 95 enabled procedural Basic/RARE keys, 42 generated slot/tier combinations, eight tutorial variants, all 20 forged Legendary definitions through strict JSON and the save codec (including skills/triggers and Bandit/Bejeweled payloads), illegal omitted/duplicated affixes, independent precision and least-harmful/converted Chaos bounds. |
| `p7_m5_t2_boundary_test` | 82 | Recognized pre-M5/legacy retirement, cleanup/marker failures and retry, confirmed replacement ordering, protected current/unknown/future generations and future markers, exact new M5 Resume and separate-profile sentinels. |
| `p7_m4_t2_boundary_test` | 67 | Prior release-policy regressions with authentic schema-1 old-item fixtures; current generations and independent profiles preserved. |
| `p7_explicit_suspend_test` | 127 | Memory-only gameplay, failed suspension/consumption, authority-last retirement, backup-only retry, unknown evidence, malformed snapshots and no resurrection. |
| `p7_memory_gameplay_test` | 98 | Connected tutorial/contract/reward progression, exact offers, explicit suspension, independent Practice and Test Mode; synthetic fight outcomes exercise production transactions, not balance. |
| `p7_m4_t2_stock_test` | 166 | Exact stock/ownership and upgrade allowances through purchases, gear rerolls, suspension and rejection paths. |

The first clean-copy import reported the known font/theme ordering diagnostics; the runner retained that log and required a successful second import. Certificate-store and shutdown ObjectDB/resource diagnostics remain in the logs; this is not a blanket engine-health claim. No visual behavior changed, so no new rendered UI acceptance is claimed.

Earlier reports are diagnostic only: `p7_m5_t2_a` caught a missing helper return, fixed before acceptance; `p7_m5_t2_b` exposed a fixture's missing authored source path and strict floating-point snapshot comparison, corrected to use the production detach helper and existing canonical/tolerant comparison; `p7_m5_t2_c` passed behavioral suites but the range fixture lacked the runner-required PASS summary. The final D run includes those corrections plus the strengthened definition/affix checks and all-20-Legendary coverage.

### Remaining scope and next action

T2 supplies item-state, range and reset foundations; its modified items and transformations are synthetic fixtures passed through production validation/persistence, not player-accessible service actions. Blacksmith fees/target selection/transactions/UI remain T3; Cathedral rituals and their new town reward queue remain T4; blessings and inheritance/retrigger integration remain T5/T6. M8 retains tuning. The approved reset will execute through normal M5 startup initialization, not through a separate manual deletion in this task.

**Next action at T2 closeout:** M5-T3 — deliver the Blacksmith against this validated item-state foundation.

## T3 — Blacksmith complete, 2026-11-30

The Blacksmith now quotes and commits rerolls and forge upgrades for carried/equipped Adventure items in town. The service uses detached candidates and existing revision/action receipts; prices, eligible slots and ownership are rechecked before one atomic in-memory charge/outcome. Quotes do not advance randomness. Ordinary actions write no suspension, and exact modifications persist through explicit Save & Quit and consuming Resume.

- Rerolls retain Basic/Master/curse category, prohibit non-Chaos duplicate stats, permanently choose the first paid slot, and double each item's fee independently. Shop discounts do not apply; overflow disables an unrepresentable fee. Chaos, Legendary and Unique special restrictions are enforced, including a retired selected curse slot.
- Forge uses the accepted separate ranges, exact 80% preferred targeting and equal accidental odds, or 100% for a sole target. Cursed negatives and Legendary/signature/Unique-special payloads are excluded. Chaos negatives cannot be preferred but can be worsened accidentally; an all-negative item has no valid preference. A successful forge preserves original rolls and locks the entire item permanently.
- The Forge selects by stable item/slot identity, retains selection across detached commits, shows full costs and stat names, and discloses odds, harmful Chaos risk and permanent restrictions before confirmation. Canceled, repeated, stale and departed confirmations cannot spend gold. Equipped stats update immediately, including with a full backpack.

### T3 verification

Seven relevant suites passed **753 checks** across disposable runs B and C. All launches redirected `APPDATA`/`LOCALAPPDATA` and verified the isolated user-data root; no real player saves were accessed. Final run C source hashes match the working scripts. Run B differs only in the subsequently corrected Blacksmith test and UI files; its four passing foundation/persistence regressions exercised the same core transaction source.

| Suite | Checks | Evidence |
| --- | --- | --- |
| `p7_m5_t3_blacksmith_test` | 124 | Run C: category/ownership/phase restrictions, exact fees and overflow, discount exclusion, one charge/receipt, deterministic outcomes, original/bonus separation, full-backpack equipped updates and exact Save & Quit/Resume. Seed 4 demonstrates a harmful Chaos miss. |
| `p7_m5_t3_blacksmith_ui_test` | 143 | Run C: actual item/stat/action pointer input, native confirmation signal tests, stale/cancel/repeat/Leave rejection, stable duplicate-name selection, fee/stat text sizing, both-size captures. |
| `p7_blacksmith_story_test` | 36 | Run C: independent three-beat introduction, guarded Proceed, saved progress and Forge/Inventory reveal at both sizes. |
| `p7_m5_t2_items_test` | 123 | Run B: strict item history/range validation and modified-item persistence. |
| `p7_m5_t2_ranges_test` | 102 | Run B: procedural and authored ranges, all 20 Legendary definitions and compatibility exclusions. |
| `p7_explicit_suspend_test` | 127 | Run B: explicit suspension/consumption, failure recovery and no resurrection. |
| `p7_memory_gameplay_test` | 98 | Run B: connected memory-authoritative Adventure, rewards and independent Practice/Test Mode. |

Reports: `project/reports/p7_m5_t3_b/summary.json` (four regression suites passed; initial Blacksmith fixture parse failure) and `project/reports/p7_m5_t3_c/summary.json` (all three acceptance suites passed). Rendered inspection covered the compact Forge, complete action prices, Unique stat picker, reroll/forge confirmations, Chaos risk and locked outcome at 1280×720 and 960×540. The initial A run passed behavior but visual inspection found truncated labels; C verifies the corrected typography and explicit text-fit checks. B's fixture used inferred Variant typing; C fixes that declaration without changing the transaction behavior.

Fresh imports retained the known font/theme ordering diagnostics and required a successful second import. Certificate-store and shutdown ObjectDB/resource diagnostics remain recorded; this is not a blanket engine-health claim. Generated UID sidecars were retained for the new scripts without opening the real project in Godot.

**Next action:** M5-T4 — Cathedral rituals, item transformations and exact pending rewards. Blessings remain T5, inheritance/retriggers T6, combined service acceptance T7 and final economic tuning M8. M5 is 3 of 7 tasks complete.

## Gear drag and drop — 2026-12-01

User-approved usability follow-up before M5-T4. Shared native item dragging now supplies a cursor preview, a glowing valid target and a preview centered in that target. The preview retains the rarity frame, stays centered under the pointer and renders above persistent drawers. Invalid targets, Escape, revision changes and navigation cancel without moving or spending anything. Mouse hit testing follows Godot's event-selected hovered control rather than requiring a second desktop-cursor query.

- Matching equipment drops use existing equip/swap operations, including full-backpack swaps. Unequip drops land in the next free slot of the existing compact backpack. Capacity-locked and incompatible destinations do not glow or accept gear. No storage schema or save compatibility change was introduced.
- Forge gear selection now uses the anvil drop slot instead of the item-list picker. The selected item remains equipped/carried; Dragging out or pressing Delete clears only the preview; Escape retains selection. Modify/Forge opens its action-specific stat picker, followed by the fee-bearing confirmation. The fixed panel stays centered with no heading, status row or price in either action label.
- The Shop has a gray square + sale slot outside the right edge of its stock window, with “drag to sell” below it. A drop opens the existing confirmation with the exact item and price. Consent is bound to that item, ownership location, quote, run and revision; canceling or replacing the item invalidates the sale.
- Cathedral has an offering drop slot with identity-based selection and clear-selection control. It explicitly says rituals are unavailable; nothing is sacrificed or charged. T4 still owns tithe/outcome presentation, confirmed rituals and pending rewards.
- Click-to-equip/unequip and right-click menus remain available. Shift+F10/Menu on focused owned gear opens the same actions; Forge/Cathedral selection is available there for keyboard use. Existing equipped-item test fixtures now model press plus release and exact item targeting.

### Drag follow-up verification and closeout

**Complete. Four focused suites passed 496 checks** in disposable runs F and I, with redirected profiles and verified user-data paths. No real player saves were read or modified. Final I source hashes match the working scripts. F's three passing regression suites used the same production source; only the new drag fixture and two legacy test assertions changed afterward.

| Suite | Checks | Evidence |
| --- | --- | --- |
| `p7_gear_drag_test` | 193 | Run I: real press/move/release gestures, target glow and snapped preview, wrong/locked/background drops, Escape, stale drags, full-backpack swaps, unequip, retained click/right-click actions, keyboard service selection, Forge/Cathedral no-transfer selection, exact sale confirmation/cancel/repeat/stale guards and consuming Resume into a fresh state matching the Title lifecycle. |
| `p7_m5_t3_blacksmith_ui_test` | 153 | Run F: item selection by actual dragging, stable identity, stat selection, exact fees, confirmations and once-only Blacksmith results at both sizes. |
| `p7_m4_t3_storefront_ui_test` | 67 | Run F: both storefronts, purchases, selling, capacity and visible controls at both sizes. |
| `p7_shop_story_layout_test` | 83 | Run F: first-visit stories, Save & Quit/Resume, drawer toggle, three/six/nine-offer layouts and bottom anchoring with the sale drop area. |

Reports are `project/reports/p7_gear_drag_i/summary.json` and the three passing regression entries in `project/reports/p7_gear_drag_f/summary.json`. Rendered inspection at 1280×720 and 960×540 confirmed readable service controls, glowing equipment/Forge/Shop/Cathedral targets, preview layering above Inventory, and expanded Shop fit. The two older monolithic fixtures were adjusted for release-based equipment clicks and exact menu-item identity; no full legacy-suite pass is claimed.

Earlier A–H reports are diagnostic, not acceptance: they exposed a sale-dialog property name, unavailable desktop cursor coordinates despite correct native hover, preview draw order, and fixture assumptions about popup keyboard routing, stock child order and save revisions. The final persistence fixture restores into a fresh state as Title does; keeping Town mounted would invoke its ordinary build-change listener and advance the in-memory revision. Fresh-import font/theme ordering diagnostics required a successful second import. Existing certificate-store and shutdown ObjectDB/resource diagnostics remain in the logs.

M5 remains **3 of 7 complete**. T4 Cathedral rituals is next; this follow-up delivers its offering interaction foundation without claiming ritual implementation or acceptance.

### Drag presentation refinement verification

**Complete. Five focused suites passed 650 checks** in `project/reports/p7_gear_polish_c/summary.json`: gear dragging 217, Blacksmith UI 247, storefront UI 67, Shop story/layout 83, and Blacksmith story 36. Source-manifest hashes match the final scripts. Disposable profiles and verified redirected user-data paths kept real saves untouched.

Rendered review at 1280x720 and 960x540 confirms the rarity-framed cursor-centered preview, gray external Shop sale slot and label, centered Forge, action-specific stat choices and readable confirmations. The Forge remains exactly 420x287 logical units across empty, selected, picker and locked states; buttons reserve the largest theme padding to prevent enabled/disabled resizing. Drag-out and Delete clear only the selection; Escape retains it. Fees remain in confirmations, not main button labels. No visible status/result row remains; details are available in the item tooltip.

Runs A and B are diagnostic: they found a shared test's assignment from a void helper, the generic empty-slot brown palette, and a one-pixel action-state padding change. C is the complete acceptance run. Additional `blacksmith_choices_*_1600` captures use the logical viewport width and contain the final 960 run; the `blacksmith_unique_1280` and `_960` captures separately show both-size stat overlays. Existing import/certificate/shutdown diagnostics remain as noted above. M5 remains 3 of 7 complete.

### Forge service drawers - 2026-12-01

Complete: user-provided schematics replace the stat overlay with a right-side sliding service drawer. Reserve its footprint without moving the main panel. Both service selectors open even when empty; show current stats and a separate paid transaction control. Modify uses the dice icon and current gold pill, refreshes values/next fee after each roll, and retains the committed reroll slot. Forge retains weighted targeting and permanently disables transactions after success. Existing confirmations, fees, item ownership and persistence rules remain in force. Verification covers empty/selected/locked drawers, repeated rolls, item replacement, drag-out, Escape, navigation cleanup, stable layout and both supported sizes.

Three focused suites passed **524 checks**: Blacksmith UI 271, gear drag 217, Blacksmith story 36. `project/reports/p7_forge_drawer_a/summary.json` passes all three. A final compact-padding-only refinement to stat rows and Close was verified by the 271-check Forge UI rerun in `project/reports/p7_forge_drawer_b/summary.json`; all final script hashes match B. No transaction, drag or story behavior changed after A. Both-size rendered review confirms the separate right drawer, empty/disabled state, dice and current-fee pill, updated locked stat, permanent Forge lock, compact scrollable rows and existing risk confirmations. The main panel does not move or resize when drawers open/switch or items change. The entire reserved main-plus-drawer area is centered, superseding the earlier main-only centering. Reduced motion opens/closes immediately. Real player profiles were untouched; existing certificate/shutdown diagnostics remain in logs. M5 remains 3 of 7 complete, with T4 Cathedral rituals next.

### Service slot and confirmation polish

Staged gear is visible only in the anvil or offering slot. Its original equipment or backpack position remains reserved during staging. Dragging out, replacing the item or leaving restores its Inventory appearance. The anvil fits the artwork, uses smaller selector buttons and toggles the drawer with the active selector. Modify rows omit numbering. The reroll warning offers a profile-wide opt-out saved after a successful confirmed roll. The Forge drawer's Modify button shows the rarity-based fee, and confirmation begins at Forge Odds with per-stat chances, Chaos risk and permanent lock.

Isolated run A passed Forge UI, gear drag (229) and Blacksmith story (36). Final run C passed Forge UI (285) after fixing the checkbox layout, with rendered inspection at 1280×720 and 960×540. Final scripts match the C source manifest. Reports are under `project/reports/p7_service_slot_polish_a` and `project/reports/p7_service_slot_polish_c`. M5 remains 3 of 7 complete.

The Modify drawer reroll button now uses a narrower base and larger die. The die rises above the button and sits slightly behind the gold pill, with their lower edges aligned. The isolated Forge UI suite passed 285 checks and rendered review at both supported sizes. Report: `project/reports/p7_anvil_reroll_die/summary.json`.

Switching between Modify and Forge now closes the current drawer before opening the other. Reduced motion switches immediately. The isolated Forge UI suite passed 291 checks at both supported sizes, including the outgoing content and fully closed position on switching. Report: project/reports/p7_forge_drawer_switch/summary.json.

### Fixed backpack positions

Unlocked backpack slots accept direct placement and occupied-slot swaps. Equipment drops go to the chosen empty slot. Click unequip and new gear use the first available position, and displaced equipment uses the slot freed by its replacement. Forge and Cathedral staging reserve the original position. Save & Quit preserves gaps and exact positions. Compatible saves without position data use their packed order.

Six isolated suites passed 934 checks in `project/reports/p7_backpack_placement_a/summary.json`. Gear drag was rendered at both supported sizes. Checks cover full backpack swaps, moving through gaps, locked slots, Escape, service/Shop interactions, Bag of Holding, exact Resume, packed-save fallback and rejection of duplicate or locked saved positions. Final scripts match the report manifest. M5 remains 3 of 7 complete.

2026-12-02 — **Gear tooltip markers:** the shared gear tooltip shows a tiny die on the rerolled stat. Once forged, only the purchased hammer marks the actual affected stat. The anvil and Cathedral offering slot use the same gear tooltip renderer. The hammer is sourced from `48-pixel-fantasy-cursors/png_32/hammer_tip_pointer.png`. Isolated gear drag passed 273 checks in `p7_forge_stat_markers`. Final Forge UI passed 307 checks in `p7_forge_stat_markers_b`, including both-size rendered inspection. The first Forge run’s injected screenshot tooltip had blocked the next test click. Final source hashes match the second run.

2026-12-02 — **Main menu startup fix:** the optional forge hammer texture loads on tooltip demand, with a raw-source fallback for source projects that have not imported it. Removing only the generated hammer texture in a disposable copy reproduced a CardStyle preload failure in `p7_title_hammer_repro`. With that cache entry still absent, `p7_title_hammer_fixed` passed 336 checks across startup pointer navigation and Forge UI. Both title sizes rendered and the forged tooltip retained its hammer.

2026-12-02 — **Anvil framing and item returns.** Art reaches the top and side frame edges. Clicking returns staged gear to its reserved source. Valid drops place it in a chosen empty backpack slot or matching open equipment slot, and invalid drops keep it staged. Successful transaction recaps are removed from hover text. Forge UI, gear drag and Blacksmith story passed 672 checks in `project/reports/p7_anvil_returns_a`, with captures reviewed at both supported sizes.

2026-12-02 — **Anvil corners and slot fill.** The frame uses matching corner radii and masks the art to the rounded top edges. The slot fill is at 50% opacity while its border and content remain legible. The Forge UI suite passed 315 checks in `project/reports/p7_forge_rounded_slot`. Empty and filled slot captures were reviewed at both supported sizes.

2026-12-02 — **Temper and Imbue.** The Forge selectors, drawers and confirmations use the new names. Imbue has the same raised-icon and gold-price button as Temper, using the purchased hammer. The Blacksmith UI and transaction suites passed 439 checks in `project/reports/p7_temper_imbue`, with rendered review at both sizes.

2026-12-02 — Imbue stat choices use unnumbered stat text, matching Temper.

2026-12-02 — Staged anvil gear uses an opaque rarity fill. When an item is staged, Temper and Imbue artwork stays fully opaque while their buttons still indicate availability. The Forge and drag suites passed 636 checks in `project/reports/p7_slot_art_opacity`.

2026-12-02 — **Cathedral altar artwork.** The supplied church interface art fills the top and sides of the altar panel using the same rounded framing as the Forge. The centered offering slot has a 50% empty fill and an opaque item rarity fill when staged. The footer keeps its height across selections. Gear drag and Forge UI passed 636 isolated checks in `project/reports/p7_cathedral_altar_art`, with the altar and its snap target reviewed at 1280×720 and 960×540. T4 Cathedral rituals are next.

2026-12-02 — **Cathedral introduction.** Two player-authored story beats appear over the Cathedral backdrop before the altar opens. Proceed advances each beat once, and explicit Save & Quit preserves the next unread beat. Completed introductions are skipped for the rest of the Adventure. Isolated gear drag and Blacksmith story suites passed 377 checks in `project/reports/p7_cathedral_introduction`. Both story beats were reviewed at 1280×720 and 960×540. T4 Cathedral rituals are next.

## T4 Cathedral rituals and item rewards

The altar now quotes the three approved tithe tiers and confirms the exact item, cost, dud risk, and consequences of consuming equipped gear. A guarded Adventure transaction revalidates the offering and charges once. The rarity table chooses the blessing block, and the tithe selects the outcome group within that block. Inapplicable outcomes become duds.

Rarity upgrades, max rolls, purification, Chaos sign conversion, and Unique special-stat rerolls return gear to its prior location and retain its item identity, reroll history, and forge lock. Gear and potion rewards use the approved pools. Exact overflow retains ownership IDs through Save & Quit and consuming Resume. Individual claim or confirmed decline resolves each entry. Town trading can free space while new rituals and expedition departure stay blocked. Blessing grants are recorded for T5 and T6. Crude's separate interaction remains deferred.

Four isolated suites passed 947 checks. Run C passed Cathedral transactions (134), M5 item-state persistence (123), and Forge UI (315). Run E passed gear drag and Cathedral UI (375) against the final source, with the altar, confirmation, and pending rewards reviewed at 1280×720 and 960×540. The transaction and save scripts match between C and E. Run C's drag failure exposed a native crash updating the tithe popup during a drop. Runs D and E verified the fix using three tithe buttons and deferred staging. Reports are under `project/reports/p7_m5_t4_cathedral_c` and `project/reports/p7_m5_t4_cathedral_e`. Tests used isolated profiles and created no real player suspensions.

**Next is M5-T5**, applying the committed blessings to the run with independent attempt durations and the approved stacking rules.

2026-12-02 — **Cathedral altar and ritual dialog polish.** The altar centers on the viewport. Gold pills show each tithe price, and clicking or dragging the offering returns it to its source. Clear selection and inline status text were removed. The dialog title lists the item and cost, the body shows the approved Arengesus line, and Offer updates that same dialog with the committed outcome. The gear drag and Forge UI suites passed 706 checks in `project/reports/p7_cathedral_dialog_polish_c` and `project/reports/p7_cathedral_dialog_polish`, with the altar and result reviewed at both supported sizes.

2026-12-02 — **Cathedral tithe typography.** Numerals use a heavier, larger face while the multiplication sign keeps its original size. The multiplier moves left to leave a gap before the gold pill. Gear drag passed 397 checks, including spacing at both supported sizes, and the captures were reviewed. The separate blessing icon shortlist is in `project/reports/p7_cathedral_tithe_typography/blessing_icon_candidates.png`.

2026-12-03 — **Cathedral tithe selection.** The selected tithe uses the raised button style while its alternatives look recessed. Gear drag passed 403 checks in `project/reports/p7_cathedral_tithe_selected`, with rendered review at both supported sizes.

## T5 and T6 Cathedral collection and active blessings

Offer now closes the confirmation and animates the exact committed outcome into the altar slot. Collect gear, potions, and blessings by clicking the slot. Two potions appear sequentially. Right-click gear or potion rewards to destroy them after confirmation. Town potion destruction can also free Belt space. Transformed gear retains its original slot assignment. If the player fills that slot while a reward waits, collection prompts them to clear it. Rewards and original slot assignments are validated and saved. Legacy recorded blessings become active, and legacy recorded life restoration applies once on Resume.

The altar uses the supplied Priest, Rogue, and Paladin icons. Inheritance uses the source Legendary item and its effect-only tooltip. Temporary blessings show their attempts, and collected blessings animate toward the town buff area and are shown with combat buffs. Combat snapshots the applicable bonuses, spends independent attempt counters on committed attempts, and preserves victory-gold factors for reward claim and Resume. Training uses applicable effects without spending charges. Inherited effects preserve granted skills and deduplicate against matching equipped gear. Extra skill and Poison repeats cannot generate descendants.

Four isolated suites passed 879 checks. Run B passed gear drag and altar UI (409), potion integration (106), and M5 item persistence (123). The altar reveal, potion collection, and blessing badges rendered at 1280×720 and 960×540. Run C passed Cathedral transactions and combat (241), including Training, loss and retry, immediate Death Potion victory, life restoration, the Midas combination and saved last-charge reward, all 20 inherited signatures, and bounded extra repeats. The earlier run used an old fixture assumption about backpack array order after returned gear was collected. Reports are under project/reports/p7_cathedral_activation_b and project/reports/p7_cathedral_activation_c. M5-T7 is next.

2026-12-03 — **Blessing tooltip format.** The altar and active buff area use the family heading and a separate line for each effect. Temporary headings show the current attempt count, and permanent headings omit it. Inherited powers retain their effect-only tooltip. Cathedral transactions, combat, and gear drag passed 655 checks in `project/reports/p7_cathedral_blessing_tooltips`.

2026-12-03 — **Named Cathedral tithes.** Tribute, Payoff, and Bribe use the approved three-button layout with tier names, one to three gold pips, total-price pills, and hover cues for premium outcome chances. The selected tier stays raised. Gear drag and Cathedral UI passed 417 checks in `project/reports/p7_cathedral_named_tithes`, with the altar reviewed at both supported sizes.

2026-12-03 — **Cathedral ritual burn.** Offer burns the sprite upward with a hot pixel edge, embers, and a brazier flare. Transformed gear reforms with the rarity flash, fresh loot rises, blessings use family colors, and duds end in smoke. Reduced motion fades. The altar is locked through the reveal, and leaving or saving preserves the committed reward. Gear drag and Cathedral transactions passed 727 checks in `project/reports/p7_cathedral_burn`; the effect was reviewed at both supported sizes.

2026-12-03 — **Cathedral reveal pacing.** The regular burn and reveal now take 0.90 seconds. Gear drag passed 483 checks at both supported sizes in `project/reports/p7_cathedral_burn_pacing`, including the reduced-motion path and collection timing.

2026-12-03 — **Forge double strike.** The mixed anvil cue plays through Sound Effects three seconds after entering the Forge and repeats every twelve seconds. The strikes are 0.26 seconds apart at −22 and −25 dB. Leaving the Forge cancels the cadence and stops both strikes.

2026-12-03 — **Imbue and Offer audio.** Imbue uses the magic hammer cue alone, and Cathedral Offer uses the burn cue alone. The focused transaction checks in `project/reports/p7_gold_cue_exceptions` verified the quoted charges and purchase cue counts for both services and Temper.

## T7 integrated verification and closeout

One seeded Adventure ran through mounted Temper, Imbue, two Cathedral offers, Save & Quit, Resume, and collection. The saved altar held the same transformed Master helm while a three-attempt blessing was active. Resume preserved the gold, exact affixes, Temper history, separate Imbue component, permanent lock, and original Backpack position. Repeated confirmations charged once. Training left the blessing at three attempts. A real resolved Stab dealt more physical damage with the blessing at the same combat seed, and the committed attempt spent exactly one charge.

Seven suites passed 1,318 checks in fresh disposable projects with redirected user-data roots. The connected journey passed 27 checks in `project/reports/p7_m5_t7_journey`. The other six suites passed 1,291 checks in `project/reports/p7_m5_t7_services`, covering rejected and repeated actions, full Backpack and Potion Belt recovery, pending reward restrictions, release compatibility, drag and drop, tooltip markers, and service audio routing. `forge_review.png` and `cathedral_review.png` record the inspected layouts at 1280×720 and 960×540. Real player saves were outside these runs. This closes M5. M6 Mountain Road and victory is next. M8 owns final pricing and balance.

2026-12-14 — **Blessing persistence rechecked.** Collecting Legendary Shop Discount lowered a shop quote and retained the discount and tooltip through combat and Save & Quit/Resume. The Cathedral and combat screens show blessing icons. Town and Shop have no copy of that row. Timed blessing checks covered wins, losses, retry, instant potion victory, Road rounds, independent counters and expiry. Training preserved charges. The isolated Cathedral and upper-mountain suites passed 416 checks in `project/reports/p7_cathedral_blessings_20261214_a`. The check used synthetic profiles. The regression test was extended to cover the reported discount.

2026-12-14 — **Shared blessing display.** The upper-left Adventure HUD now shows collected Cathedral blessings across town, shops, and combat. Timed badges show remaining fights and update after playback. Hover text lists effects grouped by icon and remaining duration. The altar collection animation targets the new row. The focused UI and Cathedral suites passed 291 checks in `project/reports/p7_shared_blessing_bar_20261214_final` with rendered review at 1280×720 and 960×540. The broader gear-drag suite stopped at its older hard-coded 10/20/40 tithe check after the economy changes.
