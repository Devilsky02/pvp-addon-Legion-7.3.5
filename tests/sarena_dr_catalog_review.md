# sArena Legion DR cross-catalog review

Baseline DR blob 3bb99a93de02c18f7b10eb602a16e1fd1083329b; BigDebuffs blob df49b03fbbcf79540c11550a139b088d67ce03cd. Static catalog comparison: 131 entries before this PR, 133 after. The user-provided local sArena archive contains 131 entries with the same category counts; its Spell.db2 ID/copy-table check found all 131, plus 19386 and 5484. Among the 52 explicit BigDebuffs cc/root records absent from the primary DR table, only 113506 was absent in Spell.db2. Presence of an ID is not proof of shared DR or aura applicability. No DB2 files are included.

## Sources and scope

- [Blizzard DR category list, March 2015](https://www.bluetracker.gg/wow/topic/gb-en/0-crowd-control-diminishing-returns/): historical baseline, not a Legion server-specific guarantee.
- [Hunter 7.3.5 guide](https://en.guiaswow.com/game-guide/beast-hunter-guide-pve-patch-7-3-5.html) and [Affliction 7.3.5 guide](https://en.guiaswow.com/game-guide/sorcerer-affliction-guide-pve-patch-7-3-5.html) confirm both missing abilities remained in Legion. The current BigDebuffs and sArena portrait lists already recognize both.
- [July 2024 UWoW changes](https://legionbugs.com/post/ispravleniya-za-iyul-2024) explicitly restore Scatter Shot 213691 to incapacitate; already correct.
- [July 2023 UWoW changes](https://legionbugs.com/post/ispravleniya-iyul-2023), July 14, places Wyvern Sting and Freezing Trap in a different category **under Mists of Pandaria**; not applied to Legion. The separate Legion Plus 2026/2027 balance changes are excluded.
- Other entries require per-effect evidence, including whether the applied aura shares a group, uses a separate DR, or does not diminish at all. This is a targeted review, not an exhaustive server changelog audit.

## Cross-catalog candidates

| SpellID | BigDebuffs category | Comment | Disposition |
|---|---|---|---|
| 204080 | roots | Frostbite | Passive settings root, not an applied aura |
| 207171 | cc | Winter is Coming | Pending aura/DR evidence; no automatic import |
| 212332 | cc | Smash | Pending aura/DR evidence; no automatic import |
| 212337 | cc | Powerful Smash | Pending aura/DR evidence; no automatic import |
| 235963 | roots | Earthen Grasp (Feral PvP); real aura duration, not its 15s cooldown | Pending aura/DR evidence; no automatic import |
| 45334 | roots | Wild Charge | Self-only DR noted in existing module; do not merge into Root |
| 81261 | cc | Solar Beam | Area silence; not automatically ordinary Silence DR |
| 113506 | cc | Cyclone (Legion LossOfControlFrame variant) | Not in supplied Spell.db2; FrameXML variant; keep pending actual CLEU evidence |
| 22570 | cc | Maim | Cast ID; applied stun 203123 already tracked |
| 19386 | cc | Wyvern Sting | Added: Incapacitate (historical baseline) |
| 19577 | cc | Intimidation | Cast ID; applied stun 24394 already tracked |
| 238559 | cc | Bursting Shot | Pending aura/DR evidence; no automatic import |
| 209790 | cc | Freezing Arrow | Pending aura/DR evidence; no automatic import |
| 157997 | roots | Ice Nova | Pending aura/DR evidence; no automatic import |
| 228600 | roots | Glacial Spike Root | Pending aura/DR evidence; no automatic import |
| 232055 | cc | Fists of Fury | Pending aura/DR evidence; no automatic import |
| 120086 | cc | Fists of Fury | Pending aura/DR evidence; no automatic import |
| 31935 | cc | Avenger's Shield | Cast/interrupt alias; separate silence aura must be verified |
| 115750 | cc | Blinding Light | Pending aura/DR evidence; no automatic import |
| 199683 | cc | Last Word | Pending aura/DR evidence; no automatic import |
| 87204 | cc | Sin and Punishment | Pending aura/DR evidence; no automatic import |
| 199743 | cc | Parley | Pending aura/DR evidence; no automatic import |
| 212183 | cc | Smoke Bomb | Area effect; no ordinary DR |
| 196932 | cc | Voodoo Totem | Pending aura/DR evidence; no automatic import |
| 77505 | cc | Earthquake (Stun) | Pending aura/DR evidence; no automatic import |
| 5484 | cc | Howl of Terror | Added: Disorient (historical baseline) |
| 22703 | cc | Infernal Awakening | Existing comment excludes DR; requires realm verification |
| 130616 | cc | Fear (Glyph of Fear) | Pending aura/DR evidence; no automatic import |
| 105771 | roots | Charge (Warrior) | Pending aura/DR evidence; no automatic import |
| 64058 | cc | Psychic Horror disarm (observed aura duration) | Pending aura/DR evidence; no automatic import |
| 287712 | cc | — | Existing UWoW opt-in special case, not missing functionality |
| 200166 | cc | — | Pending aura/DR evidence; no automatic import |
| 96294 | roots | — | Pending aura/DR evidence; no automatic import |
| 207165 | cc | — | Pending aura/DR evidence; no automatic import |
| 206961 | cc | — | Pending aura/DR evidence; no automatic import |
| 91807 | roots | — | Pending aura/DR evidence; no automatic import |
| 212540 | roots | — | Pending aura/DR evidence; no automatic import |
| 203126 | cc | — | Pending aura/DR evidence; no automatic import |
| 190927 | roots | — | Self-only DR noted in existing module; do not merge into Root |
| 212331 | roots | — | Pending aura/DR evidence; no automatic import |
| 212353 | roots | — | Pending aura/DR evidence; no automatic import |
| 200108 | roots | — | Pending aura/DR evidence; no automatic import |
| 224729 | cc | — | Pending aura/DR evidence; no automatic import |
| 187219 | cc | — | Pending aura/DR evidence; no automatic import |
| 199512 | cc | — | Pending aura/DR evidence; no automatic import |
| 205290 | cc | — | Pending aura/DR evidence; no automatic import |
| 64044 | cc | — | Pending aura/DR evidence; no automatic import |
| 196958 | cc | — | Pending aura/DR evidence; no automatic import |
| 198653 | cc | — | Pending aura/DR evidence; no automatic import |
| 213427 | cc | — | Pending aura/DR evidence; no automatic import |
| 199042 | roots | — | Pending aura/DR evidence; no automatic import |
| 221792 | cc | — | Pending aura/DR evidence; no automatic import |


## Second pass: historical Legion DRData snapshot

Source: [DRData-1.0 fork, 13 September 2017](https://github.com/vendethiel/DRData-1.0/blob/caa9074b0ccc778258f89f912522084a06ea90c0/DRData-1.0.lua). This is community data from the Legion era, not UWoW server code. The seven IDs below already exist in the port's BigDebuffs and sArena portrait catalogs and were among the client IDs checked in the first pass. Restore their ordinary DR mappings on this basis:

| Aura | Category | Note |
|---|---|---|
| 209790 | Incapacitate | Freezing Arrow |
| 199683 | Silence | Last Word |
| 200166 | Stun | Metamorphosis landing stun; not cast 191427 |
| 207171 | Stun | Winter is Coming |
| 120086 | Stun | Fists of Fury legacy aura |
| 232055 | Stun | Fists of Fury 7.1 aura; not channel 113656 |
| 228600 | Root | Glacial Spike applied root |

The [DRData project changelog](https://www.curseforge.com/wow/addons/drdata-1-0/files/2749116) records the Fists of Fury ID change in October 2016 and explicitly records removal of Ice Nova from DR tracking in July 2016. Do not import its modern retail DR category into Legion without contrary Legion-era evidence. The [January 2017 UWoW changelog](https://www.legionbugs.com/post/ispravleniya-yanvar-2017) mentions 228600 but does not establish its DR group. No new UWoW-specific category changes are established by this pass. Retain current Mind Control, Harpoon, Wild Charge, Infernal and other disputed entries pending specific evidence; the historical library is not an authority for every entry. Legion Plus balance changes excluded. Main DR table grows from 133 to 140. The remaining cross-catalog rows above are historical baseline candidates, not an automatic import list.
