<p align="center"><img src="media/icon-400.png" width="96" alt=""></p>

<h1 align="center">Commissions Forever</h1>

<p align="center">
Repeatable faction turn-ins, the materials in your bags and the next NPC to visit, in WoW: Forever's Professions window.<br>
<a href="https://github.com/cjber/commissions-forever/actions/workflows/ci.yml"><img src="https://github.com/cjber/commissions-forever/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
<a href="https://github.com/cjber/commissions-forever/releases/latest"><img src="https://img.shields.io/github/v/release/cjber/commissions-forever" alt="Latest release"></a>
<a href="https://www.curseforge.com/wow/addons/commissions-forever"><img src="https://img.shields.io/curseforge/dt/1794367?label=CurseForge%20downloads" alt="CurseForge downloads"></a>
<br><br><a href="https://github.com/sponsors/cjber"><img src="docs/github-sponsors-button.png" alt="Sponsor me on GitHub"></a> <a href="https://ko-fi.com/cjber"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Support me on Ko-fi"></a>
</p>

Commissions Forever adds a Commissions page to the Professions window. It lists every repeatable turn-in, counts the materials in your bags, shows the reputation each hand-in gives and sends the stops to Shortest Path Forever as one route.

## Features

- **Repeatable turn-ins.** Argent Dawn writs, Cenarion Circle Logistics, Thorium Brotherhood, Timbermaw Hold and Morrowgrain research share one list.
- **Pickups.** Repeatable commissions you have not picked up yet are listed with their quest giver as the stop, counting the materials already in your bags.
- **Bag counts.** The Have column follows your bags and quest log as they change, and the Need column fills in from your active quests.
- **Reputation.** Each row shows the reputation a hand-in gives and how much is left to the next standing. A faction at Exalted leaves the list and the route.
- **Search.** Type in the search box to narrow the list by material name or the name in the Turn-in column.
- **Empty list.** With nothing to show, the page says why, such as a level, reputation or an earlier quest you still need, and what to do about it.
- **Turn-in route.** **Open turn-in route** sends your hand-in NPCs and the pickup quest givers to Shortest Path Forever.
- **Hand-in totals.** Each repeat hand-in is counted from the day you install the addon, and other addons can read the total through `CommissionsForever.API` ([docs/api.md](docs/api.md)).

Hand-in places, your active commissions and completion counts need QuestieDB; without it the page still counts your materials. The page opens only once you know a profession, waits until combat ends, and `/commissions` cannot open the Professions window for you.

<p align="center"><img src="https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window.png" width="640" alt="The Commissions page listing each turn-in material with the count in your bags, what the quest needs, and the reputation the hand-in gives"></p>

Active commissions come first: the count in your bags, what the quest still asks for, the reputation it gives and how far you are from the next standing.

<p align="center"><img src="https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window-search.png" width="640" alt="The Commissions list narrowed by the search box to a single commission"></p>

The search box narrows the list by material name or the name in the Turn-in column.

<p align="center"><img src="https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window-route.png" width="640" alt="The Commissions page with the turn-in route ready to open"></p>

Open turn-in route sends the stops to Shortest Path Forever.

<p align="center"><img src="https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window-bags.png" width="640" alt="The Commissions page counting bag materials without QuestieDB"></p>

Without QuestieDB the page still counts the materials in your bags.

<p align="center"><img src="https://raw.githubusercontent.com/cjber/commissions-forever/main/docs/screenshots/window-empty.png" width="640" alt="The empty Commissions page saying which commissions are hidden and how to open them"></p>

An empty page says what is in the way.

These images are generated previews of the Commissions UI.

## Install

Install it from [CurseForge](https://www.curseforge.com/wow/addons/commissions-forever), or take the zip from [Releases](https://github.com/cjber/commissions-forever/releases) and extract it into the client's `Interface/AddOns/` folder (`_forever_` on the live client). QuestieDB, SkillUp Forever and Shortest Path Forever are optional.

## Usage

Type `/commissions` to open the page in the Professions window, or press the Commissions tab on the window's side. Choose **Open turn-in route** to send the stops to Shortest Path Forever. When no route starts, the page says why beside the button.

| Command | What it does |
|---|---|
| `/commissions` | Open the Commissions page |
| `/commissions report` | Show a report to copy into a bug report |

A commission counts whatever its objectives, kills and briefings included.

## How the numbers work

Turn-in materials are listed by item ID. Quest requirements and NPC locations come from your quest log and QuestieDB at runtime, so a task's materials are never guessed from its name.

Completions are recorded from real hand-ins, starting when this version is installed; nothing is backfilled from earlier play. Bag changes, quest titles and route clicks never count. QuestieDB must identify a repeatable commission with a finisher, matching materials or starter item, and the expected reputation reward. One-time tasks and Forever commerce work orders are not counted. See [completion records](docs/completions.md) for scope and client checks.

## Works alongside

QuestieDB provides quest and NPC data. SkillUp Forever can expand recipe inputs into raw materials. Shortest Path Forever travels between the stops. Each is optional.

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

## Development

Run `tools/gate.sh` for the lint and the specs, and `python3 tools/screenshots.py` to render the UI scenes. Set `FOREVER_CORE` to a ForeverCore checkout at the ref in `tools/forever-core.txt` when it is not at `../forever-core`.

**Translating:** German, French, Spanish, Brazilian Portuguese, Russian, Korean and Chinese, machine translated; corrections welcome through the [translation form](https://github.com/cjber/commissions-forever/issues/new?template=translation.yml).

## Credits

Quest and NPC data come from [QuestieDB](https://www.curseforge.com/wow/addons/questie), recipe materials from [SkillUp Forever](https://www.curseforge.com/wow/addons/skillup-forever) and routes from [Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever), all read at runtime with nothing copied. The ideas of listing the Argent Dawn turn-ins, showing reputation per hand-in and dropping an Exalted faction came from [Argent Dawn Grinder](https://www.curseforge.com/wow/addons/project-2750), [Muffin Factionizer](https://www.curseforge.com/wow/addons/muffinfactionizer) and [Exalted](https://www.curseforge.com/wow/addons/exalted); no code was copied from any of them. [THIRD_PARTY.md](THIRD_PARTY.md) lists every input.

<!-- forever-credits:start -->

Thanks to everyone who reports a bug or asks for a feature.

<!-- forever-credits:end -->

## Licence

GPL-3.0-or-later. See [LICENSE](LICENSE).
