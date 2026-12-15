<div align="center">

# Unsealed Wrath CDM

**Your Unsealed Wrath stacks, right on your seal's icon.**

A lightweight WoW Forever addon for Retribution Paladins that tracks [Unsealed Wrath](https://db.icy-veins.com/wow-forever/spells/1310735) in your cooldown manager and tells you at a glance when your stored stacks are ready to be spent.

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![WoW Forever](https://img.shields.io/badge/WoW%20Forever-16001-orange.svg)](#requirements)
[![Class: Paladin](https://img.shields.io/badge/class-Paladin-F58CBA.svg)](#)
[![Conventional Commits](https://img.shields.io/badge/Conventional%20Commits-1.0.0-yellow.svg)](https://www.conventionalcommits.org/en/v1.0.0/)

[Features](#features) • [Installation](#installation) • [Usage](#usage) • [Configuration](#configuration) • [FAQ](#faq) • [Contributing](#contributing)

</div>

---

## Features

- **Stacks on the seal's icon.** The Unsealed Wrath stack count is drawn on top of your seal's icon in the cooldown manager. No extra frames to place.
- **Ready-to-spend colour.** The number is **white** while the stacks belong to your active seal and turns **green** as soon as you switch seals. Your next hit will consume them.
- **Optional timer.** Show the remaining duration of the stored stacks next to the count.
- **Works with your UI.** Anchors to any EllesmereUI cooldown manager bar or to Blizzard's default cooldown manager.
- **Combat safe.** The numbers are drawn by the client's native aura containers, so they stay accurate in combat and in instances.
- **Fully configurable.** A settings window with live preview, a 3×3 position grid, and sizes and offsets for both texts. Uses EllesmereUI's cooldown manager font when it is installed.

## How the colour works

Unsealed Wrath stores a copy of your active seal on each melee hit, stacking up to 3 times. Landing a hit with a **different** seal consumes all the stacks, giving the stored seal a chance to activate once per stack.

| Number | Meaning |
|---|---|
| ⚪ **White** | The stacks are an echo of your **active** seal. They are still building. |
| 🟢 **Green** | The stacks are an echo of **another** seal. Your next hit consumes them. |

The colour updates whenever you activate a seal and after every weapon swing. A missed or parried swing keeps it green, because the stacks were not consumed.

## Installation

### From a release (recommended)

1. Download the latest ZIP from the [Releases](https://github.com/cabas/unsealed-wrath-cdm/releases) page. The ZIP already contains the `UnsealedWrathCDM` folder.
2. Extract it into `World of Warcraft\_forever_\Interface\AddOns\`.
3. Restart the game, or type `/reload` if you are already logged in.

### From source

1. Clone the repository or use **Code → Download ZIP**.
2. Put the files in a folder named **exactly** `UnsealedWrathCDM` inside `World of Warcraft\_forever_\Interface\AddOns\`.

> [!IMPORTANT]
> WoW only loads an addon whose folder name matches its `.toc` file. GitHub's ZIP download creates a folder named `unsealed-wrath-cdm-main`, so rename it to `UnsealedWrathCDM`.

## Usage

| Command | Description |
|---|---|
| `/uw` | Open the settings window. |
| `/uw status` | Print the active seal and the colour each echo would show. |
| `/uw debug` | Print the bar and icon the addon is anchored to. |

The settings window is also available from **Options → AddOns → Unsealed Wrath CDM**. `/unsealedwrath` works as an alias of `/uw`.

## Configuration

| Section | Options |
|---|---|
| **Anchor** | Bar to attach to (EllesmereUI or Blizzard), how the seal's icon is found (by position or by the seal's spell), icon number, spacing between icons. |
| **Stacks** | Position on the icon (3×3 grid: corners, edges, center), font size, X/Y offset. |
| **Timer** | Show or hide, position on the icon, font size, X/Y offset. |

While the window is open, the anchored icon is highlighted and a sample `3` / `12` shows where each text will appear. Use **Preview: green** to see the ready-to-spend colour, and **Reset to defaults** to start over.

## FAQ

<details>
<summary><b>Nothing shows on my seal's icon.</b></summary>

The number only appears while you have Unsealed Wrath stacks. Open `/uw` to see the preview on the anchored icon. If the preview is on the wrong icon, change **Icon #** or set **Find icon** to *By the seal's spell*. `/uw debug` prints which bar and icon the addon found.
</details>

<details>
<summary><b>The number stays white after I switch seals.</b></summary>

Run `/uw status` right after switching. If the active seal shows as `unknown`, the addon did not detect the seal change. Please open an issue with that output.
</details>

<details>
<summary><b>Does it work without EllesmereUI?</b></summary>

Yes. Pick **Blizzard Cooldown Manager** in the **Bar** dropdown. The seal needs to be tracked in Blizzard's buff bar.
</details>

<details>
<summary><b>Why not just track the buff in the cooldown manager?</b></summary>

Unsealed Wrath's echo buffs are not part of the cooldown manager catalogue, and their aura data cannot be read by addons on this client. This addon draws them with the client's own aura containers and places them on the seal you already track.
</details>

## How it works

<details>
<summary>Technical details</summary>

Each seal produces its own echo buff:

| Echo | Spell ID |
|---|---|
| Echo of Fury | `1311701` |
| Echo of Command | `1311703` |
| Echo of Righteousness | `1311704` |
| Echo of Justice | `1311705` |
| Echo of Light | `1328198` |
| Echo of Wisdom | `1328206` |

- Aura data for these buffs is secret to addon code, so the numbers and timers are drawn by native `AuraContainer` frames, filtered by spell ID.
- Each echo has a white and a green container. The addon only switches their alpha by comparing the echo's seal with the active seal. Alpha changes are allowed in combat; show/hide and text colour changes on engine frames are not.
- The active seal is detected from `UNIT_SPELLCAST_SUCCEEDED` and from seal aura lookups. Weapon swings come from `PLAYER_SWING`.
- The texts are placed by screen coordinates over the anchored icon, never by anchoring to the cooldown manager's own frames.
</details>

## Requirements

- WoW Forever client (Interface `16001`).
- *Optional:* EllesmereUI with its Cooldown Manager module.

## Contributing

Bug reports, ideas and pull requests are welcome. Please open an [issue](https://github.com/cabas/unsealed-wrath-cdm/issues) first for larger changes.

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>(<optional scope>): <description>
```

| Type | Use for | Example |
|---|---|---|
| `feat` | A new feature | `feat(timer): add timer position grid` |
| `fix` | A bug fix | `fix(color): keep green after a parried swing` |
| `docs` | Documentation only | `docs: add FAQ entry` |
| `refactor` | Code change with no new feature or fix | `refactor: split anchor lookup` |
| `style` | Formatting only | `style: align settings table` |
| `chore` | Maintenance, versioning, packaging | `chore: bump version to 1.1.0` |

Mark breaking changes with `!` after the type (`feat!: rename slash command`) or with a `BREAKING CHANGE:` footer.

## Credits

- Seal and echo data from the [Icy Veins WoW Forever database](https://db.icy-veins.com/wow-forever/spells/1310735).
- Inspired by [Echo Stacks](https://www.curseforge.com/wow/addons/echo-stacks).
- Built to integrate with EllesmereUI's cooldown manager.

## License

Released under the [MIT License](LICENSE). © 2026 Esteban Piñones.
