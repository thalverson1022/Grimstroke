# Phase 7 — M7 Contract Map Interface Update

Updated: 2026-12-11.

**M7 is complete. All six tasks are complete with user approval.** M8 economic audit and integrated balance is next.

The [Phase 7 project plan](Phase_7_Project_Plan.md#m7-contract-map-interface-update) owns the design scope. The [milestone tracker](Phase_7_Milestone_Tracker.md) owns phase status and acceptance.

| Task | Status | Depends on | Completion checkpoint |
| --- | --- | --- | --- |
| **M7-T1 — Prototype the horizontal map** | Complete | M6 | Render one real branching contract over its biome artwork. Encounters run left to right with vertically spaced branches and Road-style trails. Review a dense route and long enemy labels at 1280×720 and 960×540. User approves the prototype before T2. |
| **M7-T2 — Build the reusable route view** | Complete | T1 approval | Render exact generated routes. Use special-font enemy labels colored by Normal, Captain, Elite, and Boss difficulty. Mark available, selected, cleared, and locked states independently of the name palette. |
| **M7-T3 — Add encounter overtips** | Complete | T2 | On pointer hover or keyboard focus, show the enemy name, archetype tags, and exact encounter reward icons. Locked branches are inspectable and overtips fit inside the screen. |
| **M7-T4 — Integrate the Tavern preview** | Complete | T2, T3 | Fade the contract board out, crossfade Ghit Gudd's backdrop to the selected biome, and reveal the nodes. Back and Escape reverse the transition. An eligible starting selection enables Accept and uses the existing departure confirmation. |
| **M7-T5 — Integrate the active expedition map** | Complete | T2, T3, T4 | Use the shared route view for active expedition navigation and combat inspection. Show the travelled route and remaining choices, retain Fight and Abandon rules, and restore exact progress through Resume. |
| **M7-T6 — Verify and review in game** | Complete | T4, T5 | Verify representative route shapes and biomes, both window sizes, pointer and keyboard, and a connected journey through preview, departure, combat inspection, retreat, and Resume. Check Mountain Road if shared components change. |

2026-12-10 — User approved the six-task breakdown and requested the T1 visual prototype for review.

2026-12-10 — T1 rendered and inspected at both sizes. The fixture uses a generated Haunted Forest contract (seed 1, Woven Boss Approach, nine nodes) and the existing biome artwork, special font, and reward icons. Four renders show the route and Forest Witch overtip at both sizes. The isolated check passed with redirected user data. Captures and logs are in `project/reports/p7_m7_t1_scenic`. This fixture shows the appearance of the map, selection, and overtip. Live input and Tavern integration remain scheduled for later tasks. T2 is pending user approval.

2026-12-10 — Updated T1 after user feedback. Node labels match the Road font treatment, the biome heading uses the town's window-title font, and the entry reads Start. The overtip uses the standard translucent black style. Trails excluded by the selected start use the same gray as Mountain Road. The isolated render check passed and all four captures were inspected at both sizes. Revised evidence is in `project/reports/p7_m7_t1_style_review`. T1 is awaiting review.

2026-12-10 — User approved the revised prototype. T1 is complete. T2 opened with the following implementation steps.

1. Bind one reusable view to the existing contract graph. Read stable node IDs, depth, lane, and outgoing links. Take selection and eligibility from the caller.
2. Lay out the exact graph from Start to boss. Use depth for columns and lanes for vertical spacing. Fit long labels and leave room for forks and rejoins at both supported sizes.
3. Apply the approved biome artwork, title font, node font, and difficulty colors. Use markers and trails to show available, selected, cleared, and locked states. Gray paths excluded by the current selection while retaining reachable routes through rejoins.
4. Give nodes pointer and keyboard focus and emit selection requests for eligible nodes. Provide each node's position and data to the later overtip and screen integrations.
5. Verify node and link parity, state changes, and representative route layouts in an isolated fixture. Inspect both supported sizes before closing T2.

2026-12-10 — T2 implementation ready for review. The [reusable view](../project/scripts/ui/contract_route_view.gd) renders the exact contract graph, uses the approved styles, and takes eligible, selected, cleared, and travelled nodes from its caller. It emits selection requests for eligible encounters. Locked encounters keep focus targets for T3. The isolated fixture passed 497 checks across all six generated route templates and exercised pointer and keyboard selection, locked nodes, graph parity, and travel and rejoin states. Inspected Haunted Forest (Woven Boss Approach), Graveyard (Five-Way Market), and Ruined Keep (Split Spill Rejoin) at 1280×720 and 960×540. Evidence is in `project/reports/p7_m7_t2_route_view_b`. Tavern and active expedition screens will adopt the view in T4 and T5. T3 remains pending this review.

2026-12-10 — User approved T2. T2 is complete. T3 opened with the following implementation steps.

1. Read the full enemy name, saved archetype tags, and exact reward from the encounter node. Use existing reward icon and count rules.
2. Build one compact translucent black tooltip with the enemy name, a wrap-capable tag row, and the existing gear, talent point, and gold icons where applicable.
3. Bind the same presentation to pointer hover and keyboard focus, including locked encounters. Opening a tip preserves selection and leaves departure rules intact. Dismiss stale tips when the player moves away, switches nodes, or closes the map.
4. Fit the tip inside the viewport. Check the boss at the right edge, lower branches, long names, and multi-tag encounters.
5. Verify data and input behavior in isolation and render representative tips at 1280×720 and 960×540 before Tavern integration.

2026-12-10 — T3 implementation ready for review. The route view shows one standard translucent black tip for pointer hover or keyboard focus. It uses the encounter's name, saved archetype tags, and actual reward amounts with existing icons. Locked encounters can be inspected without selection. The tip stays inside the viewport, wraps long content, and clears when leaving a node, hiding the map, or replacing the route. The isolated T3 suite passed 110 checks and the T2 route view regression passed 497. Inspected Forest Witch pointer and lower-branch keyboard captures at both supported sizes. Evidence is in `project/reports/p7_m7_t3_review_a`. T4 remains pending this review.

2026-12-10 — User approved T3. T3 is complete. T4 opened with the following implementation steps.

1. Mount the shared route view in the Tavern preview and supply the exact existing offer and eligible starting encounters. Start with no selected encounter and Accept disabled.
2. Fade out the board, crossfade Ghit Gudd's backdrop to the selected biome, then reveal the route and its Back/Accept controls. Preserve Tavern ambience and drawer layering, and use the established Reduced Motion behavior.
3. Make Back and Escape reverse the transition and return to the same offers without replaying the introduction. Dismiss open tips and guard against duplicate input during the transition.
4. Route an eligible node selection to the existing departure confirmation and guarded commit. Cancel returns to the preview. Only confirmation can leave town and enter the selected encounter. Failed or stale departures keep the player in town.
5. Verify the real Tavern flow with multiple biomes, pointer and keyboard input, both supported window sizes, Reduced Motion, and rapid input. Check that preview, Back, and Cancel preserve the offer set and Adventure state.

2026-12-10 — T4 implementation ready for review. Generated Tavern offers open the shared scenic route view. The board fades out, the backdrop crossfades, and the nodes and actions fade in, with reverse transitions for Back and Escape and immediate presentation for Reduced Motion. Accept uses the existing departure confirmation and commit. Supported authored offers retain their existing preview. The isolated Tavern journey passed 102 checks, including real pointer and keyboard input, rapid input during the fade, unchanged offers and progress during inspection, cancellation, and exact encounter entry. The T3 tip regression passed 110 checks. Inspected Cave and Haunted Forest in the Tavern at 1280×720 and 960×540. Screenshots and a GIF built from the actual capture frames are in `project/reports/p7_m7_t4_review_c`. T5 remains pending this review.

2026-12-10 — User approved T4. T4 is complete. T5 opened with the following implementation steps.

1. Mount the shared scenic view for generated active contracts in the combat map. Use it both at route decisions and when opening the map from fight preparation. Preserve the existing fades, overlay order, and authored or tutorial map paths.
2. Build the display from the active contract and expedition checkpoint. Show the travelled trail, cleared encounters, current encounter, and reachable choices. Give the current encounter and any pending route choice separate states. Gray excluded branches while preserving legitimate rejoins. Resolve supported older checkpoints from existing route and reward records when necessary.
3. Route eligible selection and Fight through the existing encounter entry. Keep Fight and Abandon disabled in inspection mode while leaving hover and keyboard tips accessible. Preserve the existing map toggle and Escape behavior.
4. Keep Abandon and Flee on their existing guarded actions. Preserve the last-contract restriction, paid withdrawal and its coverage, and the zero-life ending. Refresh the route after a clear, withdrawal, or Resume.
5. Verify a branching journey from the Tavern through encounter entry, inspection, a clear, another route decision, withdrawal, and Save & Quit and Resume. Check the exact route and checkpoint along with action guards. Inspect both supported sizes and run the relevant Tavern and Mountain Road regressions.

2026-12-10 — T5 implementation ready for review. Generated expeditions use the scenic map for active route decisions and read-only combat inspection. The travelled route, crossed-out clears, green pending choice, and blue entered encounter follow existing checkpoint and reward data. Fight and Abandon retain their guards and confirmations. The isolated branching Cave journey passed 69 checks, including a controlled victory through production receipts, actual Fight selection, hover inspection, paid Flee, exact consuming Resume, and covered Abandon. Tavern preview (102), Road departure (66), and Road selection (264) regressions passed. Inspected the partly cleared and read-only modes at 1280×720 and 960×540. Captures and logs are in `project/reports/p7_m7_t5_review_a`. T6 remains pending this review.

2026-12-10 — Follow-up from T5 review. Contract Victory now uses the map and offer-card tier icon and count for generated gear choices. The boss Victory suite passed 38 checks with both sizes inspected, the encounter-tip suite passed 110, and the current tutorial Victory UI suite passed 41. The older M2 reward test stopped at its obsolete assertion that a disk write fault must reject an ordinary combat result. Evidence is in `project/reports/p7_contract_victory_badge_a` and `project/reports/p7_boss_badge_tutorial_regression`. T5 remains awaiting review.

2026-12-10 — Contract map feedback revised. Locked encounters retain inspection tips and show no selection ring. Closed branches gray out both their trails and encounter names. The chosen trail uses Mountain Road stroke weights and stays gold through forced links up to the next fork. Route view (533), encounter tips (110), and the active expedition journey (69) passed in isolation. Inspected updated preview, active, and read-only captures. Evidence is in `project/reports/p7_contract_map_feedback`. T5 remains awaiting review.

2026-12-11 — User approved T5 after the Victory badge and route feedback follow-ups. T5 is complete. T6 opened with the following verification plan.

1. Start at Ghit Gudd's board in a disposable Adventure. Preview two different biomes and route shapes, inspect locked encounters, and use Back, Escape, and Cancel. Check that the same offers remain and that Confirm alone enters the exact selected encounter.
2. Complete one branching contract through the mounted game screens. Inspect the read-only map from fight preparation, clear an encounter, test selection at a fork, and follow the route to the boss. Compare the boss Victory gear badge with the map tip, settle rewards, and verify the return to town and refreshed board.
3. Run a separate retreat case. Flee from an entered encounter, verify the life charge and reopened choice, then Save & Quit and Resume. Compare the exact route, cleared nodes, eligibility, lives, and withdrawal coverage. Check that covered Abandon costs no second life, the final remaining offer blocks abandonment, and spending the final life shows the Adventure ending.
4. Inspect the board, fades, active map, hover tips, and read-only map at 1280×720 and 960×540. Exercise pointer and keyboard, Reduced Motion, and the map alongside drawers and overlays. Run the focused Tavern, route, reward, and Mountain Road regressions. Record the results and any use of controlled combat fixtures for M7 review.

2026-12-11 — T6 verification passed and is ready for review. The [connected fixture](../project/tests/p7_m7_t6_contract_journey_test.gd) passed 54 checks. It completed a branching Cave contract through mounted game controls, checked Inventory above the read-only map, matched the boss Victory badge to the map, claimed the exact boss item, and returned to three fresh offers with one stock refresh. A separate Graveyard run verified that the last offer blocks Abandon even with withdrawal coverage and that spending the final life ends the Adventure. Combat victories used boosted damage with the real resolver and reward flow. The fixture is evidence for the map and related transactions, not a difficulty or economy playtest.

Seven isolated regressions passed another 1,182 checks for Tavern previews, route layouts, encounter tips, the boss reward badge, active-map navigation and paid Flee through exact consuming Resume, plus Mountain Road departure and selection. Inspected Tavern fades and map modes at 1280×720 and 960×540. The first connected attempt stopped on a fixture's outdated drawer API call. The corrected connected run passed. Evidence is in `project/reports/p7_m7_t6_connected_b` and the seven passing suites in `project/reports/p7_m7_t6_review_a`. M7 remains open for user acceptance.

2026-12-11 — User accepted the connected T6 verification and approved closing M7. All six tasks are complete. M8 starts with audit planning.
