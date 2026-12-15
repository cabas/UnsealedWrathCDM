# Contributing to Unsealed Wrath CDM

Thanks for your interest in improving Unsealed Wrath CDM! Bug reports, ideas and pull requests are all welcome.

## Reporting bugs

Open an [issue](https://github.com/cabas/unsealed-wrath-cdm/issues) and include:

- What you expected and what happened instead.
- The output of `/uw status` and `/uw debug`, taken right when the problem happens.
- Whether you use EllesmereUI or Blizzard's cooldown manager, and which bar the addon is anchored to.
- Any Lua error shown in chat. Enable them with `/console scriptErrors 1`.

## Suggesting features

Open an issue describing the idea and the situation it helps with. For larger changes, please discuss them in an issue before opening a pull request.

## Pull requests

1. Fork the repository and create a branch from `main` (`feat/timer-colors`, `fix/parry-color`, `docs/faq`, ...).
2. Keep each pull request focused on one change.
3. Test in game with `/reload`, in and out of combat, with the setups you can reach (EllesmereUI and/or Blizzard's cooldown manager).
4. Update `README.md` when you change commands, settings or behaviour.
5. Open the pull request against `main` with a short description of what changed and why.

## Commit messages

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>(<optional scope>): <description>

[optional body]

[optional footer]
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

## Code style

- Lua with 4-space indentation, `local` for everything that does not need to be global.
- Never add script handlers to the client's aura container buttons: the engine can no longer show or hide them from secret aura data.
- Comment the *why* of non-obvious client behaviour (secret values, combat restrictions).

## License

By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE).
