# The Road to Peak Deeps

The Road to Peak Deeps is a fantasy RPG about building a Rogue and putting your skill rotation to the test. Choose a specialization, upgrade your gear in Ponesville, and pick your way through branching contracts before tackling the White Dragon at Peak Deeps.

**[Download the Windows Playtest](https://github.com/thalverson1022/Grimstroke/releases/download/phase-7-windows-playtest-potion-icons/Grimstroke-Windows-Potion-Icons-Hotfix.zip)** · 64-bit Windows · 288 MB

![The Road to Peak Deeps main menu, with New Adventure and Practice Room set against a stormy mountain pass](docs/images/peak-deeps-main-menu.webp)

## How to play on Windows

1. Download `Grimstroke-Windows-Potion-Icons-Hotfix.zip` with the link above. If you’re on the [release page](https://github.com/thalverson1022/Grimstroke/releases/tag/phase-7-windows-playtest-potion-icons), choose that ZIP under **Assets**.
2. Right-click the downloaded ZIP, select **Extract All…**, and choose a folder.
3. Open the extracted folder and double-click **`Grimstroke.exe`**. Keep `Grimstroke.pck` beside the executable.
4. Select **New Adventure**, choose your Rogue specialization, and head to **The Noob Inn** in Ponesville for your first fight. You can also use **Practice Room** from the title screen to try out builds.

Everything you need to play is in the ZIP. Use **Save & Quit** to suspend your run and **Resume Adventure** to pick it up later. The current playtest build is for Windows.

## Playtest feedback

If you hit a bug, include your run seed, specialization, and the screen or encounter where it happened. A screenshot helps with UI issues. [Report a playtest issue](https://github.com/thalverson1022/Grimstroke/issues/new)

## Working on the source

Open `project/project.godot` in **Godot 4.7** and run the main scene. The Windows game stores saves and settings under `%APPDATA%/Grimstroke/`. [Onboarding](docs/Onboarding.md) · [Game Scope](docs/Game_Scope.md) · [Phase 7 milestones](docs/Phase_7_Milestone_Tracker.md)

Browser authoring tools and their instructions are in `tools/`. Legacy inputs are in `tools/p6/fixtures/`, and historical phase records start at commit `34cfed5`.
