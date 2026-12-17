# PvP Addons Collection — WoW Legion 7.3.5 Uwow (x100 / fun)

A collection of adapted PvP addons for **World of Warcraft: Legion (7.3.5)**.

> **(Disclaimer):**
> * I am not a developer. All the code was ported, adapted, and refined with the help of artificial intelligence (AI) exclusively for personal use. As a result, there may be errors, bugs, or inaccuracies regarding spells and mechanics. I am making this collection publicly available in case any enthusiasts would like to take these add-ons, fix any potential bugs, and develop them further.
> * *Testing conditions:** Modifications and verification of the add-ons were carried out exclusively on the **Uwow (x100 / fun)** server; therefore, their performance may differ on other projects. There was no time for comprehensive in-game testing — checks were performed only in the open world, with no testing in arenas or duels.

---

### Addons List

| Addon Folder | Function (Description) | Original / Credits |
| :--- | :--- | :--- |
| **AbilityTeamTracker (ported from patch 9.2.7)** | Tracks party/team ability cooldowns | [Ability Team Tracker by imedia on CurseForge](https://www.curseforge.com/wow/addons/att) |
| **Sarena (bug-fixed version)** | Enhanced arena frames | [Sarena by stako04 on CurseForge](https://www.curseforge.com/wow/addons/sarena) |
| **BigDebuffs (modified from patch 9.2.7)** | Enlarges icons for important crowd-control effects on default unit frames and portraits | [BigDebuffs by Jordons on CurseForge](https://www.curseforge.com/wow/addons/bigdebuffs) | 
| **FrameSort (ported from patch 12.1.0)** | Sorts party, raid and arena frames; supports secure targeting and keybindings | [FrameSort by Verz on CurseForge](https://www.curseforge.com/wow/addons/framesort) |  
| **OmniBar (Legion adaptation)** | Tracks enemy cooldowns, interrupts and important PvP abilities | [OmniBar by Jordon on CurseForge](https://www.curseforge.com/wow/addons/omnibar) |
<details>
<summary><b>AbilityTeamTracker (ATT)</b> — Отслеживание кулдаунов группы (нажмите, чтобы открыть описание)</summary>

#### Основные возможности
* Отслеживание кулдаунов участников группы и собственных способностей.
* Поддержка всех 12 классов и 36 специализаций Legion.
* Отображение личных защитных способностей и иммунитетов.
* Отслеживание внешних сейвов союзников.
* Отображение атакующих бурстов.
* Отслеживание станов, контроля и прерываний.
* Поддержка PvP-медальонов, Адаптации и расовых способностей.
* Отслеживание способностей питомцев.
* Отображение зарядов способностей и времени их восстановления.
* Отображение длительности активных важных эффектов с помощью подсветки.
* Поддержка массового рассеивания жреца.

#### Продвинутая система расчёта кулдаунов
В отличие от простых трекеров с фиксированными таймерами, ATT учитывает различные модификаторы игровых механик:
* Обычные таланты.
* PvP-таланты.
* Пассивные способности классов и специализаций.
* Особенности и ранги артефактов.
* Дополнительные заряды способностей.
* Модификаторы скорости восстановления.
* Динамические сокращения кулдаунов.
* Полные и частичные сбросы кулдаунов.
* Общие кулдауны способностей.
* Альтернативные SpellID и связанные эффекты.
* Предметные и комплектные модификаторы с учётом PvP-контекста.

> Основной приоритет — точность отслеживания защитных способностей, сейвов, контроля и ключевых атакующих бурстов.

</details>

---

> **(Русский):**
> * Я не являюсь разработчиком. Весь код был перенесен, адаптирован и доработан с помощью искусственного интеллекта (ИИ) исключительно для личного использования. В связи с этим в работе заклинаний и механик могут встречаться ошибки, баги или неточности. Я публикую эту подборку в открытом доступе на случай, если найдутся энтузиасты, желающие взять эти аддоны, исправить возможные ошибки и продолжить их развитие.
> * *Условия тестирования:* Модификация и проверка аддонов проводились исключительно на сервере **Uwow (x100 / fun)**, поэтому их работоспособность на других проектах может отличаться. Полноценное внутриигровое тестирование не проводилось — проверка осуществлялась только в открытом мире; на аренах и в дуэлях аддоны не тестировались.

 ## Disclaimer & Credits

This repository contains unofficial addon adaptations for World of Warcraft: Legion 7.3.5.

The project focuses on compatibility, bug fixes, optimization, and preservation of original addon functionality.

All original authors retain their respective copyrights. Each addon remains subject to its original license.

This is a non-commercial community project and is not affiliated with the original addon developers.

All credits go to the original addon developers. I do not claim ownership of the original addons.

## Release candidate / установка

The collection targets Legion 7.3.5 (TOC Interface 70300). The individual
addon versions remain in their TOC files. The collection build is identified
by its Git revision; see [build and verification instructions](tests/README.md).

For an authorized local build, extract the five addon folders directly into
`World of Warcraft/Interface/AddOns`. Keep the folder names `ATT`,
`BigDebuffs`, `FrameSort`, `OmniBar`, and `sArena`. Back up `WTF`
before replacing existing addons. Do not overwrite saved settings with a
fresh profile unless desired. The packages contain no client files or
SavedVariables. Optional dependencies are not bundled.

CI validates Lua 5.1, XML, TOC, selected integration and data contracts, and
ZIP integrity/reproducibility. This is not a native client combat or taint test.
Original distribution permissions and required license notices must be reviewed
before publishing a public release; this build process does not publish one.

See [upstream license and distribution review](DISTRIBUTION.md) for the component-specific notices and unresolved permissions. No collection-wide license is implied.
