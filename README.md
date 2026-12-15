# Unsealed Wrath CDM

A WoW Forever addon for Retribution Paladins. It shows your **Unsealed Wrath** stacks, and optionally their remaining time, right on your seal's icon in the cooldown manager buff bar. It works with EllesmereUI's cooldown manager or with Blizzard's default one.

## What it shows

The [Unsealed Wrath](https://db.icy-veins.com/wow-forever/spells/1310735) talent stores a copy of your active seal on each melee hit, up to 3 stacks. Each seal has its own "Echo" buff (Echo of Command, Echo of Righteousness, and so on). Hitting with a *different* seal consumes all the stacks.

The stack number is coloured:

- **White** while the echo belongs to your active seal (the stacks are still building).
- **Green** while the echo belongs to another seal (your next hit with the active seal consumes them).

The colour is re-checked whenever you activate a seal and after every weapon swing. A missed or parried swing does not change it.

## Installation

1. Download or clone this repository.
2. Put its files in a folder named exactly `UnsealedWrathCDM` inside `World of Warcraft\_forever_\Interface\AddOns\`. WoW only loads an addon whose folder name matches its `.toc` file, so rename the folder if needed: GitHub's ZIP download creates `unsealed-wrath-cdm-main`.
3. Restart the game or type `/reload`.

## Usage

- `/uw` opens the settings window. You can also open it from Options > AddOns > Unsealed Wrath CDM.
- `/uw status` prints the active seal and the colour each echo would show.
- `/uw debug` prints the bar and icon the addon is anchored to.

### Settings

- **Anchor**: the bar to attach to (an EllesmereUI bar or the Blizzard cooldown manager), how the seal's icon is found (by position in the bar or by the seal's spell), the icon number, and the spacing between icons.
- **Stacks**: the position on the icon (a 3×3 grid of corners, edges and center), the size, and the X/Y offset.
- **Timer**: show or hide, plus the same position, size and offset options.

While the settings window is open, the anchored icon is highlighted and a sample "3" / "12" shows where the texts will go.

## How it works

On this client, addon code cannot read the Unsealed Wrath auras (their data is secret). The numbers are drawn by the client's native `AuraContainer`, so they stay correct in combat. Each echo has a white and a green container. The addon only switches which one is visible, comparing the echo's seal with the active seal. Seals are detected from your casts and from seal aura lookups. Swings come from `PLAYER_SWING`.

| Echo | Spell ID |
|---|---|
| Echo of Fury | 1311701 |
| Echo of Command | 1311703 |
| Echo of Righteousness | 1311704 |
| Echo of Justice | 1311705 |
| Echo of Light | 1328198 |
| Echo of Wisdom | 1328206 |

## Requirements

- WoW Forever client (Interface 16001).
- Optional: EllesmereUI with its Cooldown Manager module.

## Contributing

Issues and pull requests are welcome.

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```
<type>(<optional scope>): <description>
```

Common types:

- `feat`: a new feature (`feat(timer): add timer position grid`)
- `fix`: a bug fix (`fix(color): keep green after a parried swing`)
- `docs`: documentation only
- `refactor`: a code change that neither fixes a bug nor adds a feature
- `style`: formatting, no code change
- `chore`: maintenance (version bumps, packaging)

Mark breaking changes with `!` after the type (`feat!: rename slash command`) or with a `BREAKING CHANGE:` footer.

## License

Released under the [MIT License](LICENSE).
