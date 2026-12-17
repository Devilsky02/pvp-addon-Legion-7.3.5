# BigDebuffs Legion v6.4 comparison

Reference: [upstream v6.4](https://github.com/jordonwow/bigdebuffs/blob/v6.4/BigDebuffs.lua), blob `d182ed71ea99b12e2fa25f2cacefd56963105b4d`. Port catalog blob `df49b03fbbcf79540c11550a139b088d67ce03cd`. Comparison of explicit entries plus the port's speed/category transformations; CI executes the full Lua catalog independently. This is a catalog delta, not a claim that every server aura or mechanic has been verified.

- Upstream: 330; port: 447; shared: 328; new: 119.
- All nine original numeric category priorities match; port adds debuffs_offensive=35 and buffs_speed_boost=10.
- Warning list: identical (8 entries). Priority list: 10/12 retained; 770 and 102355 are legacy exclusions already documented in port.
- Upstream 207810 (Nether Bond) was removed from the game in 7.1.5 ([historical record](https://warcraft.wiki.gg/wiki/Nether_Bond)); 178858 (Contender) is identified as a Draenor garrison effect in the upstream source. Neither restored.

## Category changes

| ID | Upstream | Port |
|---|---|---|
| 49028 | buffs_offensive | buffs_defensive |
| 212552 | buffs_defensive | buffs_speed_boost |
| 188501 | buffs_offensive | buffs_other |
| 196555 | buffs_defensive | immunities |
| 102558 | buffs_offensive | buffs_defensive |
| 202914 | cc | debuffs_offensive |
| 66 | buffs_offensive | buffs_other |
| 110959 | buffs_offensive | buffs_defensive |
| 12051 | buffs_offensive | buffs_other |
| 108839 | buffs_offensive | buffs_other |
| 198158 | buffs_offensive | buffs_other |
| 137639 | buffs_defensive | buffs_offensive |
| 204018 | buffs_defensive | immunities_spells |
| 228049 | buffs_defensive | immunities |
| 196762 | buffs_defensive | buffs_other |
| 205369 | cc | debuffs_offensive |
| 221660 | immunities_spells | buffs_other |
| 114050 | buffs_defensive | buffs_offensive |
| 20707 | buffs_defensive | buffs_other |
| 152277 | immunities | buffs_other |

## Parent changes

| ID | Upstream parent | Port parent |
|---|---|---|
| 202933 | 202914 | independent |
| 233022 | 202914 | 202933 |
| 110959 | 66 | independent |
| 226943 | 205369 | independent |
| 114052 | 114050 | independent |
| 152277 | 227847 | independent |

## Additional IDs

| ID | Port category | Parent |
|---|---|---|
| 2637 | cc | independent |
| 2983 | buffs_speed_boost | independent |
| 8178 | immunities_spells | independent |
| 15286 | buffs_defensive | independent |
| 19236 | buffs_defensive | independent |
| 43523 | cc | 196364 |
| 49039 | buffs_defensive | independent |
| 58875 | buffs_speed_boost | independent |
| 64044 | cc | independent |
| 64058 | cc | independent |
| 65081 | buffs_speed_boost | independent |
| 77761 | buffs_speed_boost | 106898 |
| 77764 | buffs_speed_boost | 106898 |
| 81256 | buffs_defensive | independent |
| 91807 | roots | independent |
| 93985 | interrupts | 106839 |
| 96243 | buffs_other | independent |
| 96294 | roots | independent |
| 97463 | buffs_defensive | 97462 |
| 98007 | buffs_defensive | 98008 |
| 106898 | buffs_speed_boost | independent |
| 110960 | buffs_other | independent |
| 113506 | cc | 209753 |
| 113862 | buffs_defensive | 110959 |
| 115018 | immunities | independent |
| 116841 | buffs_speed_boost | independent |
| 117679 | buffs_defensive | independent |
| 118922 | buffs_speed_boost | independent |
| 119910 | interrupts | 19647 |
| 119911 | interrupts | 115781 |
| 120954 | buffs_defensive | independent |
| 121557 | buffs_speed_boost | independent |
| 125174 | buffs_defensive | independent |
| 132168 | cc | 46968 |
| 145629 | buffs_defensive | independent |
| 152173 | buffs_offensive | independent |
| 162264 | buffs_offensive | independent |
| 162480 | roots | independent |
| 170855 | roots | 339 |
| 171018 | cc | 171017 |
| 171139 | interrupts | 171138 |
| 171140 | interrupts | 171138 |
| 186257 | buffs_speed_boost | independent |
| 187219 | cc | 31935 |
| 190927 | roots | independent |
| 191634 | buffs_offensive | independent |
| 192081 | buffs_defensive | independent |
| 192082 | buffs_speed_boost | independent |
| 196773 | immunities_spells | independent |
| 196942 | cc | 51514 |
| 196958 | cc | independent |
| 198121 | roots | independent |
| 198653 | cc | independent |
| 199042 | roots | independent |
| 199085 | cc | independent |
| 199450 | buffs_other | independent |
| 199512 | cc | 31935 |
| 200108 | roots | independent |
| 200166 | cc | independent |
| 201158 | roots | independent |
| 201633 | buffs_defensive | independent |
| 202244 | cc | independent |
| 202346 | cc | independent |
| 203126 | cc | independent |
| 203337 | cc | 3355 |
| 203819 | buffs_defensive | independent |
| 204085 | roots | independent |
| 204361 | buffs_offensive | independent |
| 204362 | buffs_offensive | independent |
| 205290 | cc | independent |
| 206961 | cc | independent |
| 207165 | cc | independent |
| 207289 | buffs_offensive | independent |
| 207290 | buffs_offensive | 207289 |
| 207498 | buffs_defensive | independent |
| 207744 | buffs_defensive | independent |
| 207771 | buffs_defensive | 207744 |
| 207777 | cc | independent |
| 208618 | cc | 205630 |
| 208963 | buffs_offensive | independent |
| 209426 | buffs_defensive | independent |
| 210141 | cc | independent |
| 212182 | buffs_other | independent |
| 212331 | roots | 190927 |
| 212353 | roots | 190927 |
| 212365 | cc | 3355 |
| 212540 | roots | independent |
| 212638 | roots | independent |
| 213427 | cc | independent |
| 213491 | cc | independent |
| 213688 | cc | independent |
| 217824 | cc | independent |
| 220107 | roots | 198121 |
| 221404 | buffs_other | independent |
| 221677 | buffs_other | independent |
| 221705 | buffs_other | independent |
| 221792 | cc | 408 |
| 224729 | cc | independent |
| 227744 | buffs_defensive | independent |
| 228050 | immunities | independent |
| 232707 | buffs_defensive | independent |
| 233395 | roots | independent |
| 233582 | roots | independent |
| 235313 | buffs_defensive | independent |
| 235314 | buffs_defensive | 235313 |
| 235450 | buffs_defensive | independent |
| 235963 | roots | 339 |
| 236321 | buffs_defensive | independent |
| 236696 | buffs_defensive | independent |
| 236748 | cc | 99 |
| 255723 | cc | independent |
| 265226 | buffs_offensive | independent |
| 274739 | buffs_offensive | independent |
| 274740 | buffs_offensive | independent |
| 274741 | buffs_offensive | independent |
| 274742 | buffs_offensive | independent |
| 287712 | cc | independent |
| 291944 | buffs_other | independent |
| 317829 | buffs_speed_boost | independent |

## Review notes

- Preserve separate armed and applied control entries: Spider Sting 202914 vs 202933/233022, Mind Bomb 205369 vs 226943.
- Distinguish Ravager (152277) from Bladestorm immunity (227847); the port already has a separate defensive aura 227744. Legion Protection Ravager granted parry, not Bladestorm immunity ([patch history](https://warcraft.wiki.gg/wiki/Ravager_(warrior_ability))).
- Wraith Walk is movement/root escape ([historical Legion class guide](https://www.wowhead.com/guide/classes/legion/death-knight)); retain existing speed category rather than assume full immunity.
- Other changes and extra IDs remain subject to per-effect client and UWoW realm verification. Do not revert the full port catalog merely to match the original snapshot.
