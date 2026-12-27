# Legion Plus — addon overlay

This branch intentionally contains only complete addon directories whose spell or gameplay handling differs from the ordinary x100/Fun edition. It is not a standalone full addon pack.

Base: [main](https://github.com/Devilsky02/pvp-addon-Legion-7.3.5/tree/main), audited baseline commit `690399ce612fac0bde411c1d5f9beab483866c1c`.

## Replacements

- **ATT** — Plus cooldown and talent rules.
- **BigDebuffs** — Plus interrupt spell 386071.
- **OmniBar** — Plus spell and cooldown rules.
- **sArena** — Plus interrupt and aura handling.

## Installation / TestLab

1. Check out the base main commit (or a later compatible main revision after validation).
2. Copy the full base addon set to a separate staging directory.
3. Replace the complete addon directories listed in `overlay.json` with the directories from this branch. Do not install duplicate copies.
4. Run regression tests from the base against the assembled set and the Legion Plus server profile. Do not apply this branch to x100/Fun.

Unchanged addons are maintained only in main. Settings-only variants are not part of this overlay; their ordinary main versions use the ordinary SavedVariables names. Existing Plus SavedVariables files are not deleted or migrated automatically.

The previous complete branch snapshot is preserved in Git history: `fe1bf64da887fda3725a83d3ccb002c163e7253e`. No main source changes were made by this cleanup. The existing conditional/unconfirmed Plus mechanics still require validation; this layout change is not certification of server behavior.
