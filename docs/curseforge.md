Commissions Forever adds a Commissions page to the Professions window. A commission is a repeatable faction hand-in quest. The page lists every one, counts the materials in your bags, shows the reputation each hand-in gives and sends the stops to Shortest Path Forever as one route.

QuestieDB, SkillUp Forever and Shortest Path Forever are optional. QuestieDB supplies quest finishers and their locations; without it the list still counts your materials. SkillUp Forever adds recipe materials to what other addons can read from Commissions Forever.

![The Commissions page listing each turn-in material, the count in your bags, what the quest needs and the reputation it gives](https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window.png)

Rows are grouped by category, with the count in your bags, what the quest still asks for and the reputation it gives. Commissions you have not picked up come last.

![The Commissions list narrowed by the search box to a single commission](https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window-search.png)

The search box narrows the list by material name or the name in the Turn-in column.

![The Commissions page with the turn-in route ready to open](https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window-route.png)

Open turn-in route sends the stops to Shortest Path Forever.

![The Commissions page counting bag materials without QuestieDB](https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window-bags.png)

Without QuestieDB the page still counts the materials in your bags.

These images are generated previews of the Commissions UI.

## Features

- **One list for turn-ins.** Argent Dawn writs, Cenarion Circle Logistics, Thorium Brotherhood, Timbermaw Hold and Morrowgrain research appear together.
- **Not picked up.** Repeatable commissions you have not picked up yet are listed with their quest giver as the stop, counting the materials already in your bags.
- **Live counts.** Bag and quest log changes refresh the list, and active quests fill in the Need column.
- **Reputation.** Each row shows the reputation a hand-in gives and how much is left to the next standing. A faction at Exalted leaves the list and the route.
- **Search.** Narrow the list by material name or the name in the Turn-in column.
- **Empty list.** With nothing to show, the page says why, such as a level, reputation or an earlier quest you still need, and what to do about it.
- **Turn-in route.** Open turn-in route sends the hand-in NPCs and the pickup quest givers to Shortest Path Forever.
- **Hand-in totals.** Each repeat hand-in is counted from the day you install the addon, and other addons can read the total through its public API.

Hand-in places, reputation rows, not-picked-up commissions, your active commissions and completion counts need QuestieDB. Cenarion Logistics assignments vary, so they come from your active quest log, not from a fixed list. The page opens only once you know a profession, and it waits until combat ends. Nothing is backfilled from earlier play.

## Usage

Type `/commissions` or press the Commissions tab on the side of the Professions window. If Professions is closed, `/commissions` asks you to open it from your spellbook and shows the page once it opens. Choose **Open turn-in route** to send the stops to Shortest Path Forever.

For a bug report, paste `/commissions report`.

Translated into German, French, Spanish, Brazilian Portuguese, Russian, Korean and Chinese (machine translated; corrections welcome through the [translation form](https://github.com/cjber/commissions-forever/issues/new?template=translation.yml)).

<!-- forever-family:start -->

## The Forever addons

Each one works on its own, and they work together when you install more than one.

| Addon | What it does | Issues |
|---|---|---|
| [Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever) | Plans journeys on foot, by air, by sea and through portals, with directions in the tracker. | [Issues](https://github.com/cjber/shortest-path-forever/issues) |
| [Adventure Guide Forever](https://www.curseforge.com/wow/addons/adventure-guide-forever) | Suggests quests for your level and routes you from one to the next. | [Issues](https://github.com/cjber/adventure-guide-forever/issues) |
| [SkillUp Forever](https://www.curseforge.com/wow/addons/skillup-forever) | Shows skill-up chances, recipe costs and levelling routes in the Professions window. | [Issues](https://github.com/cjber/skillup-forever/issues) |
| [Legacy Forever](https://www.curseforge.com/wow/addons/legacy-forever) | Shows your unfinished Legacy challenges on the world map and tracks the ones you choose. | [Issues](https://github.com/cjber/legacy-forever/issues) |
| [Tweaks Forever](https://www.curseforge.com/wow/addons/tweaks-forever) | Adds quest automation, rare alerts and merchant options to the game's settings. | [Issues](https://github.com/cjber/tweaks-forever/issues) |
| [Field Guide Forever](https://www.curseforge.com/wow/addons/field-guide-forever) | Keeps a cosmetic journal of the creatures you kill, zone by zone. | [Issues](https://github.com/cjber/field-guide-forever/issues) |
| [Commissions Forever](https://www.curseforge.com/wow/addons/commissions-forever) | Lists your commission turn-ins, the materials in your bags and the next NPC to visit. | [Issues](https://github.com/cjber/commissions-forever/issues) |
| [Macro Assist Forever](https://www.curseforge.com/wow/addons/macro-assist-forever) | Adds a macro window with every macro in one list, a mono editor with live checks, and history. | [Issues](https://github.com/cjber/macro-assist-forever/issues) |

Bug reports, feature requests and pull requests are welcome on each addon's GitHub. Everyone whose report or idea ships is thanked by name on the Thanks page in game, in the store page and in the changelog, unless they ask not to be.

For help, ideas and each day's release notes, join [cjber's Workshop on Discord](https://discord.gg/FpHugGxRJY).

<!-- forever-family:end -->

Data comes from the WoW client and QuestieDB at runtime. The addon does not bundle QuestieDB data.

<!-- forever-credits:start -->

Thanks to everyone who reports a bug or asks for a feature.

<!-- forever-credits:end -->

Free, with nothing locked behind it. If it saves you time, you can [sponsor me on GitHub](https://github.com/sponsors/cjber), which takes no fees, or [buy me a coffee on Ko-fi](https://ko-fi.com/cjber). For help and each day's release notes, [join me on Discord](https://discord.gg/FpHugGxRJY).

[![Join me on Discord](https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/discord-button.png)](https://discord.gg/FpHugGxRJY) [![Sponsor me on GitHub](https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/github-sponsors-button.png)](https://github.com/sponsors/cjber) [![Support me on Ko-fi](https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/kofi-button.png)](https://ko-fi.com/cjber)

Source code and issues: [github.com/cjber/commissions-forever](https://github.com/cjber/commissions-forever). Licence: GPL-3.0-or-later.

Built with AI assistance.