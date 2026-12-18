# Phase 7 Milestone Tracker

Updated: 2026-12-16.

**Phase status: M1 through M9 complete. Phase 7 was accepted on 2026-12-16 for wider Windows playtesting.**

M1 and all seven of its tasks are complete, with explicit user acceptance on 2026-11-15. M2-T2, the state and persistence foundation, completed on 2026-11-16 with isolated verification; detailed evidence is in the dedicated M2 tracker. The implemented release boundary retires recognized old Adventures while preserving Practice/settings. M2-T3 delivers the town hub and navigation. T4 delivers revised tutorial rewards and atomic claims. T5 delivers contract reservation, route progression and completion plus pre-entry abandonment. T6 delivers paid exits, global lives and zero-life endings. T7 delivers the revised failure summary and completes integrated M2 verification. All nine M2 tasks are complete.

The [Phase 7 project plan](Phase_7_Project_Plan.md) owns feature rules, scope, and unresolved design questions. This tracker owns milestone status, phase-level blockers, evidence, and acceptance. The user-requested [M1 task tracker](Phase_7_M1_Task_Tracker.md), [M2 task tracker](Phase_7_M2_Task_Tracker.md) and [M3 task tracker](Phase_7_M3_Task_Tracker.md) own their respective task progress. The [Game Scope](Game_Scope.md) remains the short implemented-game overview.

## Milestones

| ID | Milestone | Status | Completion checkpoint |
| --- | --- | --- | --- |
| M1 | System design and progression rules | Complete | Resolve major behavioral gaps, bound the initial service/potion/blessing content, define mountain route and boss roles, and agree on state/data changes and save compatibility. User reviews the design before implementation. Prices can remain provisional. |
| M2 | Town, Tavern, and expedition flow | Complete | A fresh run reaches town, completes the revised tutorial with slot-specific gear (backpack-first delivery with exact pending overflow), reserves and enters contracts, and returns to town. The tutorial cannot be abandoned. Three offers refresh on completion; abandonment removes a started contract and is unavailable for the last remaining contract. Global lives, retry, flee to the map, conditional paid/free map abandonment, and zero-life run termination work. The automatic shop transition is removed; the run-end summary receives the requested modest UI revision. |
| M3 | Weapon Master and character progression | Complete, 6 of 6 tasks | Tutorial refunds use the existing Talents confirmation and remain free through the tutorial. Full Dojo respecs retain subclass identities and double in cost after payment. Current-build training has adjustable targets. M8 subsequently restricted training theft to the simulation. Explicit Save & Quit and Resume preserve the build, wallet and paid respec count. |
| M4 | Shop, potions, and Alchemist | Complete, 6 of 6 tasks | The Pwn Shop trades gear and expands from three to six to nine offers. Potions & Curios trades potions and offers finite relic upgrades and life restoration. Potion storage and combat use, independent stock and rerolls, contract completion refreshes, and sold-out entries work through Save & Quit and Resume. [M4 task tracker](Phase_7_M4_Task_Tracker.md) |
| M5 | Blacksmith and Cathedral | Complete, 7 of 7 tasks | Selected-slot rerolls, weighted one-time forging, item locks, separate stat/forge ranges, sacrifices, transformations, blessing durations, and the approved initial tables work. Legendary effects cannot be forged. Tithe changes within-block odds only. Transactions resolve once and persist correctly. [M5 task tracker](Phase_7_M5_Task_Tracker.md) |
| M6 | Mountain Road and victory | Complete, 11 of 11 tasks | The fixed inspectable ascent includes Boarcerotops, the agreed route/bosses, and White Dragon. Lower encounters grant no victory rewards, and normal in-fight theft remains enabled. Abandoning resets the ascent. Defeat and retreat obey life rules. Conquest grants a Legendary choice and closes the Road for that Adventure. The player can continue contracts through the successful C30 ending or retire to the title screen. User reviews the complete functional loop. [M6 task tracker](Phase_7_M6_Task_Tracker.md) |
| M7 | Contract map interface update | Complete, 6 of 6 tasks | Apply the [Mountain Road map presentation](Phase_7_Project_Plan.md#m7-contract-map-interface-update) to generated contract previews and active maps. Routes, branches, and progress are legible. Verify existing navigation, departure, retreat, and Resume behavior, and inspect renders at both supported window sizes. [M7 task tracker](Phase_7_M7_Task_Tracker.md) |
| M8 | Economy and combat balance | Complete 2026-12-14 | Tune gold income and sinks, Gold Find/Magic Find, rarity and usable reward quality, talent/build power, contract scaling, early-game agency, and Road difficulty/mechanic impact together. Representative legal journeys demonstrate meaningful spending and choices, a viable conquest path, and exceptional-build C30 feasibility. Farming and economic build advantages follow deliberate policies. User reviews tuning. [M8 task tracker](Phase_7_M8_Task_Tracker.md) |
| M9 | Integrated playtest, polish, and acceptance | Complete 2026-12-16 | Verified the connected journey through conquest and continued contracts, the C30 ending, cross-system persistence, and the wider-playtest Windows package. The user accepted the build and documented limitations. [Windows package verification](../project/reports/p7_m9_final_candidate/windows/verification.md) |

Default sequence: **M1 → M2 → M3 → M4 → M5 → M6 → M7 → M8 → M9**. Adjust only when a dependency or agreed scope change justifies it; record the reason here. Mountain difficulty is outlined in M1 and tuned in M8. Each implementation milestone includes its own interface, persistence, and focused verification; these are not postponed wholesale to M9.

## M8 economy and combat balance planning

The user expanded M8 on 2026-12-11 to cover economy and combat balance together, including talent power, find scaling, rarity and reward quality, contract scaling, early-game agency, and Road mechanic impact. The [M8 task tracker](Phase_7_M8_Task_Tracker.md) owns the approved twelve-task sequence, dependencies, measurement requirements, and next action. The user approved the sequence and accepted T1's 25 targets on 2026-12-11. T2 is complete: exact baseline/isolation verification, formula inventory, 96 main and 24 separate audit journeys, 172 earned-state Road branches, acquisition and targeted transaction measurements, rendered observations, and the T1 gap report are recorded. T2 measured the frozen game in disposable projects with synthetic profiles. After T2, the Dojo wallet correction was delivered ahead of broader T4 tuning. The user accepted T3’s power benchmarks and matched-budget approach. T4 is complete with the tested income curve adopted. T5 is complete with the tested loot and Magic Find odds adopted. T6 is complete with the narrower price curve adopted. T7 and T8 are complete with the contract and early-game changes adopted. T9 is complete with the live Road balance accepted. T10 through T12 are complete, and the user accepted the adopted package and release save behavior on 2026-12-14. The task tracker records seed variability, policy limitations, confirmed reward-timing/Dojo discrepancies and later tuning priorities. The [plan](Phase_7_Project_Plan.md#m8-economy-and-combat-balance) owns intended behavior; the T2 report records the pre-fix baseline.

## M3 closeout and next milestone

All six M3 tasks are complete. T5 passed 772 checks across 14 isolated engine executions and included rendered review at 1280×720 and 960×540. T6 reconciled the tracked delivery and Game Scope. Final respec pricing and the repeatable training income audit belong to M8. [M3 verification and closeout](Phase_7_M3_Task_Tracker.md#m3-t5-verification--2026-11-29)

M1 design acceptance is complete; the [M1 task tracker](Phase_7_M1_Task_Tracker.md) retains its evidence and decisions. M2 delivers the playable town → tutorial → contract → town loop, global lives/retreat, the revised failure summary and its persistence foundation.

The user-requested [M2 task tracker](Phase_7_M2_Task_Tracker.md) owns task status, completion checkpoints, dependencies, focused verification, evidence and next action. M2-T1 planning, **M2-T2 — State and persistence foundation**, and **M2-T3 — Town shell and navigation** are complete. The user added **M2-T3A — UI design checkpoint** and dependent **M2-T3B — UI restructuring** before T4. The user accepted T3A on 2026-11-19 and T3B restructuring is complete with focused checks and rendered inspection. T4/T5 delivery, T6 global-life integration and T7 summary/integrated verification are complete. Later services and mountain functionality retain their M4–M6 ownership.

## Review gates

| Gate | Purpose | State |
| --- | --- | --- |
| After M1 | Approve bounded behavior, content, and data/save design | Accepted by user, 2026-11-15 |
| M2-T3A, before T3B/T4 | Agree on full-screen UI structure, navigation and bounded restructuring scope | Accepted by user, 2026-11-19 |
| After M6 | Review the complete functional town → preparation → mountain → continued-contract loop | Accepted by user, 2026-12-10 |
| After M7 | Review the Tavern preview and active contract maps through a connected expedition | Accepted by user, 2026-12-11 |
| After M8 | Review economy and progression tuning | Accepted 2026-12-14 |
| After M9 | Accept the verified playtest build and remaining limitations | Accepted by user, 2026-12-16 |

## Blockers and unresolved decisions

**M6-T1 decisions resolved:** the user accepted offered roster cycles with three-offer boards and post-defense Hermit reduction. No unresolved T1 decision blocks T2. All nine user-supplied Road boss/form sprites were integrated on December 4; map/environment artwork remains pending. The [M6 tracker](Phase_7_M6_Task_Tracker.md#m6-t1-audit--2026-12-03) owns exact findings and next actions.

**M5 has no remaining blocking issues.** The user approved provisional service fees, forge ranges, and a pre-M5 Adventure release reset. Disposable synthetic profiles verified the release boundary. T7 verified both services together through Resume and blessed combat. M8 owns final tuning, and the separate Crude interaction awaits design. [M5 task tracker](Phase_7_M5_Task_Tracker.md)

When a blocker appears, record its milestone/task, impact, and concrete next action here. Remove resolved blockers from the active list and retain only a concise resolution in the activity record.

## Activity and acceptance record

| Date | Milestone | Update | Evidence or acceptance |
| --- | --- | --- | --- |
| 2026-10-31 | Planning | Prepared the Phase 7 draft from the agreed discussion and established eight milestones. Created this tracker at the user's request. | [Project plan](Phase_7_Project_Plan.md). Detailed design and implementation remain not started. |
| 2026-10-31 | M1 | Started M1 and completed T1 task planning at the user's direction. Created the requested dedicated M1 task tracker; design tasks shifted to T2–T7. | [M1 task tracker](Phase_7_M1_Task_Tracker.md). Design acceptance remains pending. |

2026-10-31 — M1: Completed T2 flow design through user decisions and reconciled paper walkthroughs. The M1 task tracker records evidence; T3 service design followed this work. Implementation has not started, and the overall M1 design acceptance gate remains pending.

2026-10-31 — M1: Completed T3 service design through user decisions and cross-service paper checks. The M1 task tracker records evidence; T4 initial potion/blessing content is next. Full M1 design acceptance and implementation remain pending.

2026-11-01 — M1: Started T4 with the user's potion catalog and subsequent effect decisions. Detailed progress and next actions are in the M1 tracker; implementation remains unstarted.

2026-11-01 — M1: Completed T4 initial potion and normal Cathedral blessing design, including provisional probabilities and final retrigger/Poison interactions. Crude hidden-unlock design remains explicitly TBD. T5 Mountain design is next; implementation and overall M1 acceptance remain pending.

2026-11-12 — M1: T5 Mountain design in progress. Completed user-requested isolated Hermit event-frequency probes; counting rules and cap remain under review. Detailed evidence, limitations, and next action are in the M1 task tracker. Implementation and overall M1 acceptance remain pending.

2026-11-12 — M1: User accepted the Hermit adaptation design and provisional cap after the focused simulations. T5 continues with Pumacorn; the plan owns accepted rules and the M1 tracker owns detailed progress. No implementation or overall M1 acceptance.

2026-11-12 — M1: User accepted the Pumacorn adaptation design with 20 armor per dodge and 1 percentage point of resistance per dodge capped at 90%. T5 continues with Banshee Harpee cooldown design; implementation remains unstarted.

2026-11-12 — M1: User accepted Harpee per-skill cooldown growth with the 20% multiplier restricted to round two. Completed requested isolated 60-second probes; details and limitations are in the M1 tracker. T5 continues toward the Ice Queen / White Dragon finale and shared round lifecycle. Production implementation and overall M1 acceptance remain pending.

2026-11-13 — M1: T5 finale design now uses accumulating choices before each round. Completed user-requested three-round uncapped Frozen Vial probes; severe retrigger/Poison lockouts are documented in the M1 tracker. Final ceiling and remaining choice-pool rules remain under review. Implementation and overall M1 acceptance remain pending.

2026-11-13 — M1: User accepted the Frozen Vial without a protective cap, including complete damage-type shutdown. T5 proceeds to Glowing Mushroom design; overall M1 acceptance and implementation remain pending.

2026-11-13 — M1: Finale design has accepted Mushroom's modifiers/application and Chilling Kiss's 0.5-second delay with 3% max-HP/second regeneration. T5 continues with Boiling Pool weapon-stat suppression. Implementation and overall M1 acceptance remain pending.

2026-11-13 — M1: Finale choice design now includes accepted Berries suppression, item-specific Mirror/Cathedral separation, Poem rounding/scope, and Crown critical-defense gains with cross-round carryover. T5 proceeds to the ninth candidate, Haunting Song; remaining lifecycle, choice-pool, and route reconciliation remain pending.

2026-11-13 — M1: Haunting Song is accepted, completing the nine finale choice designs. T5 continues with finale lifecycle, offer rules, and encounter reconciliation; overall M1 review and implementation remain pending.

2026-11-13 — M1: Finale retry policy accepted: restore the failed round’s original entry state while retaining life/resource costs. T5 now addresses between-round preparation and carryover.

2026-11-13 — M1: Finale preparation/carryover and per-round potion/blessing costs accepted. T5 proceeds to choice offer rules; implementation remains pending.

2026-11-13 — M1: Finale offer rules accepted, including rejected-option return and backpack Mirror sacrifices. T5 proceeds to round duration and victory conditions.

2026-11-13 — M1: Finale duration and victory rules accepted. T5 proceeds to provisional starting HP and defenses for Queen and both Dragon rounds.

2026-11-13 — M1: Accepted provisional finale profiles and completed isolated legal-build three-round study (20 profiles, 1,000 finale trials). Gear combinations strongly affect readiness; detailed evidence/limitations in M1 tracker and ignored report. T5 remains in progress for design/tuning reconciliation; no production implementation.

2026-11-13 — M1: Fixed-loadout finale HP sweep completed (1,800 trials, 5,174 rounds) with separate physical/Poison accounting and unchanged defenses. 3× HP is a review candidate; no new final values adopted. T5 design remains in progress.

2026-11-13 — M1: User accepted 3× finale HP (Queen 192,000; Dragons 240,000 each) with unchanged defenses. T5 continues with exit/re-entry, effect lifecycle and remaining mountain design reconciliation.

2026-11-14 — M1: Finale flee/re-entry and effect cleanup accepted, including Mirror restoration on victory/abandonment. T5 proceeds to remaining mechanic interactions, beginning with Frozen Vial.

2026-11-14 — M1: Vial ordering and conversion classification accepted. T5 proceeds to Crown defense bypass/reduction interactions.

2026-11-14 — M1: Crown bypass/reduction rules accepted, including accumulation during suppression. T5 proceeds to Mirror granted-skill/drawback interactions.

2026-11-14 — M1: Mirror granted-skill/drawback rules accepted. T5 now addresses shared lifecycle rules for Hermit, Pumacorn and Harpee.

2026-11-14 — M1: Shared upper-mountain two-round lifecycle accepted. T5 proceeds to Hermit/Pumacorn/Harpee starting profiles.

2026-11-14 — M1: Upper-route starting profiles accepted for testing. T5 now compares Hermit against Pumacorn plus Harpee with fixed references and shared route-level potion budgets.

2026-11-14 — M1: Upper-route comparison completed with fixed references and shared potion budgets. Hermit is substantially harder for several references; longer route clears reliably, with cooldown-heavy Harpee coverage limited. T5 remains in design review; starting profiles unchanged.

2026-11-14 — M1: User retained upper-route starting values. Cooldown-heavy Harpee follow-up completed with matched curse-on/off controls and three potions shared across the longer route. All tested references clear; the curse meaningfully slows Nightkiss but has limited impact on fast buff builds. Detailed evidence and limitations in M1 tracker. T5 and overall design review remain in progress; no production implementation.

2026-11-14 — M1: Frozen-build Harpee 2×/3×/4× HP sweep completed with unchanged defenses/curse and three potions shared across the longer route. Higher HP creates build-dependent curse pressure; all five references can clear with selected damage-potion allocations. Exact baseline parity and focused audits passed. T5 awaits user review of HP candidates; original values remain accepted and implementation remains unstarted.

2026-11-14 — M1: User accepted Harpee 3× HP (480,000/540,000), with defenses and cooldown rules unchanged. T5 proceeds to early-mountain starting profiles, followed by full-ascent and remaining route/continuation reconciliation. Overall design review and implementation remain pending.

2026-11-14 — M1: Revised Boarceratops C10 study completed with 600 armor, 60 block, 9/14 resistance, 60 absorb, 100,000 HP and a 60-second window. Controlled modest gear gives physical 21/25 and Poison 20/25 clears with different timing distributions; stronger references clear 30/30. T5 awaits review of the provisional entrance gate; no production implementation.

2026-11-14 — M1: Broader Boarceratops study completed with unchanged boss and ordinary loot pools. Thirteen C10 talent templates reveal strong balanced Thief pairings and weaker tested hybrids; exact baseline and accounting checks passed. T5 remains under review, including the mountain theft interaction exposed by Thief testing. No production implementation.

2026-11-15 — M1: User accepted provisional Boarceratops values after broader C10 tests. T5 proceeds to proposed Gormac/Ezmerelda starting profiles; these remain untested and pending acceptance. Implementation remains unstarted.

2026-11-15 — M1: Matched Gormac/Ezmerelda tests completed with unchanged C10 loadouts and no consumables. Route preferences emerge, but provisional profiles are substantially harder than the intended favorable C10 path. T5 proceeds to fork tuning review; no production implementation or new balance acceptance.

2026-11-15 — M1: User accepted unchanged Gormac/Ezmerelda profiles and explicitly deferred further balance/readiness tuning to M8, accounting for revised economy, item drops and Cathedral buffs. T5 proceeds to Yeti design. Overall design acceptance and implementation remain pending.

2026-11-15 — M1: User accepted Yeti starting stats and frozen aura with balance deferred. T5 now addresses remaining ascent/continuation/presentation rules; boss starting profiles are agreed. T6 persistence, T7 overall review and implementation remain pending.

## Tracking rules

- Use **Not started**, **In progress**, **Blocked**, **Ready for review**, or **Complete**. Completed work must meet its checkpoint, have relevant verification, and satisfy any listed review gate.
- Update the summary, milestone row, and current task list together. Keep only one milestone as the default active focus; record any deliberate overlap.
- Link commits and concise test evidence when available. Keep raw execution logs and generated reports in ignored report folders; do not paste them here.
- Record material decisions and acceptance briefly. Update the actual design in the project plan rather than duplicating it in the tracker.
- Use isolated disposable test copies and redirected user-data paths. Never test against real player saves.
- Keep this as the phase-level tracker. The explicitly requested M1 task tracker owns M1 task details; do not duplicate its task table here. No additional per-milestone trackers, closeout packets, or extra handoffs unless explicitly requested.

2026-11-15 — M1: Finalized the retreat amendment, preserving tutorial/final-contract restrictions and prohibiting fleeing during playback. Reconciled the plan and M1 tracker; normal mountain theft remains allowed under finite life costs. T5 continues with ascent navigation, continuation and presentation. No production changes or runtime tests.

2026-11-15 — M1-T5: Route/navigation rules accepted and recorded. Repeat-ascent and contract-continuation recommendations are pending user acceptance; no implementation or balance changes.

2026-11-15 — M1-T5: Repeat-ascent and contract-continuation rules accepted with C30 as the successful run endpoint. C30 targets almost-impossible difficulty for M8; endless progression is deferred. Remaining T5 work includes resource reconciliation and presentation. No production changes.

2026-11-15 — M1-T5: Accepted discovery-focused mountain presentation and explained current finale offers without a full-pool preview. Added ungated mountain boss access in standalone Practice to intended scope; future discovery unlocks deferred. No runtime implementation.

2026-11-15 — M1-T5: Victory and C30 ending presentation accepted, including optional Dragon conquest. Remaining closeout work is combat/recap mechanic disclosure and resource/presentation requirement reconciliation. T5 remains in progress; implementation and integrated balance remain deferred.

2026-11-15 — M1-T5: Combat icon/tooltips and carried-resource policy accepted. Recorded source-grounded mountain/ending asset inventory, distinguishing supplied boss sprites from new art and reuse candidates. T5 closeout review is next; no production changes.

2026-11-15 — M1-T5 complete at the user’s explicit request. Accepted scope includes route/bosses, provisional profiles, multi-round rules, resources/retreat/theft, repeat ascents, C30 ending, combat tooltips, Practice access and presentation asset inventory. Five of seven M1 tasks complete; T6 is next, not started. M1 remains in progress, overall T7 acceptance pending. Documentation checks only; implementation and M8 balance remain future work.

2026-11-15 — M1-T6 ready for review: Source-grounded state/save, transaction, item identity and mountain checkpoint design plus focused persistence checks are documented in the plan. User authorized retirement of pre-Phase-7 Adventure runs rather than migration; Practice/settings remain separate. Technical design review is next, with T7 overall acceptance still pending. No production changes, runtime tests or real-save access/reset.

2026-11-15 — M1-T6 accepted and complete at the user’s explicit request. Six of seven M1 tasks are complete; T7 reconciliation is now in progress. The first journey check identified an occupied-slot tutorial reward edge case for user decision. Overall M1 acceptance and implementation remain pending. Documentation updates only; no runtime tests or real-save changes.

2026-11-15 — M1-T7: Accepted tutorial reward fallback to an open inventory slot when its equipment slot is occupied. Full-inventory handling and C30 reward/ending ordering remain under reconciliation; overall M1 acceptance is pending. No production changes.

2026-11-15 — M1-T7: Tutorial reward fallback fully reconciled and accepted, including pending retention when inventory is full. C30 reward/ending ordering is the next decision; overall M1 acceptance remains pending. Documentation only.

2026-11-15 — M1-T7 ready for overall design review: User accepted C30 reward-before-ending ordering, closing the second identified reconciliation gap. The plan and task tracker are reconciled. M1 remains in progress (six of seven tasks complete) until explicit overall acceptance; implementation remains unstarted. Documentation only.

2026-11-15 — M1 and T7 complete: User explicitly accepted the overall design and requested closure and M2 planning. Recorded the accepted M1 review gate and 1/8 completed milestones. M2-T1 planning is complete; M2-T2 foundation is next, not started. Seven-task M2 breakdown, later-milestone handoffs and focused verification are recorded in this tracker. Documentation-only work; no production implementation, runtime tests or real-save access/reset.

2026-11-16 — M2 tracking: At the user’s request, moved the existing M2 task breakdown, dependency boundaries and verification guidance into the dedicated M2 task tracker. Linked it from onboarding and the plan; retained phase status/acceptance here. No task progress changed: T1 complete, T2 next/not started, implementation unstarted. Documentation-only checks.

2026-11-16 — M2: Completed T3 town shell/navigation with persistent gear stock, guarded departure/completion/Resume, and actual UI inspection. Focused behavior/UI and relevant regression checks passed; evidence and boundaries are in the [M2 task tracker](Phase_7_M2_Task_Tracker.md). M2 remains in progress; T4 is next. No real player profiles were used.

2026-11-16 — M2 UI amendment: at the user’s request, inserted T3A design review and dependent T3B restructuring before T4. Full-screen town/location direction is confirmed; detailed screen structure/navigation remain under discussion. Existing T2/T3 work and accepted gameplay rules remain valid. See the plan and M2 task tracker; no UI implementation in this update.

2026-11-19 — **M2-T3A accepted and complete:** user accepted the reconciled UI design and bounded T3B scope. T3B implementation, isolated verification and rendered inspection are now in progress; T4 follows.

2026-11-19 — **M2-T3B complete:** UI restructuring delivered, with 288 focused UI/input checks plus 94 foundation, 14 integrity, 56 town and 10 combat-autosave regression checks passed. Actual layouts inspected at 1280×720 and 960×540; detailed evidence/limits in the M2 tracker. T4 is next; M2 remains in progress.

2026-11-22 — **M2-T4 started:** tutorial and durable reward implementation authorized and in progress. Focused delivery and verification are tracked in the M2 task tracker; no completion claim yet.

2026-11-22 — **M2-T4 complete within its delivery scope:** revised tutorial gear, durable reward/result/theft saving, exact overflow retention, failed-write retry and guarded completion delivered with focused isolated tests and rendered inspection. Detailed evidence and known test/engine limitations are in the M2 tracker. T5 is next; T6 life/withdrawal behavior and integrated M2 acceptance remain pending.

2026-11-22 - **T4 subclass reward amendment delivered:** Hood and Doublet now use the accepted fixed primary-subclass affixes, including Shadow Hood +23% Physical Damage. All four subclasses verified with focused persistence/overflow regression and rendered previews; evidence in the M2 tracker. Existing saved rewards preserved. T5 remains next.

2026-11-22 - **M2-T5 started:** contract reservation, route progression and completion work is in progress with focused verification. Detailed progress belongs to the M2 task tracker.

2026-11-22 - **M2-T5 complete within its delivery scope:** exact offers, durable route/results, once-only completion/stock refresh, first-secondary award and safe pre-entry abandonment delivered and verified. Focused evidence, rendered inspection and interim limits are in the M2 task tracker. T6 global lives/paid withdrawal is next; M2 remains in progress.

2026-11-22 - **M2-T6 started:** user authorized global-life defeat/retry/flee/abandonment transactions, coverage and route restoration, zero-life endings, Death's Door adaptation, isolated verification and documentation updates. T7 summary polish/integrated acceptance remains separate.

2026-11-22 - **M2-T6 complete:** implemented global defeat/retry/flee/abandonment costs, persistent withdrawal coverage and route restoration, zero-life endings, and equipped/inherited Death's Door adaptation. Verified with 860 behavior/persistence/UI/regression checks and actual renders at both supported sizes; detailed evidence and known diagnostics are in the M2 tracker. T7 is next; M2 remains in progress pending summary revision and integrated verification.

2026-11-22 - **M2-T7 started:** user authorized the modest run-end summary revision, connected normal/interrupted M2 journey verification, rendered inspection, and documentation reconciliation. Close M2 only after its checkpoint is verified; M3-M6 functionality and M8 tuning remain out of scope.


2026-11-22 - **M2-T7 and M2 complete:** the shared failure summary now shows saved cause/lives/contracts/DPS/seed with explicit Return to Title and New Adventure actions. Restart retirement preserves the ended primary on failure; stale summary callbacks cannot affect a fresh run. Integrated verification accepted 1,380 selected checks plus inspected town/map/preparation/result/summary renders at both supported sizes. Four tutorial fights use actual resolver/playback; generated-contract wins use controlled resolved results through production transactions. Evidence selection, superseded fixture failures and known engine diagnostics are recorded in the [M2 task tracker](Phase_7_M2_Task_Tracker.md). Nine of nine M2 tasks and two of eight phase milestones complete. M3 — Weapon Master and character progression — is next, not started; later services, mountain/C30 and economic tuning remain deferred to their owners.


2026-11-22 - **M2 playtest revisions in progress:** user requested Leave labels, centered Tavern encounter stories in place of the map window, a compact confirmed Flee action, gear-icon reward summaries and backpack-first tutorial gear, plus card-only contract offers and route-selected/confirmed departure. Investigating the reported zero-HP bar sliver. This is follow-up M2 work; M3 remains unstarted.


2026-11-22 - **M2 playtest follow-up complete:** Leave labels, centered Tavern stories, consistent confirmed Flee placement, green gear reward counts, backpack-first tutorial delivery and route-selected/confirmed contract acceptance are implemented. Fixed final-frame HP-bar settlement causing a red sliver despite zero HP. Verified 788 selected behavior/persistence/UI checks and inspected both-size renders; exact evidence and limitations are in the [M2 tracker](Phase_7_M2_Task_Tracker.md). M2 remains complete under these amended rules; M3 is unstarted.


2026-11-22 - **Shop/Inventory presentation follow-up complete:** beveled Shop gear/potion cells, plain gray purchased slots, larger dice/smaller gear artwork, and a narrower Inventory without the Equipment subheading are delivered. Verified 146 focused checks and both supported layouts; evidence in the M2 tracker. No progression, transaction or milestone scope change.


2026-11-22 - **Further M2 playtest follow-up in progress:** user requested revised map action labels/order, consistent tooltip-free contract cards, secondary claiming through Talents anywhere editing is allowed, persistent disabled Flee, distinct Shop potion types, restored stock reveal and Character-width Inventory. Secondary claiming is brought forward; other M3 services remain unstarted.


2026-11-22 - **Further M2 playtest follow-up complete:** corrected map action order/labels and contract-card hover, removed offer tooltips, enabled earned secondary selection through Talents wherever editing is allowed, retained disabled Flee, prevented duplicate Shop potion types with safe existing-stock repair, restored sequential stock reveal and matched Inventory to Character width. Verified 816 selected checks across nine suites and inspected both supported layouts; detailed evidence and limitations are in the [M2 tracker](Phase_7_M2_Task_Tracker.md). Secondary claiming is brought forward from M3; remaining M3 services are not started.


2026-11-23 - **M2 playtest interaction/presentation follow-up in progress:** investigating first-click tutorial gear equip and missing first-contract player entrance. Revising automatic focus highlights, confirmation styling/copy/buttons, Leave/map tooltips, frameless stable gear rewards and beveled Backpack slots per the user's new playtest feedback. Life, reward and expedition transaction rules remain unchanged; M3 remains unstarted.


2026-11-23 - **M2 interaction/presentation follow-up complete:** fixed the reproduced first-click tutorial equip race and missing first-contract player entrance. Delivered neutral initial focus, compact unified confirmations with requested copy/buttons, Leave/map tooltip removal, stable frameless smaller gear rewards and beveled Backpack slots. Final isolated report passes 344 checks across five suites, with both-size rendered review and matching production hashes. Detailed evidence and limitations are in the [M2 tracker](Phase_7_M2_Task_Tracker.md). M2 remains complete; M3 remains unstarted.


2026-11-23 - **Talent review and combat/drawer feedback follow-up in progress:** implementing reversible new-point allocation until Yes/No close confirmation, removing routine Talent/reward-roll status text, investigating reward/unequip interaction delays, adding contract gear flight and dynamic Cleanse progress, extending the victory shade and adjusting reward/Character presentation. This is authorized follow-up work; the Dojo respec service and other remaining M3 features are not included.


2026-11-23 - **Talent review and combat/drawer feedback follow-up complete:** confirmed new-point allocation sessions, improved reward response/Inventory flight, dynamic Cleanse progress, expanded victory shade, raised rewards, responsive ordinary gear menus and larger tooltip-free Character text delivered. Final isolated validation passes 425 checks across ten suites with 30 captures and matching production hashes. A remaining roughly 0.48-second synchronous reward-save pause in the focused test is explicitly documented in the [M2 tracker](Phase_7_M2_Task_Tracker.md). Allocation review is brought forward; remaining M3 services are unstarted.

2026-11-23 - **Combat motion/startup follow-up complete:** map dismissal and contract departure retain visible fades/artwork, larger enemy roles grow upward from a stable foot baseline, and playback speed persists across contracts within the session. Fight now acknowledges input before its durable transaction, prepares animation frames early and protects opening animation/timeline frames from startup delta. Five focused suites provide 388 passing checks with both-size rendered inspection; final flow report `p7_combat_flow_polish_g` passes with matching source hashes. The remaining measured 0.53–0.55-second synchronous result-save/setup wait and exact supporting reports are recorded in the [M2 tracker](Phase_7_M2_Task_Tracker.md). M3 is not started.

2026-11-23 - **Combat action-row and ending follow-up complete:** removed the temporary Fight caption and normalized action-button padding to prevent horizontal reflow and a one-pixel disabled-state jump. Failed Adventures now show one New Adventure action that fades to Title, with safe save-failure retry and no immediate reset. Final isolated report `p7_fight_row_and_ending_d` passes 115 checks with rendered inspection at both supported sizes. Details are in the [M2 tracker](Phase_7_M2_Task_Tracker.md).

2026-11-23 - **Explicit Save & Quit and shared hover follow-up in verification:** implementing the user's replacement persistence policy and correcting the opaque focus fill that masked green hover on Noob Inn/Enter and other focused buttons. Detailed final evidence belongs in the M2 tracker. M2 remains complete; M3 remains unstarted.

2026-11-23 - **Explicit Save & Quit and shared hover follow-up complete:** only Save & Quit creates a resumable unfinished Adventure; Resume consumes it, and unsaved close or failed-run exit creates none. Removed Adventure autosaves while preserving Practice/settings. Shared focus now leaves green hover visible on Noob Inn, Enter and other focused buttons. Acceptance totals 403 checks across focused suites, including seven successful fresh-process lifecycle phases, both-size visual inspection and matching final source hashes. Exact reports, diagnostic corrections and limits are recorded in the [M2 tracker](Phase_7_M2_Task_Tracker.md). M2 remains complete; remaining M3 work is unstarted.

2026-11-23 — **M3 task planning prepared:** created the user-requested [M3 task tracker](Phase_7_M3_Task_Tracker.md) with six tasks, checkpoints, dependencies and verification boundaries. Linked onboarding and the plan to it. M3 implementation remains not started; T1 audit is next. Documentation only.

2026-11-23 — **M3-T1 audit complete:** focused static inspection identified tutorial refund/draft policy gaps, the Dojo transaction and paid-count persistence work, Adventure training isolation requirements and superseded test assumptions. Findings and three implementation decisions are recorded in the [M3 tracker](Phase_7_M3_Task_Tracker.md). M3 is in progress with 1 of 6 tasks complete; production implementation has not started. No runtime tests or player-save access.

2026-11-23 — **M3-T1 decisions resolved:** user accepted tutorial draft confirmation, provisional respec fees of 50/100/200/400 gold and onward, and simulated training theft that grants real Adventure gold. Plan and M3 tracker reconciled; repeatable theft income belongs in M8 balancing. M3 remains 1 of 6 tasks complete, with T2 next and production implementation unstarted.

2026-11-23 — **M3-T2 complete:** free confirmed tutorial refunds and resets now use detached Yes/No review, guard the tutorial-completion boundary and preserve sequence order without auto-fill. Accepted 299 selected isolated checks and both-size rendered inspection; exact reports, corrected fixture failures and diagnostic limitations are recorded in the [M3 tracker](Phase_7_M3_Task_Tracker.md). Game Scope updated. M3 is 2 of 6 tasks complete; T3 paid Dojo respecs is next, not started.

2026-11-29 — **M3-T3 complete.** The Dojo refunds all allocated points after the tutorial, charges the quoted fee, and doubles the cost after successful respecs. Save & Quit and Resume preserve the paid count. The [M3 task tracker](Phase_7_M3_Task_Tracker.md) records the isolated checks and rendered review. M3 has 3 of 6 tasks complete. T4, current-build Adventure training, is next.

2026-11-29 — **M3-T4 complete.** The Dojo offers repeatable training with the current Adventure build, adjustable dummy settings, and exactly one payment of stolen gold per resolved attempt. The [M3 task tracker](Phase_7_M3_Task_Tracker.md) records 310 selected isolated checks and both-size rendered review. Game Scope reflects the implemented training loop. M3 has 4 of 6 tasks complete. T5 integrated verification is next.

2026-11-29 — **M3 closed.** T5 verified the connected tutorial refund, Dojo respec, Training and Save & Quit/Resume journey. T6 reconciled the three documents and recorded remaining limits and owners. M3 is 6 of 6 tasks complete. Phase 7 is 3 of 8 milestones complete. M4 remains unstarted. [M3 task tracker](Phase_7_M3_Task_Tracker.md)

2026-11-29 — **M4-T1 started.** The six-task tracker records the storefront split, relic presentation, and open decisions on potion resale, discount coverage, and existing suspensions. [M4 task tracker](Phase_7_M4_Task_Tracker.md#t1-decisions)

2026-11-29 — **M4-T1 complete.** User approved potion resale, discounts across both stores, and immediate relic effects, and chose to reset pre-M4 Adventure saves at the M4 release boundary. T2 stock and persistence work is next. [M4 task tracker](Phase_7_M4_Task_Tracker.md#t1-decisions)

2026-11-29 — **M4-T2 complete.** Independent exact stock and upgrade allowances, capacity append support, contract-only refresh, gear-only rerolls, explicit suspension validation, and the Adventure-only M4 release boundary are delivered. Four isolated suites pass 457 checks; evidence and diagnostic limits are in the [M4 task tracker](Phase_7_M4_Task_Tracker.md). M4 is 2 of 6 tasks complete; T3 storefronts are next.

2026-11-30 — **M4-T3 complete.** Separated gear and potion storefronts, implemented guarded potion purchases/resale and persistent Potion Belt ownership, and retained gear trading/rerolls. Six isolated suites pass 568 checks; ten storefront captures inspected at both supported sizes. The [M4 task tracker](Phase_7_M4_Task_Tracker.md) records pricing, evidence and limitations. M4 is 3 of 6 tasks complete; T4 relics and life services are next.

2026-11-30 — **Shop presentation follow-up complete.** Low centered stock grows upward, Inventory auto-opens with an enabled toggle, Skip is outside the panel, and enlarged dice/bottom-status cleanup are delivered. Two saved first-visit story beats precede the drawer and stock reveal. Final verification passes 348 checks with both-size rendered review; evidence and diagnostic corrections are in the [M4 tracker](Phase_7_M4_Task_Tracker.md). T4 remains next.

2026-11-30 — **Alchemist presentation follow-up complete.** Mirrored background, smaller bottom-centered potions, larger run-upgrade previews, usable auto-open Inventory and three persisted Min Max story beats are delivered. Both supported sizes reviewed; focused evidence is in the [M4 tracker](Phase_7_M4_Task_Tracker.md). T4 purchases remain next.

2026-11-30 — **M4-T4 complete.** Relic purchases now apply capacity/discount/life effects with finite allowances, exact sold stock, supplied names/icons and persisted bottom-left ownership order/counters. Alchemist relics and potions use separate centered windows; potion stock stays at three. The wizard story belongs to the Alchemist and dwarf/Min Max to the Blacksmith, each with independent saved progress. Focused behavior and both-size rendered evidence are in the [M4 tracker](Phase_7_M4_Task_Tracker.md). T5 combat potions is next.

2026-11-30 — **M4-T5 complete.** Adventure fight preparation supports saved Potion Belt selections. Fight spends the selected copies once, applies the catalog effects, and preserves eligible Midas and Gambler rewards after consumption. Training remains separate. Evidence is in the [M4 tracker](Phase_7_M4_Task_Tracker.md). T6 integrated verification is next.

2026-11-30 — **M4 closed.** T6 verified buying and using a potion, both gear stock expansions, exact Save & Quit/Resume, abandonment, and contract-only refresh in one Adventure. Five isolated suites passed 522 checks, with both storefronts inspected at both supported sizes. M4 is 6 of 6 tasks complete. M5 Blacksmith and Cathedral is next. [M4 task tracker](Phase_7_M4_Task_Tracker.md#t6-integrated-verification-and-closeout)

2026-11-30 — **M5 task tracker created.** It records seven tasks with dependencies and completion checkpoints. M5 is not started. T1 audit and implementation decisions are next. [M5 task tracker](Phase_7_M5_Task_Tracker.md)

2026-11-30 — **M5-T1 audit recorded.** Focused source/test inspection identified reusable item identity/components and transaction guards, missing range/history validation, authored-affix mapping requirements, Cathedral reward/navigation gaps, and blessing/inheritance/retrigger integration work. The [M5 tracker](Phase_7_M5_Task_Tracker.md#t1-audit--2026-11-30) contains provisional fee/range proposals, a recommendation to migrate valid M4 suspensions, and task-specific verification boundaries. Decisions await user agreement; M5 is in progress with 0 of 7 tasks complete. Static audit only; no engine runs or player-profile access.

2026-11-30 — **M5-T1 save policy resolved.** User selected a pre-M5 Adventure release reset rather than migration. Plan and M5 tracker record the boundary and separate Practice/settings protection. The fee/range package remains pending; T1 stays in progress. No player saves accessed or reset.

2026-11-30 — **M5-T1 complete.** User approved the provisional service fees and forge ranges, completing the implementation decisions after accepting the Adventure release reset. The plan owns the accepted values and range semantics; the M5 tracker retains the focused audit and verification boundaries. Documentation links/status and whitespace checked. M5 is 1 of 7 tasks complete; T2 is next, not started. No production changes, engine runs or player-save access.

2026-11-30 — **M5-T2 started.** Implementing item range provenance, semantic history validation, monotonic affix identities and the approved Adventure-only M5 release boundary. Verification uses fresh disposable copies and synthetic profiles; no real player-save access.

2026-11-30 — **M5-T2 complete.** Delivered revisioned original/forge range mappings, item-schema-2 semantic validation and stable affix/tombstone history, exact modified-item persistence, and the approved pre-M5 Adventure release reset with independent Practice/settings protection. Seven isolated suites pass 765 checks; final source hashes match. The M5 tracker records evidence, diagnostic limits and service work remaining. M5 is 2 of 7 tasks complete; T3 Blacksmith is next, not started.

2026-11-30 — **M5-T3 started.** Implementing the approved Blacksmith reroll/forge transactions, stable item/stat selection, prices and risk confirmations, with isolated persistence checks and rendered review at both supported sizes.

2026-11-30 — **M5-T3 complete.** Blacksmith reroll/forge transactions, exact fees and targeting, permanent item locks, risk confirmations and stable item selection are implemented. Seven focused suites passed 753 checks across isolated B/C runs, with final source hashes verified and revised layouts inspected at both supported sizes. Evidence and known engine diagnostics are recorded in the [M5 tracker](Phase_7_M5_Task_Tracker.md#t3--blacksmith-complete-2026-11-30). M5 is 3 of 7 tasks complete; T4 Cathedral rituals is next, not started.

2026-12-01 — **Gear drag-and-drop follow-up complete.** Equipment/backpack moves, glowing snapped targets, direct Forge placement, guarded Shop sale drops and a Cathedral offering preview are implemented, with click/right-click/keyboard alternatives retained. Four isolated suites passed 496 checks and both-size rendered review is complete; final source hashes match. The [M5 tracker](Phase_7_M5_Task_Tracker.md#gear-drag-and-drop--2026-12-01) records evidence and diagnostic limits. M5 remains 3 of 7 tasks complete; T4 owns Cathedral rituals.

2026-12-01 - **Drag presentation refinement complete.** Rarity-framed cursor-centered dragging, the external gray Shop sale slot, and a fixed centered action-first Forge are delivered. Drag-out clears only Forge selection; prices are hidden on Modify/Forge buttons and retained in confirmation. Five isolated suites passed 650 checks with both-size visual review and matching final source hashes. See the [M5 tracker](Phase_7_M5_Task_Tracker.md#drag-presentation-refinement-verification). M5 remains 3 of 7 complete.

2026-12-01 - **Forge service drawers complete.** User schematics now drive a fixed main panel with a right sliding Modify/Forge drawer. Empty drawers open with disabled transactions; Modify shows live stats, locked reroll targeting and a dice/current-price pill; Forge retains its permanent lock and confirmed weighted targeting. Three isolated suites passed 524 checks, with a final Forge-only rerun after compact row padding and both-size rendered review. See the [M5 tracker](Phase_7_M5_Task_Tracker.md#forge-service-drawers---2026-12-01). M5 remains 3 of 7 complete.

2026-12-01 - **Service slot and confirmation polish complete.** Gear appears only in the active Forge or Cathedral service slot while staged. Forge art, drawer toggles, rarity-price pill and confirmation copy are updated. Three focused suites passed 550 checks across isolated runs A and C, with both-size rendered review. See the [M5 tracker](Phase_7_M5_Task_Tracker.md#service-slot-and-confirmation-polish).

2026-12-01 - **Fixed backpack positions complete.** Gear can move or swap between unlocked slots and exact placement survives Resume. Six isolated suites passed 934 checks. See the [M5 tracker](Phase_7_M5_Task_Tracker.md#fixed-backpack-positions).

2026-12-02 — **M5-T4 complete.** Cathedral rituals use the approved tables and commit the offering, tithe, and outcome together. Transformed gear preserves its Temper and Imbue history. Exact overflow rewards survive Resume, with individual claim and decline controls. Four suites passed 947 isolated checks and both supported UI sizes were reviewed. M5 is 4 of 7 complete. [T4 evidence](Phase_7_M5_Task_Tracker.md#t4-cathedral-rituals-and-item-rewards)

2026-12-03 — **M5-T5 and T6 complete.** Cathedral rewards are collected from the altar. Blessings apply to the run, retain independent attempt counters, and show in the player buff area. Legendary inheritance and bounded extra retriggers are active. Four isolated suites passed 879 checks, with rendered review at both supported sizes. M5 is 6 of 7 tasks complete. [Cathedral verification](Phase_7_M5_Task_Tracker.md#t5-and-t6-cathedral-collection-and-active-blessings)

2026-12-03 — **M5 closed.** T7 verified a connected Forge and Cathedral journey through Save & Quit, Resume, and blessed combat. Seven isolated suites passed 1,318 checks, and both service layouts were reviewed at 1280×720 and 960×540. M6 Mountain Road and victory is next. [T7 evidence](Phase_7_M5_Task_Tracker.md#t7-integrated-verification-and-closeout)

2026-12-03 — **M6 task planning prepared.** Created the user-requested [M6 task tracker](Phase_7_M6_Task_Tracker.md) with 11 tasks, completion checkpoints, dependencies and focused verification requirements. Implementation remains not started; T1 audit/reconciliation is next when requested. The tracker flags superseded C30 resume wording, M6 save compatibility, roster mapping and asset coverage for the audit. No production changes or engine checks.


2026-12-03 — **M6-T1 audit recorded.** Inspected focused route, state/save, ending, combat/build/Practice and asset entry points. Reconciled obsolete C30 Resume wording, specified compatible M5 preservation and mountain event ordering, and documented exact gaps/test boundaries. Roster-cycle semantics and Hermit penalty placement await user input. T1 remains In progress; production implementation and engine validation have not started. [T1 audit](Phase_7_M6_Task_Tracker.md#m6-t1-audit--2026-12-03)

2026-12-03 — **M6-T1 complete.** User accepted offered roster cycles and post-defense Hermit reduction. The audit and plan now record exact mapping, compatible M5 preservation, C30 final-reward boundaries, event ordering, asset dependencies and focused checks. M6 is 1 of 11 tasks complete; T2 is next, unstarted. Documentation-only verification; no production changes or player-save access. [T1 audit](Phase_7_M6_Task_Tracker.md#m6-t1-audit--2026-12-03)


2026-12-03 — **M6-T2 complete.** Delivered validated mountain checkpoints/receipts, exact finale-choice identities, failed-round resource accounting and compatible M5-to-M6 suspension handling without a reset. Eight suites passed 883 checks across 11 isolated engine executions; final source correspondence verified. Road and authored combat remain for later tasks. M6 is 2 of 11 tasks complete; T3 is next. [T2 evidence](Phase_7_M6_Task_Tracker.md#m6-t2-state-and-persistence-foundation--complete-2026-12-03)


2026-12-03 — **M6-T3 complete:** Road inspection and the authored lower mountain are playable through Yeti, with guarded branch/retreat flow, early victory, exactly-once resources and consuming Resume. Accepted 1,089 checks across ten isolated engine executions and rendered inspection at both supported sizes. Supplied mountain art remains a T10 integration dependency; current neutral nameplates and reused environment are documented in the [M6 tracker](Phase_7_M6_Task_Tracker.md#m6-t3-route-and-lower-mountain--complete-2026-12-03). T4 is next; M6 user acceptance remains pending.


2026-12-04 — **M6 supplied Road sprites integrated:** all nine originals copied unchanged and registered with runtime horizontal flipping, individual scale and floor anchors. Passed 151 focused visual checks plus 56 existing floor-regression checks; inspected all nine at both supported sizes. Upper gameplay remains unimplemented and T4 remains next. [M6 integration record](Phase_7_M6_Task_Tracker.md#supplied-road-sprites-integrated--2026-12-04).

2026-12-04 — **M6-T4 complete:** Hermit and Pumacorn → Harpee now support their authored two-round mechanics, legal preparation, exact retry/Resume, live mechanic feedback and boss cleanup. Accepted 1,517 checks across 13 selected isolated engine executions and inspected both supported window sizes, including corrected restored-result layout. The [M6 tracker](Phase_7_M6_Task_Tracker.md#m6-t4-upper-mountain-bosses--complete-2026-12-04) records evidence and limitations. T5 is next; M6 user acceptance remains pending.

2026-12-04 — **Town Road visual prototype delivered for review:** the town menu fades into a pan/zoom toward the existing mountain, with eight image-anchored markers, curved trails, cryptic selection details and reversible Back/Escape navigation. Accepted 202 isolated checks and both-size rendered inspection. The active-ascent map is unchanged; this is partial T10 presentation work, not T10 completion. T5 remains the next gameplay task. Details are in the [M6 tracker](Phase_7_M6_Task_Tracker.md#town-road-zoom-prototype--2026-12-04).

2026-12-04 — **Scenic Road navigation revised:** centered the map, replaced numbers with place-labeled dots and enemy/clue hover tooltips, removed the side panel, and added explicit Accept/Leave actions in town and during the ascent. First-node confirmation atomically enters combat; paid Leave warns and spends one life with existing withdrawal coverage. Accepted 575 isolated checks and both-size rendered inspection. Details are in the [M6 tracker](Phase_7_M6_Task_Tracker.md#scenic-road-selection-and-departure-revision--2026-12-04). T5 remains next; T10 remains partially implemented.


2026-12-04 — **M6-T6 complete:** activated all nine finale effects, source-specific Mirror suppression and skill normalization, correct carryover/retry/cleanup, and functional effect/healing feedback. Accepted 1,968 counted checks plus event-log regression across 18 isolated executions, with both-size rendered inspection. The [T6 record](Phase_7_M6_Task_Tracker.md#m6-t6-finale-effects--complete-2026-12-04) documents evidence, compatibility and remaining presentation/balance boundaries. T7 is next; T10 custom icon/presentation work and full M6 acceptance remain pending.


2026-12-04 — **M6-T7 complete.** First and repeat conquest have dedicated resumable victory screens. Return to town preserves the active Adventure and its reserved contract. Later defeat reports first conquest. Verified 562 isolated checks and inspected both windows. See the [T7 record](Phase_7_M6_Task_Tracker.md#m6-t7-conquest-and-repeat-ascents). T8 is next.


2026-12-04 — **M6-T8 complete.** Contract boards cycle through the offered roster and continue through Contract 30. The final win closes expeditions and enables in-session reward settlement before the completed Adventure summary. Passed 447 accepted checks including compatibility and conquest regressions, with both ending variants inspected. [T8 record](Phase_7_M6_Task_Tracker.md#m6-t8-contract-continuation-and-the-c30-ending). T9 is next.


2026-12-04 — **M6-T9 complete.** Standalone Practice offers the authored Road roster, full finale and direct Dragon drills, with native round effects and isolated setup. Verified both supported windows and Adventure save isolation. [T9 record](Phase_7_M6_Task_Tracker.md#m6-t9-authored-mountain-road-encounters-in-practice). T10 is next.

2026-12-10 — **M6-T10 complete.** Verified Mountain Road and ending presentation, including keyboard tooltips, both supported layouts, finale audio and both C30 ending variants. T11 is next. [T10 closeout](Phase_7_M6_Task_Tracker.md#m6-t10-presentation-closeout--2026-12-10).

2026-12-10 — **M6-T11 verification passed.** Verified both Road routes, loss/retry/withdrawal, connected Save & Quit and Resume, conquest reward, Continue and Retire, and the Contract 30 ending variants. Both the connected suite and fresh-process regressions used isolated profiles with the Road playtest aids disabled. The evidence was ready for user review. [T11 evidence](Phase_7_M6_Task_Tracker.md#m6-t11-connected-verification--2026-12-10).


2026-12-10 — **M6 accepted and complete.** Restored the standard Adventure start and removed direct Frozen Summit entry and its test rewards. Finale offerings use the ordinary eligible draw. The user accepted the milestone. [M6 acceptance record](Phase_7_M6_Task_Tracker.md#m6-acceptance-and-standard-adventure-start--2026-12-10).

2026-12-10 — **M7 contract map interface update added at the user's request.** Apply the Mountain Road map aesthetic to generated contracts before balancing. The economy audit moves to M8 and the integrated playtest and final acceptance move to M9. M7 is next and remains not started. [M7 scope](Phase_7_Project_Plan.md#m7-contract-map-interface-update)

2026-12-11 — **M7 accepted and complete.** The user approved T6 after 1,236 passing verification checks across the connected journey and focused regressions. M8 opened with audit planning. [M7 task tracker](Phase_7_M7_Task_Tracker.md)

2026-12-11 — **M8-T2 complete.** Captured and measured the unchanged game, including 96 main journeys, 24 separate audit journeys and earned-checkpoint diagnostics. Source correspondence, accounting, repeatability and scoped checks pass; diagnostic limitations are retained. T3 talent/build-power attribution is next. No gameplay tuning or real-profile access. See the [M8 closeout evidence](Phase_7_M8_Task_Tracker.md#t2-measurement-closeout--complete-2026-12-11).

2026-12-11 — **M8-T3 accepted and complete.** Use measured power ranges as benchmarks with matched-budget comparisons across several matchups. Opened T4 for reward timing and income tuning. [T4 execution steps](Phase_7_M8_Task_Tracker.md#t4-execution-steps).

2026-12-11 — **M8-T4 ready for review.** Delivered the fight-time reward rule and verified exact claims and Resume. Measured a separate trial for victory Gold Find, overkill and advancement incentives. [Review evidence](../project/reports/p7_m8_t4_review/income_review.md).

2026-12-11 — **M8-T4 accepted and complete.** Adopted the tested victory income curve and verified live results against the trial. Opened T5 on the adopted wallets. [T5 steps](Phase_7_M8_Task_Tracker.md#t5-execution-steps).

2026-12-11 — **M8-T5 ready for review.** Tested source-specific Legendary and Unique opportunities, the tapered Magic Find curve, and the paid Shop path under the adopted income. Five trial journeys reached C10 and wore Master/Epic gear in 31 of 35 slots. The odds remain staged in isolated copies for review. [T5 evidence](Phase_7_M8_Task_Tracker.md#t5-execution-steps).

2026-12-12 — **M8-T5 accepted and complete.** Adopted the trial loot and Magic Find odds. Live controlled loot and potion data matched the accepted trial. Paid rerolls, stock persistence, Cathedral and conquest passed focused verification. Opened T6 on the adopted income and loot curves. [T6 execution steps](Phase_7_M8_Task_Tracker.md#t6-execution-steps).

2026-12-12 — **M8-T6 ready for pricing review.** Delivered the free first Dojo respec and saved paid fee progression. Tested staged prices against earned wallets, including a narrower candidate that matched all six control progression outcomes. [T6 execution steps](Phase_7_M8_Task_Tracker.md#t6-execution-steps).

2026-12-12 — **M8-T6 accepted and complete.** Adopted the narrower price curve. Live spending matched the trial, and old reroll quotes reprice on Resume with exact stock and counts preserved. T7 is ready to start on the adopted economy. [T7 execution steps](Phase_7_M8_Task_Tracker.md#t7-execution-steps).

2026-12-12 — **M8-T7 ready for review.** Measured the contract curve, tested the C10 step and late matchup pressure, and verified an earned C18-to-C30 clear with the refined trial. The candidate remains staged for review. [T7 results](Phase_7_M8_Task_Tracker.md#t7-execution-steps).

2026-12-12 — **M8-T7 accepted and complete.** Adopted the refined contract curve and verified the live generator against the selected trial. T8 is ready to start with the observed Tavern and C1 stalls. [T8 execution steps](Phase_7_M8_Task_Tracker.md#t8-execution-steps).

2026-12-12 — **M8-T8 ready for review.** Compared early agency and recovery across all four primaries on matched and fresh seeds. Trial changes improved Tavern and C1 completion. The rendered Tavern-to-C3 path passed at both supported sizes. [T8 results](Phase_7_M8_Task_Tracker.md#t8-execution-steps).

2026-12-12 — **M8-T8 accepted and complete.** Adopted the Tavern timers, narrow C1 Block cap and early preparation hints. Live replays matched the selected trial across 281 fights, and the rendered journey and map checks passed. T9 is ready to start. [T9 execution steps](Phase_7_M8_Task_Tracker.md#t9-execution-steps).

2026-12-12 — **M8-T9 ready for review.** Compared earned Road progression, route choices, and boss mechanics. Trial A improved conquest from 4 to 22 in 98 paired ascents. Review late clear margins and the unresolved Shadow-primary conquest before integration. [T9 execution and review](Phase_7_M8_Task_Tracker.md#t9-execution-steps).

2026-12-14 — **M8-T9 accepted and complete.** The user closed Road balancing after adopting the boss profiles and verifying the final Armor changes. T10 is next and will test the adopted package in full journeys, including the remaining Shadow-primary conquest coverage. [M8 task tracker](Phase_7_M8_Task_Tracker.md#t9-execution-steps)

2026-12-14 — **M8-T10 ready for review.** The integrated panel completed 36 case records on the adopted package. Road wins were demonstrated for Bladedancer after eight contracts, Assassin after 15, and Thief after 18. An earned C15 Shadow/Assassin reached the final Dragon and lost. A planner-assisted late replay cleared C30 with one life. T11 follows package review. [Integrated review](../project/reports/p7_m8_t10_frozen/review.md)

2026-12-14 — **M8-T10 accepted and complete.** The user closed the integrated balance review. The live package, including the adopted Thief, Shadow, and finale offering changes, is selected for T11 verification. Shadow conquest without Thief remains unverified. [T11 verification steps](Phase_7_M8_Task_Tracker.md#t11-execution-steps).

2026-12-14 — **M8-T11 scope confirmed.** The user fixed the accepted balance and removed new balance testing from T11. The remaining release work is save retirement, Save & Quit/Resume, and focused functional checks. [T11 execution steps](Phase_7_M8_Task_Tracker.md#t11-execution-steps).

2026-12-14 — **M8-T11 complete.** The one-time pre-M8 save retirement and post-update Save & Quit/Resume passed isolated verification. The accepted combat and economy balance carries into T12 review. [Release verification](../project/reports/p7_m8_t11_functional/t11_verification.json).

2026-12-14 — **M8-T12 in review.** Presented the accepted balance outcomes against the T1 targets. Final user acceptance and recording the M9 playtest gaps are the remaining closeout actions. [T12 closeout review](Phase_7_M8_Task_Tracker.md#t12-closeout-review).

2026-12-14 — **M8-T12 and M8 accepted and complete.** The user approved the closeout on the adopted balance and verified release save behavior. The remaining Shadow, Thief, and early relic observations are recorded for M9 playtesting. [M8 closeout and handoff](Phase_7_M8_Task_Tracker.md#m9-playtest-handoff).

2026-12-14 — **M9 playtest polish implemented.** Added inset toolbar toggles and made the Monster Manual available across screens. Moved the combat log to the toolbar, added first-fight attention, and centered the shorter log. Standardized affirmative action order, added the contract departure opt-out, simplified talent points and combat actions, and replaced the two status prompts with existing visual cues. Tavern, contract, Dojo and isolation checks passed at the supported window sizes. Standalone Practice also passed its focused Road drills. M9 remains open for further playtest feedback and acceptance. [Polish verification](../project/reports/p7_m9_polish_visual_d/summary.json) · [Practice check](../project/reports/p7_m9_polish_visual_c/p7_m6_t9_practice_test.log).

2026-12-14 — **M9 Noob Inn entry fix.** The two new toolbar and Flee textures could prevent scene compilation when their generated imports were missing. Both load their source PNGs when needed, and Practice and Dojo preload the animation helper directly. The rendered Shadow path reached first-fight preparation with both generated textures and the cached animation class omitted. [Shadow replay](../project/reports/p7_m9_shadow_inn_stale_imports/shadow_final.log).

2026-12-14 — **M9 combat controls and toolbar polish.** Fight and Flee now share a compact 118×40 layout with consistent padding across button states. The toolbar begins with Talents, Combat Log, Map, and Monster Manual. The Manual fits its checklist and scrolls when the available height is smaller. Both rendered combat suites passed at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_compact_toolbar/summary.json).

2026-12-14 — **M9 Combat Log polish.** The toolbar toggles the shorter log, which uses content-sized summary pills with larger text. Damage Breakdown, Event Log, and Run Log scroll when their contents exceed the viewport. The isolated Adventure and Dojo suites passed, with rendered checks at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_compact_combat_log/summary.json).

2026-12-14 — **M9 Manual unlock and relic layout.** Settings is the only available entry-screen menu action. The Monster Manual unlocks and glows when Ghit presents the first three contracts, and opening it clears the cue for the Adventure in the current session. Blood Ruby and Eagle Feather appear above the other owned relics at the bottom left. Three isolated suites passed, including the full seven-relic combat layout and unlock at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_manual_and_relic_rows/summary.json).

2026-12-14 — **M9 Ponesville destination map.** Replaced the town menu with seven labeled points of interest placed on the supplied artwork. The camera zooms toward a selected location before fading to it. Leave crossfades back while zooming out, and Reduced Motion switches directly between destinations. Rendered checks verified the introduction handoff, round-trip camera motion, and keyboard navigation at 1280×720 and 960×540. Mountain Road entry and the Alchemist relic layout also passed their focused suites. [Map and input verification](../project/reports/p7_m9_ponesville_map_final/summary.json) · [Road and relic verification](../project/reports/p7_m9_ponesville_map/summary.json).

2026-12-14 — **M9 Ponesville marker refinement.** Repositioned all seven destinations to match the revised placement schematic. Available markers stay red until hovered with the pointer. Keyboard focus still activates destinations and leaves the resting color intact. Rendered checks passed at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_town_marker_revision/summary.json).

2026-12-14 — **M9 Mountain Road hover copy.** Updated Boarceratops, Gormac, Ezmerelda, Yeti Chieftain and the Mysterious Hermit with the requested flavor text. The summit tooltip shows The White Dragon and eleven question marks. All eight tooltips passed checks in the town preview and active ascent. [Verification](../project/reports/p7_m9_road_hover_copy/summary.json).

2026-12-14 — **M9 Tavern door transition and Flee pictogram.** Enter at the Noob Inn clears the exterior story and zooms to the front door before crossfading into the first opponent story. Flee uses a simple ivory running-person pictogram. Town travel and fullscreen combat checks passed at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_tavern_and_flee_pictogram/summary.json).

2026-12-14 — **M9 Flee icon refinement.** The Flee pictogram is black with three trailing speed lines. Fullscreen combat passed with the new icon at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_flee_speed_lines/summary.json).

2026-12-14 — **M9 contract map action order.** Active contract maps and read-only inspection place Fight on the left and Abandon on the right. Rendered checks passed at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_contract_action_order/summary.json).

2026-12-15 — **M9 Combat Log and Monster Manual copy.** Ordinary Poison ticks omit the depletion note, and completed Monster Manual entries use their X as the completion marker. Focused Poison checks passed, and the rendered Manual passed at 1280×720 and 960×540. The inherited Phase 6 resolver signature checks reported five historical fixture mismatches. [Poison check](../project/reports/p7_m9_poison_manual_copy/focused_poison.log) · [Rendered Manual check](../project/reports/p7_m9_poison_manual_copy/p7_combat_flow_polish_test.log).

2026-12-15 — **M9 tithe relics and service tuning.** Potions & Curios sells The Seraphimiun for 110g and its upgrade The Necronomicon for 220g. They halve or quarter the selected tithe, rounding down. Bag of Holding costs 150g. Temper charges half the previous fee at each reroll count, and new Imbues double the beneficial bonus range. Blacksmith and Cathedral transaction and Resume checks passed, including legacy relic stock. Rendered Alchemist and combat relic layout checks passed at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_tithe_relics_services_b/summary.json).

2026-12-15 — **M9 Practice toolbar.** Standalone Practice uses the persistent toolbar. Settings and Abandon Run are available on entry, and Combat Log enables after a fight. Abandon Run returns to Title and preserves the Practice setup and parked Adventure. Rendered entry, Settings over the local talent picker, exit, and setup recovery checks passed. The talent panel stays below the toolbar. [Verification](../project/reports/p7_m9_practice_shared_toolbar_final/summary.json).

2026-12-15 — **M9 Practice Room redesign.** Practice uses a full-screen combat field, Adventure-sized controls, local character and equipment drawers, and the shared Talents button. The top Target drawer contains encounter, target and fight setup. The list ends with the Yeti Chieftain, with fixed enemy settings for authored encounters. Older setups with later encounters fall back to the Configurable Target. Rendered Practice checks passed at 1280×720 and 960×540. Practice talent fit, Dojo Training and Adventure fullscreen combat also passed. [Verification](../project/reports/p7_m9_practice_redesign/summary.json).

2026-12-15 — **M9 Practice drawer polish.** Inventory centers vertically and provides an editable gold stash pill. Character Stats provides a current/total lives editor. The narrow Target drawer stacks its panels, omits the manual save control and names the configurable encounter Training Dummy. Encounter backgrounds crossfade. Rendered checks covered both supported sizes, counter round-trips, legacy missing-life migration and preservation of unreadable setups. Dojo Training also passed. The legacy Adventure lives suite still expects the retired automatic Adventure save behavior. [Practice verification](../project/reports/p7_m9_practice_drawer_final/summary.json) · [Dojo verification](../project/reports/p7_m9_practice_pill_editors/p7_m3_t4_training_test.log).

2026-12-15 — **M9 enemy HUD spacing and inactive indicators.** Standard mechanics and status counters below the health bar remain visible and use grayscale when inactive. Active mechanics keep their color and tooltips. Layout spacing separates mechanic and status rows as well as stacked counters in Adventure, Practice, and Dojo. Rendered checks covered 1280×720 and 960×540. [Adventure, Practice and Dojo checks](../project/reports/p7_m9_enemy_hud_icons/summary.json) · [Potion and Cleanse playback checks](../project/reports/p7_m9_hud_potion_playback/summary.json).

2026-12-15 — **M9 playback and HP alignment.** Full-screen Adventure, Practice and Dojo share the compact Tavern playback button styling. The four buttons center as a group with the caption to their left. The enemy stats row grows left as HP text lengthens, keeping Armor and Resistance aligned at the right edge of the health bar. Rendered checks passed at 1280×720 and 960×540. [Adventure and Practice](../project/reports/p7_m9_playback_alignment_final/summary.json) · [Dojo](../project/reports/p7_m9_dojo_playback_alignment/summary.json).

2026-12-15 — **M9 Practice inventory fix.** Clicking outside the gear editor faded it to zero opacity, which carried over when the next slot reopened it. Opening a slot now restores the editor's visibility and input state. Rendered checks at 1280×720 and 960×540 reopened the dismissed editor on a different slot, changed the equipped helm through its rarity picker, and closed it with Done. [Verification](../project/reports/p7_m9_practice_gear_reopen_fixed/summary.json).

2026-12-15 — **M9 contract map design accepted.** The user approved the opening fight, expanded layout pool, variable elite placements, and varied branch archetypes. Gear reward review precedes implementation. [Approved design](Phase_7_Project_Plan.md#contract-map-expansion).

2026-12-15 — **M9 expanded contracts and gear rewards implemented.** Newly generated contracts open with a normal fight and draw from twelve layouts. Eligible elite positions and branch archetypes vary by seed. Captain, Elite, and Boss rarity rolls appear in the map tip and are stored with the offer. Each of their two choices draws independently from the full slot pool. Normal enemies retain one shared slot. The layout, encounter tip, departure, connected reward claim, and Save & Quit/Resume checks passed at the supported window sizes. [Verification](../project/reports/p7_m9_contract_maps_and_rewards_final/summary.json).

2026-12-15 — **M9 Flee icon spacing.** Centered the runner and label together with the compact combat-button gap. The combat UI suite verified the equal-sized Fight and Flee pair at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_flee_compact_icon_final/summary.json).

2026-12-15 — **M9 shared gear rarity ladder implemented.** The Shop and generated gear rewards use the branching ladder, including a 1% base Legendary upgrade from Unique or Chaos. Existing starting rarity weights and the direct Shop Legendary ticket remain in effect. Catalog Legendary upgrades preserve their upgrade history through saves and retain their previous tier when the eligible catalog is exhausted. [Focused checks](../project/reports/p7_m9_legendary_ladder_final/summary.json) · [Deterministic ladder and weight checks](../project/reports/p7_m9_legendary_ladder/rarity_ladder_rng.log).

2026-12-15 — **M9 Ponesville landmark signs.** The seven destinations use compact wooden signs with individual icons and pointers above the landmarks. Ascend the Peak uses a larger gold-pennant sign. The isolated visual check covered layout, click targets, focus, hover, Peak availability, zoom transitions, and Reduced Motion at both supported sizes. [Verification](../project/reports/p7_m9_town_landmark_signs/summary.json).

2026-12-15 — **M9 Monster Manual backdrop.** The Monster Manual shares the Combat Log's full-viewport dimming behind the toolbar. Rendered checks verified backdrop parity and toolbar dismissal at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_manual_full_backdrop/summary.json).

2026-12-15 — **M9 Retry presentation.** Removed sequence advice and routine Retry status text. A generated contract retry restores the Rogue to its idle preparation pose in the current room. Fifty-nine rendered checks covered the actual Fight, Skip and Retry buttons in the Tavern and generated contracts at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_retry_presentation/retry_verified.json).

2026-12-15 — **M9 Town sign startup fix.** A missing generated icon texture could interrupt town initialization. The signs use the shared runtime texture loader with a source-image fallback. A disposable project with the generated texture removed passed 173 checks across both supported sizes, including Save & Quit and Resume into Ponesville. [Verification](../project/reports/p7_m9_town_signs_resume_verified/summary.json).

2026-12-15 — **M9 Ponesville opening close-up.** The new Adventure story opens over the Ponesville sign. Proceed fades the story, pulls back to the full town, and reveals the seven destination signs. Reduced Motion cuts directly to the map. The isolated visual check passed 192 assertions at 1280×720 and 960×540 with the cached sign atlas removed. [Verification](../project/reports/p7_m9_ponesville_opening_zoom/summary.json).

2026-12-15 — **M9 candidate verification.** Captured 3,833 working files. The connected progression, C30 endings, services, active-contract Resume, all seven suspension process checks, and the isolated Windows export startup passed. The connected fixture uses controlled wins for part of the journey. Current earned replays ran without harness errors but did not produce a conquest. The review recommends keeping that balance coverage open and records the inherited Windows product name. Phase acceptance is pending. [Closeout evidence and balance recommendations](../project/reports/p7_m9_closeout_candidate/review.md).

2026-12-15 — **M9 reward helmet palette.** Epic, Chaos, and Unique reward helmets match the rarity text on contract cards, in map tips, and in the victory summary. The shared palette and map tooltip behavior passed at 1280×720 and 960×540. [Badge verification](../project/reports/p7_m9_reward_helm_palette/victory_palette_verified.json) · [Tooltip checks](../project/reports/p7_m9_reward_helm_palette/p7_m7_t3_encounter_tip_test.log).

2026-12-15 — **M9 contract inspection footer.** Removed the routine caption below Fight and Abandon when opening the map to inspect an active contract. Rendered checks verified the footer at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_route_inspection_footer/summary.json).

2026-12-15 — **M9 earned Bladedancer and Shadow playthroughs.** Sixteen fresh starts compared two preparation policies on four shared seeds without Forge or Cathedral services. Neither ordinary policy reached C10. Optimized Bladedancer and Shadow each reached C10 in two starts. Bladedancer reached C15 twice and conquered both Road routes on each of its two successful departure checkpoints. Shadow stopped at Boarceratops on both C10 starts. One Bladedancer fight in C10 rejected a legal rotation with an effect timeline error. The study preserved the failure and replayed the same seed with an uncommitted fallback rotation. [Study results and per-run evidence](../project/reports/p7_m9_primary_road_playthroughs/review.md).

2026-12-16 — **M9 Cursed reward progression.** Removed the separate 2% Cursed-to-Unique roll from Elite and Boss rewards. The regular Cursed ladder through Chaos to Legendary applies in the Shop and generated rewards. The Elite premium roll remains a separate source. [Verification](../project/reports/p7_m9_cursed_reward_ladder/summary.json).

2026-12-16 — **M9 Legendary effects and Lucky Coin offering.** Updated Death's Door wording and set Golden Greeves to ten times the capped overkill bonus. The Cathedral guarantees the Mysterious Lucky Coin in a dedicated no-gold exchange for the Lucky Coin. Removed the destruction unlock and excluded the coin from regular reward pools. Rendered checks and the native transaction suite verified the altar, both return locations, pending Resume, and overkill payouts. [Verification](../project/reports/p7_m9_legendary_coin_exchange/final_verified.json).

2026-12-16 — **M9 defense readouts.** Interrupt displays the current streak and the number of disabled casts. Armor and Resistance report current mitigation to one decimal place, with negative Armor reporting the damage increase. Adventure and Practice Room passed rendered checks at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_defense_tooltips/summary.json).

2026-12-16 — **M9 Lucky Coin tithe interface.** Restored the standard Tribute, Payoff, and Bribe choices and costs. Every tithe returns the Mysterious Lucky Coin. The Cathedral suite passed 308 checks, including each tithe, both return locations, and pending Resume. [Verification](../project/reports/p7_m9_lucky_coin_standard_tithes/summary.json).

2026-12-16 — **M9 hidden Cathedral offerings.** Three consecutive Basic daggers in one visit award Bandit Blade. An all-negative Chaos Charm at the highest tithe awards The Signet of the Old Kings. The Cathedral suite passed 383 checks, including streak resets and exact reward collection through Resume. [Verification](../project/reports/p7_m9_cathedral_hidden_offerings_c/summary.json).

2026-12-16 — **M9 three-row enemy defense HUD.** Adventure, Dojo, and Practice group defenses, control mechanics, and debuffs in the same order. Adventure and Practice passed rendered checks at 1280×720 and 960×540. Dojo and live Cleanse progress also passed. [Verification](../project/reports/p7_m9_defense_rows/summary.json).

2026-12-16 — **M9 Practice Target drawer polish.** Sized the Target button to its label and removed the drawer footer. Autosave errors are accessible from the button tooltip. Rendered checks passed at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_practice_target_trim/summary.json).

2026-12-16 — **M9 compact Interrupt counter.** Removed spaces around the separator in `x/3:y`. Rendered checks verified the format in Adventure and Practice Room at 1280×720 and 960×540. [Verification](../project/reports/p7_m9_interrupt_compact/summary.json).

2026-12-16 — **M9 Character Sheet click.** Removed the hidden diagnostic popup from ordinary clicks on the shared stat readout. Verified Town and combat clicks and preserved scrolling in the fullscreen suite. The broader drawer suite also failed its Shop auto-open assertion on the baseline build. [Focused verification](../project/reports/p7_m9_character_sheet_fullscreen/summary.json) · [Shop baseline](../project/reports/p7_m9_character_sheet_click/baseline_shop.log).

2026-12-16 — **M9 Bladedancer tooltip and Shadow DPS trial.** Removed the parenthetical from the primary Bladedancer bonus. An isolated trial compared the proposed Shadow intrinsic and per-point bonus with live values on 60-second zero-defense dummy fights using only a Crude Dagger. The best rotations on paired holdouts averaged 31.85 → 34.37 at 3/0, 188.99 → 197.01 at 15/0, and 830.98 → 1,028.54 at 35/0. [Benchmarks and best rotations](../project/reports/p7_m9_shadow_intrinsic_trial/final_summary.json).

2026-12-16 — **M9 Beguiling Presence Cleanse trial.** The isolated Shadow trial added Cleanse protection for the full buff duration, including casts that consume zero Decay. All 600 matched 60-second dummy results reproduced the previous trial exactly. A separate target verified protection at zero Decay and Cleanse resuming after expiry. [DPS rerun](../project/reports/p7_m9_shadow_beguiling_trial/summary.json) · [Cleanse probe](../project/reports/p7_m9_shadow_beguiling_trial/15_buff.log).

2026-12-16 — **M9 live Shadow buffs.** Promoted the 100% crit-to-Poison intrinsic, +1 base physical damage per primary point, and full-duration Beguiling Presence Cleanse protection with or without Decay fuel. The live resolver matched all 300 approved trial DPS samples. Shadow combat, tooltips, and Cleanse playback passed 161 focused checks. [Verification](../project/reports/p7_m9_live_shadow_buffs_final/summary.json) · [DPS parity](../project/reports/p7_m9_live_shadow_dps/summary.json).

2026-12-16 — **M9 Shadow win-rate rerun.** Replayed the four matched seeds and two preparation policies for both primaries with the live buffs and a same-build control. The controls reproduced the original aggregate results. Optimized Shadow improved from 2/4 to 3/4 starts completing C10 and from 0/4 to 1/4 completing C15. Shadow reached the second finale round in one route attempt and recorded no conquests. Optimized Bladedancer still had two conquering starts, with its C15 Road route clears increasing from 2/4 to 4/4. All 32 journeys completed. [Comparison and per-run evidence](../project/reports/p7_m9_shadow_winrate_rerun/review.md).

2026-12-16 — **M9 Run Log overkill.** Added Overkill % between DPS and Result, narrowed Enemy, and shortened contract names. Newly recorded fights preserve exact excess damage through Resume. Older rows estimate from saved damage and mark the estimate. Rendered checks passed at 1280×720 and 960×540, and Mountain finale history passed. [Verification](../project/reports/p7_m9_run_log_overkill/summary.json).

2026-12-16 — **M9 confirmation opt-outs follow the Adventure.** Contract departure and Blacksmith Temper remember their choices independently through Resume and show confirmations by default in a fresh Adventure. The departure opt-out leaves the Abandon Map confirmation available. Both rendered suites passed. [Contract departure verification](../project/reports/p7_m9_run_confirmation_optouts_final/p7_m7_t4_tavern_preview_test.log) · [Temper verification](../project/reports/p7_m9_run_confirmation_optouts_forge_verified/p7_m5_t3_blacksmith_ui_test.log).

2026-12-16 — **M9 Glowing Mushroom stat check.** The reported White Dragon HUD matches the accepted 2.5× HP and 0.75× Armor and Resistance multipliers. The hover copy says “increase … by 250%” and should describe 250% of normal HP. Gameplay and tooltip copy remain as reviewed. [Encounter math](../project/scripts/systems/mountain_encounter_catalog.gd#L75) · [Hover copy](../project/scripts/systems/finale_offering_catalog.gd#L55).

2026-12-16 — **M9 Shadow conquest reported and balance accepted for wider playtest.** The user reported clearing the White Dragon with Shadow after 11 completed contracts and supplied the conquest recap. The secondary specialization was not recorded. The earlier candidate passed connected progression, C30, persistence, and Windows startup. Closeout still needs verification of the current candidate and its Windows export, a disposition for known issues, and the user's acceptance of M9 and Phase 7. Thief income and early relic timing are observations for the wider playtest. [Earlier candidate verification](../project/reports/p7_m9_closeout_candidate/review.md).

2026-12-16 — **M9 Windows playtest candidate verified.** Corrected the Windows product name, Glowing Mushroom's health wording, and the C30 singular life readout. Both Road routes, conquest and continuation, the C30 ending, services, rerolled contract layouts, the confirmation opt-outs, Practice, and Run Log passed. Release compatibility and all eleven suspension and Road process phases passed with isolated profiles. The packaged executable passed a new Shadow Adventure through the Noob Inn entry and a separate Save & Quit and Resume across a restart. The extracted ZIP also passed default Windows startup. The connected test uses controlled wins for part of the journey, and the user's Shadow clear supplies live conquest evidence. [Connected run](../project/reports/p7_m9_final_candidate/p7_m6_t11_journey_test.log) · [Persistence](../project/reports/p7_m9_final_candidate/parallel_checks/summary.json) · [Windows smoke](../project/reports/p7_m9_final_candidate/windows/verification.md) · [Playtest ZIP](../project/reports/p7_m9_final_candidate/Grimstroke-Phase-7-Windows-Playtest.zip).

All 24 primary regression executions and three additional rendered suites passed. [Primary results](../project/reports/p7_m9_final_candidate/summary.json) · [Combat and Practice results](../project/reports/p7_m9_final_candidate/supplementary_ui.json) · [Shop results](../project/reports/p7_m9_final_candidate/p7_shop_story_layout_test.log).

**Remaining limitations for acceptance.** The test environment still reports a Windows certificate-store diagnostic and some audio resources retained during shutdown. The packaged launches and save checks completed successfully. The older Shop drawer assertion expects a fixed-open drawer. The current focused check passes the accepted behavior, including a usable toggle. Thief campaign income and early relic affordability remain wider-playtest observations. [Windows diagnostics](../project/reports/p7_m9_final_candidate/windows/verification.md).

2026-12-16 — **M9 and Phase 7 accepted and complete.** The user approved the verified Windows playtest build and the documented limitations. The approved ZIP is `Grimstroke-Phase-7-Windows-Playtest.zip` with SHA-256 `9b04298aea9bd27ce42324911085824d0a97b2fe45cec19882d4162279a70b77`. Thief income and early relic affordability carry into wider playtesting.

2026-12-17 — **Post-release Windows potion icon fix verified.** Potion icons now use the shared loader for imported textures. The original exported pack loaded zero of 16 icons and the hotfix pack loaded all 16. Both potion suites and Windows startup passed with isolated profiles. [Windows hotfix](https://github.com/thalverson1022/Grimstroke/releases/tag/phase-7-windows-playtest-potion-icons) · [Package check](../project/reports/p7_windows_potion_icons/fixed-pack-probe.log) · [Potion suites](../project/reports/p7_windows_potion_icons/summary.json).

2026-12-17 — **Post-release reward capacity fix verified.** Freeing a backpack slot clears the capacity warning and refreshes ready-to-claim tooltips. Reward cards resolve the original selection by item identity when another Adventure transaction has refreshed the pending choices. The regression reproduced the stale warning in the prior source and verified the exact claim on the same card after equipping gear. The connected contract and C30 suites passed, and the local Windows hotfix passed startup. [Reward regression](../project/reports/p7_reward_backpack_refresh/fixed-connected.log) · [C30 regression](../project/reports/p7_reward_backpack_refresh/p7_m6_t8_contract_test.log).

2026-12-17 — **Post-release Windows contract backdrops fixed.** Combat now loads imported biome textures through the shared scenic texture cache. The released pack fell back to the generic contract art in all six biomes. The fixed pack displays all six biomes and preserves the Tavern backdrop. The connected contract and Road suites, packed potion icons, and Windows startup passed. The Windows hotfix also includes the reward capacity fix. [Windows release](https://github.com/thalverson1022/Grimstroke/releases/tag/phase-7-windows-playtest-contract-hotfix) · [Pack check](../project/reports/p7_windows_contract_backdrops/fixed-pack.log) · [Regression suites](../project/reports/p7_windows_contract_backdrops/summary.json).
