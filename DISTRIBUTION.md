# Upstream license and distribution review

Reviewed 2026-12-17. These notes document available evidence; they do not grant
permission or establish a new license for the collection. The published project
license may differ from the exact historical source used for a port.

| Component | Published upstream terms | Evidence / action |
| --- | --- | --- |
| ATT (imedia) | All Rights Reserved | [CurseForge](https://www.curseforge.com/wow/addons/att). Confirm terms of the actual original build or obtain written permission. |
| BigDebuffs (Jordon) | All Rights Reserved | [CurseForge](https://www.curseforge.com/wow/addons/bigdebuffs), [source](https://github.com/jordonwow/bigdebuffs). Same review required. |
| OmniBar (Jordon) | All Rights Reserved | [CurseForge](https://www.curseforge.com/wow/addons/omnibar), [source](https://github.com/jordonwow/omnibar). Same review required. |
| FrameSort (Verz) | All Rights Reserved | [CurseForge](https://www.curseforge.com/wow/addons/framesort), [Wago](https://addons.wago.io/addons/framesort). Same review required. |
| sArena (Stako) | MIT | [CurseForge](https://www.curseforge.com/wow/addons/sarena), [original license](https://github.com/stako/sArena/blob/master/LICENSE.txt). Restored verbatim in sArena/LICENSE.txt. |
| Ace3 and bundled CallbackHandler | Ace3 Style BSD | [Ace3 license](https://www.curseforge.com/wow/addons/ace3/license), [upstream text](https://github.com/WoWUIDev/Ace3/blob/master/LICENSE.txt). Original Ace3 notice restored in the three addon library folders. Embedding permitted with conditions; standalone redistribution restricted. |
| LibStub | Public domain | [WowAce](https://www.wowace.com/projects/libstub), original notices retained in modified private copies. |
| LibDualSpec | Custom redistribution terms | Existing copyright and complete terms in the bundled Lua headers retained. Embedded redistribution permitted subject to those terms; standalone redistribution restricted. |
| ATT renamed helper libraries, MSA-DropDownMenu, RoundSwipe and its textures, other inherited assets | Exact provenance/terms pending | Match the actual imported versions to their source notices and verify any additional conditions. Do not infer permission from a renamed file or the parent addon license. |

The original sArena and Ace3 license texts were retrieved from their upstream repositories.
The MIT text applies to the original sArena work, not automatically to every third-party
library or additional asset. No blanket license is assigned to this mixed collection.

Before publishing a release, verify permissions for the four restricted addons,
the exact imported versions and all remaining third-party components; preserve all
required notices inside each distributable archive. Existing author attribution is
not equivalent to permission. A public repository also distributes source code:
if permission is not established, review its visibility and distribution with the
rights holders. This audit does not change repository visibility or publish releases.
