# Phase 7 M3 Task Tracker

Updated: 2026-11-29.

**M3 is complete with 6 of 6 tasks complete. M4 — Shop, potions, and Alchemist — is next and remains unstarted.**

## Purpose and completion checkpoint

Deliver the Weapon Master (The Dojo) as a place to rebuild and test the current Adventure character. M3 completes when free tutorial refunds, escalating paid full respecs, and adjustable current-build training work with the existing talent interface, town restrictions and explicit Save & Quit/Resume policy, with focused verification and rendered inspection.

The [phase milestone tracker](Phase_7_Milestone_Tracker.md) owns milestone status and acceptance. This user-requested tracker owns M3 task status, dependencies, checkpoints, evidence, blockers and next action. The [plan's Weapon Master section](Phase_7_Project_Plan.md#weapon-master) owns intended behavior; its [player journey](Phase_7_Project_Plan.md#player-journey) includes the authoritative explicit suspension policy. [Game Scope](Game_Scope.md) owns the implemented baseline. Follow [Onboarding](Onboarding.md) before inspecting task-specific source and tests.

## Existing baseline and boundaries

- M2 already delivers secondary claiming through Talents wherever editing is allowed, free spending of unspent points, and confirmation of newly allocated points. Preserve and verify these rather than treating them as new M3 delivery.
- M3-T2 now permits free refunds of confirmed tutorial ranks through the detached allocation draft, with Yes/No confirmation. After tutorial completion only newly added draft ranks are reversible; T3 adds full respecs at The Dojo after tutorial completion.
- Paid full respecs retain subclass identities, earned points, gear and pending secondary offers. Remove newly locked skills from the sequence while retaining the order of still-unlocked entries; do not silently fill it.
- The next paid fee is B × 2^n, where n counts successful paid respecs in the run. Free tutorial refunds do not increment n. No reset on contract completion, mountain victory or explicit save/load. Provisional B is 50 gold (accepted 2026-11-23); exact final B belongs to M7.
- Training uses the actual Adventure build and existing Practice target controls/legal ranges. Legal build edits remain real edits. Training simulates theft, including within-fight gold-dependent effects, and credits the stolen gold to the real Adventure wallet exactly once per valid resolved attempt. Free repeatable training allows repeated theft income. It grants no additional victory gold, life loss, loot, progression, stock refresh, potion use/effects or blessing-duration consumption. This gold follows the explicit Save & Quit policy. Active blessings apply when that system is available; standalone Practice remains separate.
- Training is town-only and cannot bypass tutorial or final-contract commitment. M4 potions, M5 blessings/services, M6 mountain/C30 and M7 balance remain with their owners. Define and verify integration boundaries without implementing those milestones prematurely.
- Adventure gameplay commits in memory. Only explicit Save & Quit creates a resumable unfinished snapshot; Resume consumes it. Do not reintroduce autosaves or resumable failed endings.

## Tasks and completion checkpoints

| ID | Task | Status | Depends on | Completion checkpoint |
| --- | --- | --- | --- | --- |
| M3-T1 | Focused implementation audit | Complete | Existing M2 baseline | Inspect only relevant progression, Talents, Dojo, training and persistence entry points/tests. Record reusable behavior and concrete gaps here, reconcile tutorial refunds with allocation confirmation, identify later-system hooks and determine the provisional fee decision needed for T3. |
| M3-T2 | Free tutorial refunds | Complete | T1 | Confirmed talent points can be refunded free during the tutorial under legal prerequisite/budget rules. Preserve earned points and subclasses, clean newly locked skills from the sequence, retain confirmation/navigation protections and verify the tutorial-completion boundary. Free refunds never advance paid-respec pricing. |
| M3-T3 | Dojo full-respec service | Complete | T1, T2; provisional B selected | Show the current fee and full-refund consequence before confirmation. At the Dojo after tutorial completion, refund both trees and charge/increment exactly once on success. Preserve identities and remaining skill order. Cancel, insufficient gold, zero allocated points and repeated/stale input cannot charge or partially mutate state. Include the paid count in explicit suspension/resume. |
| M3-T4 | Current-build Adventure training | Complete | T1, T3 | Provide free repeatable adjustable dummy attempts from the Dojo using actual gear/talents and legal target/duration controls. Exclude synthetic build editors and potion effects. Legal edits affect the real build; simulated theft credits real gold exactly once, while training results have none of the other prohibited resource/progression effects. Keep Practice independent and respect town/expedition restrictions. |
| M3-T5 | Integrated verification and rendered review | Complete | T2–T4 | Verified the connected tutorial refund, paid respecs, training and explicit suspension. Verified secondary/draft behavior, sequence cleanup, rejected and repeated actions, save and resume retries, and Practice isolation. Reviewed both supported resolutions. Evidence below. |
| M3-T6 | Documentation reconciliation and milestone closure | Complete | T5 | Reconciled this tracker, the Phase 7 milestone tracker and Game Scope against the T5 evidence. Closed M3 and recorded the remaining limitations and next milestone. |

Default execution order: **T1 → T2 → T3 → T4 → T5 → T6**. Each implementation task includes its own focused tests and UI/persistence work; T5 verifies their integration rather than postponing all checks until the end.

## Blockers and decisions

T1's three design decisions were resolved by the user on 2026-11-23:

1. **Tutorial confirmation:** accepted the proposed detached draft for confirmed-rank refunds and reallocations. Yes commits the revised allocation; No returns to editing. Use tutorial-specific copy explaining free editing until tutorial completion.
2. **Provisional base fee:** B = **50 gold**, doubling after every successful paid respec: 50, 100, 200, 400, and so on. Free tutorial refunds do not increment the paid count. Final tuning remains M7.
3. **Training theft:** simulate stolen gold and its within-fight stat effects **and pay the stolen gold to the real Adventure wallet**. This explicitly replaces the former zero-income rule. Credit exactly once per valid resolved attempt; playback, Skip and repeated callbacks must not duplicate payment. Repeated free attempts can earn more gold. Other prohibited resource/progression effects and Practice isolation remain unchanged; M7 must include this income source.

The T1 decisions for tutorial refunds, paid respecs, and training theft are settled. All M3 tasks are complete.

## Verification and evidence rules

Use fresh disposable project copies with redirected APPDATA and LOCALAPPDATA before import or launch. Verify the actual user-data root and keep Adventure, Practice, Practice-core, legacy and epoch-marker paths distinct. Never read, load, hash or reset real player profiles as fixtures. Inspect runners before use; use the [Phase 7 runner guidance](../tools/p7/README.md).

Keep raw reports and captures in ignored reports. For each completed task, record the relevant report paths, check results, rendered evidence when applicable, known diagnostics/limitations and next action below. Exercise boundary cases rather than merely mirroring implementation. M4/M5 owners must verify real potion/blessing integration when those systems ship; synthetic M3 hooks alone are not proof of later gameplay delivery.

## Next action

M4 — Shop, potions, and Alchemist — is next and remains unstarted. Its status and completion checkpoint are in the [Phase 7 milestone tracker](Phase_7_Milestone_Tracker.md#milestones).

## M3-T1 audit findings — 2026-11-23

**Evidence scope:** static inspection of the current working tree, including its existing uncommitted M2 work. No production edits, engine import/launch, runtime tests, rendered review or player-profile access occurred. No repository AGENTS.md was found by the workspace search. Findings below establish code structure and coverage gaps, not newly passing runtime behavior. Phase 6 history was not loaded.

### Progression and tutorial refunds

- [BuildProgression](../project/scripts/systems/build_progression.gd) already owns the 45-point cap and reward increments. [RankedBuild](../project/scripts/systems/ranked_build.gd) provides validated single-rank, single-tree and full refunds: `configure`/`validate` enforce budget, rank limits, lower-tier investment and prerequisites. Full refunds retain tree identities and budget. Reuse these primitives rather than introducing another allocation model.
- [talent_overlay.gd](../project/scenes/combat/talent_overlay.gd), `_start_draft`, `_rebase_floor`, `edit_draft`, `reset_tree_draft` and `_confirm_draft`, already separate pending ranks from the live build, gate alternate exits, validate stale baselines and commit a candidate against current live state. Secondary claiming rebases the draft without confirming new ranks. Preserve those protections and current wallet/gear changes when committing.
- **Confirmed gap:** the opening rank map is both the change-detection baseline and the minimum refundable floor. Both edit and commit paths prohibit removing confirmed ranks, including during the tutorial. T2 must separate the immutable opening baseline from the tutorial's zero refund floor; simply clearing `_floor` would break unchanged detection and stale-build checks. Recheck tutorial eligibility at commit as well as at opening, so a stale draft cannot cross the completion boundary.
- [ranked_talent_view.gd](../project/scripts/ui/ranked_talent_view.gd) also consults `draft_floor` and displays the unconditional Dojo restriction. Update refund/reset availability and confirmation/error copy together. Single-rank refunds must still reject invalid prerequisite/tier removal; a tree reset can use the existing validated model operation.
- **Policy mismatch in the lower-level API:** [BuildState](../project/scripts/autoload/build_state.gd) `can_respec` still permits Tavern planning and some contract-offer states; `deselect_talent`, `refund_tree_talents` and `refund_all_talents` rely on it. This is broader than the accepted post-tutorial paid-only rule, even though the current draft UI blocks confirmed refunds. T2/T3 must align the underlying Adventure policy, not merely expose new buttons; preserve separate Test/Practice behavior.
- The actual tutorial boundary is `phase7.tutorial_completed`, set by `complete_expedition_to_town` after the final tutorial victory and required reward decisions. Navigation preparation also sets it for compatible transition states. Do not substitute first contract acceptance, scene name, gold amount or the last combat's victory alone.
- `_finish_rank_edit` already prunes through [BuildResolver](../project/scripts/systems/build_resolver.gd) `normalize_rotation`, preserving the order of still-unlocked skills and adding none. Commit from the current live sequence, then prune against final accepted ranks; transient refunds/rebuys inside a draft should not permanently delete a skill that remains unlocked in the accepted build. Add visible sequence-edit guidance when committed refunds actually remove entries.

### Dojo and paid respec

- [town_screen.gd](../project/scenes/town/town_screen.gd) already provides The Dojo destination, artwork, Leave/navigation and shared Adventure drawers, but its Weapon Master branch is an unavailable-service description. No full-respec transaction or paid-count field was found in the audited paths. The description also still advertises secondary claiming as a future service, although that feature already works through Talents.
- Add a dedicated paid operation with town/Dojo, alive, tutorial-completed, allocated-point and affordability checks. Bind confirmation to the displayed fee, run/revision and action identity; stale/double confirmation must not charge. Refund both trees, subtract gold and increment the count on one detached candidate. Preserve equipment/item identities, earned points, subclass roles, pending secondary offers and remaining sequence order. Cancel, zero points and insufficient gold are no-ops.
- Reuse `can_visit_town` for the Adventure boundary, with an explicit Dojo action context; it alone does not identify the selected destination. It rejects active expeditions/results and pending reward choices, preventing training/service access from bypassing tutorial or final-contract commitment.
- Derive the fee from B and the successful paid count, not a resettable shop counter. Use overflow-safe affordability/display logic for exponential growth without introducing a gameplay price cap. Free tutorial refunds must leave this counter unchanged.

### Training reuse and isolation

- [game_root.gd](../project/scenes/game_root.gd) `_show_training_room` currently opens standalone Practice and returns to Title. [training_room.gd](../project/scenes/training_room/training_room.gd) creates its own [TrainingRoomState](../project/scripts/systems/training_room_state.gd), loads/saves Practice setup, exposes synthetic gear/tree/budget/gold controls and connects playback theft to `add_practice_combat_gold`. It cannot be used unchanged as Adventure training.
- Reuse the target panel and combat presentation through an explicit Adventure training host/session. Read the real Adventure rotation and `current_player_stats` so equipped/carried gear, wallet-based stats and Adventure missing-lives effects are retained. Legal gear/sequence/talent edits must continue through real Adventure controls and confirmation. Do not use Practice's hypothetical talent, gold or missing-lives editors, Practice save callbacks, or Adventure encounter/result/reward completion APIs.
- [training_target_panel.gd](../project/scenes/training_room/training_target_panel.gd) exposes armor 0–999; block/absorb 0–100; dodge/crit-negation/resistance/suppress/slow 0–100%; Cleanse 0–20; stun 0–5000 ms; Interrupt 0–5. Practice duration UI is 1–120 seconds. Its state setters accept broader values for some fields (for example suppress/slow up to 10.0 and duration with only a minimum); enforce the reused player-facing ranges rather than assuming the setters already provide matching bounds. Preserve percentage conversion and the existing target generation controls where reused.
- Practice presents fixed-window damage rather than Adventure win/loss. Keep training presentation/results local and repeatable, with the accepted exception of exactly-once stolen-gold wallet credit: no life change, additional victory reward, loot, completion, stock refresh, expedition mutation or best-run-result mutation. Keep attempt target/seed/results separate from Adventure encounter state. Use a dedicated training theft commit without Adventure encounter/reward progression; playback and Skip must not settle it again. The user accepted internal theft simulation with real wallet credit after this audit.
- M4/M5 hooks: accept a combat context that excludes potion selection/effects/consumption and applies future active blessings without consuming duration. Do not manufacture potion or blessing state in M3. Their owners must later verify actual effects and resource isolation, not just synthetic hooks. Standalone Practice remains independent.

### Explicit persistence

- [SaveSystem](../project/scripts/systems/save_system.gd) `detached_candidate` and `commit_candidate` already support deep candidate isolation, run/revision/action validation and once-only in-memory publication. Use these for respecs; do not revive per-action disk writes or old save-queue failure semantics.
- [Phase7AdventureState](../project/scripts/systems/phase7_adventure_state.gd) currently uses schema 1 with an exact field count and typed validation. It contains no paid-respec count. Adding a field requires deliberate compatible decoding/normalization and validation of old explicit suspensions, not merely a default in `fresh`. Preserve existing legitimate suspensions with a zero count for the pre-service schema; reject malformed/negative/non-integer counts. Update serialization/restoration and any exact-schema fixtures together.
- Explicit `suspend_run` is the disk boundary; `resume_run_result` validates a detached snapshot and consumes generations before publishing. Verify build, paid count and next fee across that boundary, failures and process relaunch. Dojo/training should restore to a valid town context without persisting an in-progress dummy attempt or touching Practice profiles.

### Focused verification handoff

| Task | Required checks and relevant existing evidence to adapt |
| --- | --- |
| T2 | Tutorial confirmed-rank refund/rebuy, prerequisite/tier rejection, whole-tree reset, unchanged close, Yes/No and alternate exits, stale run/build/tutorial boundary, sequence pruning without auto-fill, free-count invariance. `p7_talent_draft_test.gd` and `p7_talent_draft_boundaries_test.gd` contain useful UI scenarios but explicitly lock tutorial confirmed ranks and assume failed disk writes/old queues; revise those expectations before treating them as current acceptance coverage. |
| T3 | One/two-tree full refund, exact B/2B/4B fees, pending secondary preservation, no discount, cancel/insufficient/zero points, wrong location/phase, duplicate/stale action and atomic validation failure. Add count/schema compatibility and explicit suspend/resume checks. `p7_secondary_anywhere_test.gd` likewise has old replacement-failure assumptions; preserve its identity/offer scenarios under current memory commits. |
| T4 | Real gear/talents/rotation/wallet/life context, legal edits, target bounds, repeated attempts and Skip, chosen theft semantics, exactly-once stolen-gold credit with otherwise unchanged Adventure resources/routes/stock/results and unchanged Practice files. `training_room_entry_test.gd` checks independent Practice entry; `training_room_fight_setup_test.gd` covers target/control behavior. These are reuse/regression references, not existing Adventure-training coverage. |
| T5 | Connected tutorial → refund → completed tutorial → paid respec → training → explicit suspend/consumed Resume. Use current `p7_memory_gameplay_test.gd` for memory-only allocation/secondary behavior and `p7_explicit_suspend_test.gd` plus the process lifecycle suite for suspension boundaries. Extend coverage for the new count and absence of autosaves. Render Dojo, confirmations and training at 1280×720 and 960×540. |

Read [runner guidance](../tools/p7/README.md) and each selected fixture before execution: some README sections and older tests still describe superseded autosaving. Use only fresh disposable copies and verified redirected data roots. No test pass totals are claimed for T1.

## Activity and evidence

2026-11-23 — Created this tracker at the user's request from the six-task M3 outline and accepted Weapon Master rules. Added checkpoints, dependencies, existing M2 boundaries, the provisional-fee decision and isolated verification requirements. Planning/documentation only; no implementation audit, production changes or runtime checks performed. M3 remains not started, with 0 of 6 tasks complete.

2026-11-23 — **M3-T1 complete:** audited focused progression, talent draft/refund policy, Dojo shell, Practice reuse, explicit persistence and relevant test entry points. Recorded reusable behavior, policy/schema gaps, future-system boundaries and verification needs above. Raised tutorial confirmation, provisional B and simulated training theft for user decisions before their dependent implementation. Static audit/documentation only; no production changes, runtime acceptance claims or real-save access. M3 is in progress, 1 of 6 tasks complete; T2–T6 remain not started.

2026-11-23 — **T1 decisions accepted:** user approved tutorial draft confirmation, selected a 50-gold base respec fee doubling on each paid respec, and explicitly requested real Adventure gold from simulated training theft. Reconciled the plan and tracker, including exactly-once payout and M7 economic ownership. No production changes or runtime tests; T1 remains complete and T2–T6 remain unstarted.

2026-11-23 — **M3-T2 started:** user authorized free tutorial refunds, verification and tracker/Game Scope updates. Implementation extends the detached draft, keeps Yes/No confirmation and rechecks the completion boundary. Isolated verification is in progress; no completion claim yet.

## M3-T2 delivery and verification — 2026-11-23

**Complete.** Adventure Talents now permits free confirmed-rank refunds and tree resets until `phase7.tutorial_completed`. Changes remain detached until Yes; No keeps editing and cancels a pending alternate exit. Unchanged refund/rebuy closes without confirmation. Tutorial confirmation explains free editing and warns when the accepted allocation will remove newly locked sequence entries. Confirmation applies the final ranks to a fresh current-state candidate, preserving still-unlocked sequence order and base skills without filling new entries.

The opening allocation remains the comparison/stale-build baseline while the tutorial refund floor is zero. Confirmation checks tutorial completion again, rejecting a draft that crosses the handoff; No reloads the current confirmed build. After the tutorial, confirmed ranks remain locked and newly added ranks remain reversible. The lower-level Adventure refund policy no longer grants free refunds between contracts. Fighting/ended-run guards remain in force, and Practice/Test retain their separate behavior. No paid-count field or pricing service was introduced: free refunds preserve gold, earned budget, subclass and equipment identity, and the existing Phase 7 schema.

**Implementation:** `talent_overlay.gd` owns the draft floor, boundary check and contextual confirmation; `ranked_talent_view.gd` has matching reset/refund guidance; `build_state.gd` restricts the lower-level free-refund policy; `ranked_build.gd` removes outdated between-contract refund error copy. The new `project/tests/p7_m3_t2_refunds_test.gd` replaces obsolete tutorial-floor/autosave assumptions for this task; runner guidance identifies the older suites as superseded acceptance coverage.

**Accepted evidence: 299 selected checks.**

- `project/reports/p7_m3_t2_refunds_c/summary.json`: passing fresh isolated import and focused refund suite, **79 checks**, with six captures. Covers actual right-click refund, native Yes/No, unchanged/refund/rebuy/reset, alternate Save & Quit confirmation, rejected-commit retry, duplicate Yes, tutorial-boundary rejection, post-tutorial floor and reversible additions, fight/ended guards, prerequisites/tier support, sequence cleanup, Practice isolation and explicit suspension/consumed Resume at both supported sizes.
- `project/reports/p7_m3_t2_refunds_b/p7_memory_gameplay_test.log`: **93 checks passed**, including the connected tutorial/contract flow, in-memory allocation and secondary claiming, no ordinary Adventure files and independent Practice persistence.
- `project/reports/p7_m3_t2_refunds_b/p7_explicit_suspend_test.log`: **127 checks passed**, including write/consume failure and retry, protected companions and explicit suspension rules. These two successful suites are selected evidence from report B; its overall summary is **not** passing because the then-current refund fixture incorrectly expected an empty sequence after a full refund.
- Final production hashes match report B for all four changed production scripts and report C for those scripts plus the final refund fixture. Six final captures are under `project/reports/p7_m3_t2_refunds_c/artifacts/p7_m3_t2_refunds_c/p7_m3_t2_refunds_test/`. Actual tutorial confirmation layouts were inspected at 1280×720 and 960×540, plus the post-tutorial confirmation; text and buttons fit. Reports remain ignored.

**Limitations and corrected evidence:** report A's dedicated fixture failed on an invalid prerequisite setup and manual freeing of a RefCounted Practice object; report B's dedicated fixture failed on an incorrect empty-sequence assertion. Both were test errors, corrected in the passing C fixture; neither failed dedicated run is counted as acceptance. The runner retained known first-import theme/font ordering diagnostics and required a successful second import. Certificate-store and shutdown ObjectDB/resource diagnostics remain visible; passing checks do not establish general engine health. Tutorial-boundary and dependency edge cases use controlled legal state fixtures; the selected gameplay regression covers the normal tutorial completion transaction. No real player profiles were accessed. T3 must implement and verify the paid counter and price progression; T2 does not claim those features.

2026-11-23 — **M3-T2 complete:** delivered free confirmed tutorial refunds with detached Yes/No review, sequence consistency and completion-boundary protection. Accepted the 299 selected isolated checks and rendered inspection above. Updated Game Scope and phase status. M3 is 2 of 6 tasks complete; T3 is next, not started.

## M3-T3 delivery and verification (2026-11-29)

The Dojo shows the current fee, explains why an unavailable respec is disabled, and confirms the cost and number of refunded points. A successful respec refunds both trees, charges exactly once, and advances the fee from 50 to 100 to 200 to 400 gold and onward. The transaction retains earned points, subclasses, gear, and pending secondary offers. It removes newly locked skills while preserving the remaining sequence order. The fee uses checked integer arithmetic and is unaffordable once the exact amount exceeds the wallet's numeric range.

Phase 7 Adventure state schema 2 stores the successful paid respec count. An older valid explicit suspension with schema 1 resumes with a count of zero. New snapshots validate the count alongside the existing state. Paid respecs commit in memory. Save & Quit writes the count and build, and Resume consumes the snapshot before returning to town.

- `project/reports/p7_m3_t3_dojo_b/p7_m3_t3_dojo_test.log` passed **123 checks**. Evidence covers town entry, a pointer click on Respec, cancellation, stale and repeat input, rejected candidate rollback, insufficient gold, zero allocated points, both trees and gear, exact fees, and Save & Quit/Resume through Title. It also covers pre-respec suspension compatibility and rejects malformed counts. Tutorial and first-contract wins use controlled combat results through production settlement. Inspected the four Dojo and confirmation captures at 1280×720 and 960×540.
- The tutorial refund and explicit suspension regressions passed **79** and **127** checks. The seven fresh-process suspension checks in report A passed **29** checks covering process exit, retirement failure and retry, and successful consumption. The BuildState and save sources match between the two runs.
- Report A caught clipping in the first Dojo render. The panel now sizes to its contents and report B verifies the corrected control and pointer path. Existing first-import font ordering, certificate-store and shutdown resource diagnostics remain in the logs. The runner verified the redirected user-data root each time.

T3 is complete. T4 is next.

## M3-T4 delivery and verification (2026-11-29)

The Dojo's Train action opens Adventure training and Leave returns to The Dojo. Entry requires a valid Adventure build in town and respects committed expedition and story boundaries. Training uses the shared Adventure drawers, Talents confirmation, and skill palette and sequence. It reuses the Practice panel's manual defense controls and the 1–120 second duration range. The dummy, playback and combat log are local to the visit.

Each valid attempt resolves once using the current Adventure rules for gear, talents, wallet and global lives. The combat resolver simulates theft and its effects within the fight. A validated memory transaction credits exactly the stolen gold and records the action receipt. Playback, Skip, a second Fight during playback and repeated finish callbacks cannot settle the attempt twice. Training leaves rewards, lives, progression, stock and the Practice profile unaffected. Standard Save & Quit persists the updated wallet and build. Resume consumes the suspension and returns to town.

The training resolver uses the current build without attaching expedition potion selections or consuming resources. The shared potion belt is hidden during training. Active blessing application without duration consumption belongs to the later blessing system and has no live fixture in T4. Repeatable theft income remains part of the M7 economic audit.

The dedicated test compares real resolver damage and theft against the same live build and dummy settings, checks the rest of serialized Adventure state for unintended changes, and drives the Title flow to verify a genuine restore. Tutorial wins used controlled combat results through production settlement. The standalone Practice screen retains its generated target controls, and its save is compared before and after Adventure training.

- Report B exposed a shared drawer refresh that restored the potion belt. The drawer visibility rule now applies on every refresh. Report C exposed a fixture passing an untyped empty sequence to a typed gameplay method. Report D passed **92** checks after correcting the fixture. Its visual review identified the top menu overlap over the Combat Log Close button.
- The respec and memory-only gameplay suites in report C passed **123** and **93** checks. Report A independently passed **73** headless tutorial refund checks before the drawer and log refinements. Selected runtime evidence uses fresh disposable projects and verified redirected data roots. The runner retains known first-import font ordering, certificate-store and shutdown resource diagnostics.
- Final report `project/reports/p7_m3_t4_training_e/summary.json` passed **94** focused checks. It verified repeated real theft, invalid settings, Skip and stale actions, live gear/talent/sequence edits, expedition guards, Practice separation, and actual Save & Quit/Resume. Six rendered captures cover setup, playback and log at 1280×720 and 960×540. The corrected log clears the top menu at both sizes, and pointer clicks on Close passed at both sizes. The final source manifest matches the changed production scripts and fixture.

T4 is complete with **310 selected checks** across the final training suite and the two report C regressions. T5 is next.


2026-11-29 — **Dojo presentation follow-up complete.** Train and Full respec sit low over the art without an enclosing window or routine status copy. Train fades the location controls, then reveals the translucent shade, sprites and combat controls on the Dojo background. The target panel stays on the left and starts with Time, Health and Armor. Health sets the dummy's starting HP and drives the playback bar. The timer still governs the training window. Character and Inventory retain their shared Adventure behavior, and the combat log shows theft results.

The final training run `project/reports/p7_dojo_presentation_d/summary.json` passed **107** isolated checks. It captured preparation, playback and the log at 1280×720 and 960×540, and checked animation order, control placement, HP setting and settlement, theft and Resume. Report B's Dojo respec suite passed **123** checks and its captures confirm the lowered frameless service buttons. Earlier training attempts exposed a container overriding control offsets and a stage reset making sprites visible too soon. The final training pass covers both fixes. T5 remains next.

2026-11-29 — **Dojo button and startup follow-up.** Train and Respec sit side by side in a compact row. The Respec button reuses the Shop's gold price pill and shows the current fee. The reported gray Train screen came from a missing global `UiMotion` cache entry. The combat view now loads the motion helper directly. Report `p7_dojo_button_row_b` passed the 107-check training suite on Forward+ with that entry deliberately removed. Report `p7_dojo_button_row_c` passed 127 respec checks with the final button widths under the same conditions. Both supported Dojo layouts were inspected. T5 remains next.

2026-11-29 — **Dojo combat presentation follow-up.** The player and dummy share a foot baseline using the sprites' contact points. Dojo damage text uses Adventure placement with the rendered dummy as its target anchor. Cleanse reads the combat events and shows current hits over its threshold, including the reset and the final value after Skip. Dojo and standard combat now construct the same enemy health bar. The Dojo target panel remains on the left, above the bar.

The final `p7_dojo_combat_alignment_b` report passed 121 training checks on Forward+ at 1280×720 and 960×540, with impact captures inspected. Report A passed 30 standard Cleanse checks and 21 standard zero-health bar checks. The only production change after report A was the Dojo-specific rendered sprite anchor. T5 remains next.

2026-11-29 — **Dojo spacing and reward shade follow-up.** The target panel sits above Leave in the bottom right, clearing the standard health bar. The rogue and dummy are higher and closer together on their shared baseline, with more room above Fight. Report `p7_dojo_reposition_a` passed 129 training checks and rendered both supported sizes. The separate Choose Reward shade now reaches the top of the viewport behind the menu. Report `p7_reward_shade_top_c` passed 20 checks for shade bounds, clickable Settings, and screenshots at both sizes. T5 remains next.

2026-11-29 — **Dojo introduction added.** First visits use the Tavern story presentation for the room description, the seated man's reveal, and Master Senzo Tanaka's greeting. Two Proceed actions reveal the greeting and the services. Later visits use Senzo's short welcome. Explicit suspension preserves the current beat, and older saves without the field start at the first beat. Isolated Forward+ report `p7_dojo_intro_a` passed 304 checks across story, respec, and training. Story renders were reviewed at both supported sizes. T5 remains next.

2026-11-29 — **Dojo sprite centering and greeting follow-up.** The rogue and dummy are centered together above Fight, with the dummy slightly higher. Senzo says “Welcome back. How may I assist you?” after leaving and re-entering the Dojo. Returning from Training retains the greeting for the current visit. Isolated Forward+ report `p7_dojo_center_greeting_a` passed the story and training suites, including both greeting transitions and the sprite positions at 1280×720 and 960×540. Both training layouts were visually reviewed. T5 remains next.

2026-11-29 — **Dojo heading removed.** The Dojo screen has no location heading. The town destination button still reads The Dojo. Isolated Forward+ report `p7_dojo_no_heading_b` passed the story suite, and the greeting screen was reviewed at 1280×720 and 960×540. T5 remains next.

## M3-T5 verification — 2026-11-29

**Complete.** [Isolated Forward+ report](../project/reports/p7_m3_t5_journey_b/summary.json) passed **772 checks across 14 engine executions**, with the `UiMotion` cache registration deliberately omitted. Adventure, Practice, Practice-core, legacy and epoch-marker paths were redirected inside the disposable project.

| Evidence | Checks | Verified |
| --- | ---: | --- |
| `p7_m3_t5_journey_test.gd` | 109 | One Adventure earned and refunded a confirmed tutorial rank with No/Yes, finished the tutorial and first generated contract, canceled and then paid the 50-gold respec once despite a repeated confirmation, kept the pending secondary pair, claimed a secondary with a draft open, and refunded both trees for 100 gold. Two resolved Training attempts paid exactly their theft once each through Skip. Save & Quit from Training was retryable after a write failure. Resume was retryable after a consume failure and restored the same run, trained rank, equipped item, Steal sequence, secondary, wallet and 200-gold quote before retiring the suspension. Ordinary play made no autosave, and both independent Practice files retained their hashes. |
| `p7_m3_t2_refunds_test.gd` | 79 | Right-click and native No/Yes, detached refunds, rank and prerequisite boundaries, sequence pruning with retained order, and retryable stale or rejected drafts. |
| `p7_m3_t3_dojo_test.gd` | 127 | Price and refund quote, cancel, insufficient gold, no points, wrong location, stale and duplicate actions, atomic rejection, paid cost doubling and older snapshot compatibility. |
| `p7_m3_t4_training_test.gd` | 131 | Real resolver, live build edits, target controls, playback and Skip, damage text and Cleanse, exactly-once theft, expedition guards and standalone Practice. |
| `p7_dojo_story_test.gd` | 77 | First-visit beats, hidden heading, Training return versus a new visit, and story progress through Resume. |
| `p7_memory_gameplay_test.gd` and `p7_explicit_suspend_test.gd` | 220 | Memory-only progression and secondary claims, Practice/Test Mode separation, save write/flush/replacement and consume faults, malformed and foreign save data. |
| `p7_suspend_process_test.gd` | 29 | Seven fresh-process phases cover native close, explicit suspension, failed consume and retry, consumed-snapshot retirement, and failed-ending exit. |

Reviewed the tutorial and post-tutorial confirmations, Dojo story and service buttons, paid respec confirmation, Training setup, impact and log, and the Resume error notice at 1280×720 and 960×540. Captures are alongside the report under `artifacts/p7_m3_t5_journey_b/`.

The connected fixture supplied synthetic tutorial and contract wins through the production result, reward and route transactions. Training used actual resolver output. The run verifies progression and integration. Balance and repeatable theft income remain M7 work. The first journey attempt failed because the test addressed the town Talents field on Combat. The corrected fixture passed. The successful run still logged Windows certificate-store, pre-existing freed lambda-capture and shutdown resource diagnostics. These did not fail the tested journey or the rendered review.

No production gameplay changes were needed for T5.

## M3-T6 closeout — 2026-11-29

M3's completion checkpoint is met. The T5 report verifies the tutorial refund, escalating paid respecs, current-build training, and explicit Save & Quit/Resume in one Adventure. Focused suites cover draft and secondary behavior, sequence cleanup, town and expedition restrictions, Practice isolation, and both supported screen sizes. This documentation closeout uses that existing verification.

M4 owns potion gameplay and its integration checks with Training. M5 owns active blessing integration and duration checks. M6 owns the mountain and C30 continuation. M7 owns final respec pricing, repeatable training theft income, and balance. The T5 fixture limits and engine diagnostics remain in the verification record above.

Closed M3 at 6 of 6 tasks and Phase 7 at 3 of 8 completed milestones. Reconciled Game Scope with the delivered Dojo behavior and the explicit Adventure suspension policy. M4 remains unstarted.
