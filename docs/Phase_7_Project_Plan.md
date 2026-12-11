# Phase 7: Project Grimstroke

**Design status: M1 accepted on 2026-11-15. Use the Phase 7 milestone and task trackers for current implementation progress.**

## Goal

Turn the existing contract-based DPS game into a town-centered Adventure with meaningful ways to invest in a build, a finite mountain conquest goal, and continued contract play after victory.

The player earns resources through contracts, spends them on equipment and town services, and prepares to climb Peak Deeps and defeat the White Dragon. The mountain is available from the start but initially far too difficult. Preparation, build choices, and judgment determine when to attempt it.

**Design the new systems first; balance the economy around them afterward.** Gold rewards, prices, resale, and spending opportunities must be evaluated together once the services are defined.

This plan records the accepted M1 design and implementation stages. Approved provisional values and illustrative numerical examples are not final M7 balance specifications. The [Game Scope](Game_Scope.md) describes the implemented starting baseline; this plan describes the accepted Phase 7 scope.

## Player journey

**Explicit Save & Quit amendment, 2026-11-23 — authoritative persistence policy:** ordinary Adventure play is memory-only. Only the player choosing Save & Quit creates a resumable, unfinished Adventure snapshot and returns to Title after a successful write. Resume fully validates a detached snapshot, consumes the suspension and all recoverable generations, then publishes the restored session. Consumption failure stays at Title with a retryable suspension; gameplay must not start first. Closing the application without Save & Quit loses the active Adventure, including an Adventure previously resumed. Neither native close nor scene teardown may autosave. Failed Adventures cannot be suspended or resumed; their single New Adventure action fades to Title without saving. Starting a fresh run remains a separate title choice.

This policy supersedes earlier autosave scheduling, save-before-each-action, crash recovery of active play, and resumable-ended-summary requirements throughout this plan. “Commit” now means an atomic validated in-memory gameplay change; “save/load” means an explicit suspension/resume boundary. Keep revision/action guards, exact random outcomes, item identities, reward receipts, resource costs and legal build checks. Perform full serialization/untrusted-file validation at explicit suspension/resume, rather than on every gameplay edit. Save failure retains live progress for retry. Consume all snapshot companions before retiring the authoritative generation last so partial cleanup cannot enable duplicated play or resurrect consumed progress. Preserve Practice/settings independently. Do not automatically treat older autosaves as manual suspensions; preserve them until deliberate replacement. Recovery candidates from incomplete writes are not automatically resumable. Validate all behavior in disposable profiles, including actual process exit/relaunch.

**Combat motion follow-up, 2026-11-23:** fade both ways between combat and its map, and preserve a visible transition when leaving a contract. Keep the player's selected 1×/2×/4× playback speed across contracts within the application session. Larger captain/elite/boss art grows upward from the normal enemy's foot baseline instead of downward toward the combat buttons. Smooth Fight startup by preparing animation resources before playback and keeping resolver/save work outside the opening visual frames; preserve the durable result boundary and input guards. Keep Fight/Flee/Combat Log labels and row geometry stable during startup; acknowledge the press through their disabled state instead of swapping in a wider temporary label.

1. Choose a class and primary subclass, then arrive in town with all destinations visible and accessible. The player starts without gold.
2. Enter the Tavern and complete a lightly revised version of the existing tutorial encounters. Replace the shopping introduction with the Lucky Coin, gold, talent points, and primary-subclass gear rewards. Completing the Tavern does not refresh shop stock.
3. Meet **Ghit**, the contract giver. The Tavern becomes the recurring quest hub.
4. Inspect and accept a contract. Acceptance reserves it; the player can prepare in town before departing.
5. Preview, reserve and depart for a contract from the Tavern contract menu, or choose the Mountain Road through the Road destination.
6. Complete contracts, acquire resources, and return to town to choose how to spend them. The automatic post-contract shop is removed.
7. Earn the secondary-subclass unlock from the first completed contract. It appears in the rewards and can be claimed through Talents wherever talent editing is allowed.
8. Attempt the fixed Mountain Road, progressing through authored encounters and branching choices to the White Dragon.
9. Defeat the White Dragon to conquer Peak Deeps and see the victory screen. Continue the same run through contracts afterward. Completing C30 ends the run successfully. C30 is intended to be almost impossible and substantially harder than the White Dragon; endless progression is deferred.

## Town and expedition rules

**Talent review and feedback amendment, 2026-11-23:** opening Adventure Talents starts an allocation session. Previously confirmed ranks remain the baseline; newly spent available points can be freely added and removed within normal tree dependency/budget rules until confirmed. Closing a changed allocation opens the shared compact confirmation with “Are you happy with your choices?” and Yes/No buttons, explaining that later changes require the Dojo. No returns to editing; Yes saves the accepted allocation and closes. Unconfirmed allocations must not become permanent through background autosaves or alternate navigation. Failed confirmation remains retryable without losing the draft or committing partial changes. Ordinary bottom-right status text is removed; necessary failure feedback stays actionable. Practice remains independently editable; this does not deliver the Dojo respec service itself.

**Combat/drawer feedback amendment, 2026-11-23:** choosing contract gear should respond promptly and fly the selected item toward Inventory using the established reward presentation. Rolling/reveal status text is removed in favor of the existing slot animation. Cleanse displays its current qualifying-hit count over its threshold, starting at 0/x and resetting when Cleanse triggers, without changing combat rules. The victory dim layer extends to the viewport top underneath persistent menu controls. Raise the gear-choice group slightly while preserving its fixed position when drawers open. Smooth temporary disabled context-menu presentation after unequipping without permitting conflicting gear edits. Character drawer tooltips are hidden and stat/category type is enlarged within the supported layouts.

**Playtest presentation amendment, 2026-11-23:** contract offers and confirmation buttons must not receive an unsolicited initial highlight when opened with the pointer; deliberate keyboard navigation remains available. Leave and selected-contract map action buttons have no hover tooltips. Contract acceptance uses the compact Abandon Run confirmation style and text: “Are you ready? Once you leave you can only return to town at the cost of 1 life.” Its buttons are Accept and Cancel. Flee uses the same font/style with text: “The coward's way out. This will cost you 1 life. Are you sure you want to runaway?” Its buttons are Flee and Cancel. These replace the earlier expanded default warning copy; transaction guards, life costs, final-contract restrictions and retryable failure feedback remain unchanged. Apply consistent confirmation presentation across the existing confirmation surfaces. Contract gear choices lose their enclosing large panel, stay centered when the Inventory drawer opens, and use smaller artwork with the Shop bevel; Backpack slots share that bevel. Freshly received tutorial gear must equip on the first normal click, and first contract entry must display the player entrance/run-up animation. These are M2 follow-up corrections, not new progression features.

The town is the main interface. Its destinations are the **Tavern, Shop, Blacksmith, Alchemist, Cathedral, and Weapon Master**, with the **Road** providing Mountain Road access and the Tavern contract menu providing contract preview and departure. The exact visual layout and interaction design will be developed within this phase.

### UI design checkpoint before M2-T4

**T3A design and bounded T3B scope accepted on 2026-11-19.** The user requested full-screen town and town-location experiences because the expanding game no longer fits cleanly into windows over the combat dashboard. Establish and review screen structure and navigation before implementing the redesign or proceeding to M2-T4. This extends presentation scope without reopening the accepted gameplay rules or the completed T3 checkpoint.

T3 already separates town from combat at the screen-routing level, but its shared panel layout and the combat dashboard's map/reward/build overlays are the implemented baseline, not the final design. Retain T2 persistence and T3 transactions, stock ownership, navigation safeguards and verification. Build on those foundations rather than replacing their gameplay behavior.

**Accepted screen direction — user mockups confirmed 2026-11-16:**

- Preparation and combat share one expanded screen. Available skills and the skill sequence remain within that screen. Player buffs and enemy status/mechanic indicators belong in the combat display; remove the separate always-visible fight-setup/mechanics panel. Preserve useful explanations through indicators/tooltips and the combat log, respecting the accepted mountain discovery rules.
- Character information opens from the left and equipment/inventory from the right. These drawers slide **over** the combat area and the player toggles them open and closed; they do not shrink or reflow the combat area. Confirmed 2026-11-18: drawers remain interactive during combat playback for inspection, but combat-affecting edits are locked. Players cannot change the macro/skill sequence, swap gear or otherwise change the combat build/resources during playback. Inspection, tooltips, drawer toggles and playback controls remain usable; this does not permit fleeing or town-service access. The separately accepted Talent Trees button lock remains in force. Confirmed 2026-11-18: both drawers may remain open simultaneously, with independent open/close toggles. Detailed drawer contents remain to be agreed.
- Town uses a destination-choice menu over its own background, similar in structure to the initial subclass menu. Choosing a destination replaces the whole screen with that location's interface; the combat dashboard is not underneath it.
- Each location has an activity-specific full-screen composition. The Shop reference places character stats on the left, merchant stock in the center, and equipment/inventory on the right, with reroll and general game controls available. Confirmed 2026-11-18: equipment/inventory automatically opens on entering the Shop and is integrated into its layout because item management is central to shopping. Character stats retains its normal toggleable drawer behavior. Apply the same contextual equipment/inventory integration to other item-using locations, including the Cathedral and Blacksmith. Confirmed 2026-11-19: the integrated equipment/inventory panel stays fixed open while visiting these item-using locations; it cannot be manually collapsed. Service-specific contents/actions remain with their owning milestones.
- Mockup colors, dimensions, placeholder buttons, stock/equipment squares and the four illustrated town choices are schematic. They do not change the seven destinations, seven equipment slots, stock counts, inventory rules or milestone ownership. Preserve supplied asset identities; final artwork/layout is still implementation work.
- **Confirmed 2026-11-17:** Talents has its own full-screen interface, replacing the current screen like the Shop and other locations. It opens from the top menu bar, not from a drawer tab or window overlay. The top menu bar includes Map, Boss List, Exit and Talent Trees. Map shows the current contract map or Mountain Road, according to the active expedition. Contextual character stats/equipment access remains as agreed; a combined character/build workspace is not required. The user confirmed that existing top-bar buttons retain their current behavior; add the Talent Trees button without redesigning Map, Boss List or Exit. Updated 2026-11-20: clicking the top-menu star again returns Talents to its originating screen, preserving preparation and expedition state; remove the separate Back button. Escape follows the accepted dismissal/Back priority below. Confirmed 2026-11-18: disable the Talent Trees button during combat playback and enable it again when the result appears, subject to existing ended-run restrictions. Talent changes happen between attempts. Any integration conflict with accepted expedition commitment rules must be identified explicitly rather than silently changing existing controls.

**Accepted screen responsibilities:**

**Inventory drawer capacity presentation, 2026-11-22:** rename the shared Gear heading to Inventory and the carried-item section to Backpack. Show six backpack positions in two rows of three; the three upgrade positions have a red overlay and lock icon. Apply the same treatment to the two locked Potion Belt positions. Tooltips identify Larger Backpack (+3 slots, one purchase) and Better Potion Belt (+1 slot per level, two levels) at the Alchemist / Potions & Curios. This previews the accepted M4 upgrades; it does not grant capacity or implement purchases ahead of M4.

**Shop/Forge compact controls, 2026-11-21:** keep the Shop activity panel as small as practical around readable stock. The 2026-11-22 refinement removes top text and separate sale controls, fixes the stock grid to square items, and moves reroll to a compact button on the left using the supplied dice icon with a gold cost pill at unchanged font size. A separated three-slot potion panel sits to the right of the gear grid, using horizontal 56×56 cards (half the gear-card width). The 2026-11-22 follow-up brings forward saved random potion stock using the agreed rarity/type draws and refresh rules. Purchases and potion use remain in M4. Selling uses the Inventory right-click menus and confirmation. Show Reroll and Forge Upgrade buttons on the compact Forge interface; until M5 implements their transactions, keep them disabled with explanatory availability text/tooltips.

**Further playtest amendments, 2026-11-22:** contract preview map actions are Back then Accept, left to right; this specific Back label overrides the general Leave convention. An embarked contract map uses Abandon then Fight. Remove contract-offer hover tooltips and give every offer consistent pointer-hover treatment while preserving keyboard accessibility. Flee remains in the combat action row in all combat states and is disabled whenever its existing rules prohibit use; story activities may hide the whole combat interface. Match Inventory drawer width to Character (350 logical pixels), superseding the earlier macro-edge alignment width.

Shop potion stock must contain distinct potion types regardless of rarity. Generation excludes already selected types. Existing saved duplicate types require a deterministic, durable repair that preserves unaffected slots and does not reset the Adventure or invalidate older saves. Restore the existing Shop slot-machine stock reveal as presentation over already committed stock; reveal does not reroll gameplay RNG, charge again, or change offers. Preserve reduced-motion/reveal preferences, safe cancellation and unavailable purchase/reroll controls during the reveal.

**Secondary selection amendment, 2026-11-22:** after the first contract earns the fixed saved pair, the player can select the secondary through Talents anywhere talent editing is allowed, including active expedition preparation. There is no Weapon Master visit requirement. Selection commits once, survives reload, and remains retryable on save failure without rerolling the options. Existing playback, ended-run and modal editing restrictions apply. This brings secondary claiming forward into the M2 follow-up; M3 still owns full respecs and current-build training, and no other service is brought forward.

**Shop/Inventory playtest refinement, 2026-11-22:** Shop gear and potion boxes use the equipment-slot beveled edge treatment. Purchased gear leaves an empty gray slot without a slot-type silhouette or sold-item label. Increase the reroll dice artwork and reduce item artwork within the slots for a crisper presentation. Remove the redundant Equipment section heading from the Inventory drawer and narrow its horizontal padding/width so its left edge aligns with the right edge of the combat macro bar at the supported layouts. Preserve stock identity, purchase/sell/reroll transactions, tooltip access, inventory capacity and the future M4 potion-purchase boundary.

**Town destination names, 2026-11-21:** display Tavern as **The Noob Inn**, Shop as **The Pwn Shop**, Blacksmith as **The Forge**, Alchemist as **Potions & Curios**, Cathedral as **St. Critopher's Cathedral**, and Weapon Master as **The Dojo**. Road retains its name. Use the user's supplied location backgrounds with the shared crossfade transitions. These are presentation names; existing internal destination keys and service responsibilities remain unchanged.

**Location Back label, 2026-11-21:** label the existing return-to-Town action simply “Back,” size it to its text with normal padding, retaining its navigation, Escape behavior and save/required-choice guards.

**Historical town edit responsiveness, 2026-11-21 (superseded by the explicit Save & Quit amendment above):** initiate autosaving after build edits without blocking talent input or rendering. A single isolated save job owns persistence at a time; further talent edits queue the latest state and remain visibly pending until saved. Show a small Saving status on Talents and a retryable failure state. Save & Quit drains pending work before returning to title. Abandon discards queued edits, waits for any in-flight write to finish safely, then deletes the current run before returning to title; no delayed save may recreate it. Trading, departure, story commits and other persistence mutations must not race the save job. Retain exact offers, live item identities, revision checks and generation recovery. This changes save scheduling, not reward ownership or the T4 durable-reward scope.

**Reward flight targets, 2026-11-21:** claimed gold flies to the gear drawer arrow while inventory is closed, or its gold display while open. Talent-point rewards fly to the persistent top-menu talent star. These are presentation changes; preserve reward accounting and the current durable-reward milestone boundary.

**Contract choice cards, 2026-11-21:** restore the original parchment-icon cards with gold outlines, boss names, location text and gear/talent/gold reward badges, using the existing authoritative offer/reward formatting. Keep a visible reserved state. Updated at the user’s request on 2026-11-21: use a compact centered contract window with the title/class/subclass menu typography. Clicking a card previews the exact offer without commitment; explicit reservation and departure are available in the contract menu. Remove contract departure from the Road, which remains the mountain destination. Reservation and departure remain separate guarded transactions. Preserve the full-screen Ghit destination and shared navigation/drawers.

**Responsiveness and reward cues, 2026-11-20:** investigate menu pauses separately from the accepted slow fades, and optimize measured loading or repeated UI work without weakening save/transition guards. Consider busy feedback only for meaningful remaining waits. Successful gear rewards draw attention to the inventory edge arrow until inspected; available talent points draw attention to the top-menu star. Keep combat feedback near the combatants in the expanded field. At 4× speed, startup work must not consume the opening attack animations; preserve event ordering, outcomes, speed controls and Skip behavior. These are post-T3B presentation/performance refinements, not M2-T4 gameplay completion.

**Post-Tavern Ghit story, 2026-11-20:** after the final Tavern victory and required reward decisions, commit tutorial completion and fade from the Tavern to the supplied `Ghit_Gud_Background.jpg` as a full-screen background. Present the existing Ghit greeting and pitch in order, then reveal the existing available contract reservations over that background. Keep persistent navigation/drawers and the established story typography/fades. Completion or acknowledgement save failures must remain retryable; dialogue must not regenerate offers, award rewards twice, reserve a contract or depart automatically. Persist a pending conversation so Save & Quit cannot bypass it; an interrupted conversation may restart at its greeting. Older completed saves retain their current progress. Later completed-Tavern visits show the existing offers against the Ghit background without replaying an acknowledged introduction. This is presentation/acknowledgement work, not the remaining M2-T4 reward overhaul.

**Tavern and Talents refinement, 2026-11-20:** center playback-speed controls below the clock on the same horizontal row as health/armor values. Bring the combatants closer together and lower both, with the enemy lower relative to the rogue; retain Practice placement. Talents fades the originating activity out and replaces its backdrop with a split full-screen presentation: primary tree artwork on the left, secondary artwork on the right, or black with the existing locked/unselected message when no secondary is chosen. Tree graphs use their natural minimal width within each half, without an enclosing window or inset artwork cards. Restore the star/available-points counter; updated 2026-11-21 to bottom center, raised slightly clear of the screen edge. Keep the top menu available under normal context/playback/modal rules; clicking the star again returns to the originating activity. Remove the separate Back button. Preserve shared drawers, point allocation, pending decisions, save/abandon behavior and ordered Escape. This supersedes the earlier Talents Back-button presentation.

**Combat composition refinement, 2026-11-20:** the user's revised mockup carries the full-screen location aesthetic into combat. Tavern/encounter artwork fills the viewport behind the persistent menu and drawer controls, without the old enclosing combat card or full-width stacked dashboard panels. Center the timer above a broad health bar; put player buffs and enemy status on opposite sides of the fighting area. Keep the actual combatants central, Fight/Combat Log below them, and compact Available Skills/Skill Build panels centered at the bottom. Preserve the established game typography, buttons, authored artwork, status/tooltips and gameplay controls; the mockup's bright blocks and dragon are schematic placeholders. The ten-slot macro must remain usable at supported window sizes. Story-to-preparation fades, playback inspection/edit locks and result/reward ownership remain unchanged.

**Persistent drawers and motion, 2026-11-20:** use one shared Adventure character/gear drawer layer with consistent middle-edge arrow controls across town, locations, story beats, combat and full-screen inspection/build activities. Preserve manually opened drawer state across same-run screen changes; updated 2026-11-21: inventory automatically opened by an item-using location slides closed on returning to town; do not replace the arrows with combat's former top text buttons. Item-using locations automatically open inventory and retain their fixed-open policy. Keep the shared drawers above ordinary activity screens and below blocking settings/dialogs. Before a valid Adventure character exists, show inactive arrows without exposing stale build data; Practice retains its independently owned build presentation. Standardize major screen, story and panel transitions with shared slower sine easing (0.50s screen/background fades, 0.30s content fades and drawer slides). Retain staged content-out/background/content-in navigation where appropriate. Live combat feedback, tooltips and native popup/dialog behavior are not screen-transition animations. Fades must not change gameplay settlement order, allow duplicate input or bypass modal/playback locks. No new save schema is needed for drawer presentation state.

**Tavern story progression, 2026-11-20:** selecting Tavern before tutorial completion fades to its full-screen exterior artwork and the existing Tavern introduction text, styled like the post-subclass arrival story, with an **Enter** button. Enter commits tutorial departure and fades to the tavern room artwork with the first opponent's existing story. The user selected first-opponent story followed by combat rather than the encounter-selection map. Proceed commits the first encounter selection and reveals combat preparation; it does not start the fight automatically. These opening story beats no longer use the old framed map/story overlays. Preserve retryable save failures, resume at the committed stage, explicit tutorial commitment, existing later encounter progression, and the completed-tutorial Tavern's contract offers. No tutorial reward changes or automatic expedition abandonment.

**Adventure exit semantics clarified 2026-11-20:** Abandon Run discards the current Adventure and returns to title with Resume Adventure unavailable; reset signals and outgoing-screen callbacks must not recreate that save. Save & Quit preserves the current Adventure and returns to title with Resume Adventure available to continue its saved progress. Normal in-game autosaves remain; abandoned runs are not retained as resumable history.

**Destination menu typography, 2026-11-20:** match the main menu card's font rules: the shared 22-point gold PanelHeader style for “Pick Your Destination,” matching “Pick Your Poison,” and the existing shared 12-point button font. The game-title lettering remains specific to the title screen.

**Fresh Adventure introduction, 2026-11-20:** move the existing Ponesville story text and Proceed button from the first Tavern entry to immediately after primary subclass selection. Show the story over the town scene before exposing the destination-choice menu; Proceed fades the narrative out and reveals that menu. Smoothly fade the title/class/subclass/introduction transitions as well. The Adventure Tavern entry goes directly to its map without repeating the opening story. Preserve the distinct Test/Practice flows. Persist pending introduction acknowledgement for newly created Adventures so interrupted starts resume correctly; older saves without this presentation field retain their existing progress. A failed acknowledgement save keeps the narrative retryable and does not reveal destinations. This changes presentation order, not tutorial rewards or M2-T4 ownership.

**Town destination transitions, 2026-11-20:** fade the destination-choice panel out before crossfading from the town background to the selected location background, then reveal the location content. Keep drawer edge controls and the persistent top menu mounted and visually steady throughout. Apply the same staged return to town; ordinary updates within the same location do not replay navigation fades. Reuse existing destination artwork, including shared town artwork where no separate location background exists. Transitions must not duplicate actions or alter stock, saves or expedition commitments.

**Ponesville weather, 2026-12-03.** Use rain as the town ambience. Pulse the existing lightning above the distant peak with the same short bursts as the title screen. Play the supplied thunder through Sound Effects once per burst and let it finish before the next burst. Reduced Motion suppresses the flash. The Tavern keeps its own ambience and music.

**Location audio, 2026-12-03.** Fade rain out on entry and restore it on return to the town menu. The Shop rings its entry bell. The Alchemist fades in music and quiet potion bubbles, and the Cathedral fades in its own music. The Forge keeps its periodic anvil strikes and uses a stronger magic strike for a successful Imbue. An accepted ritual plays the burning cue as the altar reveal begins. Each other successful gold spend plays the purchase cue once.

**Town presentation refinement, 2026-11-20:** use a smaller, slightly transparent destination panel to expose more of the background. Opening the gear drawer does not disable otherwise available navigation. Give each town drawer one outer frame, without a second framed character/gear panel inside it. Inventory cells are square and sit at the bottom of the gear drawer, with the potion belt immediately above them. Show the belt's planned one initial slot and two locked upgrade positions as noninteractive presentation until M4 supplies potion functionality; do not fabricate carried potions. Increase character stat text and make category headings larger than their values. Preserve scrolling, existing counters, fixed service inventory and playback restrictions.

**Town drawer refinement, 2026-11-19:** remove the footer gold/lives display; gold remains in equipment/inventory. Show current/max Lives directly below the contract counter in the character drawer, using the same pill styling. The rogue head cropped from the idle sprite replaces the original crossed swords as of 2026-12-02. Remove the extra Close character button; the edge arrow and Escape close the drawer. Both toggleable town drawers slide closed as well as open, including safe reversal when toggled during animation. Fixed-open item-service inventory remains unchanged.

**Post-T3B refinement accepted 2026-11-19:** keep the top icon menu visible across all screens, including title and class/subclass selection. Use the Talent Trees star immediately left of Map, followed by the existing Monster Manual, Save & Quit, Abandon Run and Settings controls. Unavailable actions remain visible, gray and nonfunctional; visibility does not grant new navigation or bypass playback, required-choice, save-failure or expedition restrictions. Preserve the existing action meanings. Town removes its upper-left Ponesville heading and redundant bottom-right Return to title button. Character stats opens from a small arrow at the middle-left edge; inventory opens from a small arrow at the middle-right edge. Item-using locations retain their fixed-open inventory and their Back to Town action. This is a presentation refinement within delivered T3B, not the start of T4.

| Screen | Responsibility |
| --- | --- |
| Town | Destination-choice menu over the town background, with all seven destinations represented. |
| Town locations | Distinct full-screen Tavern, Shop, Blacksmith, Alchemist, Cathedral, Weapon Master and Road layouts, each showing information relevant to its activity. Later milestones still own their service functionality. |
| Expedition map | Route inspection, progress, encounter selection and explicit permitted withdrawal/abandonment actions. |
| Preparation and combat | One shared screen with skills/sequence, in-display status/mechanic information, toggled overlay drawers and explicit fight start; playback includes speed/skip and combat-log access. Free inspection must remain distinct from committed encounter entry. Potion preparation belongs in the inventory interface; active blessings appear with player buffs and effect/remaining-duration tooltips. Phase-specific controls remain to be reviewed. |
| Results and rewards | Confirmed 2026-11-19: retain presentation similar to the current game within the combat flow, rather than introducing a separate full-screen results destination. Preserve outcome, reward decisions and permitted next actions; unresolved rewards and save failures remain visible and retryable. This does not supersede the separately accepted run-end and mountain-victory presentations. |
| Talent Trees | Dedicated full-screen talent interface accessed through the top menu bar. Clicking the star again returns to the originating screen; no separate Back button. The button is disabled during combat playback and re-enabled at the result, subject to ended-run restrictions; existing point-spending and Weapon Master ownership rules are unchanged. |
| Character/equipment access | Independently toggleable overlay drawers in combat. Shop, Cathedral and Blacksmith automatically open equipment/inventory as an integrated part of their location layout; character stats keeps normal drawer behavior. Integrated equipment/inventory panels stay fixed open in these locations; detailed contents remain open. |

**Potion placement — confirmed 2026-11-19:** use the expanded equipment/inventory interface for potion storage and selection for the next fight, rather than placing potion preparation beside the skill sequence. This applies to the combat inventory drawer and integrated inventory panels in item-using locations. Use the extra inventory space for a clear potion section; exact arrangement remains layout work. Existing capacity, selection and consumption rules remain unchanged, combat-affecting edits remain locked during playback, and potion functionality stays in M4. Confirmed 2026-11-19: active Cathedral blessings appear alongside player buffs in the combat display. Their tooltips explain the effects and remaining duration, using the blessing’s actual duration unit. Blessing functionality remains owned by M5.

**Menu typography — confirmed 2026-11-19:** carry the existing title/class/subclass typography into the new town/location menus, Talent Trees and drawer headings. Use the shared theme’s standard button text and body font, the class/subclass gold heading treatment for screen titles, and its smaller card-heading treatment for drawer titles. Keep the distinctive main-title lettering specific to the title screen.

**Shared resource visibility — confirmed 2026-11-19:** keep gold and current/max global lives readily visible across combat, town and location screens without requiring the character drawer. Their position is not fixed to the upper menu bar. Use the additional screen space to place them appropriately in the representative layouts; exact placement remains a layout decision.

**Return navigation — confirmed 2026-11-19:** each town location has a **Back to Town** button. Updated 2026-11-20: Talent Trees returns to its originating town location or combat preparation by clicking the top-menu star again, preserving activity and preparation state; it has no separate Back button. This does not grant town-service access during an expedition: Back to Town belongs to town-location screens and is not an expedition retreat shortcut. Existing top-bar controls retain their behavior. Confirmed 2026-11-19: Escape first closes the most recently opened dismissible overlay or drawer; when none remains, it follows the current screen’s return action (including the Talents star toggle). Fixed-open equipment/inventory panels in item-using locations are not dismissible. Escape never automatically flees or abandons an expedition, and it cannot bypass pending rewards, save failures or required decisions. Screens without an applicable Back action do not gain an implicit exit. Focus restoration remains an implementation/review detail.

**Remaining presentation proposal:** tooltips, comparisons, settings and short confirmations may remain overlays; major activities use their agreed screen space. Shared gold/lives placement follows the flexible layout decision above.

Navigation must preserve accepted commitments: free enemy inspection is not encounter entry; leaving a committed encounter uses the flee rules; returning from an expedition to town requires completion or permitted abandonment. Back/Escape must not imply a free retreat or trigger a paid/destructive action without its explicit flow. Screen changes cannot reroll offers, repeat purchases/rewards, bypass unresolved decisions or revive ended runs. Existing save/recovery boundaries remain authoritative.

#### T3A reconciliation and T3B scope — accepted

Accepted by the user on 2026-11-19 after reconciliation of the UI decisions and a focused source/test inspection. The following reconciles intended behavior with the implemented T3 baseline; it is a paper review, not executed runtime verification. T3B implementation is now authorized.

| Case | Reconciled behavior and delivery boundary |
| --- | --- |
| Pending combat gear reward / full inventory | Keep the reward in the combat flow and allow permitted inventory management. Proposed layout: reward choices and the right inventory drawer remain usable together; required reward choices cannot be dismissed as a decline. Escape closes dismissible UI only. Neither Back, Talents nor Map may advance the expedition or lose the obligation. Returning from Talents restores the pending result. Exact payloads/claim state survive reload under the owning reward rules. T3B preserves existing pending-choice behavior; T4 delivers revised tutorial overflow and durable claim ordering. |
| Claim animation / repeated input | One submission remains in flight; screen changes and repeated clicks cannot resubmit or skip outstanding deposits/choices. Preserve T3's busy guards while adapting their visual targets. T4 still owns committing all rewards before animation; the present implementation retains animation-time deposits. |
| Failed purchase, sale, reroll or completion save | Keep the committed wallet/items/stock and activity state, show the failure near the action, and offer retry without reporting success or silently navigating onward. A failed Return to Town stays at the settled result with its retry control. T3B preserves T2/T3 transaction guarantees and does not claim to fix every legacy save path. |
| Talents round trip | Return to the originating activity, including Shop, preparation or pending result, preserving selection/obligations. Refresh derived stats and available skills after legitimate talent edits; apply existing build validity/reconfirmation rules rather than treating a changed build as still confirmed. Do not regenerate stock or rewards when rebuilding a view. |
| Map inspection versus encounter entry | Preserve the existing Map button and map presentation for T3B. Inspection does not release a committed encounter, change reachability or grant town access. Keep explicit entry actions separate from inspection; T5 owns remaining lifecycle/inspection completion and T6 owns paid withdrawal. No full-screen map conversion or Boss List redesign is inferred from the town/Talents decisions. |
| Playback interaction | Drawers, inspection/tooltips and permitted playback controls work while macro, equipment and other combat-affecting edits are locked. Talent Trees stays disabled. Source inspection confirms Map currently disables during playback; retain that existing top-bar behavior rather than interpreting general interaction permission as enabling every control. |
| Back/Escape and required choices | Escape dismisses the latest dismissible layer, otherwise follows the applicable Back action. It never means decline, confirm purchase, flee or abandon. Fixed-open location inventory is excluded. An unresolved mandatory decision keeps its owning flow active. Existing Exit behavior is preserved, including its save/resume obligations. |
| Reload / interrupted display | Reconstruct from committed Adventure state: pending reward first where required, settled result with Continue/Return to Town, active expedition or ended summary. Do not persist a drawer, tooltip or Talents return stack as gameplay authority. Preserve exact gameplay state; exact transient UI restoration across application restarts is not required. |
| Defeat / zero lives / endings | Preserve the existing result/ending routing during restructuring; opening Talents or a drawer cannot revive an ended run. T6 implements actual global-life costs and T7 the revised failure summary. Mountain victory and C30 remain M6 work, including reward-before-final-summary ordering. |
| Cathedral pending rewards (future M5) | The fixed inventory panel supports permitted space-making. Existing accepted rules allow town selling while ritual rewards remain pending, so Back to Town is not a blanket discard/block: retain obligations, block another ritual/departure, and provide return to the pending reward flow. This is an M5 integration requirement, not a T3B ritual implementation. |

**Accepted representative layout contract for T3B:** retain the supplied town background with seven destination choices; make each existing location a full-screen activity with Back to Town. Shop uses stock centrally and fixed equipment/inventory at right; stats overlays from the left. Blacksmith/Cathedral use the same fixed inventory arrangement around clearly unavailable service content until their milestones. Combat retains preparation, skills/sequence and results within its expanded screen, with independently overlaid drawers and in-display mechanics/status information. Talents uses split full-screen tree backgrounds and the top-menu star to return. Existing map/Boss List content and top-bar behavior remain; gold/lives are visible in a suitable non-obscured area without requiring top-bar placement.

At 1280×720 and 960×540, both combat drawers must be able to remain open, each with a reachable close control. Scroll long contents and bound tooltips to the viewport; never silently force one drawer closed. Combat can be covered as agreed, but pending reward choices and inventory management must remain reachable together. On dismiss/Back, restore focus to the opener or a valid nearby control if the opener no longer exists. Consume Escape once so it cannot also activate the underlying screen's Back action. Exact pixel sizes/art polish are implementation choices subject to rendered review, not another gameplay design gate.

**Accepted T3B work packages:**

1. **Shared navigation and screen ownership:** preserve existing Map/Boss List/Exit behavior, add Talent Trees access to the main activity layouts, implement origin-aware Back and ordered Escape/focus handling. Screens render shared authoritative state; changing screens does not create a fresh run, encounter, stock cycle or reward.
2. **Town and location layouts:** convert the town menu and all seven existing destination shells to the accepted full-screen composition. Deliver the working gear Shop with fixed equipment/inventory and normal stats drawer. Blacksmith/Cathedral receive the item-panel layout but retain explicit unavailable service content; other future services remain honest shells. Reuse supplied assets.
3. **Expanded combat and drawers:** move existing stats and gear/inventory into independent overlay drawers, keep skills/sequence in the main view, remove the duplicate permanent enemy-mechanics panel while retaining in-display information/tooltips, preserve playback/edit locks, and integrate current results/rewards and log controls.
4. **Full-screen Talents:** reuse existing talent functionality in a full-screen view with star-toggle return, correct originating context and refreshed build presentation. Preserve the current staged secondary-choice behavior until M3 replaces it; do not implement Weapon Master claim/respec/training here.
5. **Resource display and future integration:** show actual gold and current/max life state without suggesting T6 costs are already implemented. Accommodate the agreed potion section and blessing indicators in layout/component design; do not expose fake stock, selectable dummy potions or blessings. Functional potion selection/consumption and blessing content arrive in M4/M5.
6. **Focused verification and rendered review:** test navigation/return, Escape ordering, focus restoration, both drawers, playback locks, unchanged top buttons, Talents build refresh, pending/settled results, stale/duplicate input, failed Shop/completion saves and reload routing. Inspect town, Shop, unavailable item-service shell, combat with both drawers, Talents and pending/failure states at both supported check sizes. Run relevant T2/T3 regressions and shared combat/Practice smoke checks where shared presenters change. Use disposable copies and redirected user data; no real profiles.

**Not included:** revised tutorial rewards/durable claim work (T4), full contract lifecycle (T5), global-life/retreat implementation (T6), revised failure summary/integrated M2 acceptance (T7), new service mechanics or mountain content (M3–M6), economy tuning, replacement artwork, or a separate Practice UI redesign. Preserve Practice behavior/isolation if shared code changes. No new save schema/reset is planned for presentation alone; identify any actual persistence dependency before expanding scope.

T3B is complete only when its accepted layouts/navigation are implemented, focused behavior checks pass, actual renders have been inspected, and limitations are recorded. User acceptance completed T3A on 2026-11-19; T3B implementation and focused verification completed on 2026-11-19; evidence is in the M2 tracker. T4 is next. The M2 tracker owns task status and evidence.

### Lives, defeat, and retreat

**Confirmed retreat amendment, 2026-11-15:** leaving after a victory costs one life. Paying one life to flee an entered encounter covers immediate permitted map abandonment without a second charge. Starting another combat attempt ends that coverage; map inspection and preparation do not. Defeat costs remain separate. No fleeing is allowed during combat playback. The tutorial and final remaining contract cannot be abandoned, even after paying to flee. Successful completion is free; any life cost that reaches zero ends the run before returning to town.


- Lives are global across the run. Fresh Adventures start at **3/3 lives**; maximum lives can increase. Tutorial defeats and fleeing use the same life costs as expeditions, replacing the baseline first-fight unlimited-retry exception.
- Losing a combat attempt costs one life. At zero lives, the entire run ends.
- With lives remaining, the player stays at the encounter and may adjust the macro, prepare potions, and retry the same enemy.
- Fleeing an encounter costs one additional life and returns the player to that expedition's map. It does not return directly to town.
- From the map, the player can choose another available path or, when abandonment is permitted, return to town. Leaving after a victory costs one life; immediately leaving after a paid encounter withdrawal costs no additional life. Starting another combat attempt ends that paid-withdrawal coverage. The tutorial and final remaining contract remain non-abandonable, including after paid withdrawal.
- Defeat followed by fleeing therefore costs two lives. Any action that reduces lives to zero ends the run.
- Training does not cost lives, award rewards, consume potions, or advance encounter-limited blessings.

Players receive three contract offers. Completing a contract replaces the set with three fresh offers. Abandoning a started contract removes it from the current set, leaving the other two, then one; the final contract cannot be abandoned. There is no request for fresh offers or offer reroll. Earning rewards from early encounters before permitted abandonment remains allowed, but cannot generate unlimited fresh contracts. Later encounters and completion rewards should make deeper progression more attractive.


**Retreat exploit review (2026-11-15):** preserve paid-withdrawal coverage across map inspection/save-load but scope it to the current expedition and clear it on new combat, completion or abandonment. Deduct life and transition state once atomically; reload/skip must not duplicate theft, refunds or exit coverage. Mountain farming then spends a finite life per incomplete ascent exit rather than being indefinitely repeatable without life costs. Existing restoration offers are limited to four purchases per run, with two one-time maximum-life increases; profitability still belongs to M7. Playback must finish (or be skipped to its resolved outcome) before result actions; fleeing cannot cancel or truncate the attempt.

### M1-T2 flow specification

T2 flow design is complete. The rules below incorporate the user decisions made on 2026-10-31 and the accepted retreat amendment of 2026-11-15. This defines intended behavior, not implemented functionality; the overall M1 design was accepted on 2026-11-15.

**Confirmed by the user, 2026-10-31:** fresh Adventures start at 3/3 lives; tutorial defeats and fleeing have normal life costs; Mountain Road entry is available before tutorial completion; contracts unlock after the tutorial.

**Also confirmed, 2026-10-31:** the tutorial reward table below, including two Basic items with fixed gear slots (stats superseded by the accepted 2026-11-22 primary-subclass table below), and one-time stock generation at Adventure creation. The M4 gear-stock amendment below changes the initial gear count from six to three.

#### Fresh Adventure and tutorial

- Start in town with the selected primary subclass, the existing Crude Dagger, no gold, and **3/3 lives**. All town destinations are accessible; service eligibility and affordability still apply. Mountain entry is available immediately; contracts unlock after the tutorial. Tutorial defeats cost one life and fleeing costs one additional life, with zero lives ending the run, including on the first tutorial fight.
- Retain the four tutorial fights in order: Mouthy Drunk, Drunk Buddy, Tavern Bouncer, Hired Goon. Use the agreed rewards below; gold values are base amounts before existing build modifiers and remain subject to M7 tuning.

| Tutorial victory | Base gold | Talent points | Agreed item reward |
| --- | --- | --- | --- |
| Mouthy Drunk | 12 | 1 | None |
| Drunk Buddy | 18 | 0 | Existing Lucky Coin; deliver to backpack |
| Tavern Bouncer | 24 | 2 | Basic Hood with the primary-subclass stat below; deliver to backpack |
| Hired Goon | 36 | 3 | Basic Doublet with the primary-subclass stat below; deliver to backpack |

**Primary-subclass reward amendment accepted 2026-11-22:** each Hood/Doublet has exactly one fixed Basic affix. All eight values are legal within the existing Basic pools and ranges for those slots; ordinary loot pools and ranges are unchanged. "Increased stacks" means Increased All Stacks. Secondary subclass, random seed, and gold/magic-find bonuses do not select or scale these fixed affixes. Existing reward-time gold modifiers still apply to currency rewards. Already owned or committed pending items retain their saved stats; the amendment applies when generating an unclaimed reward.

| Primary subclass | Tavern Bouncer: Basic Hood | Hired Goon: Basic Doublet |
| --- | --- | --- |
| Assassin | +30% Increased Elemental Damage | +2 Increased All Stacks |
| Shadow | +23% Increased Physical Damage | +35% Increased Elemental Damage |
| Bladedancer | +2 Increased All Stacks | +3% Crit Chance |
| Thief | +4% Crit Chance | +25% Increased Gold |

- This retains the baseline 90 base gold and six talent points, adds two subclass-specific items, and removes the automatic shopping introduction. **Playtest amendment accepted 2026-11-22:** all Tavern/tutorial gear rewards, including Lucky Coin and both subclass-specific Basic items, go to the carried backpack (the user's stash) without auto-equipping, even when the equipment slot is empty. This supersedes the earlier auto-equip and occupied-slot fallback rules, teaching manual equipment management. If the backpack is full, retain the exact reward pending until the player makes room or explicitly declines it; never discard or replace gear automatically. Existing owned/equipped items retain their state. Use fixed Hood and Doublet slots and the primary-subclass affixes above; ordinary contract reward handling remains unchanged. Reward summaries show the existing green gear symbol with x1 instead of the item name.
- **Confirmed:** the tutorial cannot be abandoned. Once started, complete it or reach run end; there is no return-to-town action from its encounter story. Fleeing an entered tutorial encounter still costs one life and returns to that story if lives remain; it cannot skip ahead or exit the tutorial. Cleared fights and claimed rewards remain cleared and cannot be repeated for rewards. Immediate mountain access applies before starting the tutorial, or after completing it, not as a detour during it.
- After the Hired Goon reward, introduce Ghit, unlock contract offers, end free tutorial respecs, and return to town. Tutorial completion neither grants a secondary subclass nor refreshes shop stock. A pre-tutorial mountain visit does not complete or reset the tutorial.
- Generate initial stock once when the Adventure is created: three gear offers under the M4 amendment, using the existing pre-contract gear generation, plus three random potion offers. Opening shops, tutorial completion, reservation changes, and mountain travel preserve offers and sold-out entries. Initial generation is distinct from a stock refresh. Service upgrade interactions belong to T3.

#### Reservation and departure

**Confirmed by the user, 2026-10-31:** three offers per set, fresh offers only on completion, started-contract abandonment removes that offer, no abandonment of the final remaining contract, reservations persist through mountain trips, and pending secondary-subclass claims do not prevent departure.

- **Playtest amendment accepted 2026-11-22:** the contract board shows a horizontal row of narrow selectable cards below Ghit Gudd's face without additional buttons or status text. Selecting a card opens its exact map. Accept remains disabled until the player selects an available starting route. Accept opens a confirmation warning that the player is leaving town and should finish preparation; it also discloses entering the selected encounter and the one-life flee cost, and the final-offer restriction when applicable. Confirmation atomically reserves, departs and enters that selected encounter. Preview, selection, cancellation and Leave back to offers do not mutate the Adventure. This supersedes the separate visible reserve/depart controls. Existing unstarted reservations remain supported by saved state; future mountain handling retains its ownership.
- Generate three offers when contracts first unlock. Reopening offers, town visits, and mountain trips preserve the set. There is no fresh-offer request. Completing any contract discards the remaining set and generates three fresh contracts at the next progression level.
- Abandoning a started contract is permitted from its map only when another offer remains. After a victory it costs one life; a paid encounter withdrawal covers the following map exit without a second charge until another combat attempt begins. Before entering any encounter, permitted map abandonment remains free. Remove the abandoned contract permanently from that set, retain already earned rewards, discard its route progress, and return to town to select from the remaining offers. Abandonment does not advance progression, replace offers, or refresh shop stock. With one contract left, abandonment is unavailable; communicate this before departure and on the map.
- An unstarted reservation survives mountain trips. Only one expedition is active at a time. Returning from an active contract to town requires completion or permitted abandonment before switching to the mountain. **Confirmed:** after departing into the final remaining contract, the player stays until completion or run end. There are no town visits, service access, or mountain detours while preserving that active contract. Fleeing still returns to its map if lives remain; it does not permit leaving the contract. Show this commitment before departure.
- Completing a contract advances progression once, resolves its rewards, refreshes gear and potion stock once for its boss kill, and returns to town. The first completion creates the pending secondary choice for Talents. Further departures are allowed before claiming it, with a reminder instead of a forced visit. Normal contract completion must not terminate the run when the existing generated boss roster has been exhausted; roster reuse follows the accepted M1-T5 continuation design and is delivered in M6. M2-T5 validates contract flow within the existing roster; its interim roster endpoint is not the final C30 behavior.

**M2-T5/T6 delivery boundary (2026-11-22):** T5 delivered free pre-entry map abandonment and the final-offer restriction. T6 integrates the accepted one-life defeat/flee/post-victory exit costs, free retry, paid-withdrawal coverage and zero-life termination with those durable contract transitions. Tutorial and final-contract abandonment remain prohibited, including after paid fleeing. The first completion records the fixed secondary options; claiming them is now available through Talents anywhere editing is allowed under the latest playtest amendment, with no forced visit or departure block. Implemented gear and potion stock refresh on contract completion; Alchemist stock remains M4 work.

**M2 playtest presentation amendment (2026-11-22):** screen Back/Go Back navigation is labeled Leave. Tavern encounter selection uses centered flavor text and Proceed over the existing story background instead of the framed Tavern map, including after victories and paid fleeing; remove the entering-commits instruction from that Tavern story. Proceed still commits the current encounter without starting combat, preserving tutorial ordering and the no-abandon rule. Flee appears between Fight and Combat Log, labeled Flee; its modal warning states the one-life cost and final-life consequence before confirmation. Existing playback, save-failure and duplicate-input guards remain mandatory.

**Tavern story follow-up (2026-11-23):** after reward presentation, fade in the next opponent story using the shared content duration and enable Proceed once it settles. The final victory crossfades to Ghit Gudd. Inventory equipment and Talents are usable during the Tavern stories, including the Ghit conversation. The skill sequence may stay locked while the player equips a reward between tutorial fights. Closing Talents returns to the same story. Keep Tavern music through the Ghit conversation and contract board, and restore town music when leaving the Tavern for the town menu.

**Tavern opener tuning (2026-11-23):** Mouthy Drunk has 130 HP and keeps the 12-second timer. Preparation uses the standard Available Skills header.

**Combat inspection controls (2026-11-23):** the top Map and Monster Manual buttons toggle their overlays. The inspection map shows disabled Abandon and Fight actions. Reopening a pending route decision restores its selection controls. The town offer preview still uses Back and Accept. The Manual uses the same translucent backdrop as the Map.

**Contract abandonment confirmation (2026-11-23):** open with a line specific to the contract's biome, then warn the player that Git will not be happy and state the actual life cost. Use Abandon and Cancel. Free and already-paid exits show “No additional life cost.” A paid exit on the last life still warns that the Adventure will end.

**Secondary choice with unconfirmed talents (2026-11-23):** earned secondary options stay selectable while the player has unconfirmed talent allocations. The secondary choice dialog says “This choice cannot be undone, so choose wisely” with Accept and Cancel. Accept confirms the subclass and updates the open tree while keeping the player's existing rank changes in the draft. Those ranks still require the separate Yes confirmation when closing Talents. Cancel leaves the offers and draft available.

#### Encounter commitment, victory, and retreat

- **Confirmed:** distinguish free inspection from encounter entry. Inspecting an enemy from the map leaves the player on the map. Explicitly entering it commits the encounter; leaving then requires fleeing, even before the first attempt. Display this consequence before entry. Fight preparation may change gear, sequence, unspent talent allocation, and selected potions; refunds follow the Weapon Master rules.
- Use spends a potion and applies its effect to the entered encounter. Starting an attempt starts potion timers and spends one charge of applicable encounter-limited blessings. Fleeing clears effects from used potions. **Confirmed:** no fleeing during playback; resolve the attempt, then offer the appropriate result actions.
- **Confirmed:** a win resolves rewards, then returns to the expedition map or town on completion. Clear the encounter once; cleared encounters cannot be replayed for rewards. Apply tutorial backpack delivery and existing contract reward handling, without automatic tutorial equipment changes. Mountain wins grant no rewards; White Dragon victory records victory and shows the victory screen before returning to town with the run intact.
- A defeat deducts one global life once. If lives remain, show the recap and allow preparation/retry or fleeing. **Confirmed:** retry returns to preparation with no extra life cost. It does not reroll the enemy or route. Each subsequent defeat costs another life; there is no separate per-encounter retry allowance.
- **Confirmed:** fleeing deducts one additional life, then returns to the map if any remain. Restore the **last cleared route position** (or the starting position if nothing is cleared): the fled encounter and the other choices that were reachable from that position are selectable again. No descendants of the uncleared encounter are unlocked, earlier committed branches stay closed, and mandatory bosses cannot be bypassed. A linear segment therefore offers re-entry or permitted abandonment, not a free skip. Fleeing does not override tutorial or last-contract abandonment restrictions.
- Permitted map abandonment returns to town if lives remain after its cost. Leaving after a victory costs one life; leaving under paid-withdrawal coverage costs no additional life. Before entering any encounter, permitted map abandonment is free. It preserves earned items, gold and talents; it does not refund spent potions, blessing charges, or life losses. Contract progress is discarded and its offer removed; mountain ascent progress resets without removing a reserved contract. Town arrival and successful expedition completion do not automatically restore lives.
- At zero lives from defeat, fleeing or paid map abandonment, end the entire Adventure before any map/town transition. Show the cause and run summary with title/new-Adventure actions. Keep the ended state on ordinary resume; no retry or town revival is available. The user confirmed this screen and requested a slightly revised UI compared with the current game. Refine its layout and styling during M2 implementation and rendered UI review, retaining these contents and actions. Save representation belongs to T6. On 2026-11-15 the user authorized retiring all pre-Phase-7 Adventure runs; the T6 release-reset policy supersedes the earlier no-reset restriction.

**M2-T7 summary implementation (2026-11-22):** reuse the existing combat result surface for failed Adventures, including reload and all three zero-life causes. Show the cause, current/maximum lives, contracts completed, highest run DPS and seed, with one New Adventure action (updated 2026-11-23). This action leaves the ending without saving and fades to the main title screen using the standard screen transition; remove the separate Return to Title action and do not immediately start or reset an Adventure. Keep the ending non-dismissable into gameplay; its exit does not create a suspension. A new run is chosen separately from the title screen, retaining its existing safe retirement rules. This modest revision does not deliver M6 conquest/C30 endings.

#### T2 walkthroughs and review checklist

These paper walkthroughs check the agreed flow rules. They are not executed game tests; implementation validation remains for the relevant milestones.

| Journey | Expected result |
| --- | --- |
| Tutorial completion → first contract boss | Tutorial awards claimed once; Ghit unlocks contracts; boss awards three contract points subject to the 45-point cap, creates the secondary unlock, refreshes stock once, and returns to town. |
| Start tutorial → enter fight → flee before fighting | Lose one life; if lives remain, return to the tutorial's last cleared/start position. No potion or blessing charge is spent without an attempt; no abandonment, town visit, or mountain detour is available. |
| 3 lives → defeat → retry → win | 2 lives remain; retry preparation is free; a new attempt needs fresh potions; clear and rewards happen once. |
| 3 lives → defeat → flee | 1 life remains at the last cleared map position; re-enter the same enemy, choose a reachable alternative, or abandon for free if allowed. |
| Win → map → abandon | Lose one life and return to town if lives remain and abandonment is permitted; zero ends the run. |
| Flee → inspect/prepare → map exit | No second life charge; save/load preserves this expedition-local coverage. Starting another attempt ends coverage. |
| Combat playback → request flee | Flee unavailable; playback/skip resolves the complete attempt and its outcome first. |
| 2 lives → defeat → flee | Defeat leaves 1; fleeing reaches zero and ends the run without returning to the map. |
| Three offers → start A → abandon → start B → abandon | Apply the exit life cost for each expedition (no second charge after paid fleeing); if lives remain, keep claimed rewards; remove A then B without replacement, progression, or shop refresh; C is the only remaining offer and cannot be abandoned. |
| Switch reservation A → B before departure | Both offers remain in the set; no cost, replacement offers, or progression. B is now reserved. |
| Start final contract C → flee → map | Life cost applies normally; C remains active. No abandonment, town visit, or mountain detour; continue until completion or run end. |
| Complete any remaining contract | Replace the entire set with three fresh offers; grant completion credit and boss stock refresh once. |
| Reserve contract → mountain → abandon | Apply the normal exit cost, with no second charge after paid fleeing. If lives remain, mountain progress resets and spends no reservation; return with the same contract reserved and the same shop stock. Life losses persist. |
| Flee at a mandatory boss | Re-entry or permitted map abandonment is available; the boss remains uncleared and its descendants remain inaccessible. The final contract cannot be abandoned. |
| White Dragon victory → town → contract | Victory remains recorded; no mountain reward or stock refresh; the same character continues contracts. Repeat ascents are defined in T5. |
| Save/load at reservation, loss, reward, or run end | Preserve the same choices, costs already charged, claim state, and ended status; no duplicate rewards or stock refresh. T6 defines storage and focused checks. |

T2 is complete: flow and life rules, slot-specific tutorial auto-equip, initial stock, contract offer lifecycle, and run-end behavior are settled. The walkthroughs cover normal completion, defeat/retry/flee, restricted abandonment, reservations, and victory continuation. T3 owns service eligibility/caps, T4 potion/blessing content, T5 authored mountain/continuation content, and T6 data/save design. M2 owns the modest run-end UI revision; T7 overall design acceptance was recorded on 2026-11-15.

### Mountain Road

**Presentation direction, revised 2026-12-05.** Ascend the Peak fades away the town menu and zooms toward Ponesville's central mountain. Keep the town's rain, thunder and artwork-anchored lightning during the zoom. Center the map and label large solid dots with place names. Available nodes are red, the selected node is green and unavailable nodes are gray. Connect nodes with dashed trails and gray out competing branches when the player chooses a path. Hover tooltips show full enemy names in larger bold type above the provisional cryptic clues. The same map displays active-ascent progress. Bottom-right Leave and Accept use the compact location sizing. Accept starts disabled and requires an explicit eligible-node selection. Hover and keyboard focus provide inspection. The first-node confirmation is titled Ascend the Mountain and warns that returning costs one life before it commits the ascent and first encounter together. Leaving before confirmation returns directly to town for free. During the ascent, Leave warns before deducting one life and resetting the ascent. A prior paid withdrawal covers that exit, and a final-life exit ends the Adventure. The authored route, branch guards and round checkpoints govern the available choices. The map is part of T10. New Adventures start the Road at Mountain Road and reach Frozen Summit through the authored routes. Round offerings use the standard random eligible draw, and entering the summit grants no gear.

- The map is fixed and inspectable before entry, with authored enemies and some choice of path.
- The first boss is the **Boarcerotops**, envisioned as a large DPS check. The final boss is the **White Dragon** at the top of Peak Deeps.
- Mountain encounters grant **no rewards**. They do not refresh town shop stock.
- Defeat, retry, flee, and abandonment use the same life rules as contracts.
- Leaving for town resets the ascent. A later visit starts over rather than retaining cleared bosses.
- Victory marks the main playthrough goal but does not end the character's run. Contracts remain playable afterward.

#### T5 route and navigation — accepted

Confirmed 2026-11-15: Boarceratops → Gormac or Ezmerelda → Yeti Chieftain → Mysterious Hermit or (Pumacorn → Banshee Harpee) → Ice Queen/White Dragon. The Hermit route contains five encounters/eight rounds; the Pumacorn/Harpee route contains six encounters/ten rounds, excluding retries.

The whole authored route is inspectable before departure, but Adventure boss descriptions use cryptic, tongue-in-cheek flavor text rather than explicit mechanic previews. This presentation amendment supersedes the earlier promise of inspectable enemy mechanics. Winning a branch encounter commits that branch. Fleeing restores the last cleared position and its still-reachable alternatives, with earlier committed branches closed and no skips past uncleared mandatory encounters. Cleared encounters cannot be replayed within the ascent. Inspection does not reveal or reroll future random finale choice pairs or expose the complete offering pool. Explain the current offered pair when presented.

#### T5 mountain presentation and Practice access — accepted direction

Confirmed 2026-11-15: discovery through facing bosses, failing and learning is intentional. For encounters before the Ice Queen/White Dragon finale, use cryptic, tongue-in-cheek flavor text on the Adventure map. Do not provide the proposed exact mechanic panels, round-by-round mechanic previews or explicit build-counter recommendations. Keep route/navigation information distinct from mechanic disclosure; detailed map layout and final flavor copy remain to be agreed.

At the finale, show and explain the two currently offered choices so the player can make an informed selection. Do not provide a browsable list of all possible offerings or reveal future pairs. Previously selected active choices remain visible under the agreed carryover rules. This supersedes earlier full-catalog inspection language; offering generation, locking and retries are unchanged.

Make all mountain bosses available in the standalone Practice Room for now, without discovery gates, with more explicit mechanic information to support learning and testing. Include their authored multi-round behavior and signature carryover, rather than static targets alone. This is intended implementation scope, not a claim that the bosses are already available. Preserve Practice/Adventure isolation; selecting or defeating a Practice boss grants no Adventure progress or resources. This does not automatically add boss access to the separate town training service. A future system may unlock Practice bosses after encountering them in a previous run; that discovery/unlock persistence system is deferred and not required now.

#### T5 mountain flavor copy — accepted provisional text

Confirmed 2026-11-15; final art/layout integration may refine this copy:

| Boss | Map description |
| --- | --- |
| Boarceratops | The road is open. He disagrees. |
| Gormac | Many have tried to knock some sense into him. His opinions remain remarkably firm. |
| Ezmerelda | Her Majesty welcomes dazzling displays. She has seen better. |
| Yeti Chieftain | Visitors are encouraged to take their time. Most find they have little choice. |
| Mysterious Hermit | The shack looks empty, but a faint light burns inside. |
| Pumacorn | Every narrow escape seems to thicken its hide—and its self-confidence. |
| Banshee Harpee | She insists you pause between verses. Longer, this time. |

#### T5 repeat ascents and contract continuation — accepted

Confirmed 2026-11-15, with C30 as the endpoint: White Dragon victory records conquest permanently for this Adventure, clears ascent-specific effects (including Mirror suppression), and returns to town after the victory presentation. Preserve character progression, wallet, equipment, remaining lives, spent resources, town stock and any unstarted reserved contract. Victory does not heal, replenish consumables, refresh stock or advance contract level. Later run death retains conquest in the run summary rather than undoing the achievement.

Keep the Mountain Road available for optional repeat ascents at the same authored difficulty. Each starts at Boarceratops with fresh route progress and boss counters; generate fresh finale offers under the ordinary locked-offer rules. Normal costs and theft apply, with no new victory payout or scaling reward. Repeats let players try the other branch or a changed build; do not add escalating mountain tiers in this phase. Show a short repeat-victory result rather than requiring the full first-conquest presentation again.

Contracts continue from the existing progression level and offer/reservation state. Before the C30 ending, completing contracts retains normal rewards and town-stock refreshes. Exhausting authored contract bosses before C30 must not end the run: reuse the roster at later contract levels, retaining level-based scaling rather than resetting difficulty or rewards to early-contract values. Cycle through the roster before reuse and avoid an immediate repeat at the cycle boundary. M6-T1 user decision, 2026-12-03: an entry is used when offered, not only when defeated; keep three fresh offers. The explicit deck mapping is recorded below. The 45-point talent cap and finite per-run service allowances do not reset. Completing C30 is the successful run endpoint: do not generate C31 or offer further expeditions in that completed run. Preserve the run summary and whether the White Dragon was conquered. Reaching C30 alone does not end the run; normal defeat/retry/life rules apply until completion or zero lives. C30 should be almost impossible but beatable through exceptional preparation and build execution, rather than an intentionally unwinnable encounter. Exact difficulty belongs to M7 after economy, item acquisition and Cathedral effects are integrated. Endless continuation may be revisited later and is outside current scope. These are accepted design rules, not implemented functionality; ending presentation follows the accepted section below.

#### T5 victory and ending presentation — accepted

2026-12-10 amendment: the final Dragon hit slows locally, followed by a close-up and dying breath. The Dragon's fire dies after the camera pulls back, and its sprite dissolves before the three victory story beats. A full ascent locks a choice of up to three distinct unowned Legendaries, and the player claims one before the conquest recap. Continue returns through the peak zoom to Town and keeps the Adventure open through C30. Retire returns to the main menu. This replaces repeat ascents and the earlier no-reward rule for the final victory. Lower Road victories retain their existing reward rules.

Confirmed 2026-11-15: first White Dragon conquest uses a full-screen defeated-Dragon or quiet-summit illustration and musical payoff, headed “Peak Deeps Conquered” with “The mountain has fallen silent. Your story continues.” Show contract level at conquest, route taken, the three selected offerings and lives remaining. Primary action: “Return to town,” with an explanation that contracts and repeat ascents remain available. Do not imply a reward payout. Record conquest before presenting the screen. Repeat victories reuse the artwork with a shorter “Peak Deeps Conquered Again” result.

Successful C30 completion uses distinct artwork/treatment, a brief ending passage, and “Contract XXX Complete / Adventure Complete.” Show primary/secondary specializations, contracts completed, remaining lives and White Dragon conquest status (including contract level at first conquest). An optional “View final build” panel shows equipment and talent distribution. Damage totals and speed are not the headline achievement. Offer “Return to title” and deliberate “Start new Adventure” actions; keep the completed result available in-session until the player leaves it. Completed Adventures cannot be suspended or resumed under the authoritative explicit Save & Quit policy.

**T7 ordering accepted 2026-11-15:** record successful C30 completion and disable further expeditions immediately. Resolve all earned reward choices, deliveries and declines through the normal reward interface and permitted inventory management before freezing the final build and displaying the ending. C30 victory ends the Adventure immediately, including while final rewards remain pending. Those rewards and the completed summary remain in-session only; Save & Quit is unavailable from that victory onward. This grants no town visit, additional fight or C31.

C30 completion does not require defeating the White Dragon. Acknowledge either conquest or the undefeated Dragon without invalidating C30 success. Share the underlying summary interface with run defeat, distinguishing outcomes through artwork, music, headings and text. Final composition/assets are implementation work; the successful endpoint and information requirements are accepted.

#### T5 closeout reconciliation

Confirmed 2026-11-15: display in-combat mechanic icons with mouse-over tooltips explaining some information about the active mechanic. Keep pre-fight map flavor cryptic; do not turn tooltips into previews of unreached phases or the hidden Queen pool. Practice provides more explicit explanations. Exact concise tooltip copy is implementation/content work; do not assume every hidden formula must be disclosed. Support the same information through keyboard focus using existing tooltip controls.

Confirmed 2026-11-15, the player takes what they have up the mountain: actual carried inventory (one potion slot initially, up to three after upgrades) is shared across every encounter/round/retry without mountain replenishment. Earlier three-potion route/finale studies were isolated balance probes, not separate allotments per segment. Applicable blessing charges are spent per attempt, town services remain unavailable during an ascent, and only specified boss state carries between rounds. This is a consistency check, not a new resource budget decision.

The asset inventory below identifies required map, boss/form, combat-location and ending visuals plus reusable/new audio for implementation; asset creation and final layout do not need to finish during T5. T6 owns state/save compatibility, M7 integrated balance, and T7 the overall design acceptance gate. The disclosure boundary and full-ascent resource policy are settled. The following inventory identifies presentation work for implementation; final artwork and layout are not T5 completion requirements.

#### T5 asset inventory — implementation planning

Inventory audited 2026-11-15 against current asset directories, icon assignments, combat icon/tooltip UI and combat background bindings. This is a coverage and reuse inventory, not a visual-quality review or authorization to generate replacement art. The user has made boss sprites and will supply/integrate them later; do not recreate them. Counts below are planning estimates and can shrink through reuse.

**Boss visuals:** nine character/form identities: Boarceratops, Gormac, Ezmerelda, Yeti Chieftain, Mysterious Hermit, Pumacorn, Banshee Harpee, Ice Queen and White Dragon. Confirm supplied coverage, dimensions, transparent bounds, facing, anchors and available animation frames at integration. Reuse the Dragon for both Dragon rounds unless a distinct treatment is needed; no new form is currently required. Derive map portraits and Practice thumbnails from supplied sprites where readable. Hermit/Pumacorn second-round changes can use status icons/tint/FX; separate sprites are not required.

**New mechanic icon estimate: 14 base designs.** Nine Queen offering icons, reusable on choice cards and active-effect chips: Frozen Vial (frosted vial), Glowing Mushroom, Chilling Kiss (icy lips), Boiling Pool (weapon in bubbling liquid), Mysterious Berries, Frosted Mirror, Cryptic Poem (rune-covered parchment), Frozen Crown, Haunting Song (spectral musical symbol). Additional upper-boss designs: Hermit studying and learned adaptation (two related designs), Pumacorn elemental evasion and hardened adaptation (two), Harpee growing cooldown curse (one). Yeti aura can reuse Slow/Suppression icons with frost treatment; a separate combined aura badge is optional. These motifs are art recommendations, not locked final art.

Do not draw separate icons for every counter/skill/round. Use numeric badges, state treatment and tooltips: Vial exposes separate physical/elemental values under one parent effect; Hermit lists affected sources; Pumacorn uses current dodge/armor/resistance state; Harpee lists affected skill cooldowns; Crown uses block/absorb totals; Mirror references the actual sacrificed item's existing icon. Active/disabled/suppressed states must remain distinguishable beyond color. Exact revealed details obey the accepted discovery policy; current Queen effects remain explained.

**Existing reusable icon/UI coverage:** assigned armor, resistance, block, absorb, dodge, crit-negation, interrupt, stun, cleanse, slow and suppression icons; Poison/Shred/Decay/Penetration/Potency and skill/item art. Use `GameIcons` assignments instead of choosing duplicate raw icon files arbitrarily. Existing `CombatStatusIcons`, `CombatEffectIcons`, `IconTooltipButton` and countdown/stack treatments provide reusable patterns, but new enemy effects, multi-round carryover and grouped counters need implementation. Icon art must read at existing small status sizes (22px) and larger effect-chip sizes (52px); review actual rendered legibility before finalizing sizes/style.

**Map and environments:** one finished mountain map based on the user's rough route concept (reference only, not production background art). Eight location treatments: mountain road, river bridge, enchanted forest, frozen pass, treacherous road/Hermit site, frozen plains, frozen cliffs, hidden ice cave. These are eight scene needs, not necessarily eight unique paintings: road/pass/cliff variants can share work; existing forest/cave biome backgrounds are reuse candidates pending visual review. No matching finished mountain-specific environment set was established by this audit. Reuse the cave across all finale rounds with lighting/FX changes.

**Supplied Road environments, accepted 2026-12-04:** use the eight original JPEGs from the user’s finished Road backgrounds folder: `mountain_road.jpg` → Boarceratops, `Bridge.jpg` → Gormac, `magic_forest.jpg` → Ezmerelda, `mountain_pass.jpg` → Yeti Chieftain, `shack.jpg` → Mysterious Hermit, `tundra.jpg` → Pumacorn, `cliffs.jpg` → Banshee Harpee, and `ice_cave.jpg` → Ice Queen and both White Dragon rounds. Preserve the artwork and existing scenic map separately.

**Road boss proportions, revised 2026-12-04:** enlarge Boarceratops and the Yeti for more imposing fights. Keep the Hermit approximately player-sized and unassuming, and mirror his Shack background horizontally. Reduce the Ice Queen; make the White Dragon the largest enemy sprite in the game. Preserve readable combat controls and health bars at both supported window sizes, and retain original source artwork.

Map UI needs node frames and available/current/cleared/closed states, readable connecting paths, branch selection, route progress and round indicators. Build simple states/lines as UI/vector elements rather than commissioning separate bitmap art for each. Derive boss thumbnails from supplied sprites. Reuse existing map, fight, clock, lock and exit symbols where suitable; verify lives/potion/blessing indicators during shared Phase 7 HUD work.

**Ending visuals:** one White Dragon conquest/summit composition, reused for repeat victory; one distinct C30 ending composition or treatment. Reuse shared summary panels, buttons and final-build equipment/talent art. A conquest mark may be a simple UI emblem; no separate achievement art collection or cinematic is required.

**Effects and audio:** cover Queen-to-Dragon transformation, phase transition, Yeti frost aura, Pumacorn evasion/hardening, Hermit adaptation, Harpee curse, regeneration and Queen offering application using existing particles/tints/shaders where suitable. Do not commission nine separate offering animations by default. Existing combat hits, block, buff/debuff and interface sounds plus cave/forest/epic music are reuse candidates. Identify mountain wind ambience, boss/finale music treatment, Harpee cry, transformation/phase cue, conquest sting and C30 completion sting; whether each needs a new file requires listening/art-direction review. No new per-boss music track is required by the design.

**Boarceratops encounter opening, 2026-12-05.** Use red for available map dots, green for the selection and gray for unavailable locations. Push toward the selected dot as the map crossfades to the Road, bring the Rogue in from offscreen and show two story beats before revealing the boss. Fade in Boarceratops, pause, push the camera in and give the sprite a brief wobble during the roar. Return to the battle framing, fade in the combat interface, then start the supplied Road fight songs in shuffled rotation with a fade at each track boundary. Keep the story and roar with Reduced Motion and hold the camera and sprite still during the reveal.

**Road encounters and Pixie Queen reveal, 2026-12-05.** Use the selected-dot zoom and backdrop crossfade for every encounter reached from the Road map. Highlight the chosen trail in yellow, mark completed encounters with a red X and darken unavailable dots. Show only the full enemy name and clue in a map tooltip. On the first approach to Ezmerelda, keep the combat interface hidden through the Rogue's run-in, the three story beats, and the sprite reveal. Use the supplied laugh during the close-up before returning to the battle view.

After a Road victory, Continue crossfades from the fight to a close-up of the cleared marker, then pulls back to the full route. Reduced Motion uses the crossfade with still framing.

**Bridge Troll reveal, 2026-12-05.** Use the same approach and reveal for Gormac at Broken Pass. The two story beats introduce the icy river and the towering ogre. Play the trimmed supplied smash during the close-up before returning to the battle view.

**Yeti Chieftain reveal, 2026-12-05.** Use the shared approach at Frostbound Gate, with the combat interface hidden as the Rogue runs in. The two story beats introduce the narrow, icy pass and the charging figure. Fade in the Yeti, push in for the mixed entrance roar and return to the battle framing before fading in the combat interface.

**Text/integration assets:** active-mechanic names and partial-information combat tooltips; explicit Practice descriptions; nine offered-choice descriptions; round-transition lines; saved accepted map flavor; exit/resource labels; conquest/C30 text; Practice boss selectors using the same portraits. Practice must exercise authored rounds and carryover, not only display a static sprite. Existing Adventure save isolation remains mandatory. Full Phase 7 town/service/potion/blessing artwork is a separate implementation inventory; this audit covers T5 mountain/ending needs and shared dependencies only.

Evidence: `project/assets/backgrounds/` (including biome images), `project/assets/enemies/`, `project/assets/audio/`, `project/assets/ui/`, `project/data/ui/icon_assignments.json`, `project/scripts/ui/combat_status_icons.gd`, `project/scripts/ui/combat_effect_icons.gd`, `project/scripts/ui/game_icons.gd`, and the combat screen's background bindings. Files/source inspected only; no engine launch, image generation or production changes.

#### T5 mountain theft — normal contract rules

The user prefers normal contract theft on the mountain. Retain native theft amounts, multipliers, triggers, combat bonuses and persistent wallet credits, including gold stolen during failed attempts. The earlier temporary combat-only tally proposal is superseded. Mountain encounters still grant no victory rewards and do not refresh stock; in-fight theft is separate from a victory payout.

The accepted life rules make leaving an incomplete ascent after combat cost a life, directly or through paid fleeing. Defeat costs remain separate; retries do not refund stolen gold or consumed resources. Normal per-fight theft counters reset with ordinary round state, while wallet gold persists. This permits deliberate life-for-gold farming; it does not permit unlimited cost-free withdrawal farming. Life restoration purchases remain finite. M7 will assess profitability, and T6 must ensure playback, skip and save/load cannot credit the same theft twice.

#### T5 Boarceratops starting profile — accepted provisional values

Revised by the user 2026-11-14: one 60-second base round (normal time modifiers), **100,000 HP, 600 armor, 60 block, 9/14 resistance (approximately 64.2857%) and 60 absorb**. Resistance matches the native physical mitigation of 600 armor: 0.75 × 600 / (600 + 100) = 9/14. Other starting defenses remain zero. This supersedes the initial 300-armor/30-block/50%-resistance/30-absorb proposal.

Target: coherent, reasonably equipped C10 physical and Poison builds clear without potions or blessings, ideally in roughly 40–50 seconds; strong targeted/farmed builds may clear faster. This is a tuning target, not an established result. Block and absorb subtract flat amounts after corresponding percentage mitigation; matching starting percentages does not imply identical practical difficulty after build-specific reductions/bypass. Compare modest generated gear against the stronger saved references, clearly distinguishing controlled equipment samples from acquisition/economy evidence. Confirmed 2026-11-15: user retained this profile after both C10 studies. These are accepted provisional starting values; integrated balance remains for M7.

**Initial C10 study (2026-11-14):** five independent native loot pools of 21 C10 Master/Epic items (two Master and one Epic per slot), shared between physical and Poison archetypes and selected separately by a single greedy undefended-target pass. Legal 36-point reference talents/macros remained fixed; no potions, blessings, Legendary effects or edited affixes in these modest equipment samples. Five held-out combat seeds per equipped build: physical 21/25 clears, successful median 41.765s, 10/25 in the 40–50s target; Poison 20/25 clears, successful median 29.887s, 1/25 in target. Six stronger saved C10 references cleared 30/30; their gear is not ordinary readiness evidence. Matched zero-block/zero-absorb diagnostics retained the same ordinary clear counts, so the flat defenses did not explain the failing sets by themselves. These controlled samples are not economy/acquisition or population success estimates. Evidence and exact loadouts: ignored `project/reports/boarceratops_20261114/`. User retained this profile on 2026-11-15 after the broader study.

**Broader C10 talent study (2026-11-14):** held the boss and all 105 previously generated ordinary candidate items fixed. Tested 13 legal 36-point talent templates across the same five pools and five held-out seeds: 325 main fights at zero starting gold, plus 25 frozen-setup 500-gold sensitivity fights for the Gilded Thief template. The original two templates reproduce all 50 prior baseline rows exactly. New templates choose equipment from the same pools and select between two authored sequences on a separate undefended training target; these are bounded prepared templates, not global talent/sequence optimization. Balanced 18/18 Bladedancer/Thief in either primary order and Shadow-primary/Thief-secondary clear 25/25; Assassin/Shadow and reversed primaries clear 24/25 and 23/25. Bladedancer18/Assassin18 and both Assassin/Thief primary orders have 0/25 clears. Thief30/Bladedancer6 and Shadow30/Assassin6 clear 25/25. Native in-fight theft remains enabled in this prototype; 500 starting gold improves the Thief30 successful median from 31.77s to 25.48s. No potions, blessings or victory rewards are granted. The later mountain theft decision retains normal persistent theft; this simulation itself did not settle that policy. Detailed templates, ranks, sequences, accounting and limitations: ignored `project/reports/boarceratops_builds_20261114/`. User retained the boss values on 2026-11-15.

#### T5 Gormac and Ezmerelda profiles — accepted provisional values

Confirmed 2026-11-15 after matched C10 tests: the user locked in both current profiles. Each has **150,000 HP and one 60-second base round**, with normal time modifiers and early victory. All defenses and native mechanics in the table below remain unchanged. Intended route identities remain elemental-focused builds preferring Gormac and physical-focused builds preferring Ezmerelda.

Further numerical tuning is deferred to **M7's integrated balance pass**, after economy, item drop rates/acquisition and Cathedral buffs are accounted for. Earlier C10 readiness and 40–55-second targets are exploratory benchmarks, not fixed acceptance gates or reasons to reopen these profiles now. Contract-level readiness may shift substantially under the revised progression systems; evaluate the full ascent, consumables, blessings and resource economy together.

| Stat | Gormac | Ezmerelda |
| --- | ---: | ---: |
| Armor | 1,200 (69.23% physical mitigation) | 100 (37.5% physical mitigation) |
| Block | 90 | 20 |
| Resistance | 35% | 80% |
| Absorb | 40 | 100 |
| Crit negation | 40% | 0% |
| Dodge | 15% | 10% |
| Interrupt | Native trigger; 1 subsequent same-skill use skipped | 0 |
| Stun duration | 750ms on native large-hit trigger | 0 |
| Suppression | 0% | 100% |
| Cleanse | None | Every 10 qualifying attack executions |
| Slow | 0% | 0% |

Retain native mechanics: Gormac interrupts the third consecutive qualifying execution and skips one later use of that skill; a direct hit of at least 12% max HP (18,000 here) triggers its stun. Ezmerelda suppression adds 1.0 to the natural Poison interval factor, not a universal elemental damage reduction; forced ticks retain native behavior. Cleansing also removes eligible physical defense debuffs, so its frequency needs matchup testing and must not erase the intended physical-friendly route. Armor alone has diminishing returns and is countered by Shred; Gormac's other physical defenses carry part of its identity. Compare both bosses using identical build/loadout samples before tuning, including the unfavorable paths. All unlisted defenses zero.

**Matched fork study (2026-11-15):** restored all 65 C10 loadouts, ranks and sequences from the broader Boarceratops study unchanged. Five seeds against both bosses: 650 zero-gold fights plus 50 matched 500-gold Thief30 sensitivity fights, with no potions or blessings. Zero-gold Gormac clears 47/325, Ezmerelda 30/325; 74 paired cases clear either, three clear both. Of 234 corresponding cases that previously cleared Boarceratops, only 74 clear either fork boss. This is a matched readiness comparison, not a sequential ascent with carried theft gold. Poison-heavy templates generally favor Gormac and physical-heavy templates favor Ezmerelda, but many fail the favorable matchup. Baseline physical clears 0/25 Gormac and 2/25 Ezmerelda; baseline Poison clears 20/25 Gormac and 0/25 Ezmerelda. Thief30 improves from 1/25 and 16/25 to 3/25 and 24/25 with 500 starting gold. Gormac produces only two macro stun flags in all zero-gold fights, while Ezmerelda cleansing is frequent; this does not isolate either mechanic's causal contribution. These provisional profiles do not yet meet the intended accessible no-consumable C10 route choice. Evidence: ignored `project/reports/fork_routes_20261115/`; exact frozen metadata and all-row enemy/accounting checks passed. User accepted these unchanged values after reviewing the study and deferred further tuning to M7; T5 proceeds to Yeti design.

#### T5 Yeti Chieftain starting profile — accepted provisional values

Confirmed by the user 2026-11-15: **150,000 HP, 400 armor (60% physical mitigation), 60% resistance, 30 block and 30 absorb**, in **one 60-second base round** with normal time modifiers and early victory. Frozen aura applies **100% Slow and 100% Suppression** from fight start through the attempt, without stacking or carrying into later encounters. Other starting defenses/mechanics are zero: no dodge, crit negation, cleanse, interrupt or stun.

Role: a sustained-output checkpoint after the contrasting fork bosses, centered on reduced action/tick frequency. Retain ordinary native counters and exceptions. Slow 1.0 multiplies ordinary resolved execution time by 2 after attack-speed timing; it does not double cooldown timers. Suppression 1.0 adds 1.0 to the natural Poison interval factor (a 1-second unmodified interval becomes 2 seconds); Echoing Toxin and other cadence modifiers retain their native formula, and forced ticks are not directly delayed by suppression. Slower skill execution can still reduce Poison application and forced-tick opportunities. Block/absorb stay lower than Boarceratops so the aura, not additional flat mitigation, defines the encounter. HP equals the preceding bosses intentionally because the timing penalties already add pressure. The user accepted this untested profile as the starting design and explicitly deferred balancing. Contract-readiness and final balance remain deferred to M7 with economy, item drops and Cathedral buffs.

#### T5 shared upper-mountain round rules — accepted

Confirmed 2026-11-14: Hermit, Pumacorn and Harpee each use two independent 60-second base rounds with normal time modifiers. End a round immediately at zero HP, including opening Death Potion victories; no overkill or unused time carries. Early victories limit learned/adaptation counts, potentially to zero with an opening potion kill. Start each next round at its own full HP and reset ordinary statuses, buffs, resources and remaining cooldown timers. Allow normal gear/sequence edits, unspent point allocation and potion preparation between rounds; town/refund restrictions remain.

Each round attempt starts any applied potion effects and spends one applicable blessing charge. Defeat costs one life; retry the failed round from its original entry state without accumulating extra penalties from failed attempts or refunding spent resources. Fleeing costs its normal additional life and preserves the current round checkpoint. Encounter victory clears that boss's adaptations/curses; ascent abandonment resets the ascent. The full three-potion carried limit spans the ascent, without replenishment.

Carry only signature state: Hermit freezes round-one per-source learning for round two; Pumacorn converts round-one dodges into round-two defenses and loses dodge; Harpee retains per-skill +5-second stacks, resets remaining timers, applies the round-two 20% multiplier and continues accumulating. Pumacorn and Harpee are separate encounters: winning Pumacorn advances the route and removes its adaptation; Harpee defeat never repeats Pumacorn within the same ascent. Thus the Hermit branch requires two successful rounds and the longer branch four, with corresponding resource/charge costs.

#### T5 upper-route starting profiles — accepted for testing

Confirmed 2026-11-14: use the following provisional starting values and compare the Hermit route against Pumacorn plus Harpee with the same saved reference builds. The three-potion maximum is shared across each entire route; it does not refresh between encounters.

| Encounter | Round | HP | Base armor | Base resistance | Signature defense |
| --- | ---: | ---: | ---: | ---: | --- |
| Hermit | 1 | 400,000 | 0 | 0% | None; learns source uses |
| Hermit | 2 | 600,000 | 0 | 0% | Frozen learned source penalties, capped 50% |
| Pumacorn | 1 | 120,000 | 0 | 0% | 30% dodge, including elemental |
| Pumacorn | 2 | 140,000 | 0 before adaptation | 0% before adaptation | 20 armor and 1 percentage point resistance per round-one dodge; resistance cap 90%; no dodge |
| Harpee | 1 | 480,000 | 200 | 50% | Per-skill cooldown growth |
| Harpee | 2 | 540,000 | 200 | 50% | Carried cooldown growth and round-two 20% multiplier |

Confirmed 2026-11-14 after the cooldown-heavy HP sweep: Harpee uses **480,000 HP in round one and 540,000 HP in round two** (3× the original test baseline). Armor remains 200, resistance 50%, and the accepted +5-second per-skill cooldown growth / round-two-only 20% multiplier are unchanged. Hermit and Pumacorn profiles remain unchanged. These are accepted provisional starting values for later integrated tuning. The studies below used their historical profiles; the original Harpee baseline was 160,000/180,000 HP. Sweep evidence: ignored `project/reports/harpee_hp_sweep_20261114/`.

All have zero starting block, absorb, crit negation and unlisted defenses. These are starting test values, not demonstrated route equivalence or final economic balance. Counter-based effects modify them under each accepted mechanic.

**Upper-route study (2026-11-14):** tested the nine fixed saved reference builds with no potions and up to three identical Speed or damage-Master potions shared across the entire route. Enumerated all four Hermit or twenty longer-route allocations on five selection seeds, then evaluated one fixed allocation per type on five separate held-out seeds. Completed 2,540 selection/evaluation/agency trials, 8,935 round records, and 3,040 unique native resolves with deterministic prefix reuse. Seventeen focused/native-parity checks, all-row damage/HP/defense/cooldown formulas, signature carryover, failed-round stops and three-potion limits passed.

Held-out fixed-macro full-route wins: Hermit 23/45 without potions, 37/45 with selected Speed allocations, 40/45 with selected damage-Master allocations; Pumacorn plus Harpee 45/45 in each strategy. Both primary C15 references fail Hermit without potions but clear the longer route; one potion in Hermit round one plus two damage-Master copies in round two rescues both to 5/5. Strong farmed and targeted builds can clear Hermit unaided. The marginal C20 physical reference fails Hermit even with tested potion strategies but clears the longer route using its native Arctic 80-second windows. Results are conditional on exact selected gear, not population readiness estimates.

Separate no-potion Hermit preparation probes change only C15 round-two macros. The second Assassin/Shadow candidate rescues 0/5 to 5/5, still dealing almost entirely Poison damage despite retained shared-Poison adaptation; altered support/skill synergy matters, not merely renaming Poison's source. Physical alternatives fail. All main physical macros have zero cooldown skills; poison macros contain only Master of Poisons, so Harpee's curse is not strongly stressed by this reference set. Native defense reductions can substantially neutralize Pumacorn adaptation. The study assumes arriving at the branch with the stated remaining inventory, not a refill or a full-ascent/finale success guarantee. No blessings/retries/acquisition economy are simulated. Hermit damage penalties used post-mitigation placement as an explicit prototype assumption; the user adopted that placement for implementation during M6-T1 on 2026-12-03. Evidence, exact per-round states, allocations, alternate macros and limitations: ignored `project/reports/upper_routes_20261114/`. No starting profiles were changed after the test.

#### T5 Hermit adaptation — accepted design

Accepted by the user on 2026-11-12 after the isolated event-frequency probes. The Mysterious Hermit is a two-round encounter: an undefended first-round DPS check followed by adaptation to observed sources. This is intended behavior, not implemented combat.

- Track each named skill separately. Count one completed execution, including additional retrigger/repeat executions; do not count individual hits within that execution separately. An executed attack that misses counts, but interrupted, cooldown-blocked, and resource-unavailable attempts do not.
- Track Poison in one shared counter: one count per active natural, forced, or repeated tick, regardless of stack count. Empty clock ticks, stack application, and stack consumption alone do not count. Damage belonging to a consuming skill uses that skill's counter; an actual separately resolved Poison tick uses Poison's counter.
- Separate elemental damage procs use their own named-source counters, once per activation rather than per damage packet. Current critical elemental procs apply Poison stacks and therefore are not separate damage instances.
- Each source loses one percentage point of damage per round-one use, capped at 50% reduction. These are accepted provisional tuning values; the probes establish the need to avoid total damage removal but do not establish an optimal cap.
- Apply only one adaptation penalty to each damage event: its skill or separate proc source, or shared Poison. M6-T1 placement accepted 2026-12-03: apply it after normal defenses and damage floors, matching the prototype. Do not also apply the originating skill's penalty to separate proc or Poison damage. Non-damage utility and buff benefits are not weakened.
- Freeze learning at the end of round one. In Adventure, keep the second phase a surprise. On the first approach, use the shack story, the Hermit’s fade-in and close-up, and his mumble. A first-round win fades out the combat HUD and leads directly to the two reveal beats, a red eye flash, and a close-up with the laugh. After the camera pulls back, give the player normal preparation for the second phase.
- In Adventure, use the supplied Rogue 10 icon to hint that the Hermit is studying the player's attacks. After the reveal, use the supplied Warrior 9 icon and show observed counts and exact penalties on hover. Unused sources retain full damage.
- Shared round transition, retry, carryover and resource rules are accepted above. The M1 design gate was accepted on 2026-11-15; implementation follows the milestone sequence.

#### T5 Pumacorn adaptation — accepted design

Accepted by the user on 2026-11-12 after the isolated dodge-count probes. The Pumacorn is a two-round encounter on the longer upper-mountain branch before the Banshee Harpee. This is intended behavior, not implemented combat.

- Round one has intrinsic 30% dodge as its only defensive mechanic, including the ability to dodge elemental damage.
- Each direct attack execution, including a repeat, receives one dodge roll; attached elemental damage shares that result. Independently triggered elemental damage receives its own roll. Each active Poison tick receives its own roll regardless of stack count. Buffs, debuff applications, and empty Poison ticks do not receive additional rolls.
- Count one adaptation stack per successful dodge roll. A dodged parent attack does not generate extra rolls for effects it never triggered.
- A dodged Poison tick still consumes its normal stacks; its damage misses.
- Round two has no dodge. Each round-one adaptation stack grants **20 armor and 1 percentage point of resistance**, with **resistance capped at 90%**. No separate adaptation armor cap is specified; the existing armor formula has diminishing returns. Display the accumulated count and resulting defenses before round-two preparation.
- In Adventure, the first approach uses the frozen-field story and a cougar growl. Use the standard dodge artwork in red with an Elemental Dodge tooltip that explains both damage types. Winning the first round fades into the revival story, a purple horn shimmer, and a close-up with the lion roar. As the HUD returns, split the dodge icon toward armor and resistance and count up to the actual adapted defenses. Keep the adaptation details on the defense tooltips after the reveal.
- Enemy-cannot-dodge effects apply to both attack and elemental/Poison dodge. Denying dodge throughout round one deliberately prevents adaptation gains and trivializes the signature mechanic.
- The 20-armor value supersedes the initial 10-armor draft; the 90% resistance cap supersedes the suggested 75% cap. Values remain subject to M7 tuning. Shared round transitions, carryover, retry and resource policies are accepted above.

#### T5 Banshee Harpee cooldown curse — accepted design

Accepted by the user on 2026-11-12, with a requested 60-second simulation check. This two-round encounter follows the Pumacorn on the longer branch. Intended behavior only; production implementation has not started.

- Each actual cooldown start adds **5 seconds** to that specific skill's accumulated cooldown penalty. Count cooldown starts, not individual damage events or free retrigger/repeat executions that do not start another cooldown.
- Only skills with a native nonzero cooldown qualify. Native zero-cooldown skills remain exempt, deliberately preserving a fallback and a favorable matchup.
- The new stack affects the cooldown started by that use. With native cooldown C seconds and n cumulative qualifying uses including the current use, round one uses C + 5n.
- Carry each skill's accumulated stacks into round two, but reset remaining cooldown timers so skills begin available. Round two alone applies the **20% increase**: (C + 5n) × 1.2. Continue adding stacks on qualifying uses in round two.
- Apply player cooldown reduction after these flat additions and the round-two multiplier. No separate stack cap is specified for the initial design; simulation and M7 tuning assess severity.
- Show the curse and expected cooldowns clearly. This supersedes the initial global-cooldown wording and the proposed 20% intrinsic penalty in both rounds.
- In Adventure, the Harpee's summit approach leads into the eagle cry. The first win leads directly into an interlude. Fade in the siren song on the singing beat while lowering the Road music. Let the song fade under the opening of the scream at the close-up, then restore the Road music. The defensive bar shows the supplied Harpee's Curse hourglass in the first phase and the Corrupted Time hourglass after the reveal. The first tooltip describes the five-second penalty. The second lists the resulting cooldown for each cooldown skill in the sequence.
- Shared round state, retry and resource policies are accepted above. Earlier probes used ordinary fight-state resets that are now accepted for this encounter.

#### T5 finale choices and Frozen Vial — accepted design

The user's revised finale is three rounds: Ice Queen, then White Dragon for rounds two and three. Before each round, present two choices drawn from a mechanic pool; the selected mechanics persist into subsequent rounds. This replaces the earlier suggested one-time selection of a fixed three-round variant. The nine mechanic designs below are agreed. Offer rules, retries, and preparation are accepted as specified below; round duration and victory conditions are accepted below; provisional starting profiles are accepted below, pending balance testing.

For the Ice Queen's first round, the Rogue enters the cave while the Road score recedes under the cave ambience. Four story beats lead to the sobbing Queen and a dimmed offering window with two illustrated choices and rules on hover. Committing the choice reveals the Queen's close-up and spoken line before the combat HUD returns with the selected offering in the defense bar. The first victory fades the HUD and starts the interlude. The Queen rises to offer the second choice, then screams in close-up. As the camera pulls back, her sprite transforms into the White Dragon. The Dragon roars in a second close-up before the combat HUD returns. The first two rounds omit the round panel. All three rounds share the centered offering cards and active-offering icons. Crown and Vial icons show their current gains. Mirror requires placing an owned Legendary in its slot. Pool and Mirror strike through suppressed item text, Berries strikes through the zeroed Attack Speed line, Kiss heals show as green numbers, and Song uses the interrupt lock marker.

After the second victory, two story beats lead to the third offering and two more follow the choice. The Dragon bursts into flames to the mixed explosion and fire-wave cue, then shakes in close-up with a roar made from the old roar, furnace and magic recordings. Use the supplied fiery Dragon sprite from the reveal through the third round, including direct Practice. All finale round panels are hidden in Adventure, with the active offering icons on the defensive bar.

The Frozen Vial deliberately creates a severe matchup for retrigger-heavy physical and Poison builds, rewarding avoidance or late selection rather than making every choice equally manageable.

- A retriggered physical skill execution that deals positive physical damage adds 0.1 percentage points of physical damage reduction. Ordinary macro attacks and automatic executions of a different triggered skill do not qualify merely because they are automatic.
- Each Poison damage tick that deals positive damage adds 0.1 percentage points of elemental damage reduction. Include active natural, forced, and repeated ticks, once per event regardless of consumed stack count. Applications and empty/zero-damage ticks do not qualify. Other elemental damage does not add stacks under the user's narrowed rule.
- Maintain independent physical and elemental counters. Apply the new increment after the triggering event; subsequent damage of the respective type is reduced globally, not only the source that built the counter.
- The accumulated penalties and ongoing mechanic carry between rounds. Selecting the Vial later gives fewer rounds of exposure.
- **Confirmed by the user, 2026-11-13:** the Frozen Vial is uncapped, and complete damage-type shutdown is intentional. At 1,000 qualifying events, additive reduction reaches 100%; damage floors at zero rather than becoming negative. Further zero-damage events cannot earn additional stacks under the positive-damage rule. No 50%, 90%, or other protective reduction cap applies.
- **Confirmed 2026-11-14:** apply Vial after ordinary damage bonuses and all enemy mitigation, matching the tested post-mitigation multiplier. Resolve each event with its incoming penalty; only positive final damage earns a qualifying increment, applied to later events. Minimum-damage rules must not restore damage at 100% reduction. If Crown also qualifies, both counters increment after the same event.
- **Confirmed conversion rule:** classify Vial by original damage type/source. Originally physical damage uses the physical penalty even when converted to elemental; originally elemental damage, including Poison converted to physical, uses the elemental penalty. A damaging retrigger of an originally physical skill increments the physical counter; a damaging Poison tick increments the elemental counter. Ordinary physical casts and other elemental damage receive their respective penalties without adding stacks. Both conversion flags still cause only one Vial multiplier per packet, based on original type. Conversion can change applicable defenses but cannot bypass accumulated Vial penalties.
- Existing simulation builds exclude damage conversion. The accepted conversion extension is a design decision, not a tested production implementation.

#### T5 finale offers — accepted

Before each round, reveal two distinct, equally likely choices from the remaining eligible mechanics. Remove selected mechanics from the pool; rejected mechanics remain eligible for later offers. Do not protect builds from difficult pairs or filter out mechanics merely because they have little effect on the current build. The player finishes a successful encounter with three different selected mechanics.

Reveal and explain only the current pair before final preparation; do not expose the complete nine-mechanic catalog in Adventure. Lock the pair when first revealed: closing preparation, changing gear, or reloading cannot reroll it. Retries retain the committed choice and any Mirror sacrifice. Abandoning and restarting the mountain generates fresh offers for the new ascent.

Mirror is eligible only when the player owns a qualifying Legendary item, equipped or carried. Either may be sacrificed; Cathedral bonuses never qualify. Eligibility uses owned items, so unequipping gear does not remove Mirror from the pool. No qualifying item means Mirror is excluded from the draw.

Before confirmation, display each offer's exact rule and relevant current information, including bonus attack speed for Berries and eligible items for Mirror. After selection, display accumulated mechanics alongside the next round's enemy stats.

#### T5 finale retries — accepted round-entry restoration

On defeat, retry the failed round rather than restarting against the Ice Queen. Restore that round's original entry state, retaining the same selected choices and incoming mechanic counters. Accumulation during the failed attempt does not worsen the next retry. Failed attempts still cost one life and consumed resources; these run-resource costs are not restored by the round-entry snapshot. Normal zero-life run termination still applies. This acceptance is specific to the finale. Preparation and carryover follow the accepted rules below.

#### T5 finale exit and cleanup — accepted

Confirmed 2026-11-14: fleeing costs the normal additional life and preserves the finale's current round-entry checkpoint. Re-entry restores that checkpoint, including committed choices, Mirror sacrifice identity, and incoming mechanic counters. Fleeing cannot reroll offers or erase penalties. Victory or abandoning the ascent clears all finale mechanics, including restoring the sacrificed item's Legendary effect. Life losses, consumed potions, and spent blessing charges are not refunded. This is temporary item-effect suppression, not permanent item alteration.

#### T5 finale preparation and carryover — accepted

Between rounds, allow normal preparation: swap equipped and carried gear, rearrange the skill sequence, spend unspent talent points under normal prerequisites, and select remaining potions. Existing town-service and talent-refund restrictions remain. Show the next pair of choices before finalizing preparation; allow inventory inspection before commitment. After committing the choice, including any Mirror sacrifice, allow final build adjustments before combat.

- Preserve all selected finale mechanics. Carry Frozen Vial reductions and Frozen Crown gains forward, with Crown gains added to the next form's own starting defenses. Keep the Mirror-selected item's Legendary effect disabled; replacement gear works.
- Reset ordinary Poison, Shred, Decay, other combat stacks, temporary buffs/debuffs, and triggered-effect counters. Reset cooldowns and combat resources to normal fight-start values. Haunting Song grants each cooldown skill its one normal use again.
- Start each new form at its own full modified maximum HP. Reset the Chilling Kiss damage-free timer. Apply Mushroom once to the new form's starting stats, and apply Pool, Berries, and Poem to the newly prepared build.
- Treat each round attempt as an attempt for resources: Use spends the potion during preparation, and the round starts its timers and spends one applicable blessing charge. Potion effects last that round attempt only. The next round or retry needs fresh potions. Failed attempts can exhaust blessings before the final round; display remaining charges clearly.

These are intended design rules, not implemented behavior. Round duration and victory conditions follow the accepted rules below.

#### T5 finale readiness — accepted direction and provisional profiles

The Dragon should normally require substantial farming beyond C10, while a clever build with appropriate gear and consumables can defeat it earlier. Favor higher starting armor and lower HP than the initial exploratory profiles. The user accepted the provisional profiles below for testing, using legal C15–C20 builds and clever C10–C12 builds. These are not yet calibrated evidence of contract-level readiness. Tune with legal builds and complete choice sequences, preserving opportunities for mechanical counters and preparation to outperform raw progression.

Current accepted starting profiles (2026-11-13, following the HP sweep):

| Form | HP | Armor | Resistance | Starting block/absorb | Other starting defenses |
| --- | ---: | ---: | ---: | --- | --- |
| Ice Queen | 192,000 | 400 | 60% | 0 / 0 | None |
| White Dragon round 2 | 240,000 | 800 | 66⅔% | 0 / 0 | None |
| White Dragon round 3 | 240,000 | 800 | 66⅔% | 0 / 0 | None |

User accepted the tested 3× HP setting: Queen 192,000 and each Dragon 240,000, retaining armor/resistance and all other starting defenses. Historical study references to 1× mean the earlier 64,000/80,000 profiles; their results are not rewritten. Selected mechanics modify the current profiles under the accepted rules. C15–C20 and C10–C12 are test brackets, not guarantees of readiness. Source baseline caps earned talents at 45 (six tutorial points plus three per completed contract) and gear contract-depth scaling at 12; later farming must be represented by gear acquisition/selection assumptions, not invented extra points or depth scaling. Simulated potion use must respect the three-potion maximum carried inventory across the finale, with no mountain replenishment.

**Provisional profile study (2026-11-13):** isolated native-engine prototype tested 20 legal physical/Poison profiles at completed C10/C12/C15/C20 across ten route/resource cases and five combat seeds each: 1,000 finale trials, 2,966 attempted rounds. Smaller selected item pools cleared 322/360 playable trials; larger farming pools 360/360; targeted early catalog-access profiles 180/180. All 100 no-choice diagnostic controls cleared. These are conditional selected-loadout results, not player-population clear rates or validated stage thresholds. Higher-stage pools are independent gear realizations, not one character's longitudinal progression. Strong C10 combinations and heavily farmed C20 builds can kill forms in seconds, limiting accumulation; maximum observed Vial penalties were 10.9% physical / 16.6% elemental and Crown gains 66 each. Mushroom/Kiss defeated some smaller-pool builds, and legal three-potion allocations rescued some failures. No starting values changed after the study.

The study respects native talent/gear caps, carries at most three potions total, and assumes one spare unequipped Legendary for Mirror. It excludes Poem, conversion builds, offer-draw probabilities, retries, blessings, economy/acquisition likelihood, and earlier ascent fights. Vial is applied after mitigation as an explicit unresolved-ordering assumption; damage-potion multipliers precede mitigation. Twelve focused invariants/native parity checks passed; independent review found no remaining material harness defect. Reproducible harness, exact loadouts, results, and detailed limitations are in ignored `project/reports/finale_profiles_20261113/`. User confirmed retaining the accepted armor/resistance values for the next tuning pass. Next balance work should establish reference loadouts and examine HP sensitivity without treating contract number alone as power. Production implementation remains pending.

**Fixed-loadout HP sweep (2026-11-13):** user authorized 2×/3×/4× HP testing with defenses unchanged, five C15–C20 reference builds and four targeted C10–C12 builds. Completed 1,800 finale trials / 5,174 rounds including 1× paired controls; all 1,345 control round records reproduce the prior study on 16 original outcome/resource/timing/count fields. Twelve native/mechanic checks and per-round raw/effective physical-versus-Poison accounting passed; every round retains the correct defense profile. Exact saved items, ranks, macros, route sequences and three-total-potion budgets were reused; no gear optimization occurred.

At 3× (Queen 192,000 HP; each Dragon 240,000 HP), the primary C15 physical reference clears Mirror→Song→Kiss 5/5, with Dragon means about 20.8/25.1 seconds. The C15 Poison reference clears Mirror→Kiss→Vial 5/5 at about 41.0/33.4 seconds, but fails Mirror→Song→Kiss 0/5 without potions; three Speed potions, one per round, rescue it to 5/5. The marginal C20 physical reference loses all tested no-potion sequences at 3× but retains potion-assisted clears. Targeted early builds remain viable. The user subsequently accepted 3× as the current starting HP; it is not a universal 30–50-second benchmark. At 4× some marginal potion rescues disappear while strong combinations remain fast.

Damage separation confirms the C15 primary references are 100% physical and about 99.8% Poison respectively in 3× diagnostic controls (effective HP damage, overkill excluded). Maximum observed Vial reductions are 47.2% physical / 22.6% elemental; Crown gains reach 173 each. Full conditional scenario results, actual damage totals/shares, remaining HP, timing, exact loadouts and unchanged study limitations are retained in ignored `project/reports/finale_hp_sweep_20261113/`. The test made no production changes; subsequent user acceptance of 3× HP is recorded in the current profile table above.

#### T5 finale duration and victory — accepted

Each round has an independent 60-second base timer. Chronos potions and other applicable time modifiers affect that attempt normally. Victory occurs immediately when the current form reaches zero HP; any remaining HP at timeout means defeat, regardless of cumulative damage before regeneration. Resolve damage events exactly at the deadline before declaring timeout; actions finishing later do not complete.

On victory, stop combat, regeneration, and further mechanic accumulation. Resolve the killing event's own qualifying Vial/Crown increment before saving carryover; later unresolved retriggers do not occur. Neither overkill nor unused time carries into the next round. An opening Death Potion victory clears only the current round and still consumes the full selected potion batch and applicable blessing charges. Round three victory completes the finale and follows the agreed mountain-victory flow. Extra time does not restore Haunting Song uses.

#### T5 Glowing Mushroom — accepted modifiers

Confirmed by the user on 2026-11-13: multiply the enemy's armor and resistance by **0.75** (retain 75%, a 25% reduction) and maximum HP by **2.5**. This supersedes the user's earlier exploratory half-defense/double-HP values. Provisional base profiles are specified in the finale readiness section.

The user explicitly intends harsh interactions between accumulated finale choices, including the Mushroom's larger HP pool potentially extending Frozen Vial exposure or increasing the absolute healing of percentage-max-HP regeneration. Do not automatically neutralize these interactions for fairness. Regeneration follows the accepted Chilling Kiss rules below.

Confirmed by the user: apply these modifiers once to each remaining round's own starting stats, then apply defense debuffs afterward. Do not compound the multipliers again across rounds. The modifier changes armor, resistance and maximum HP; it does not specify changes to block or absorb. Starting/current HP follows the accepted round lifecycle above. Do not treat illustrative effective-health comparisons as chosen phase stats or verified encounter balance.

#### T5 Chilling Kiss — accepted delay and rate

**Confirmed by the user, 2026-11-13:** use a rolling **0.5-second delay without positive damage** before regeneration becomes active. A new positive-damage event resets that delay. This replaces the original engine-tick wording. The user also accepted **3% of maximum HP per second while active**. Use the round's modified maximum HP, including Mushroom's multiplier. Healing cannot exceed maximum HP or revive a defeated enemy. Values remain subject to M7 tuning; detailed tie ordering and shared round lifecycle require implementation reconciliation. Mushroom synergy is intentional; provisional base profiles are specified above.

Current source inspection confirms event-driven millisecond combat timestamps, not a fixed simulation frame rate; retrigger children can share their parent timestamp and playback animation pauses do not advance combat time. At the user's request, compared 0.25/0.5/0.75-second rolling damage-free delays over 60-second current-engine traces. Those comparisons measure regeneration-eligible time after first damage, before choosing a healing rate or modeling the maximum-HP ceiling. The user selected the 0.5-second delay after these comparisons; the 3%/second rate was subsequently accepted. At 3%/second, potential healing equals eligible seconds × 3 percentage points of maximum HP, before full-health clipping. This is an arithmetic projection from the traces, not a new HP-aware simulation. See the M1 tracker for probe evidence.

#### T5 Boiling Pool — accepted stat suppression

Confirmed by the user on 2026-11-13: disable all weapon stat modifiers, including **Basic, Rare, and Unique special stats**, while preserving the weapon's **native damage range and Legendary effect**. The purpose is to weaken a strong source of DPS stats without removing the weapon's intrinsic damage or Legendary identity. Unique special stats and Legendary effects are distinct; the former are disabled and the latter remain active.

- Apply the burden to the weapon slot throughout the remaining finale rounds. Replacement weapons are subject to the same suppression.
- Disable the affixes and their attached forge bonuses. The user's all-stats rule includes negative stat modifiers; the earlier proposed exception retaining Drawback-category stat modifiers is superseded.
- Preserve native rarity-based weapon damage and the Legendary effect, including its effect-specific behavior. Stats from other equipment and talents remain active.
- Do not permanently edit or destroy the item. Suppression ends with the encounter; retry and exit behavior follows the accepted finale lifecycle above.

#### T5 Mysterious Berries — accepted attack-speed override

Confirmed by the user on 2026-11-13: the displayed **increased attack speed** stat is fixed at exactly **0%** throughout the remaining encounter. Apply this as a persistent final effective-stat override after gear, talents, temporary buffs, conversions and Legendary-derived additions; it is not a one-time removal of current bonuses.

- Suppress all contributions to that stat, including Fast Hands, Signet conversion, Touch of Darkness speed and Wingjammer Dash. Preserve unrelated components of mixed effects (e.g. Touch's damage, Signet's physical conversion and no-crit drawback).
- Exactly zero also replaces a net negative value. Enemy Slow remains separately applicable.
- Fancy Footwork's direct execution-time reduction, Bejeweled's minimum-execution-time proc, and cooldown reduction continue working. Ordinary skill minimum times and self-buff timing rules remain intact.
- Retrigger chance and repeat execution remain intact, though fewer ordinary casts may mean fewer trigger opportunities.
- Poison cadence uses zero for its attack-speed input, removing Hastened Poison/Accelerant's speed-derived acceleration; independent modifiers such as Wyvern's tick-rate effect remain active.
- Preserve the existing rules for stats from other sources except their attack-speed contribution. The override remains visible in the effective stats sheet and ends with the encounter.
- Kiss may exploit longer damage gaps; Vial may accumulate more slowly; Boiling Pool's removed weapon speed overlaps rather than being removed a second time. These interactions are intentional.

#### T5 Frosted Mirror — accepted item-specific suppression

The Mirror acts as a sacrifice of one chosen Legendary item's effect. **Confirmed by the user, 2026-11-13:** suppress the selected item's contribution, not the Legendary effect globally and not its equipment slot. The item itself is not described as destroyed.

- Swapping gear is deliberately allowed to bypass the penalty. Replacement items are not suppressed, including another item providing the same Legendary effect. Carrying a backup Legendary to sacrifice is preparation the user wants rewarded.
- **Cathedral-granted Legendary bonuses cannot be affected.** If the Cathedral independently supplies the same effect as the selected item, that inherited effect remains active. Suppressing one source must not clear the shared effect while an unsuppressed source still supplies it.
- This supersedes the earlier effect-identity-wide suppression wording. Do not add a slot lock or transfer suppression to replacement items.
- Equipped and backpack Legendary items are eligible; exclude Mirror from offers when no qualifying item is owned. Suppression persists through flee/re-entry and ends on finale victory or ascent abandonment; granted-skill and drawback behavior follows the accepted rules below. Do not infer permanent item destruction or permanent effect removal from the sacrifice analogy.


**Confirmed 2026-11-14 — full Legendary contribution:** suppress all benefits, granted skills, skill modifications and drawbacks belonging to the chosen item's Legendary effect. Retain ordinary item stats (including negative affixes) and native weapon damage. Independent sources, including Cathedral effects and replacement gear, continue supplying their complete behavior.

- A skill granted only by the suppressed item becomes unavailable. If another source independently unlocks it, retain that source's ordinary version and enhancements. Remove the selected item's special version/augmentation and automatic triggers.
- Examples: Nightkiss loses its sole-source Exsanguinate; Cloak loses automatic Quick Cut triggers but independently unlocked Quick Cut remains; Umbral loses its Death Strike enhancement while an independent unlock remains; Decrepit loses its special Poison Strike behavior, reverting to the independently unlocked ordinary version if available.
- Signet suppression removes both conversions and its no-crit restriction. Crits become possible again unless another active source still provides the restriction. Restored crits can feed Frozen Crown.
- Before confirmation, preview affected skills and effect changes. Normalize the sequence by removing unavailable skills, preserving remaining order, and updating retained skills to their available definitions. Permit normal preparation afterward. Cleanup restores skill availability without overwriting sequence edits made during the encounter.

#### T5 Cryptic Poem — accepted stack modifiers

Confirmed by the user on 2026-11-13: halve player-generated status and stack-based buff caps and stack applications, **rounding upward** so one-stack applications continue working.

- Apply ordinary stack bonuses first, then halve the resulting application and round up. For example, 10 becomes 5, 5 becomes 3, and 1 stays 1.
- Halve finite stack caps with upward rounding (20 becomes 10; 5 becomes 3). Uncapped effects remain uncapped.
- Do not halve consumption costs.
- Exclude one-use permission charges such as Readiness.
- Exclude finale burden counters, including Frozen Vial accumulation and the proposed Frozen Crown defense gains.
- This modifier persists through the remaining encounter under the finale-choice model. Detailed initialization of already-active stacks follows the shared round-lifecycle reconciliation.

#### T5 Frozen Crown — accepted critical-defense accumulation

**Confirmed by the user, 2026-11-13:** each critical damage event dealing positive damage grants **+1 block and +1 absorb**, and accumulated Crown defenses carry between rounds. Apply the gain after the triggering event resolves; include individual critical retriggers and critical Poison ticks, once per event regardless of consumed stack count. Noncritical and fully prevented damage do not add stacks. The mechanic remains active in later rounds and continues accumulating defenses.

Requested probes apply accumulated defenses during combat to account for flat mitigation stopping smaller hits and preventing further qualifying crits. The user subsequently accepted the tested cross-round accumulation. Carry the accumulated Crown gains, rather than copying a prior round's entire base-defense profile. **Confirmed 2026-11-14:** treat Crown gains as ordinary underlying enemy block/absorb. Calculate base defense plus accumulated Crown gains, then percentage reduction or suppression, then flat reductions. Block/absorb denial suppresses the corresponding Crown defense; armor/resistance bypass alone does not. Finders Keepers applies to base plus Crown block; Penetration/Potency and Shatter/Smoke reduce the corresponding effective defense normally, including negative-defense benefits.

Crown still accumulates on every positive damaging crit while its defenses are bypassed or suppressed. Tears temporarily suppresses the underlying defenses, not the stored count; on expiry recompute from current base plus accumulated gains and reductions still active. Carry the full Crown count between rounds, not the reduced effective defense. Ordinary debuff/potion expiry follows the accepted round rules and cannot permanently remove Crown stacks. For example, 100 Crown block with 50% block reduction and 30 Penetration yields 20 effective block; suppressing underlying block with a persistent -30 reduction yields -30 effective block.

#### T5 Haunting Song — accepted per-round cooldown lock

Each native cooldown-bearing skill has one normal use per round: when it starts a cooldown, lock that skill for the rest of the round. Reset availability at the next round, while retaining the Song's rule in all remaining rounds.

Accepted boundaries: native zero-cooldown skills remain unrestricted; free retriggers that normally bypass cooldowns still execute; ordinary cooldown reduction and running-cooldown recovery cannot clear the lock; attempts that never start a cooldown do not spend a use; track by skill identity so macro edits or re-equipping do not restore use. Existing semantics start cooldowns on completed eligible casts including dodged/interrupted attempts, but not resource-unavailable or clipped attempts.

## Town services

### Tavern

Reuse the existing opening encounters with the agreed reward and shopping changes. Introduce Ghit and the contract loop, then retain the Tavern as the quest hub. The contract selection interface must support inspection, reservation, and returning to town for preparation.

### Shop

The Pwn Shop sells gear and buys gear back from the player. Potions & Curios buys and sells potions in M4, moving the existing potion offers and card presentation from the Shop. [M4-T1](Phase_7_M4_Task_Tracker.md#t1-decisions) records approval.

Automatic gear and potion stock refreshes follow a successful **contract boss kill**. Ordinary victories, abandonment, Tavern completion, and mountain bosses do not qualify. Purchased offers sell out.

Gear retains the current paid reroll mechanics. Rerolling is an intended core method of seeking strong equipment, not incidental behavior to suppress. Potions have a separate fixed number of randomly drawn offers; gear rerolls cannot change or replenish them.

Alchemist upgrades can expand gear offer counts and improve purchase discounts. Potion stock remains fixed at three under the 2026-11-30 amendment. A separate permanent gear-reroll discount is included. **M4 gear-stock amendment, 2026-11-29:** a fresh Adventure starts with three gear offers. Two sequential upgrades expand the gear stock to six and then nine offers. Initial potion stock contains three random offers. Both initial sets are generated once at Adventure creation. The capacity and offer upgrades below specify how newly added slots fill.

**M4-T3 provisional pricing, 2026-11-30:** potion base prices start at 20/40/80/160 gold for Basic/Master/Epic/Legendary. Apply the accepted purchase discount and one-gold floor; resale remains 50% of undiscounted base price, rounded down. These implementation prices enable trading and are not final M7 balance values.

**Alchemist/relic presentation amendment, 2026-11-30:** mirror the background, omit bottom status text, and show separate relic and potion windows stacked near screen center, with larger relic cards above three smaller potion cards. Auto-open Inventory after the introduction while retaining a usable toggle. The current Adventure owns these relic upgrades (the user's “account upgrades”); they reset on a new Adventure. First entry uses three Proceed beats before revealing the store:

1. “The acrid smell hits your senses almost knocking you to the ground. Before you are an assortment of glowing jars and ancient relics.”
2. “An ancient wizard stands before you. His billowing robes and stained and singed. He barely even acknowledges you as you enter.”
3. “Speak quickly. I am not one for idle chit chat & I do not have all day.”

**Blacksmith introduction correction, 2026-11-30:** the dwarf story belongs to The Forge. Give it its own saved three-beat introduction, then reveal the existing Forge interface and Inventory:

1. “The ringing of the dwarf's hammer deafening. Sparks and magical energies dance across the room with each strike.”
2. “The dwarf after noticing your presence plunges the blade into a bucket of oil. The glowing blade sings and hisses. He tosses his hammer to the side, wipes his hands, and looks at you. From your vantage you can make out three letters craved into the head of the massive forging hammer… B.A.N.”
3. “Greetings boy, I am Min Max. What brings you into my shop in the dark of night?”

Both introductions preserve partial/completed progress through Save & Quit/Resume and do not replay once completed.

**Shop presentation amendment, 2026-11-30:** center the gear offerings low over the background, with a fixed bottom edge. Additional upgrade rows appear above existing rows. Auto-open Inventory when stock is revealed, but keep its drawer toggle usable; closing it must not move the offerings or immediately reopen it. Place a plain toggle labeled “Skip” outside the stock panel, enlarge the reroll die so it extends beyond its button background, and omit the Shop's bottom status text.

The first Shop visit has two Proceed beats before the Inventory opens and stock fades in:

1. “Gleaming armor and ornate blades sparkle and dance in the light. Some of the items in here must cost a fortune.”
2. “Welcome my friend. Please tell me what McSwindle can help you with. We have all manner of items for any adventurer… on any budget.”

Track this introduction once per Adventure, including partial progress through explicit suspension. Later visits go straight to stock and auto-open the usable drawer. Existing M4 saves without the story field start at the first beat. Trading and stock-refresh rules are unchanged.

**Alchemist reroll and slot appearance, 2026-12-02.** Use the recolored empty slot artwork from the paper-doll set for empty Backpack and Potion Belt slots. Add the Shop-style die outside the potion window. Its fee is five times the current displayed Shop reroll fee. It replaces the three potion offers, including sold slots, independently of gear and relic stock. Persist the exact potion offers and their reroll sequence, reset that sequence on contract refresh, and default older saves to the initial sequence.

**Potion rarity reveal and Magic Find, 2026-12-02.** Paid potion rerolls reveal the three committed offers in sequence, from the initial color to each offer’s full rarity. Reuse the Shop’s Skip preference and reduced motion behavior. Each generation uses current Magic Find to scale the cumulative Master-or-better, Epic-or-better and Legendary probabilities by (1 + Magic Find), bounded at 100%. The zero-Magic-Find weights remain 50/30/15/5. Apply only when generating offers and persist the exact result.

#### T3 Shop transaction rules

- Retain the purchase capacity check: gear purchases require room in carried inventory, and potion purchases require a free potion slot. Insufficient gold or capacity leaves gold and stock unchanged. Purchases deliver the item once and mark the offer sold out. There is no automatic purchase-to-equip bypass; tutorial auto-equip is a separate rule.
- Allow selling carried or equipped gear at The Pwn Shop and carried potions at Potions & Curios for their displayed resale values. Selling removes the exact owned item once and preserves current stock. Keep existing gear resale rules and use a provisional potion resale value of 50% of the undiscounted base price, rounded down. M7 tunes prices and resale. Purchase discounts leave resale values unchanged.
- Retain paid gear rerolls as a full new set at the current gear-offer count, including replacing sold-out gear slots. This paid action is distinct from automatic boss-triggered refresh and never changes potion offers or Alchemist stock. Retain the current linear fee escalation by paid rerolls within a stock cycle; apply the separate confirmed reroll discount afterward. Reset that escalation only when contract completion refreshes stock, not on service reopening, abandonment, mountain travel, or an offer-count upgrade.
- Show actual transaction prices and capacity constraints. A successful purchase, sale, or reroll commits once; canceled or rejected actions change nothing. Sold items, offer identities, and reroll counts must persist without duplication or rerolls on ordinary reload.

### Blacksmith

**Item interaction, accepted 2026-12-01:** owned gear supports dragging between matching equipment slots and the backpack, onto the Forge anvil, onto a Cathedral offering slot, or into a clearly marked Shop sell area. A valid hovered destination glows and the dragged preview snaps to that slot; leaving it removes the highlight. Invalid drops and Escape preserve ownership and state. A service drop selects the existing owned item without transferring or consuming it; only the subsequent confirmed transaction modifies, sells or sacrifices it. The Forge's item-list picker is replaced by direct placement, with keyboard/right-click alternatives retained. Presentation refinement: retain the rarity frame and center the drag under the pointer. Place a gray + sale slot outside the Shop’s right edge, labeled “drag to sell”. Center a fixed-size Forge panel with no heading or status text; drag-out clears its selection, while Escape retains it. Choose Modify or Forge before choosing the stat; omit prices on those buttons but retain fees in confirmation. Keep result details in the item tooltip. Cathedral uses the same offering pattern when T4 adds tithe controls, outcome information and confirmed rituals. Until then its offering preview must clearly show that rituals are unavailable. Keep click-to-equip/unequip shortcuts and existing capacity, phase, identity and transaction guards.

**Forge service drawer revision, 2026-12-01:** replace the in-panel stat overlay with a drawer sliding out to the right, using the user's supplied schematics as layout guidance and retaining the existing game theme. Reserve the drawer space so the artwork/item panel does not shift when opening, switching services, or rerolling. Modify and Forge always open their drawer, including with an empty item slot; empty drawers show no stats and disable the transaction control. Modify shows current item stats and a separate dice reroll button with the current gold pill. Select a stat before rolling; after the first confirmed reroll the item's established reroll slot is locked, while its displayed value and next fee update after each roll. Forge shows stat choices and a separate paid action; a successful forge permanently locks the item and disables the action. Preserve approved costs, weighted target odds and existing item restrictions. Changing or clearing the item refreshes the open drawer without spending, and Escape closes it before leaving the location.

**Forge and Cathedral slot refinement, 2026-12-01:** show staged gear only in its service slot while reserving its original position. Dragging it out, replacing it or leaving restores its Inventory display. Fit the anvil frame to the artwork, compact the main buttons and toggle drawers with their selectors. Reroll rows show the stat without numbering. The reroll confirmation reads “Only one stat can be rerolled. Are you sure?” with a saved opt-out applied on successful confirmation. The Forge drawer action reads Modify and shows the rarity-based fee in a gold pill. Its confirmation starts at Forge Odds, retaining the per-stat chances, Chaos risk and permanent lock.

**Forge action names, 2026-12-02.** The Forge remains the location name. Use Temper for rerolling and Imbue for the one-time upgrade across the selectors, drawers and confirmations. Both transaction buttons use an oversized icon and gold price pill, with a die for Temper and the purchased hammer for Imbue.

**Anvil presentation and return, 2026-12-02.** Extend the artwork to the top and side frame edges. Match the top frame corners to the bottom and clip the artwork to the curve. Use a translucent fill only on the empty anvil slot. Staged gear uses its solid rarity color and keeps the die and hammer fully opaque. Click the staged item to restore its source, or drag it to an empty unlocked backpack slot or matching empty equipment slot. The reserved original slot also accepts the item. Invalid drops leave it staged. Show updated stats in the drawer and keep inline tooltip markers, removing the successful transaction recap.

**Tooltip markers, 2026-12-02:** put a tiny die beside the committed reroll stat. Once forged, show only a small hammer on the actual forged stat. Use the existing gear tooltip styling and the purchased hammer from the pixel fantasy cursors pack.

**Backpack placement refinement, 2026-12-01:** assign each carried item an unlocked slot position. Drag to an empty slot to move or an occupied slot to swap. Equipped gear can land in any empty unlocked slot. Click unequip, purchases and rewards fill the first available slot. Equipping and selling preserve other positions. When equipment is swapped with a carried item, the displaced item takes the same backpack slot. Forge and Cathedral staging reserve the original slot. Save and resume exact positions, using packed order for older compatible saves without placement data.

**Forge presentation, 2026-11-21:** mirror the location background horizontally. Use the supplied `forge_interface.png` artwork in a compact panel with one square inventory-style gear-selection slot. Selecting equipped or carried gear previews the same owned item without transferring or consuming it. Inventory stays open alongside the panel. The two modification transactions remain M5 work.

The blacksmith offers focused, permanent item modifications through two actions:

| Action | Agreed behavior |
| --- | --- |
| Reroll | The first attempt selects the only stat slot on that item that may ever be rerolled. Each attempt rolls a stat and fresh value from that equipment slot's eligible pool, preserving Basic versus Master category. Attempts are unlimited, with per-item price doubling. Non-special stat categories, including curses, are eligible; a curse rerolls only into another curse. Chaos and Legendary gear cannot be rerolled. |
| Forge upgrade | The player chooses any eligible normal stat slot as the preferred target. It receives 80% of the targeting probability, with 20% split equally among other eligible slots; a sole eligible slot receives 100%. The upgrade permanently locks the entire item against further blacksmith rerolls and upgrades. |

Legendary items may receive the one-time forge upgrade, but only to normal stats. Their Legendary effect is never an eligible target, including an accidental target.

The original stat roll and forge bonus have separate ranges. A Cathedral max-roll blessing maximizes both components where a forge bonus exists; it does not grant a forge bonus to an unforged stat.

**Illustrative example, not balance values:** an original +3–5 stat rolls +4. Forging grants +1 from a +1–3 bonus range, making the total +5. A later max-roll blessing produces +5 original and +3 forge bonus, totaling +8. Without forging, that blessing would produce only +5.

#### T3 Blacksmith eligibility and transactions

Reroll category/item restrictions, per-item price doubling, committed reroll outcomes, and forge targeting odds are confirmed. Forge range/pricing policy, Cursed-item positive-only forge eligibility, and Cathedral lock preservation are also confirmed. Chaos forging may hit an unintended negative normal stat and make it more negative; Chaos stat rerolling remains prohibited. Special-category stats occur only on Unique gear, not Chaos gear; they are distinct from Legendary effects. No Blacksmith implementation is present in the inspected baseline.

- Work on owned carried or equipped gear in town. Editing equipped gear updates the actual build; no inventory slot is needed for an in-place modification. Reject items already forge-locked before charging.
- Confirmed reroll targets: all stat categories except special stats, subject to item restrictions. Chaos and Legendary items cannot be rerolled at all. On a Cursed item, a curse may only reroll into another eligible curse/drawback for that equipment slot; it cannot become a beneficial stat or remove the curse. Other eligible affixes retain their Basic/Master category. Fixed starter/tutorial items require an existing eligible affix and a defined roll pool/range; do not manufacture affixes on items without them.
- The first successful reroll permanently selects that item's reroll slot. Future rerolls can only use it, preserve its category and curse status, and draw from the current equipment-slot/category pool (curse-only when rerolling a curse). Retain the current legal generation rules for duplicate stats. The result replaces the old stat/value and may be worse or unchanged; there is no keep-old-result option. Show this before committing.
- Confirmed reroll price: a base fee for that item's rarity multiplied by 2^n, where n counts successful paid rerolls on that item. Fee escalation is per item and never resets on equip, inventory moves, or save/load. Canceling or failed eligibility/payment does not select a slot or increase n. Shop/reroll discounts do not discount Blacksmith actions.
- Forge targets: on Cursed items, only positive normal stats are eligible; the curse cannot receive either the preferred or accidental upgrade. On Chaos items, negative normal stats are included among potential accidental targets: if the forge misses the chosen stat and hits a negative stat, that stat becomes more negative. Special-category stats are exclusive to Unique gear and are excluded from Blacksmith modifications; Legendary effects remain excluded. Targeting odds remain 80% for the chosen eligible slot, with 20% split equally among the other eligible slots; a sole eligible slot receives 100%. Chaos forging does not permit ordinary stat rerolling.
- Resolve a forge as one modifier to the selected-by-chance slot and permanently lock the entire item against further reroll/forge actions. Ordinary eligible positive stats receive a positive bonus; the confirmed Chaos exception strengthens an accidentally targeted negative stat in the negative direction. Show targeting odds, any harmful-result risk, and the permanent lock before payment.
- Confirmed forge range policy: author separate modifier ranges per equipment slot, stat, and category, using the stat's existing units and precision. Positive-stat bonuses are positive; an accidentally targeted Chaos negative stat receives a negative modifier, increasing its harmful magnitude. Do not multiply the current rolled value; keep the original roll and forge bonus separate. This permits a forged total above the ordinary roll maximum without changing combat-wide caps. Exact range values are tuning data for M7; reject any target without a valid bonus range before charging. Forge prices use a separate base fee by item rarity, above that rarity's first reroll fee; prior rerolls do not add a discount or surcharge.
- Confirmed Cathedral lock policy: a returned/transformed version of the same item keeps its forge lock, selected reroll-slot identity, and reroll count. A transformation cannot reset Blacksmith costs or permit a second forge. If it removes the selected curse slot, do not unlock a replacement reroll slot. T4 defines which transformations preserve/change stat components; T6 defines persistent slot identity.
- Both actions charge and resolve once. Reopening or save/load cannot reroll a committed outcome or duplicate a bonus. T6 owns item identity, persisted slot selection, cost count, original roll, forge bonus, and lock storage.

#### M5-T1 provisional service fees — accepted 2026-11-30

These are implementation starting values, not balance findings. Existing undiscounted gear prices are 18/32/46/40/55/70/80 gold for Basic/Master/Epic/Cursed/Chaos/Unique/Legendary; Dojo begins at 50 gold and relics commonly cost 50/100. The accepted provisional fees make early experiments accessible and permanent upgrades a larger commitment. New Adventures start with 0 gold and earn their first gold through the Tavern.

| Item rarity | First reroll | One-time forge | Cathedral base tithe G |
| --- | ---: | ---: | ---: |
| Basic | 20 | 60 | 10 |
| Master | 30 | 90 | 20 |
| Epic | 40 | 120 | 30 |
| Cursed | 40 | 120 | 30 |
| Chaos | Ineligible | 150 | 40 |
| Unique | 60 | 180 | 50 |
| Legendary | Ineligible | 240 | 60 |

Rerolls cost the rarity's base fee times `2^successful_rerolls`; forging has no prior-reroll surcharge or discount. No Shop discounts apply to either service. Cathedral tiers are G/2G/4G with the already approved probabilities; there is no extra ritual fee. Crude has no supported current Blacksmith target and its Cathedral interaction remains deferred, without a normal ritual price/table. T3 must reject an unrepresentable or unaffordable doubled fee without changing history. M7 owns all final tuning.

#### M5-T1 provisional forge ranges — accepted 2026-11-30

Author a separate revisioned catalog keyed by equipment slot, canonical stat and category. The following magnitudes define each supported key; sharing values between slots does not merge their identities. Use the current procedural pools to enumerate generated keys and explicit authored-item normal-affix mappings to add Legendary exceptions. Do not create missing affixes or make a stat newly eligible for procedural generation.

| Normal stat | Basic-category bonus | Master/`RARE`-category bonus |
| --- | --- | --- |
| Base physical damage | Dagger/Gloves +1–2; Ring +1–3; authored other-slot normal affix +1–2 | Same slot ranges if authored |
| Base elemental damage | Dagger/Gloves/Pants +1–2; Hood/Ring/Necklace +1–3; authored Doublet +1–2 | Same slot ranges if authored |
| Increased physical or elemental damage | +5–10 percentage points | +5–10 percentage points if authored |
| Increased attack speed | +2–5 percentage points | +2–5 percentage points if authored |
| Crit chance | +1–2 percentage points | +1–2 percentage points if authored |
| Crit damage | +10–20 percentage points to the multiplier | +10–20 percentage points if authored |
| Increased all stacks | +1 | +1 if authored |
| Shred value | +1–2 armor reduction per stack if authored | +1–2 if authored |
| Increased gold | +5–10 percentage points | +10–20 percentage points |
| Shop discount or magic find | +2–5 percentage points if authored | +2–5 percentage points |
| Chance to Shred, Decay or Retrigger | +1–2 percentage points if authored | +1–2 percentage points |
| Crit applies element, Penetration or Potency | +2–4 percentage points if authored | +2–4 percentage points |
| Cooldown reduction | +1–2 percentage points if authored | +1–2 percentage points |
| Increased buff duration | +2–5 percentage points if authored | +2–5 percentage points |

Only existing supported normal affixes get keys. Other legacy/compatibility stats and all special/signature payloads are excluded unless an explicit normal-affix mapping is established; a missing mapping rejects the operation before payment. A static enumeration of all 20 catalog-listed Legendary definitions found 20 distinct Basic/RARE normal stat IDs, all covered by these accepted ranges, including authored Shred value. T2 must turn those exact slot/category exceptions into catalog coverage checks rather than silently disabling a normal stat. Cursed drawbacks are never forge targets. Chaos accidental negative targets use the negative of the corresponding Basic magnitude interval (for example -2 through -1); the preferred target is a beneficial normal stat. With no beneficial preferred target, disable forging. This beneficial-only preferred-target policy was accepted with the M5-T1 package on 2026-11-30.

Use integer points for flat damage/stacks and 0.01 increments for percentages/chances, with inclusive uniform discrete draws. Store the sampled bonus separately and derive displayed/effective total from the components. The accepted provisional bonuses have no rarity, depth or current-roll multiplier; rarity still changes the fee and original roll. This avoids scaling a bonus from an unusually large or small existing roll. Ordinary combat caps remain unchanged.

**Accepted authored original-range rule:** preserve authored fixed normal rolls as singleton original ranges `[authored value, authored value]`, including tutorial rewards and Legendary normal stats. A Blacksmith reroll replaces that original range with the appropriate procedural slot/category/rarity/depth mapping. A Cathedral rarity regeneration similarly installs the new generated ranges. Max-roll on an untouched authored fixed stat therefore leaves its original component fixed while maximizing an existing forge component. This prevents a procedural maximum from reducing a deliberately larger Legendary stat. Sign-converted ranges retain their transformed sign; purification keeps a removed selected-slot tombstone. No signature or compatibility effect is maximized or forged. These range semantics were accepted on 2026-11-30; implementation and verification belong to M5-T2 through T4.

### Cathedral

The player offers gear and a gold tithe to receive one random blessing. The offering and tithe are committed to the ritual. A dud returns nothing. A transformation blessing returns the offered item with the specified change; other results consume it in exchange for the reward or buff.

Blacksmith-modified items can be offered. A max-roll result retains their stat identities and maximizes the original and existing forge components. Purification can remove a curse while preserving the item's beneficial properties.

The terminology separates gear families:

| Family | Rarities |
| --- | --- |
| Angelic | Crude, Basic, Master, Epic, Unique |
| Demonic | Cursed, Chaos |
| Neutral | Legendary |

Cursed and Chaos are not steps between Epic and Unique on a single Angelic rarity ladder. For offerings, **quality means rarity**. A bonus for prior Blacksmith investment is deferred from the initial implementation; it does not affect either probability stage.

The probability model has two stages; T4 defines the tables:

1. **Choose a blessing block.** Offering rarity determines the block distribution. Higher reward blocks remain possible at very low odds; they are not absolutely locked out. Explicit probabilities must describe cross-family results rather than relying on an assumed linear rarity ordering.
2. **Choose a result inside that block.** The tithe reduces the odds of less advantageous outcomes and improves the distribution within the selected block, even if it is a rare higher block. It never changes block-selection odds.

Exact tables remain hidden from the player. We must design understandable offering feedback without exposing the full table. Duds are allowed and are the only unsuccessful outcome in the initial catalog: the offering and tithe are lost, with no additional harmful blessing. This does not change the separately agreed risk of worsening a Chaos stat during forging.

#### T3 Cathedral transaction rules

These service rules are confirmed. T4 owns the bounded blessing catalog, transformation eligibility, probability tables, tithe schedule, and effect interactions.

- Accept owned carried or equipped gear, including Blacksmith-modified/locked items, subject to the T4 offering table. Selecting an item previews its identity/rarity and consequences without removing it. Require confirmation before committing that exact item and the displayed tithe. If equipped, warn that a consumed result leaves its slot empty. Canceling or insufficient gold changes nothing.
- Require a positive minimum tithe, with optional higher tiers. A higher tithe improves within-block odds only; it cannot choose the outcome, eliminate all duds, or change block-selection odds. No extra flat ritual fee or Shop discount applies. T4 defines the tier schedule and qualitative feedback; M7 tunes gold costs. Defer the candidate bonus for prior Blacksmith spending so the first version depends only on offering rarity and tithe.
- On confirmation, commit the offering, tithe, and one outcome together. A dud consumes both and grants nothing. A returned transformation preserves item identity and Blacksmith history/locks, and returns to its prior equipped slot or carried location. A different gear/potion reward is a new reward, not an automatic equipment replacement.
- If a new reward cannot fit, hold that already-resolved reward pending while the player makes space or explicitly declines it. Do not silently discard rewards, reroll the ritual, or charge again. Block another ritual and expedition departure until the pending reward is resolved; allow inventory management and town selling to make space. Multi-item rewards are resolved individually. T6 owns persistence of the committed outcome and pending claims.
- Show the offering, tithe, risk of no return, and resulting consumption before confirming. Reopening, repeated input, or ordinary save/load cannot reclaim the offering, refund the tithe, or reroll a committed result. Blessing application occurs once; T4 defines duplicate/cap behavior before implementation.

**Cathedral presentation refinement, 2026-12-02:** Center the altar on the screen and put each tithe price in a gold pill. Clicking or dragging the offering out returns it to Inventory. Keep the selection and status text out of the altar panel. In the ritual dialog, show the item and selected tithe in the title and use the approved Arengesus line as the body.

**Tithe labels:** The altar presents Tribute, Payoff, and Bribe in ascending order. Each button shows its total gold price and one, two, or three gold pips for the relative chance of a premium outcome. Hover explains that a dud is still possible.

**Cathedral reveal and collection, 2026-12-03:** Offer closes the confirmation and reveals the committed result in the altar slot with the gear reward effect. Click the reward to collect it. Show multi-potion rewards in order, one at a time. Right-click a gear or potion reward to destroy it after confirmation. Inventory management, including town potion destruction, can make room while the exact draw waits. Returned gear uses its original slot. Uncollected rewards persist across Save & Quit and Resume.

The offering burns upward in the altar slot with embers and a brief brazier flare. Transformed gear reforms and receives the rarity flash. New loot rises into place, blessings use their family color, and a dud ends in smoke. Reduced motion uses a quick fade. The altar accepts collection after the reveal finishes.

Use Priest 3 for Angelic blessings and Rogue 22 for Demonic blessings. Stronger versions of common blessings keep their family art. Exclusive Legendary blessings use Paladin 26. Inheritance displays the sacrificed Legendary item's icon and its effect text. Temporary blessings show the attempt count in the altar slot. Collecting a blessing activates its effect and animates it toward the player buff area.

Blessing tooltips use the family name as the heading and put each effect on its own line. Temporary blessings append `x <remaining attempts>` to the heading. Run-long blessings use the heading alone above their effects.

#### T4 Legendary blessing scope and limits

**Confirmed (2026-11-01):** include both “retriggers retrigger again” and acquiring the sacrificed item's Legendary effect in the initial catalog. Confirmed rules and remaining compatibility questions are recorded below; the initial blessing catalog and provisional probability tables are now approved; retrigger/Poison compatibility rules are confirmed below.

**Confirmed retrigger scope (2026-11-01):** when a skill retriggers for the first time within an original cast's chain, it automatically executes once again. Each distinct skill can receive this automatic extra repeat once in that chain; later original casts start fresh eligibility. This is not a once-per-fight or once-per-run limit. Mark the skill as used within the chain before emitting the bonus execution so the bonus cannot award itself again. The run-long blessing does not stack with itself, and its automatic extra execution cannot generate further retriggers or repeat itself. Existing normal retrigger processing remains intact. For example, Stab's first retrigger in chain A grants one extra Stab; further Stab retriggers in A grant no blessing repeat; the first Stab retrigger in chain B qualifies again. Poison tick chains also qualify: the first successful Poison retrigger in each original tick’s chain grants one automatic extra Poison tick; later original ticks start fresh eligibility. Bonus skill executions use normal hit/crit rolls, resource requirements, damage, status application, and ordinary on-hit/on-crit effects, including qualifying Meditation. Preserve normal Poison tick resolution for its bonus. Suppress every effect that would generate further retriggers from either bonus, including indirect repeat generation. Existing engine depth/candidate limits remain technical safeguards, not the definition of the blessing.

**Confirmed inherited Legendary scope (2026-11-01):** all twenty current Legendary effects are eligible as they are. This supersedes the earlier case-by-case approval requirement; no further per-item eligibility interview is needed. Inherit the effect for the run, preserving its existing granted skills, conditions, drawbacks, caps, and interactions. Do not transfer ordinary item stats, weapon base damage, or forge modifiers. The same effect from inheritance and equipped gear applies once; already granted skills do not duplicate. There is no additional numerical cap beyond distinct inherited effects. The reviewed examples below document behavior rather than limit eligibility to those items. If the offering has no Legendary effect or its effect is already inherited, rolling inheritance produces a dud: consume the offering and tithe without granting an effect. Do not exclude that outcome, reroll it, or redistribute its probability. Block-selection odds remain unchanged.

Existing behavior remains the baseline, with specific compatibility changes required by Phase 7's new systems handled explicitly. Death's Door now uses missing global lives (maximum lives minus current lives), not failures against the current encounter. This confirmed change applies to equipped and inherited versions alike. Use max(1, 2 × missing global lives): ×1/×2/×4/×6/×8 for zero through four missing lives. Healing and life-cap changes update it from the resulting current/max lives.

**Confirmed inheritance group 1 (2026-11-01):**

| Sacrificed item | Confirmed inherited benefit | Confirmed limits |
| --- | --- | --- |
| Wyvern Kriss | Its Legendary effect: Poison ticks twice as fast for the run | No weapon damage, normal affixes, or forge modifier transfers. An equipped copy does not double the same effect again. |
| Mithril Karambit | Its Legendary effect: Stab and Heavy Slash gain 50 percentage points of Retrigger Chance for the run | Preserve existing eligibility/chance rules; no other skills gain this bonus. No ordinary item stats transfer; an equipped copy does not add a second copy of this effect. |
| Bandit Blade | Its Legendary effect: +1 base physical damage per 10 gold currently in the stash, capped at +100 | Recalculate as gold changes; spending lowers the benefit. No weapon base damage or ordinary affixes transfer; an equipped copy does not duplicate the effect. |

These rows are confirmed examples under the blanket eligibility rule. Interaction with separate faster-Poison blessings remains part of the later blessing stacking review.

**Confirmed inheritance group 2 — skill-granting weapons (2026-11-01):**

Each confirmed inheritance grants the named skill and its item-specific behavior for the run without the sacrificed weapon's base damage, ordinary affixes, or forge modifier. The skill uses the current build and current equipped weapon wherever its existing formula normally does. Already unlocked/granted skills appear only once; equipping the same Legendary effect does not duplicate the inherited effect. The user accepted each row and these terms individually.

| Item | Confirmed inherited effect | Interaction to preserve |
| --- | --- | --- |
| Umbral Stiletto | Grant Death Strike and its +1 base damage per active Decay stack | Retain Death Strike's existing formula, including its existing Poison interaction; the inherited item adds its Decay benefit once. |
| Decrepit Blade | Grant Poison Strike and its all-Poison-stack burst behavior | Vile of Everlasting Death allows the burst using available stacks without removing them, as already agreed for consuming skills. It does not grant stacks that are absent. |
| Nightkiss Kitana | Grant Exsanguinate and its health removal from consumed Shred | Use the current build's Shred value and actual available/consumed Shred, not the sacrificed item's old stats. Everlasting Death protects Poison only and does not preserve Shred. |

**Confirmed inheritance group 3 and interactions (2026-11-01):**

For each row, transfer the listed Legendary effect for the run, but not ordinary item stats, weapon damage, or forge modifiers. An equipped copy of the same effect does not duplicate it. Different approved inherited effects retain their normal interactions.

| Item | Confirmed inherited effect | Limits/interactions |
| --- | --- | --- |
| Bejeweled Push Dagger | Retain its 40% chance to use the skill's minimum execution time | Preserve cooldown/readiness restrictions and existing timing floors. Current code uses minimum execution time; “instantly” in its display text is not a new zero-time cast rule. |
| Crown of Concertation | Retain its doubling of existing self-buff magnitudes, including applicable Meditation/Dash effects | Preserve existing scope; do not newly double potions, permanent Cathedral stat bonuses, durations, stack caps, or the extra-retrigger blessing. |
| Helm of the Samurai | Retain Meditation on qualifying retriggers: +20% damage per stack, up to 5, with 3-second base duration | Preserve current stack/duration modifiers and Crown interaction. The new blessing's automatic bonus execution also grants Meditation when it otherwise qualifies, but still cannot generate further retriggers. |

The confirmed Samurai bonus-execution rule settles only its Meditation interaction, not blanket permission for other proc effects on the new blessing's extra execution.

Compatibility review must include effects that reference a weapon, current lives/attempts, crit conversion, proc eligibility, or cooldowns. In particular, update Death's Door's old missing-attempts description and calculation to the agreed missing-global-lives basis; preserve the agreed legacy multiplier sequence on that new basis. T6 owns persistence of inherited effect identities and granted skills.

**Confirmed Death's Door formula (2026-11-01):** missing lives = maximum lives − current lives; multiplier = max(1, 2 × missing lives). This retains the old multiplier progression rather than adding +100% per life: full lives ×1, one missing ×2, two missing ×4, three missing ×6, four missing ×8. It applies equally to equipped and inherited effects. At zero lives the run ends, so no further combat benefit is available. Update player-facing wording to match the formula rather than describing it as a simple additive +100% per missing life.

**Confirmed transformation eligibility:** if the rolled transformation cannot apply to the offered item, it is a dud: consume the offering and tithe and grant nothing. Do not reroll, redistribute weight, or select a different blessing block. Examples include curse removal without a curse and a Unique-special-stat reroll on a non-Unique item. This matches invalid/duplicate Legendary inheritance handling.

**Confirmed item transformation rules (2026-11-01):**

- Chaos sign conversion flips the sign of negative rolls, preserving their magnitude: -4 becomes +4. Apply this to negative original-roll and existing forge-modifier components; positive components remain unchanged. It does not reroll values, change stat identities, create a forge bonus, or clear the item's Blacksmith lock/history.
- Max-roll means maximize benefit, not blindly choose the numerically largest magnitude. Positive components take their most beneficial allowed value; harmful components take their least harmful allowed value. Resolve original rolls and existing forge modifiers against their separate legal ranges. Do not invent a forge component or remove a negative stat merely because it is harmful; if its entire legal range remains negative, use the least harmful value in that range. Preserve identity and Blacksmith history/locks.
- Purification of a Cursed item removes the curse while preserving positive stats, existing positive forge bonuses, identity, and Blacksmith history/locks. If the removed curse was the permanently selected reroll slot, no replacement slot becomes selectable. Purification of an item without an eligible curse is an invalid transformation and therefore a dud.

**Confirmed rarity and special-stat transformations (2026-11-01):**

- A target-Master or target-Epic upgrade accepts any lower Angelic rarity, not only the immediately preceding tier. Use the Angelic order Crude → Basic → Master → Epic → Unique; Cursed, Chaos, and Legendary are not lower Angelic rarities. An equal/higher or other-family offering yields a dud for that outcome. Crude's separately reserved hidden-unlock route remains TBD; this general eligibility rule does not assign it normal ritual probabilities.
- On a successful rarity upgrade, regenerate the item's stats using its equipment slot and target rarity's generation rules, rather than preserving old rolls and adding slots. Preserve item identity and agreed Blacksmith lock/history. Retain the existing forged slot and regenerate its forge bonus using the new stat’s separate eligible forge range; do not transfer an old numeric bonus into incompatible units. This preserves the one existing forge, not an additional forge. The item stays forge-locked. Keep the selected Blacksmith reroll slot at the same position/category and retain its reroll count even though its stat is regenerated; new slots do not become alternative reroll targets. Do not add a forge component to a previously unforged item.
- Unique special-stat reroll replaces only the special stat using that equipment slot's legal special-stat pool, allowing the same result. Preserve normal stats, rolls, existing forge modifiers, identity, and Blacksmith locks/history. It is a Cathedral transformation, not a Blacksmith reroll: it neither increments the Blacksmith reroll count nor selects/replaces its one permitted reroll slot. A non-Unique offering is ineligible and yields a dud.

**Crude offering exception — explicitly TBD:** accept Crude gear for a hidden unlock, whose condition, result, cost/tithe behavior, repetition rules, and presentation remain undecided. Do not assign Crude the Basic probability table or silently make it a normal ritual/dud. Treat this as a user-directed separate interaction requiring design before implementation. The hidden unlock is not approved as a new progression system or specified reward merely by this placeholder.


#### Approved initial blessing blocks

The initial catalog is approved. Detailed effect, eligibility, stacking, and probability rules below govern these summaries; numerical strengths and odds remain provisional for M7 tuning.

| Block | Results |
| --- | --- |
| Basic | Nothing; return the offering upgraded to Master; +1 base physical and +1 base elemental damage for 3 attempts. |
| Master | Nothing; random Basic item; return the offering upgraded to Epic; +3 base physical and +3 base elemental damage for 5 attempts. |
| Epic | Nothing; random lower-level Angelic item; random Cursed item; random potion; maximize the offered item's stats; +5 base physical and +5 base elemental damage for 10 attempts. |
| Unique | Nothing; random lower-level Angelic item; random Demonic item; random potion; maximize item stats; reroll the special stat; a run-long buff to base damage, crit chance, attack speed, magic find, or shop discount. |
| Cursed | Nothing; random Angelic item; random potion; return the offering without its curse; disable Block, dodge, and Absorb together for 5 attempts; +100% crit damage for 2 attempts. |
| Chaos | Nothing; random Cursed item; random Angelic item; random potion; return the offering with all values changed to positive; disable Block, dodge, and Absorb together for 5 attempts; +100% crit damage for 2 attempts. |
| Legendary | Nothing; random lower-level item; 2 random potions; run-long base damage, crit chance, attack speed, magic find, or shop discount; all attacks inflict poison; +10 poison stack maximum; retriggers retrigger again; acquire the sacrificed item's Legendary effect; restore 1 life (dud if full); disable Block, dodge, Absorb, and cleansing together for 10 attempts; +200% crit damage for 5 attempts; poison ticks 100% faster for 5 attempts; +10 seconds for 5 attempts; +100% gold rewards for 5 attempts. |

**Confirmed temporary damage, defenses, and restoration (2026-11-01):**

- Basic, Master, and Epic damage outcomes each grant both base physical and base elemental damage: +1 to each for 3 attempts, +3 to each for 5 attempts, and +5 to each for 10 attempts, respectively. These are single combined outcomes, not a random choice of damage type. Use the existing base-damage stats and their normal scaling.
- Cursed/Chaos defense suppression is one combined outcome disabling Block, dodge, and Absorb for 5 attempts. The Legendary version combines those mechanics with cleanse prevention for 10 attempts. Preserve beneficial negative Block/Absorb contributions; the effect prevents positive defensive mitigation rather than deleting accumulated reductions. This replaces the separate-one-mechanic proposal.
- The Legendary-block life reward restores one missing life without increasing maximum lives or spending an Alchemist restoration allowance. At full lives the result is a dud; consume the offering/tithe without refund, reroll, or probability redistribution. No restoration can revive a run that has already ended.

**Confirmed temporary and run-long buff values (2026-11-01):**

- Cursed/Chaos crit damage adds +1.0 to the crit multiplier for 2 attempts; Legendary adds +2.0 for 5 attempts. Thus an otherwise ×2 crit becomes ×3 or ×4, respectively. These are additive bonuses, not multipliers of the existing crit multiplier.
- Three separate Legendary temporary outcomes last 5 attempts each: double Poison tick rate; add 10 seconds to the fight; or double encounter victory gold after build bonuses, excluding theft, sales, and other gold sources. Duplicate/cross-source combination rules are defined below.
- Run-long stat buffs are five separate outcomes in Unique and Legendary blocks, with the following approved provisional magnitudes for M7 tuning:

| Outcome | Unique block | Legendary block |
| --- | --- | --- |
| Dual base damage | +3 base physical and +3 base elemental | +6 base physical and +6 base elemental |
| Crit chance | +5 percentage points | +10 percentage points |
| Increased attack speed | +10% | +20% |
| Magic find | +10% | +20% |
| Shop purchase discount | +5 percentage points | +10 percentage points |

Use the existing corresponding stat semantics and normal caps. Shop discount applies to gear/potion purchase prices, with the agreed one-gold floor, and not to rerolls or other services. Repeated permanent bonuses add under the confirmed stacking rules below.

**Confirmed blessing stacking and poison outcomes (2026-11-01):**

- Repeated run-long numeric stat blessings add their bonuses without a separate blessing-specific cap. Normal stat caps and the one-gold purchase-price floor still apply. Do not replace a weaker permanent blessing with a stronger one or treat the repeated numeric reward as a dud solely because its type is already owned.
- Temporary blessings stack their strengths and retain independent remaining-attempt counters, including identical repeats and different-strength versions. Do not merge them into extended duration or suppress weaker versions. Each applicable counter advances once per actual combat attempt, whether won or lost, including an immediate Death Potion victory; training advances none. Binary suppression cannot disable a mechanic twice, but independent instances retain their timers so suppression persists while any relevant instance remains active.
- Two separate run-long Legendary poison outcomes are approved: add one Poison stack on each connected attack, using normal stack-application bonuses; or increase maximum Poison stacks by 10. These do not alter the fixed stack payloads of potions. Both outcomes may be acquired repeatedly with no separate blessing cap: add +1 attack-applied stack and +10 maximum stacks per acquisition. Apply the summed cap bonus after the build’s normal cap; a gear-set cap of 40 plus two cap blessings becomes 60. Combine the attack-applied blessing stacks before applying normal application bonuses once, rather than granting extra application bonuses independently for each acquired copy.
- Confirmed victory-gold formula: resolved victory gold after build bonuses × (1 + selected Midas copies) × (1 + active +100% gold blessings). Bonuses add within each source group, and the potion total multiplies the blessing total. One Midas plus one blessing gives ×4; one Midas plus two blessings gives ×6. Theft, sales, and other gold sources remain excluded. Each blessing keeps its own attempt counter.
- Confirmed Poison-rate formula: active +100% rate blessings combine into a multiplier of (1 + active rate blessings), then multiply the build’s existing tick-rate factors, including Wyvern’s separate ×2. Wyvern plus one blessing gives ×4 base rate; Wyvern plus two gives ×6, before any other existing rate factors. Owning an inherited and equipped Wyvern effect still counts only once. Potion duplicate rules remain unchanged.

An encounter-limited blessing consumes one duration charge per actual combat attempt, whether the player wins or loses. Training consumes none. Permanent blessings last for the remainder of the current run.

**Confirmed generated reward pools (2026-11-01):**

| Outcome | Eligible rarities, equally weighted |
| --- | --- |
| Epic-block lower Angelic item | Basic, Master |
| Unique-block lower Angelic item | Basic, Master, Epic |
| Legendary-block lower item | Basic, Master, Epic, Unique, Cursed, Chaos |
| Unrestricted random Angelic item | Basic, Master, Epic, Unique |
| Random Demonic item | Cursed, Chaos |
| Explicit Basic or Cursed item | The named rarity only |

Choose the gear slot uniformly among all seven slots, then use existing generation rules for the selected slot/rarity. These pools exclude Crude and Legendary items. They are explicit reward distributions, not a linear ordering of Angelic and Demonic rarities.

Cathedral potion rewards use Basic/Master/Epic/Legendary probabilities of 50%/30%/15%/5%, then uniform selection among that rarity's available potion types. A two-potion outcome makes two independent draws; duplicates are allowed. Apply the agreed pending-reward capacity rules.

#### Confirmed provisional Cathedral block probabilities

These percentages were approved on 2026-11-01 as provisional values for later M7 tuning. Rows are offering rarity; columns are the selected blessing block. Each row sums to 100%. Tithe does not alter this roll. Crude is omitted because its hidden-unlock interaction remains TBD.

| Offering | Basic | Master | Epic | Unique | Cursed | Chaos | Legendary |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Basic | 85 | 12 | 2 | 0.4 | 0.3 | 0.2 | 0.1 |
| Master | 20 | 60 | 15 | 2 | 1.5 | 1 | 0.5 |
| Epic | 8 | 17 | 50 | 15 | 5 | 4 | 1 |
| Unique | 3 | 7 | 15 | 55 | 10 | 7 | 3 |
| Cursed | 8 | 12 | 20 | 5 | 45 | 8 | 2 |
| Chaos | 3 | 7 | 15 | 10 | 15 | 45 | 5 |
| Legendary | 2 | 3 | 10 | 15 | 10 | 10 | 50 |

Design rationale: Basic/Master usually select modest blocks but retain small chances of every block. Angelic progression increasingly favors Epic/Unique. Cursed and Chaos favor their own distinct blocks while keeping explicit cross-family chances. Legendary offerings favor the Legendary block but do not guarantee it. A block roll is not a successful reward: duds and invalid transformations remain possible in the second stage. Higher tithes cannot repair an inapplicable transformation by changing eligibility or redistributing its weight.

Confirmed tithe structure (2026-11-01): three levels, costing G, 2G, and 4G for the offering's rarity. The [M5-T1 provisional service fees](#m5-t1-provisional-service-fees--accepted-2026-11-30) set the accepted starting G values; final tuning remains M7. All three preserve the block table. The approved provisional within-block outcome groups/weights are defined below.

#### Confirmed provisional within-block tithe weights

Approved on 2026-11-01 for later M7 tuning: select one of the three groups below, then choose uniformly among that block's individual outcomes in the selected group. Each permanent stat buff is an individual outcome. These are content groupings, not a claim that an outcome is better for every build/offering.

| Tithe | Explicit dud | Standard outcomes | Premium outcomes |
| --- | ---: | ---: | ---: |
| G | 30% | 40% | 30% |
| 2G | 20% | 35% | 45% |
| 4G | 10% | 30% | 60% |

| Block | Standard outcomes | Premium outcomes |
| --- | --- | --- |
| Basic | Temporary +1 dual base damage | Upgrade offering to Master |
| Master | Random Basic item; temporary +3 dual base damage | Upgrade offering to Epic |
| Epic | Lower Angelic item; random Cursed item; random potion | Maximize offering stats; temporary +5 dual base damage |
| Unique | Lower Angelic item; random Demonic item; random potion | Maximize offering stats; reroll special stat; each of the five permanent stat buffs |
| Cursed | Random Angelic item; random potion | Purify offering; combined defense suppression; temporary crit damage |
| Chaos | Random Cursed item; random Angelic item; random potion | Flip negative signs; combined defense suppression; temporary crit damage |
| Legendary | Lower item; two random potions; restore one life | Each of the five permanent stat buffs; attack-applied Poison; Poison cap; extra retrigger; inheritance; combined defense/cleanse suppression; temporary crit damage; faster Poison; extra time; victory gold |

Invalid transformations, unavailable inheritance, and full-life restoration still become duds after the draw, without redistribution. Therefore the explicit-dud percentage is not the total failure probability. Paying more can increase actual failure risk for offerings incompatible with a block's premium transforms; it does not guarantee a more useful result. This accepted tradeoff must remain visible in ritual risk presentation.

The Crude hidden-unlock interaction remains explicitly TBD at the user’s direction and requires separate design before that interaction is implemented. Do not substitute a normal ritual or dud for it.

#### T4 design checkpoint and paper checks

The sixteen-potion catalog and normal Cathedral blessing catalog are defined. Crude hidden-unlock behavior is explicitly deferred; additional suggested potions, harmful ritual outcomes, and prior-Blacksmith-investment bonuses are excluded. M7 tunes numbers/economics, T6 defines persistence, and T7 retains overall design acceptance.

- First Stab retrigger grants one bonus; later Stab retriggers in that chain grant none. A later original cast qualifies again. Poison follows the corresponding original-tick chain rule. Neither bonus generates further retriggers.
- Everlasting Death preserves available Poison while granting the consuming operation’s normal effect and consumption-triggered bonuses. No unavailable stack count is invented; cleansing remains possible unless separately disabled.
- Temporary strengths add with independent attempt counters. An immediate Death victory advances each applicable counter once; training advances none.
- One Midas plus two gold blessings gives ×6 victory gold after build bonuses. Wyvern plus two rate blessings gives ×6 base Poison rate before other existing factors.
- Each block row and tithe group row totals 100%. Invalid transforms remain additional duds without redistribution. Highest-tithe Unique uses 10% explicit dud, 30% standard, 60% premium, uniformly split within each group.
- Rarity regeneration retains forge lock and reroll history, regenerating the existing forge bonus for its new stat. Pending multi-item rewards retain their committed draws while resolved individually; no reload reroll or departure while unresolved.

These are design consistency checks, not runtime tests or balance evidence.

### Alchemist

Potions & Curios sells potions and presents permanent improvements for the current run as ancient relics. Bag of Holding increases Backpack capacity by three slots. The potion stock and rotating upgrade offers are separate. The Alchemist also offers life restoration.

The catalog includes increased maximum lives, life restoration, increased Backpack and Potion Belt capacity, expanded gear offers at The Pwn Shop, expanded potion offers at Potions & Curios, a purchase discount, and a gear reroll discount.

The Alchemist offers a changing subset of the available upgrade catalog, rather than every upgrade being permanently available. Each upgrade/level has a finite purchase allowance for the current run. Once its allowance is exhausted, it no longer appears. Two maximum-life upgrades and four one-life restorations are confirmed; the remaining catalog counts are specified below. Levels are offered in order. Purchases and exhausted allowances persist for the run and do not carry into a new Adventure.

#### T3 Alchemist offers and upgrades

**Confirmed:** the offered subset refreshes only after successful contract completion. Abandonment, tutorial completion, mountain encounters/victory, reopening the service, and save/load do not refresh it. Purchased offers remain sold out until the next qualifying refresh; buying does not immediately replace them. Buying +1 maximum life also grants +1 current life: 1/3 becomes 2/4, preserving the existing missing-life deficit. This is distinct from a restoration purchase. The earlier proposed six-life cap and permanently available restoration menu are not accepted rules.

- Generate three distinct random upgrade types per set, with levels offered in order as specified below. Use the catalog allowances below. Refreshing offers must not reset purchase allowances or make exhausted upgrades available again. A refresh rerolls the offered subset, but does not guarantee different upgrade types when the eligible pool is small.
- **Confirmed:** ordinary life restoration belongs to the rotating finite offer pool. It is not a separate repeatable service. Each successful restoration uses its finite allowance and leaves that offer sold out until refresh, like other upgrades. Each restores one life, with four purchases total per run and at most one restoration offer per set. The per-life fee is fixed; offers may appear at full lives, but purchase is disabled while full.
- Offer selection, purchases, and remaining allowances must survive reopening and save/load without rerolling or granting twice. T6 defines their storage and focused checks.
- Transaction behavior: show the upgrade effect, resulting values, remaining allowance, and price before purchase. Charge and grant once only on success. Insufficient gold, unmet eligibility, canceled confirmation, or repeated submission of the same transaction changes nothing. A maximum-life upgrade remains useful at full current lives because it increases both current and maximum lives.
- Prices should distinguish lasting capacity/discount improvements from consumable restoration; exact amounts belong to M7. The catalog's steps and counts determine the effective caps. Confirmed level pricing uses a separate base fee per upgrade type, multiplied by its level number (B, 2B, 3B). The first maximum-life upgrade should cost more than a one-life restoration because it adds permanent capacity as well as a current life. Exact base fees are deferred to M7; restoration retains its fixed per-life fee.

Shop transaction rules and Alchemist level-price relationships are confirmed. These services are available in town while the Adventure is alive; they cannot revive a zero-life run or bypass expedition commitments.

#### Alchemist selection and life catalog

Selection count, ordered levels, and life-catalog counts below are confirmed. Restoration uses a fixed per-life fee (amount deferred to M7) and may appear at full lives, with purchasing disabled until a life is missing.

- Generate three offers once at Adventure creation, then reroll on each contract completion. Choose uniformly among eligible upgrade types without duplicate types in the same set. Show fewer than three if fewer types remain; show an exhausted-catalog message if none remain. Unpurchased offers can reappear in later sets, and merely appearing does not consume their purchase allowance.
- For upgrades with multiple levels, offer only the next unpurchased level. A purchase unlocks later levels for the next refresh, not for immediate replacement. The catalog will specify the effect and finite allowance for each level; selection must not jump over prerequisites.
- Confirmed maximum-life catalog: two sequential +1 upgrades, each purchasable once per run. Starting at 3 maximum lives, buying both reaches 5; each also grants +1 current life.
- Confirmed restoration catalog: four purchases per run, each restoring one missing life, with at most one restoration offer per set. Use a fixed per-life fee tuned in M7. Keep restoration eligible to appear at full lives, but disable purchase while full; this lets an unpurchased offer remain useful after a permitted abandoned expedition. A disabled or unpurchased offer does not consume the allowance.
- Paper checks: purchase one of three offers and retain two plus a sold-out entry; abandon a contract and retain that same set; complete a contract and reroll only eligible types; exhaust an upgrade and never offer it again; reopen/reload without rerolling or replenishing. Remaining life counts and offer state carry forward independently.

#### Capacity and offer upgrades

The following starting capacities and upgrade counts are confirmed. Each listed upgrade level is purchased at most once, in order, through the rotating Alchemist pool. New Shop slots fill immediately on purchase.

| Upgrade type | Starting value | Agreed levels | Result after all levels |
| --- | --- | --- | --- |
| Carried gear capacity | 3 unequipped items | One upgrade, +3 slots | 6 carried items; equipped items remain separate |
| Potion capacity | 1 slot | Two levels, +1 slot each | 3 potions; one potion per slot |
| Gear offers in Shop | 3 offers | Two levels, +3 offers each | 9 gear offers (3 → 6 → 9) |
| Potion offers at Potions & Curios | 3 offers | No upgrades (removed 2026-11-30) | 3 potion offers |

Apply inventory-capacity increases immediately. Each gear-offer upgrade fills three new slots; potion stock stays at three. Append the new offers as part of the purchase and retain existing offers and sold-out entries. Use the larger gear count on future paid rerolls and the larger gear stock count on qualifying refreshes. Each upgrade affects only its own stock. Save/load and repeated confirmation preserve the exact offers without appending them again.

#### Relic names, supplied artwork, and owned display

User-approved 2026-11-30. Artwork is copied unchanged from `F:/Data/Junk/DPS Game/Purchased Sprites/Rpg Icon Pack/` into `project/assets/ui/relics/`.

| Effect / level | Relic name | Supplied icon relative to pack |
| --- | --- | --- |
| +3 Backpack slots | Bag of Holding | Misc. Items/39.png |
| Potion Belt 1 → 2 | Demonhide Sash | Armor/Belts/25.png |
| Potion Belt 2 → 3 | Belt of the Giants | Armor/Belts/34.png |
| +1 maximum and current life, twice | Eagle Feather | Armor/Trinkets.Amulets/56.png |
| Gear offers 3 → 6 | Silver Guild Coin | Misc. Items/13.png |
| Gear offers 6 → 9 | Golden Guild Coin | Misc. Items/16.png |
| Purchase discount 0% → 5% | Sneezing Power | Loot/Monster loot/43.png |
| Purchase discount 5% → 10% | Hypnotic Dust | Loot/Monster loot/63.png |
| Reroll discount 0% → 10% | Burnt Sage | Loot/Monster loot/83.png |
| Reroll discount 10% → 20% | Mandrake Root | Loot/Monster loot/89.png |
| Restore one missing life, four times | Blood Ruby | Minerals/23.png |

Show owned relic icons at the bottom left across Adventure screens in purchase order. Buying a higher level removes its predecessor and adds the higher version at the newest position. Eagle Feather and Blood Ruby retain their first-purchase position and show `icon × count` as subsequent purchases accumulate. Preserve this order and counts through explicit suspension/Resume. No potion-stock increase remains in the eligible pool. Existing M4 saves containing that unpurchased offer replace only that retired slot with an eligible relic, retaining other stock.

Provisional M4 base fees are 50 gold per type, with level multiples 50/100 for two-level upgrades; Blood Ruby stays 50 gold for each purchase. These implementation values use the approved provisional-pricing policy and remain subject to M7 tuning. Shopping discounts do not reduce relic fees.

#### Discount upgrades

The following discount upgrades, their effects, and level-price relationships are confirmed.

- Purchase discount: two sequential upgrades, each adding five percentage points on gear purchases at The Pwn Shop and potion purchases at Potions & Curios, for ten percentage points total. Apply to remaining offers without retroactive refunds. Combine additively with existing build discounts and retain the one-gold floor. Resale, relics, life restoration, gear rerolls, and other town services use their own pricing rules.
- Gear-reroll discount: two sequential upgrades, each adding ten percentage points of discount on the paid gear-reroll fee, for twenty percentage points total. Keep this separate from the purchase discount; potion offers remain unaffected by gear rerolls. Retain existing reroll cost escalation and apply the discount to the resulting fee with a one-gold floor.
- Confirmed pricing: Alchemist upgrades use a separate base fee per type and level multiples B, 2B, 3B. Exact base gold amounts remain for M7. Restoration has the separately confirmed fixed price. Shop discounts do not automatically reduce Alchemist upgrade prices.

### Weapon Master

**M3-T1 decisions accepted, 2026-11-23:** tutorial refunds of confirmed ranks and reallocations use the existing detached allocation draft. Yes commits the complete revised allocation; No returns to editing. Explain free tutorial editing in the confirmation copy. Paid respecs begin at 50 gold and double after each successful paid respec; free tutorial refunds do not advance the price. Adventure training simulates theft and pays the stolen gold to the real player wallet, superseding the earlier no-training-income rule. This repeatable income is included in the M7 economic audit. These are intended rules; M3 implementation remains pending.

- Spending unspent talent points is free and possible anywhere.
- During the Tavern tutorial, respecs are free and available through the talent interface.
- After the tutorial, respecs occur only at the Weapon Master. They refund all allocated points and do not change the primary or secondary subclass.
- Paid respec prices double after each successful paid respec: B, 2B, 4B, 8B, and so on. Free tutorial refunds do not advance the price; the provisional base fee B is 50 gold (accepted 2026-11-23), with final tuning in M7.
- The first completed contract visibly awards the secondary-subclass unlock. Claim it through Talents wherever editing is allowed: confirm one of two fixed random options, both distinct from the primary. Reopening Talents cannot reroll the choices.
- Training uses the player's actual gear and current talent allocation against a dummy with adjustable mechanics. Reuse the Practice Room presentation where useful, without its gear editor or hypothetical talent allocation.

#### T3 Weapon Master service rules

Respec price doubling, full-respec transaction rules, and free permanent secondary claiming are confirmed by the user on 2026-10-31. Training controls, persistent Adventure build edits, and active-blessing-only training are also confirmed. Service rules below consolidate those decisions with the existing build-consistency behavior. Existing requirements above and T2's departure/expedition rules remain in force. Final gold amounts belong to M7.

| Action | Eligibility | Result |
| --- | --- | --- |
| Spend points | Unspent earned points and a valid talent prerequisite; no active combat resolution | Spend points at no gold cost through the normal talent interface, including outside town. This does not count as a respec. |
| Tutorial refund | Tutorial not yet completed; no active combat resolution | Preserve free talent-interface editing. Tutorial refunds do not increment the paid-respec count. |
| Paid full respec | At the Weapon Master after tutorial completion, at least one allocated point, and enough gold | Refund every allocated point across both selected trees. Retain earned points, subclass identities, gear, and pending secondary offers. Charge once and increment the run's paid-respec count once on success. |
| Claim secondary | First contract completed, saved secondary offer pending, no secondary already chosen, and talent editing currently allowed | At no gold cost, confirm one of two saved options; permanently add that subclass for this run. No extra talent points, automatic refund, or paid-respec increment. |
| Train | At the Weapon Master in town with a valid current build | Free repeatable dummy attempts using actual owned/equipped gear, current talents, and active blessings; adjustable target mechanics and duration; no potion effects; simulated theft pays real Adventure gold, with no other run-resource side effects. |

**Confirmed respec rules:** let B be the base fee and n the number of successful paid respecs in this run. The next fee is B × 2^n: B, 2B, 4B, 8B, and so on, with no cap or reset on contract completion, mountain victory, or save/load. Free tutorial refunds never increment n. Refund all allocated points across both subclasses while preserving their identities and total earned points. The first fee should be affordable early; repeated rebuilding becomes a competing gold expense. The provisional B is 50 gold, accepted on 2026-11-23: successive paid fees are 50, 100, 200, 400 gold and so on. Final tuning remains M7. Display the current fee and full-refund result before confirmation. Canceling, insufficient gold, or zero allocated points changes nothing and does not increment n. Shop discounts do not automatically discount this service.

**Build consistency:** a refund removes newly locked skills from the sequence while preserving the order of still-unlocked entries; show that the sequence may need editing. Keep inherent subclass skills that remain unlocked. Do not silently fill the sequence or change subclasses. Paid per-point and single-tree refund actions are unavailable after the tutorial; full respec is the service action. Spending refunded points remains free anywhere.

**Confirmed secondary claim:** claiming is free and permanent for the run, requires confirmation, and grants no automatic respec or extra talent points. **Offer lifecycle:** generate and save the two distinct non-primary choices when the first contract completion grants the unlock. Reopening Talents, canceling selection, later contracts, and respecs cannot reroll them. The player may inspect both before confirming; a repeated claim cannot charge or grant anything. T2 already permits departure with a reminder before claiming. Selecting the secondary adds its ordinary inherent bonuses and unlocks, without changing primary-only per-point scaling.

**Confirmed training rules:** use the existing Practice target controls and legal ranges for defenses and duration, but omit Practice's synthetic gear/talent editors. The training screen uses the actual Adventure build; normal legal build edits remain real edits, not temporary hypothetical allocations. Refunds still require the Weapon Master transaction after the tutorial. Keep the standalone Practice save separate. Training simulates stolen gold and its within-fight stat effects, and credits that stolen gold to the real Adventure wallet (user amendment, 2026-11-23). Free repeatable training therefore permits repeated theft income. Credit each valid resolved attempt exactly once; replay, Skip and repeated callbacks cannot pay again. There are no additional victory gold rewards, life loss, loot, completion credit, shop refresh, potion consumption, or blessing-duration advancement. Gold commits in memory and is retained across sessions only through explicit Save & Quit/Resume. Currently active blessings apply to training without spending duration charges. Potions cannot be selected, used, or previewed in training, including carried potions; the training result excludes their effects and leaves the Adventure potion inventory and any expedition selection untouched. Training is accessible from town only and cannot bypass tutorial or final-contract commitment.

**Paper transaction checks:** cancel a respec and retain gold/points/count; attempt it without enough gold and change nothing; complete one and refund all points exactly once at the displayed fee; repeat the same confirmation and do not charge twice; reopen/reload and retain the next fee and secondary choices; claim a secondary once without losing unspent points; train repeatedly with exactly-once theft income but no other expedition-resource changes and no changes to the Practice profile. T6 owns storage and transaction implementation checks. These are paper checks; no runtime tests have been run for the new service rules.

### T3 service reconciliation

T3 service design is complete. This records intended behavior; implementation remains pending; overall M1 design acceptance was recorded on 2026-11-15. The following paper checks reconcile transactions across services:

| Scenario | Required result |
| --- | --- |
| Buy gear with full inventory or a potion with its slot full | Reject without charging or selling out the offer; sell or otherwise make space first. |
| Buy a Shop-offer expansion after purchasing existing stock | Fill only the new slot; preserve old offers and sold-out slots; do not alter the other stock type or Alchemist set. |
| Pay for a gear reroll | Replace all gear offers at upgraded count, including sold-out slots; leave potions/Alchemist unchanged; advance the gear-reroll fee once. |
| Complete versus abandon a contract | Completion refreshes Shop/Alchemist and resets the Shop reroll fee; abandonment does none of these. Upgrade allowances and Blacksmith/respec cost history do not reset. |
| Buy an Alchemist upgrade, then reopen/reload | Preserve its effect, sold-out offer, and reduced allowance; no replacement until completion; exhausted types never reappear. |
| Buy both maximum-life upgrades and four restorations | Maximum lives rise from 3 to 5; each cap purchase also adds one current life; restoration allowance is exhausted after four purchases. Full-life disabled offers consume nothing. |
| Train with a charged blessing and carried potions | Apply the active blessing without charge loss; exclude potion effects; preserve lives, gold, progression, and Practice saves. |
| Reroll a Cursed item's curse | Select only a curse outcome in the same eligible equipment/category pool; never cleanse it. Chaos and Legendary items reject rerolls before charging. |
| Forge a Cursed versus Chaos item | Cursed negative affixes are never targets; a Chaos accidental negative target becomes more negative. Lock the item after the single forge either way. |
| Transform forged or previously rerolled gear at Cathedral | Keep forge lock, reroll slot identity, and count. Removing the chosen curse slot does not permit choosing a new reroll slot. |
| Cathedral dud or full-capacity reward | Dud consumes offering/tithe; a new reward that cannot fit stays pending until claimed or declined. Neither reopening nor reload rerolls the committed result. |

T4 owns initial potion/blessing content, remaining transformation eligibility, tithe tiers and probability tables. Chaos sign conversion, benefit-maximizing rolls, and Cursed purification are defined above. T6 owns storage, save compatibility, and once-only transaction checks. M7 tunes exact gold prices, resale economics, and per-stat forge values. The T7 design gate was accepted on 2026-11-15; retain these dependencies during implementation.

## Potions

Potions are powerful, single-attempt consumables intended to overcome difficult mechanics, cover build weaknesses, and enable dramatic combinations. They are particularly important for mountain preparation.

- One potion occupies one dedicated potion slot; inventory copies do not stack into one slot.
- Use carried potions while preparing an entered encounter. Use consumes the copy immediately and applies its effect to the next attempt.
- Fight starts potion timers and the full rotation.
- Effects expire after the attempt, including on defeat. Fleeing clears effects without a refund. A retry requires fresh potions.
- Numerical effects stack. Duplicate binary effects, such as ignoring resistance, confer no additional benefit.
- Training excludes potion use and effects, including previews of carried potions.

### T4 potion catalog

**Potion artwork, 2026-11-22:** use the 16 supplied transparent icons, preserved in `project/assets/ui/potions/`, with the presentation mapping in `project/scripts/ui/potion_card.gd`. Render a solid rarity background behind the icon using the matching gear palette: Basic green, Master blue, Epic white, Legendary orange. Keep icon alpha intact; multi-rarity potions reuse the same icon. The supplied “Poison of Speed” refers to Potion of Speed; “Touch of Midas” is the display name for the existing Midas's Brew effect. The subsequent Shop follow-up brings forward saved random stock; prices, purchases and combat effects remain in M4.

User-provided catalog and decisions, 2026-11-01. Retain the supplied numbers as the initial design, including 100 Shred and 100 Decay; the suggested reductions were not accepted. Rarity affects shop appearance chance and cost. Multi-rarity entries use the approved fixed X values and draw probabilities below; prices remain for M7. Effects last for the attempt unless a shorter duration is stated. Selected potions apply before the first combat action; detailed interactions are defined below.

| Group | Potion | Rarity | Intended effect |
| --- | --- | --- | --- |
| Attack | Death Potion | Basic / Master / Epic / Legendary | Remove X current health as flat, unscaled health removal, bypassing defenses. Can immediately win the fight; Use the approved rarity values below. |
| Attack | Poison Potion | Basic | Apply 20 Poison stacks. |
| Attack | Potion of Speed | Master | +100% increased attack speed. |
| Attack | Liquid Luck | Master | +50 percentage points of crit chance, capped at 100% effective crit chance. |
| Attack | Potion of the Weapon Master | Legendary | Double physical damage through a separate ×2 multiplier after existing build damage bonuses. |
| Attack | Potion of the Poison Master | Legendary | Double elemental damage through a separate ×2 multiplier after existing build damage bonuses. |
| Status | Blood Vile | Basic | Apply 100 Shred. |
| Status | Vile of Ichor | Basic | Apply 100 Decay. |
| Status | Shatter Bomb | Basic / Master / Epic / Legendary | Reduce Block by X for the attempt, with no timer; may push below zero using Penetration-style negative-defense behavior. |
| Status | Smoke Bomb | Basic / Master / Epic / Legendary | Reduce Absorb by X for the attempt, with no timer; may push below zero using Potency-style negative-defense behavior. |
| Status | Holy Water | Epic | Enemy can no longer Stun, Cleanse, or Interrupt for the attempt. |
| Status | Tears of the Fallen Angel | Legendary | Suppress enemy defenses for the first 10 seconds, then restore their underlying values; active debuffs persist and combine with the restored defenses. Covers armor, resistance, Block, Absorb, dodge, crit negation, stun, cleanse, interrupt, slow, and suppression. |
| Miscellaneous | Chrono Potion | Basic / Master / Epic / Legendary | Add X time to the attempt. |
| Miscellaneous | Gambler’s Brew | Master | On an eligible contract victory, generate one extra independent gear reward using that encounter’s gear-reward rules. No effect in the tutorial, mountain, or encounters without gear rewards; defeat still consumes the potion. |
| Poison support | Vile of Everlasting Death | Legendary | Poison ticks and skills that consume Poison stacks retain those stacks while still resolving their effects. Does not create stacks that were not present. |
| Miscellaneous | Midas's Brew | Master | Double encounter victory gold after build bonuses. Does not multiply stolen gold, sales, or other gold sources. |

**Confirmed scope:** no dedicated crit-negation counter is needed. The user's expectation that physical builds scale better than poison is a balance hypothesis, not a verified result. An anti-dodge addition and other assistant-suggested potions have not been approved. The named catalog supersedes the earlier generic potion examples.

**Shatter/Smoke intent:** large, particularly Legendary, reductions are deliberately DPS increases as well as counters to high Block/Absorb. Their below-zero behavior follows the respective negative-defense mechanics; do not clamp them at zero. Their modifier has no expiry timer within the attempt, unlike ordinary Penetration/Potency. Their potion contribution cannot be cleansed. Track it separately from ordinary temporary Penetration/Potency so expiry or cleansing of those stacks cannot remove the potion contribution.

**Confirmed additions (2026-11-01):** Vile of Everlasting Death prevents Poison-stack consumption by both normal ticks and consuming skills. A consuming skill uses the stacks that would normally be available for that action but leaves them present; it does not gain an invented stack count. Preserved stacks count as consumed for consumption-triggered bonuses, including Death Pact’s Penetration/Potency grants. Use the count the operation would consume from available stacks, grant the corresponding bonuses once for that operation, and leave the stacks present. This does not invent unavailable stacks or make cleansing a consumption event. Consumption prevention does not by itself grant cleanse immunity. Midas's Brew multiplies the resolved victory-gold reward by two after build bonuses, leaving combat theft, item sales, and other gold sources unchanged. No victory gold means no bonus gold. Duplicate Midas bonuses add as specified below; final currency rounding follows the reward transaction.

**Confirmed damage/reward semantics (2026-11-01):** the two Legendary damage potions each apply a separate ×2 multiplier to their relevant damage after existing build bonuses. Liquid Luck adds 50 percentage points, respecting the 100% effective crit cap. Gambler’s Brew rolls an extra independent gear reward, not a copy of the original, on a victorious contract encounter that already grants gear. Use that encounter's existing gear-reward rules. It adds no tutorial or mountain rewards and grants nothing on defeat; normal fight-start consumption still applies. Duplicate potion stacking follows the confirmed rules below.

**Potion use and sale menu (2026-11-30):** right-click a carried potion for **Use** and **Sell**. Use is available during Adventure fight preparation and consumes the potion immediately. Its effects appear in the encounter HUD while the timers remain stopped. Sell is available in Potions & Curios and requires confirmation. The belt has no status text below it. Save & Quit preserves used effects for the entered encounter. Fleeing clears them without a refund. This supersedes the earlier rules for selecting carried copies and spending them on Fight.

**Potion use cues (2026-11-30):** Use plays a brief throw and splash for enemy effects or a drink and rising glow for player effects. Use the carried potion icon, short sound cues, and a pulse on the affected HUD indicator where applicable. Reduced motion keeps a static fading cue. Fight alone starts the encounter timers. With the animation playtest complete, randomly draw three distinct potion types for new Adventures and contract refreshes. Preserve existing offers and sold slots until the next refresh.

**Combat icon placement, 2026-12-02.** Inventory overlays the enemy defense row without moving it. Show used potion icons in the player buff area at the left end of the health bar during preparation and playback. Keep the potion tooltips and pulse both the potion icon and the affected HUD readout on impact.

**Confirmed timing and cleansing (2026-11-01):** the player uses potions before combat, applying their effects to the entered encounter. The fight-start commitment starts all potion timers and the first combat action. The attempt starts with the stated stack payload (for example 20 Poison or 100 Shred); these are not opening attacks or mid-fight activations. Enemy-disable effects behave as if the enemy lacks the corresponding mechanic for their duration. Using potions alone does not start a combat attempt. Poison/Shred/Decay follow normal cleansing rules. Holy Water prevents enemy cleansing; Everlasting Death prevents Poison consumption but does not grant cleanse immunity. Shatter/Smoke reductions cannot be cleansed and last for the attempt.

**Confirmed Tears restoration behavior:** temporarily suppress underlying enemy defenses rather than erasing debuffs or permanently changing the encounter. Start its 10-second timer with combat. Existing and newly applied debuffs continue to follow their own lifetime/cleanse rules during this window. At expiry restore underlying defenses and recompute effective values with the debuffs that remain; do not restore a stale pre-potion effective-value snapshot. For example, suppressing 100 Block with a persistent -30 reduction yields -30 effective Block during Tears and 70 afterward. Tears must not erase the reduction or leave the enemy permanently defenseless. Confirmed scope includes armor, resistance, Block, Absorb, dodge, crit negation, stun, cleanse, interrupt, slow, and suppression. All eleven are suppressed during the window. On expiry, restore only mechanics not independently disabled by another active effect: for example, Holy Water still disables stun, cleanse, and interrupt for the attempt.

**Confirmed stack payloads (2026-11-01):** Poison Potion applies exactly 20 stacks, Blood Vile exactly 100 Shred, and Vile of Ichor exactly 100 Decay, subject to the normal applicable stack caps. Gear/talent extra-stack bonuses and stack-application multipliers do not increase these payloads. Existing per-stack strength and downstream skill interactions still apply. Changes to the build's legal stack cap remain effective; the potion does not raise the cap itself.

**Confirmed duplicate rules (2026-11-01):**

- Weapon Master, Poison Master, and Midas each use a multiplier of 1 + N for N copies of that potion: one copy ×2, two ×3, three ×4. Apply this separate multiplier after existing relevant build bonuses. Copies do not multiply one another; different damage types retain separate multipliers.
- Tears duration is 10 seconds per copy, beginning at combat start: 10/20/30 seconds. No later manual activation or extra benefit from a window extending beyond the fight.
- Other numeric effects add their listed values, subject to normal applicable caps. Mixed-rarity copies add their own X values. Stack applications still ignore gear/talent extra-stack bonuses.
- Each Gambler’s Brew grants one additional independent gear reward on an eligible victory. Two copies grant two extra rewards, not a duplicate of the first reward. Normal capacity resolution still applies.
- Holy Water and Vile of Everlasting Death are binary effects; duplicate copies grant no additional effect. Show a pre-fight warning for redundant selected potions, including cap-wasted effects. These warnings do not grant extra slots or refund potions committed to the attempt; all selected copies are consumed.

**Death Potion and zero health (updated 2026-11-30):** immediately remove a flat amount of current enemy health when used. Sum the used copies, bypass defenses, and clamp health at zero. Damage bonuses, crits and attack triggers do not affect that removal. Zero health does not start or end the attempt. Fight still runs the full rotation, and its damage and skills can earn normal overkill gold and theft. Midas and Gambler apply to eligible victory rewards when the fight resolves. Mountain reward exclusions remain in force.

### Potion rarity values and stock selection

**Confirmed selection:** for each potion offer at Potions & Curios, roll rarity first, then choose uniformly among potion types available at that rarity that have not already appeared in the current stock. The 2026-11-22 playtest amendment prohibits duplicate types, including across different rarities. Potion stock stays separate from gear rerolls. Confirmed initial probabilities are Basic 50%, Master 30%, Epic 15%, and Legendary 5%, unchanged by contract depth and subject to M7 tuning; each multi-rarity potion contributes one eligible type at each supported rarity, not extra tickets to the rarity draw.

**Approved provisional values (2026-11-01):** fixed values per rarity, not a second random amount roll. The user accepted these source-informed starting values and the rarity probabilities for later M7 tuning. They have not been playtested.

| Potion effect | Basic | Master | Epic | Legendary |
| --- | ---: | ---: | ---: | ---: |
| Death: flat health removed | 250 | 1,000 | 5,000 | 25,000 |
| Shatter: Block reduction | 10 | 25 | 60 | 150 |
| Smoke: Absorb reduction | 10 | 25 | 60 | 150 |
| Chrono: extra seconds | 3 | 5 | 8 | 12 |

Source basis: `runtime_monster_generator.gd` defines base tempo windows of 11–16, 18–24, 26–34, and 38–52 seconds before role modifiers. `contract_route_generator.gd` caps early-contract Block at 5–14 and Absorb at 3–10 depending on contract/role, then applies rising defense curves later. HP generation combines target-DPS bands, duration budgets, archetype/role modifiers, mitigation, and contract scaling; therefore these Death values are intentionally a broad starting ladder, not a claim about a measured HP percentile or mountain readiness. Current source permits substantial late-contract HP growth; flat Death values will not retain a fixed percentage of enemy health.

The Basic bombs can clear many early defenses and create small negative values; Legendary bombs deliberately support below-zero DPS gains. Equal Shatter/Smoke values are an initial convenience, not a claim of equal physical/elemental benefit. Chrono is kept to a gentler ladder because its benefit is broadly applicable: on a 20-second fight these values add 15%, 25%, 40%, or 60% more time, before considering build ramping. Three Legendary copies still add 36 seconds. Death may bypass weaker encounters entirely, as explicitly allowed; validate boss and late-contract relevance in M7. Mountain starting targets are accepted in T5; T7 checks integration and M7 tunes balance.

**Potion paper checks:** three Weapon Master copies give ×4 physical damage, not ×8; three Tears copies suppress the listed mechanics for 30 seconds; three Legendary Chronos add 36 seconds; three Basic Death copies remove 750 health. Death plus Midas/Gambler resolves eligible victory rewards even without a skill cast. Poison plus Everlasting Death starts with 20 stacks subject to the build cap, prevents consumption but not cleansing; adding Holy Water disables cleansing. Tears plus Shatter retains the potion reduction when enemy defenses return. Shop rarity probabilities sum to 100%; its current stock excludes duplicate potion types under the 2026-11-22 amendment. Separate Cathedral reward draws retain their explicitly allowed duplicates. These checks verify rule consistency, not runtime balance.

**Potion design checkpoint:** catalog effects, application timing, cleansing, duplicate rules, fixed rarity values, and Shop selection probabilities are settled. The normal blessing catalog, transformations, stacking, and Cathedral tables are also settled; the Crude hidden unlock remains explicitly deferred. T7 checks cross-system consistency; M7 tunes prices, potion resale ratios, and provisional strengths/rarity odds. No balance tests or implementation are implied by this catalog.


## M1-T6 data and persistence design

**Status: Complete — accepted by the user on 2026-11-15.** The user accepted the state ownership, item identity/components, transaction/recovery boundaries, mountain checkpoints, Adventure-only old-run reset and focused persistence checks below. This is accepted design, not production implementation or runtime validation. T7 reconciliation and overall M1 acceptance were completed on 2026-11-15.

### Current source findings

| Boundary | Implemented baseline and required change |
| --- | --- |
| Adventure ownership | [BuildState](../project/scripts/autoload/build_state.gd) owns the build, wallet, inventory, reward claims, shop, generated offers, route and run outcome. At M1 design time, `start_fight()` cleared remaining offers and `finish_fight()` used encounter-local allowances. M2-T5 now retains offers and separates saved reservation/departure; M2-T6 replaces Adventure allowances with global lives. `_complete_contract_and_offer_next()` still ends on roster exhaustion until M6 delivers C30 continuation. |
| Save envelope and build | M6-T2 delivery: [SaveSystem](../project/scripts/systems/save_system.gd) writes Adventure version 9 / `grimstroke.phase7.m6`, Phase 7 state schema 3 and item schema 2, with compatible unfinished M5 version-8 loading; [BuildSaveCodec](../project/scripts/systems/build_save_codec.gd) uses build schema 1 and stable class/tree/talent/skill IDs. [BuildContentRegistry](../project/scripts/systems/build_content_registry.gd) separates Adventure and Practice revisions. Generated route schema 1 stores materialized routes, encounter payloads and rewards, not merely a seed. Preserve that snapshot approach. |
| Load and write safety | `load_run_result()` decodes a detached candidate before copying into live state. `write_json()` writes and flushes a temporary file, deletes the destination, then renames; it has no previous-good backup and does not guarantee power-loss durability. Existing temporary files block ordinary saves. Phase 7 must define recoverable replacement and surface write failures before presenting a transaction as complete. |
| Release reset | [SevenSlotSaveBoundary](../project/scripts/systems/seven_slot_save_boundary.gd) can delete old Adventure and Practice envelopes when its marker is absent; even `has_save()` invokes it. The newly authorized Adventure reset must not invoke that shared cleanup against Practice. |
| Combat and rewards | [CombatScreen](../project/scenes/combat/combat_screen.gd) resolves synchronously and saves the outcome before playback. Animated theft calls `record_combat_stolen_gold()` during playback; reward gold is deposited after animation when using `claim_current_reward(true)`. Both must move into authoritative transactions; animations then display already-committed changes. |
| Item persistence | [GearItem](../project/scripts/resources/gear_item.gd) and [StatModifier](../project/scripts/resources/stat_modifier.gd) have content IDs, provenance, categories and rolled values but no separate instance/affix identities or forge components. SaveSystem stores resource-backed items by path and canonicalizes known authored IDs on load; reusing this path for modified Legendary items would lose modifications. |
| Independent Practice | [TrainingRoomState](../project/scripts/systems/training_room_state.gd) owns standalone experiments; [PracticeSaveSystem](../project/scripts/systems/practice_save_system.gd) has separate version-4 setup/core files. Weapon Master training must share presentation without importing Practice possessions or writing those files. |

### State ownership and save contract

Keep one authoritative Adventure aggregate owned by BuildState, with focused records/helpers rather than screen-owned persistent flags. SaveSystem owns validation, encoding and disk replacement; BuildSaveCodec continues owning legal build allocation. Content catalogs own definitions/ranges; combat resolves a detached attempt context. UI requests actions and renders committed state. Field names below describe responsibilities, not a requirement to expand the existing monolith or use a particular class layout.

M6-T2 implements envelope 9 / `grimstroke.phase7.m6` and an explicit compatible decoder for unfinished M5 envelope-8 suspensions, as specified in the M6-T1 reconciliation below. Keep envelope, build/content, item and authored-route versions distinct. A compatible build ID alone must never make an old Adventure eligible to load. Preserve current stable build IDs and the 45-point budget; change build schema only if its representation changes. Materialize random choices once and save their identities/values as well as deterministic generation context.

| Record owner | Persistent authoritative data | Lifetime and invariants |
| --- | --- | --- |
| Adventure/run | Unique run ID, seed, save revision, next instance/action counters, tutorial progress, alive/failed/completed status and cause, current/max lives, wallet, earned points/build, paid-respec count | Fresh run begins at 3/3 lives with zero gold and agreed starter gear. Lives, upgrades and respec history survive every expedition. Zero lives terminates before map/town transition. Failure has no resumable snapshot. Explicit suspension applies only to unfinished Adventures; completed-ending presentation remains in-session. |
| Contract offers | Offer-set ID, exact remaining contract snapshots, reserved offer ID, progression level, completed count, roster-cycle membership and last completed boss | Reservation is separate from the active expedition. Keep unused offers after fighting; abandonment removes only its offer. Completion generates the next set once, except C30 generates none. Use a per-cycle boss set separately from lifetime history; preserve no-immediate-repeat information across cycle rollover. |
| Expedition | Unique expedition/ascent ID, kind (tutorial/contract/mountain), active contract reference, route/version, cleared nodes, committed branches, last cleared position, entered encounter, attempt sequence, paid-withdrawal coverage | Only one active expedition. Coverage belongs to that expedition, survives inspection/load, ends on another attempt or expedition end. Inspection is not entry. Restrictions derive from tutorial/remaining-offer state, not a screen toggle. |
| Town stock | Separate gear, potion and Alchemist offer records: stable offer/slot IDs, exact payload/type/level, sold flag, generation cycle; gear-reroll count | Preserve sold-out entries. Contract completion refreshes all three once and resets only the gear-reroll escalation. Paid rerolls affect gear only. A stock capacity purchase appends and fills its new slots in the same transaction, preserving existing slots. |
| Services/upgrades | Purchased level per upgrade type, restoration purchases used, paid-respec count, committed service-action sequence | Derive capacities/discounts from levels rather than independently editable totals. Validate sequential levels and finite allowances. No refresh, mountain victory or reload resets them. Life restoration from Cathedral does not consume Alchemist allowance. |
| Gear ownership | Instance table plus references from seven equipment slots, carried inventory, stock and pending rewards | An owned instance occupies exactly one owned location. Definition/effect ID is not instance identity. Transfers keep instance IDs; generated replacements get new IDs. Use detached mutable instances, never modify cached catalog resources. |
| Potions | Distinct instance IDs with type/rarity, carried slot order, used copies for the entered encounter | One copy per slot. Use removes the exact copy and saves its pending effect. Fight runs the effects once; Flee clears them without returning the potion. Older selections remain carried. |
| Blessings | Run-long numeric grants, distinct inherited effect IDs/binary flags, individual temporary instances with magnitude and remaining-attempt charges | Independent timers for repeats. Snapshot active effects before decrementing charges so a last-charge blessing still affects that attempt and its eligible reward. Permanent grants remain until run end. Chain-repeat eligibility is combat-local and never a run-long used flag. |
| Pending rewards | Source transaction/encounter ID, exact generated payloads/choice groups, per-entry pending/claimed/declined state, committed currency/point receipts | Supports baseline choice rewards, independent Gambler rewards and individually resolved Cathedral rewards. No regeneration on reopening/load. Pending Cathedral rewards block another ritual/departure while allowing permitted space-making actions. |
| Attempt result | Unique attempt ID, encounter/round, seed, outcome, theft total, resource receipt, summary, reward basis and attempt-specific potion/blessing reward modifiers, resulting signature state | A committed result is resumed without repeating simulation or payment. Preserve existing reward-time build-bonus behavior unless separately changed; snapshot the attempt-specific effects even after their inventory/charge entries are spent, then freeze final currency/gear outcomes when the reward transaction commits. |
| Mountain checkpoints | Per-encounter round index, locked current offers, selected mechanics, Mirror instance ID and incoming signature counters; next-ascent counter | Keep checkpoints for entered but uncleared encounters reachable after fleeing, not only the most recently opened encounter. A different branch's victory closes the discarded branch; it cannot reset and replay an uncleared checkpoint for free. New ascents use a new identity. |
| Conquest/ending | First-conquest contract level, route, three offerings and lives; latest ascent result/presentation status; completed-C30 result and final-build snapshot | Commit conquest before showing victory. Repeat conquest never overwrites the first record. Death retains conquest. C30 ends successfully with or without conquest; resolve pending earned rewards before freezing the final-build snapshot. C30 victory ends the Adventure before final reward resolution; final rewards and the ending are in-session only, with no Save & Quit, Resume, town visit or C31. |

Do not persist UI overlays, tooltip state, animation progress, cached derived stats, remaining ordinary cooldowns, or raw live Resource pointers as gameplay authority. Load derives the screen from state and pending obligations and requires build reconfirmation. A compact result/recap is sufficient; full timeline replay across sessions is not added by T6.

### M6-T1 implementation reconciliation — 2026-12-03

This is static audit/design reconciliation, not delivered Mountain functionality. The [M6 task tracker](Phase_7_M6_Task_Tracker.md#m6-t1-audit--2026-12-03) owns findings, decision status and implementation dependencies.

- **C30 boundary:** commit C30 success, completion count and the exact earned reward obligations once when its boss victory commits. Block further attempts, town access, expeditions and Save & Quit immediately. Keep a distinct in-session reward-resolution stage so ending locks do not prevent claim/decline and permitted space-making edits. Freeze the final build only after those obligations settle. Closing discards this ended session. A suspension before the C30 attempt remains legal and is consumed on Resume; it cannot resurrect the completed run. This applies the 2026-11-23 policy to the earlier reward-before-summary ordering and supersedes its reload wording.
- **Compatible M5 preservation:** target M6 envelope 9 / `grimstroke.phase7.m6` and Phase 7 state schema 3, with separately versioned mountain/roster records. Keep item schema 2, legal-build IDs and release epoch 3 unless their representation actually changes. Strictly validate a recognized M5 envelope using its existing rules before adding empty mountain/conquest/ending records and initializing cycle bookkeeping from known history/exact offers. Preserve existing offer, reservation, route, item, wallet, life and pending-result payloads. Do not invent past conquest or reopen an ended run. New saves use M6; valid unfinished M5 suspensions remain consumable through an explicit compatible decoder. No M6 reset is authorized or proposed.
- **Compatibility is more than defaults:** `_validated_data`, load, full dry-run validation, backup/companion consumption and release-marker repair must all recognize supported M5 and M6 generations. Validate the original generation before in-memory conversion; consume only validated owned companions, authority last, before publishing the converted live candidate. Missing/corrupt epoch bookkeeping must preserve both versions. Unsupported/malformed/future data stays untouched. No migration writes during title probes or gameplay; the next explicit suspension writes M6. T2 must prove these properties with synthetic fixtures before claiming compatibility.
- **Contract mapping — user accepted offered cycles, 2026-12-03:** current content contains 30 bosses across six biomes, five per biome. Use a deterministic shuffled deck with persisted cycle number, order, cursor, previous board and last completed boss. Each refresh draws three distinct bosses and consumes all three entries when offered, regardless of which is later completed, abandoned or discarded. Finish the deck before reuse; at rollover, defer the previous board's bosses and last completed boss so the new board contains none of them. Defer rather than discard entries, preserving complete cycle membership. Visits, reservations, abandonment, mountain return and Resume never draw replacements. Use explicit boss/biome targeting before route payload creation, retain `completed_contract_count` for level-based pressure/rewards, persist exact generated offers and versioned cycle state, and remove roster exhaustion as a successful-ending condition. Never rely on 160 random attempts to guarantee a complete board. C30 generates no next board. Reduced-roster fixtures must exercise rollover; if their roster makes three distinct offers or boundary exclusion mathematically impossible, report that unsupported constraint rather than silently duplicating bosses. The production 30-entry roster supports all these rules.
- **M5 cycle initialization:** retain its exact current board, active/reserved contract and level. Seed the compatible run's remaining deck excluding validated known defeated and currently offered boss IDs; set previous-board and last-completed references from that saved evidence. Previously discarded offers were not fully recorded, so this is a documented cycle initialization, not recovery of a nonexistent offered-cycle history. After this remaining deck is exhausted, ordinary fresh offered cycles apply. A partial remaining deck may cross into the next cycle to fill three slots, excluding the previous board, last completed boss and all entries already drawn for this board; defer excluded new-cycle entries. Never regenerate the retained M5 board during conversion.
- **Mountain combat isolation:** use an explicit authored-round context, keeping ordinary contracts and ordinary Practice targets on their current full-window/overkill path. Construct each round's authored profile and modified maximum HP once; derive effective defenses from native values plus signature counters under current suppression/reduction. Reset ordinary statuses, cooldown timers and transient resources; carry only accepted signatures. A failed round restores only its incoming boss/choice checkpoint, never the player's resource ledger or legal build edits.
- **Event and deadline ordering:** initialize the attempt at time zero with the whole potion batch and applicable blessing charges. Death Potion health removal is distinct from damage/critical events; an opening kill completes only this round. Between event timestamps, integrate Chilling Kiss at 3% modified maximum HP/second over only the elapsed portion after the last positive final damage plus 500 ms, capped at maximum HP. At a timestamp, advance expiries and elapsed healing, then preserve native due-Poison, cast and child-event order. Positive final damage resets Kiss's delay; zero damage does not. Apply the killing event's own qualifying signature increments before capturing carryover, then terminate immediately without later ticks, hits, children or healing. Process legal damage at the exact deadline before declaring loss; no time elapses after that deadline. Do not let an expired suppression or same-time healing revive a killed form. T4–T6 must verify equal-time cases and preserve ordinary-combat parity.
- **Source/defense mechanics:** Pumacorn requires one roll per direct execution shared with attached elemental damage, independent proc/tick rolls and normal Poison fuel consumption on a dodge. Harpee and Song attach to actual native nonzero cooldown starts, not free repeat children. Source-specific Mirror suppression must happen before equipped/inherited effects and granted skills are collapsed into resolved flags; do not delete or replace the owned item. Hermit applies its single source penalty after normal defenses/floors, as explicitly adopted by the user on 2026-12-03.

### Item components and stable identity

Add an explicit item-instance encoding for all mutable owned/reward/shop gear, including authored and Legendary items. Store instance ID separately from base definition/effect ID, base-definition revision, slot/rarity, provenance, identification/reward reveal metadata and actual rolled components. Do not let canonical authored-ID lookup replace that instance with an unmodified catalog item on load.

Each affix has a persistent slot token and position/category, stat ID, operation, drawback flag, original-roll component and optional forge component. Keep range identifiers/revision, scale/depth and units/precision sufficient to resolve the two legal ranges independently. Existing `RARE` naming is a code category; map design terminology explicitly rather than changing serialized enum meanings. Validate finite values and supported identities without rerolling stored values against today's generation pool.

Store the selected reroll-slot token, successful reroll count, forged-slot token and item-wide forge lock. A reroll changes that slot's stat/value, not its token. Purification tombstones a removed selected curse slot, so compacting the affix array cannot unlock a replacement. Rarity regeneration maps retained tokens by the accepted position/category rule, assigns new tokens to added slots and regenerates the existing forge component in the new stat's units. Max-roll/sign conversion edit each component separately. Reject an action before payment if its required pool/range mapping is undefined; do not erase a forge or select a new reroll slot to make it fit. Special-stat rerolls retain normal components/history. Persist these invariants through every transformation.

Mirror stores only the chosen item-instance reference in the finale checkpoint. Derive suppression of that instance's Legendary contribution; do not rewrite its permanent item record or suppress the definition globally. Preserve independent Cathedral/other-item sources. Cleanup removes suppression and restores availability without restoring an obsolete skill sequence. If the item is legitimately sold/destroyed through an otherwise permitted action, retain a retired identity record for the checkpoint; never attach suppression to a later replacement.

### Transaction and recovery boundaries

Each consequential action validates against a run revision plus a stable action/source ID, constructs a detached candidate, validates its live-state invariants, then publishes the committed memory state/signals. No gameplay action writes an Adventure file. A stale repeated submission fails without payment; deliberate repeated rerolls use a new action and price. Failed validation does not partially mutate wallet, inventory, counters or route. Exact materialized outcomes and receipts remain in memory and are included in a later explicit Save & Quit snapshot. Failed suspension does not undo or reroll gameplay; the active session remains available for retry.

Use deterministic context keys extending [RunRng](../project/scripts/systems/run_rng.gd): run/offer cycle, expedition/ascent, encounter/round/attempt, ritual sequence and item-operation count. Inspection, UI reopen and load advance none of these. Save concrete results; seeds are reproduction metadata, not an invitation to regenerate current offers under changed content.

| Commitment | Changes that must be indivisible |
| --- | --- |
| New Adventure | Run identity, starter build/lives, tutorial state and initial three gear, three potion, and three eligible Alchemist offers. Initialize exactly once. |
| Reservation/departure/entry | Reserved offer, active expedition and route/entered-encounter identity at their separate boundaries. Do not discard other offers. |
| Valid combat attempt | In a detached context, snapshot active blessings and selected potions, apply/debit them at fight start, clear withdrawal coverage, resolve synchronously, then persist the complete valid outcome: resource costs, theft, life loss, history, result and signature state. No externally resumable half-spent FIGHTING state. Invalid simulation commits no attempt or resource charge. If resolution is interrupted before commit, retain the previous preparation state and deterministic attempt seed. |
| Playback/skip | Presentation only. Theft is credited once from the full valid result before playback; the presenter displays the increase without changing the wallet. Apply the same rule to ordinary contracts and mountain theft. Disable flee during playback as already agreed. An explicit suspension after commit resumes the result without further credits or consumption. |
| Reward claim | Claim receipt, gold, talent points, fixed tutorial gear and materialized reward groups together; animate afterward. Each later choice/delivery/decline has its own stable entry receipt. A full-capacity claim cannot grant a partial fixed batch. |
| Contract completion | Once-only completion receipt, progression, secondary unlock/options at first completion, shop/potion/Alchemist refresh, reroll reset and next offer set (unless C30). Persist reward obligations before leaving the result; pending choices must not be lost during completion. C30 commits its completion without C31; retain the reward-resolution stage until all earned rewards are claimed/declined, then freeze the final build and present the completed result. |
| Shop/Alchemist/respec | Payment, exact item transfer or grant, sold flag, counters, level effect and any newly appended shop slot together. Canceled, invalid, full-capacity or stale actions change nothing. |
| Blacksmith/Cathedral | Exact offering/item identity, price/tithe, operation counter, committed random outcome and modifications/locks or blessing/pending reward together. A dud is a successful paid ritual with no grant, not a failed save. |
| Retry/flee/map abandonment | Retry changes preparation/attempt context without a second defeat charge. Flee charges once and sets expedition-local exit coverage; map abandonment consumes coverage or charges its applicable life, removes/reset expedition state and returns to town only if alive. Reaching zero commits an ended result instead. |
| Round/conquest advancement | Successful-round checkpoint and carryover, or encounter clear and cleanup; final Dragon victory additionally commits first/latest conquest and presentation data before town access. Costs remain in the run ledger. |

Retain candidate-before-live loading and strict JSON validation for explicit suspensions. Write and validate the temporary snapshot before making it resumable. A successful manual-save marker and unfinished status are required; unmarked autosaves and orphan candidates do not enable Resume. A failed write preserves live progress; retry may remove only exact files created by that failed attempt, never pre-existing or changed files. Resume preflights every companion for ownership/schema before deleting anything, removes owned companions before the authoritative snapshot, and publishes only after consumption succeeds. Unknown/future/foreign data is preserved and blocks ambiguous consumption until deliberate replacement. Use focused write/consume fault-injection tests; no universal power-loss durability is claimed. Keep paths bounded to the game-owned namespace, with no recursive deletion.

### Multi-round checkpoint lifecycle

The round-entry checkpoint contains only boss/choice state, not a copy of the entire Adventure. It must never restore wallet, lives, potions, blessing charges, paid-service counters or earlier build edits.

| Boundary | Saved state and restoration |
| --- | --- |
| Before finale choice | Save the first revealed pair and its round/ascent identity. Explicit suspension/resume cannot reroll; closing without saving discards the whole active Adventure. Evaluate Mirror ownership eligibility when drawing; once revealed, keep the pair fixed. If no eligible item remains at confirmation, disable Mirror confirmation until eligibility returns; do not replace the offer. |
| After choice, before attempt | Commit selected mechanic and exact Mirror item if applicable. Store the round's immutable incoming signature state; allow normal preparation afterward. An entry checkpoint does not freeze the player's loadout. |
| Successful earlier round | Persist next round and carried signature state. Hermit: frozen per-source learning. Pumacorn: dodge count. Harpee: per-skill curse stacks. Finale: selected mechanics, Vial physical/elemental counts, Crown count and Mirror identity. Draw the next pair once when revealed. |
| Failed attempt/retry | Keep failed result for recap and spent run resources; restore incoming signature state for the same round. Failed accumulation does not replace the checkpoint. Start ordinary combat state afresh and allow legal preparation. |
| Flee/re-entry | Preserve that encounter's round checkpoint, pair/choice and incoming counters across map navigation/save-load. Return to the last cleared position. An alternative branch remains available only under T5 reachability rules; opening it cannot erase the checkpoint of the fled encounter. |
| Encounter victory | Clear that boss's signature state. Pumacorn victory does not become a checkpoint inside Harpee. Finale victory clears suppression and records conquest; ascent abandonment clears every ascent checkpoint. |

Ordinary Poison/Shred/Decay, buffs, cooldown timers, resources, per-chain repeat guards, Song per-round usage and Kiss damage-free timers reset on each attempt/round. Derive full modified HP and current defenses from the authored form, new preparation and carried signature counters; never carry damaged HP or effective suppressed defenses. Apply Mushroom once per form construction. Mirror is source-specific; Crown grows from its saved count, including growth while defenses were suppressed. Counters are integers with explicit units (for example Vial event counts), avoiding repeated serialization of rounded percentages.

### Existing-run policy — user accepted

**M5 release boundary, approved 2026-11-30:** the user chose “Yes reset any save” in response to the M4 Adventure migration/reset decision. Retire all recognized pre-M5 Adventure saves, including M4 suspensions and known recovery companions, when introducing the M5 format; do not migrate their progress. Preserve Practice/setup/core saves, settings and unrelated data. Keep explicit Save & Quit and consuming Resume for new M5 Adventures. T2 must verify bounded cleanup, retry after partial retirement/marker failure, and protection of valid M5 generations when bookkeeping is missing or corrupt. Preserve malformed/unidentified and future-format evidence for deliberate handling; ordinary probes remain read-only. This approves the release policy, not a deletion during the T1 documentation audit.

**M4 release boundary, approved 2026-11-29:** retire all pre-M4 Adventure saves and their recovery copies when the M4 format is introduced. Start fresh Adventures with three gear offers. Keep Practice saves and settings separate and intact. Retain explicit Save & Quit and consuming Resume for M4 Adventures.

**2026-11-15: “Lets erase all old runs. Then use the new rules for al future runs.”** This supersedes the earlier no-reset restriction for pre-Phase-7 Adventure runs. Do not migrate old gold, gear, talents, lives, pending rewards, contracts, conquest or ended results. All subsequent new Adventures use the agreed Phase 7 rules from creation. This authorizes the release reset design; this documentation task does not access or delete player saves.

Use a dedicated Phase 7 Adventure save path and reset marker. Scope cleanup to the old Adventure paths `user://adventure_p6_m6.json` and `user://save.json` and their known `.tmp` companions. Preserve standalone Practice/setup/core files, settings, the shared seven-slot marker, assets and unrelated data. Implement an Adventure-specific release boundary; Phase 7 title/load/save entry points must bypass the destructive `SevenSlotSaveBoundary.ensure_ready()` cleanup. Keep its useful path-isolation checks without its cross-mode deletion policy. Mark the Phase 7 reset complete only after authorized old-run cleanup succeeds. A failed cleanup must be retryable without deleting a newly created Phase 7 run; do not create that run until reset completion is durable. Ordinary title probing must be read-only; execute the release transition through an explicit startup initialization step and explain that old Adventures were retired.

Recognizable pre-Phase-7 Adventure versions are reset targets, including active and ended runs. Preserve malformed/unidentified or future-version files and report them instead of guessing that they are disposable old runs. They cannot become resumable Phase 7 Adventures or be overwritten by ordinary autosave. The user can deliberately replace such an Adventure through the existing new-run confirmation. Reset does not grant a reusable route to erase future Phase 7 runs when the marker is missing. Keep current valid Phase 7 saves intact and repair/finish only the release bookkeeping when safe.

### Focused persistence checks and delivery dependencies

These are implementation acceptance checks, not tests claimed to have run. Use a fresh disposable project copy, redirected APPDATA/LOCALAPPDATA and verified actual user-data root. Set distinct Adventure, Practice, Practice-core, legacy, epoch/reset marker, temporary and backup paths before calling any persistence API. Use synthetic fixtures only; never inspect or delete a real profile for validation.

| Check group | Required evidence |
| --- | --- |
| Release reset | Synthetic active/ended/pending pre-P7 Adventures retired once; no progress imported; Practice/settings unchanged. Missing/corrupt marker, partial cleanup and interrupted marker write cannot wipe a valid P7 run. Malformed/future files preserved. Fresh run gets initial state once. |
| Save integrity | Strict duplicate-key/type/range/version/ID checks; unique item ownership and valid references; detached failure leaves live state/signals unchanged. Inject failures at write/flush/backup/replacement/recovery and verify an intact recoverable generation. Reject unknown nested schemas without mutation. |
| Town services | Round-trip partial sold stock, every upgrade allowance, next respec/reroll fee and capacity append. Repeated action IDs cannot buy/charge/append twice. Gear rerolls leave potion/Alchemist snapshots unchanged. Completion refreshes once; abandonment/mountain/reopen do not. |
| Items/rituals | Seven slots, identical definitions with distinct instance identities, modified Legendary round-trip, separate base/forge ranges, selected-slot tombstone, regenerated slot history, exact pending reward payloads and individually claimed/declined multi-item rewards. Duds and full-capacity rituals remain committed. |
| Attempt/result | Compare instant, normal playback, skip and reload before/after result commit: identical lives, potion/charge costs, theft, history and reward receipts. Test invalid resolver and save failure; Death Potion can reduce health to zero before Fight. The full attempt still runs, and eligible Midas, Gambler and last-charge blessing effects resolve once. |
| Flow/withdrawal | Save before/after defeat, retry, flee and abandonment; test 3→2→1 lives, zero-life endings, coverage across inspection/load and clearing on new attempt. Tutorial/final-offer restrictions survive reload; abandoned offer does not reappear. |
| Mountain | Save at locked pair, committed Mirror selection, each round entry/result, failed retry and flee-to-alternative/re-entry. Verify exact signature carryover/reset, no resource rollback, no duplicate choices/sacrifices, identity-specific suppression and cleanup without overwriting sequence edits. |
| Continuation/endings | Reservation survives ascent; first/repeat conquest metadata and resource state persist. Roster cycle survives reload without ending early or immediate repeat. C30 completion with/without conquest never produces C31; ended sessions are not resumable under the explicit suspension policy. Conquest metadata survives explicit unfinished-run suspension. |
| Mode isolation | Weapon Master training permits real legal build edits and credits simulated stolen gold exactly once to the Adventure wallet; it otherwise leaves run resources/progression/history and Practice files unchanged. Standalone Practice mountain selections use only Practice state. Test Mode produces no persistent Adventure changes. |

Relevant existing test starting points: [current autosave](../project/tests/p6_m7_t11_current_autosave_test.gd), [save boundary integration](../project/tests/p6_save_boundary_integration_test.gd), [generated contract round trips](../project/tests/generated_contract_save_load_test.gd), and [failure state](../project/tests/run_failure_state_test.gd). These were inspected, not executed. The generated-contract suite explicitly uses a legacy registry; the failure suite asserts the old unlimited-first-fight/two-attempt behavior. Port the relevant cases to the active Phase 7 registry/rules and isolated paths rather than treating those old assertions as acceptance requirements.

M2 must establish the Adventure-only release boundary, envelope/commit infrastructure, lives/offer ownership and result transactions. M3 adds persistent secondary/respec and isolated current-build training; M4 adds stock/potions/upgrades; M5 adds item components and rituals; M6 adds mountain checkpoints/conquest/C30. Define shared item/instance contracts before these consumers diverge. Each milestone delivers its relevant persistence checks. M7 changes tuning through explicit data revisions; it must not silently regenerate committed offers or erase item history. T7 reconciles representative full journeys and the overall design gate. Crude hidden-unlock design remains separately deferred.

**T6 acceptance:** on 2026-11-15 the user explicitly accepted this design and requested T6 completion and progression to T7. Ownership, transaction/recovery boundaries, item components, checkpoints, old-run policy and focused checks meet the T6 design checkpoint. Overall M1 acceptance was subsequently recorded on 2026-11-15; subsequent production delivery is recorded in the milestone and task trackers.

## M1-T7 reconciliation and design review

**Status: Complete — overall M1 design explicitly accepted by the user on 2026-11-15.** The user accepted both reconciliation decisions below and the complete M1 scope, dependencies and deferred work. Paper walkthroughs establish design consistency, not runtime correctness or balance. Subsequent implementation progress belongs to the trackers.

### Representative journey review

| Journey | Reconciliation result |
| --- | --- |
| New Adventure → early mountain visit → town purchases → tutorial | **Resolved:** auto-equip into an empty equipment slot; otherwise place into an open inventory slot. If both are full, preserve the exact reward pending until space is made or the player explicitly declines it. Reload does not reroll or duplicate it. |
| Tutorial → first contract → secondary unlock → another departure | Consistent: tutorial grants its agreed points/rewards; first completion locks two secondary choices, refreshes stock once and returns to town. Claiming the secondary remains optional before departure and is available through Talents wherever editing is allowed. |
| 3 lives → defeat → retry, or defeat → flee → permitted abandonment | Consistent: retry preparation is free; defeat leaves two lives, flee leaves one, and the immediately covered map exit charges nothing further. New combat clears coverage. Tutorial/final-contract restrictions and zero-life termination take precedence. |
| Cathedral multi-item reward → full inventory → sell/make space → reload | Consistent: exact outcomes remain pending and individually resolved. No new ritual/departure until resolution; town selling is allowed. Costs, draws and already-claimed entries cannot repeat. |
| Last-charge blessing + selected potions → opening Death victory → reload | Consistent: the whole potion batch and applicable blessing charge are spent once. The saved attempt context retains reward modifiers after consumption; mountain victories still grant no victory rewards. Playback cannot credit theft/rewards again. |
| Upper-mountain/finale defeat → flee → alternative inspection → re-entry | Consistent: checkpoint restores only the failed round's incoming signature state. Resources remain spent, locked offers/choices remain fixed, and last-cleared-position reachability prevents a skip. Separate encounter checkpoints prevent navigation from erasing a fled encounter's penalties. |
| Reserved contract → Dragon conquest → town → repeat ascent/contracts → later death | Consistent: reservation, remaining resources and town stock survive; conquest is recorded before presentation. Repeat ascent resets ascent state only; later death retains first-conquest information. |
| C30 boss victory → pending gear rewards → completed summary | **Resolved:** record C30 success and block further expeditions, resolve earned pending rewards in-session, then freeze the final build and show the ending. Save & Quit is unavailable after the C30 victory commit. No town visit or C31. |

### First decision: occupied tutorial reward slots

Immediate mountain access, normal theft and accessible town services allow gear acquisition before the tutorial. Its reward slots can therefore already be occupied.

**Accepted 2026-11-15:** auto-equip a tutorial reward if its equipment slot is empty. If occupied, preserve the equipped item and automatically put the reward into an open carried-inventory slot. No extra keep/decline choice is needed when space exists. Apply this to Lucky Coin, Hood and Doublet; retain their agreed fixed slots and rewards. This replaces the proposed always-pending fallback for occupied equipment slots.

**Full-inventory fallback accepted 2026-11-15:** when both the equipment slot and inventory are full, retain the exact reward pending until the player makes room or explicitly declines it. Preserve the committed item and claim state across save/load, without rerolling or duplicate grants. Do not silently discard or overwrite an item, grant extra inventory capacity, or reopen town access during the non-abandonable tutorial. This closes the occupied-slot tutorial reward decision.

### Accepted ordering: C30 rewards before the ending

The C30 completion transaction retains earned pending rewards. A full inventory or additional Gambler rewards can leave obligations outstanding, so reward resolution must precede the final-build snapshot and ending.

**Accepted 2026-11-15:** record successful C30 completion and disable further expeditions immediately, then resolve its earned reward choices/deliveries/declines using the normal reward interface and permitted inventory management. Under the later explicit Save & Quit policy, C30 victory is the ended-run boundary: pending final rewards remain claimable in-session, but neither they nor the completed summary can be suspended or resumed. Once all rewards are resolved, freeze the final build and show the completed summary. This adds no town visit, additional fight or C31. This closes the C30 reward/ending ordering decision.

### Scope and acceptance boundary

Both identified journey gaps are resolved by user acceptance. The user accepted the reconciled overall M1 design on 2026-11-15; no further blocking design contradiction was identified in the reviewed journeys. Keep system design separate from M7 numerical tuning; retain the finite C30 endpoint, optional Dragon conquest, accepted risky mechanics, and finite service allowances. Final artwork, tooltips and rendered layouts belong to their implementation milestones. Crude's hidden unlock remains explicitly deferred and requires separate design before implementation. No new classes, talent redesign, crafting materials, between-run progression or endless contracts are added by T7.

T6 already assigns the persistence foundation to M2 and system-specific persistence/checks to M3–M6. The accepted design preserves those dependencies and per-milestone validation, with actual UI review for visual work and isolated synthetic save fixtures. T7 and M1 are complete at the user’s explicit request; M2 task planning and progress are maintained in the user-requested [M2 task tracker](Phase_7_M2_Task_Tracker.md).

## Milestones and completion criteria

The [Phase 7 milestone tracker](Phase_7_Milestone_Tracker.md) owns the eight milestones, completion checkpoints, phase-level blockers, and review gates. The user-requested [M1 task tracker](Phase_7_M1_Task_Tracker.md), [M2 task tracker](Phase_7_M2_Task_Tracker.md) and [M3 task tracker](Phase_7_M3_Task_Tracker.md), [M4 task tracker](Phase_7_M4_Task_Tracker.md), [M5 task tracker](Phase_7_M5_Task_Tracker.md), and [M6 task tracker](Phase_7_M6_Task_Tracker.md) own their respective detailed task status and evidence. This plan owns system rules and scope. Consult the trackers for current progress rather than maintaining a second status table here.

The mountain's intended difficulty and route are designed early so services have a clear purpose. Final values are tuned after the systems exist. C30 is the final contract and successful run endpoint, with an almost-impossible difficulty target. M7 must evaluate its feasibility with exceptional legal builds and integrated resources; C31+ and endless progression are out of scope. Acceptance does not require exhaustive balance of every possible build.

## Cross-system validation

Test the boundaries where these systems meet, not only each screen independently:

- Save/load preserves current and maximum lives, pending secondary choices, stock and sold offers, potion inventory, queued consumption, service costs, forge history, blessings, expedition state, and mountain victory.
- Rewards, purchases, sacrifices, life losses, and boss-triggered refreshes cannot occur twice from repeated input, reopening a screen, or ordinary save/load.
- Fleeing does not count as clearing an enemy or bypass a mandatory route requirement. Define alternate-path availability explicitly.
- Potions and blessings apply to actual resolution, not merely playback. Replaying or skipping the animation does not consume them again.
- Equipment transformations handle inventory capacity, item ownership, unique effects, and blacksmith locks consistently.
- The player sees costs, permanent commitments, life consequences, and available choices before confirming consequential actions.
- Preserve supplied asset identities and existing gameplay outside the agreed changes. Run tests in fresh disposable copies with redirected user-data paths; never use real player saves as fixtures.

## Scope controls and remaining decisions

M1 design is accepted. The following scope controls distinguish settled behavior from deferred tuning, presentation and the separately unspecified Crude interaction:

- Town layout, art requirements, and navigation. T2 flow rules are settled; the requested modest run-end UI revision belongs to M2 presentation work. No automatic life restoration occurs on town arrival or completion. Economic tuning remains for M7.
- T3 service rules are settled. Exact service base prices and per-stat forge modifier values remain M7 tuning data under the agreed pricing/range policies. T6 defines persistent transaction state and existing-Adventure compatibility.
- T4 potion catalog, combat interactions and overflow/selection rules are settled. Prices and provisional strengths remain M7 tuning; redundant-effect warnings and final presentation belong to implementation.
- T4 Cathedral tables, transformations, catalog, stacking, and compatibility are settled. The Crude hidden unlock remains explicitly TBD before its implementation. Additional harmful ritual outcomes and prior-Blacksmith-investment bonuses are excluded from the initial catalog.
- T5 mountain design is settled: roster/route, provisional boss profiles and mechanics, resources, retreat, repeat ascents, C30 endpoint, presentation direction, Practice access and asset requirements. Final art, tooltip wording and rendered layouts belong to implementation; numerical balance belongs to M7. T6 owns persistent state and T7 checks cross-system consistency.
- T6 compatibility policy is settled: the user authorized retiring pre-Phase-7 Adventure runs on 2026-11-15; all future new runs use Phase 7 rules. Practice/settings remain separate. The T6 state, transaction, checkpoint and recovery design and focused checks were accepted on 2026-11-15; no real saves have been reset during design.

This phase does not implicitly add new playable classes, a talent-tree redesign, town building or NPC simulation, crafting materials, potion crafting, between-run progression, or a separate post-victory mode. New mechanics required by an approved potion or blessing are scoped within that system; broader combat rewrites require an explicit decision.

Maintain **one Phase 7 design plan** here and **one milestone tracker** for progress and acceptance. Keep the game scope short, exact values in their owning code/data, and test outputs in ignored reports. Do not create per-milestone documents, additional handoffs, or duplicated status summaries unless requested.

**Button focus/hover amendment, 2026-11-23:** shared action-button keyboard focus is an outline over the current normal, hover or pressed fill. It must never paint an opaque fill that masks green hover, including automatically focused Noob Inn and Tavern Enter buttons. Retain keyboard focus and Tab/Shift-Tab/Enter navigation.
