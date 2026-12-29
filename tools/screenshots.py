#!/usr/bin/env python3
"""Render Commissions Forever's surfaces from its UI anchors and real model output."""

import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CORE = Path(os.environ.get("FOREVER_CORE", ROOT.parent / "forever-core"))
sys.path.insert(0, str(CORE / "tools" / "wowmock"))
import wowmock  # noqa: E402

SOURCE = (ROOT / "UI" / "Window.lua").read_text()
TOC_TEXT = (ROOT / "CommissionsForever.toc").read_text(encoding="utf-8-sig")
TOC_METADATA = dict(re.findall(r"^##\s*([^:]+):\s*(.*?)\s*$", TOC_TEXT, re.MULTILINE))
ART = (ROOT / "UI" / "RowArt.lua").read_text()
ROW_HEIGHT = int(re.search(r"local ROW_HEIGHT = (\d+)", SOURCE)[1])
ROW_WIDTH = 576  # Window.list is 584 wide, minus the row's 4-unit left and right insets.
NATIVE_ROW_HEIGHT = int(re.search(r"local NATIVE_HEIGHT = (\d+)", ART)[1])  # WhoList.xml draws these on a 69-high row.
WIDTH, HEIGHT = 673, 594  # Blizzard_Professions/Camelot/Blizzard_ProfessionsFrame.xml
X, Y = 24, 24

# Every identity surface draws the icon the TOC declares, the same value the addon reads at load.
COMMISSIONS_ICON = TOC_METADATA["X-Forever-Icon"].replace("\\", "/").lower()
if not COMMISSIONS_ICON.endswith(".blp"):
    COMMISSIONS_ICON += ".blp"


def row_atlas(canvas, ui, name, x, y, width, height):
    """Draw a Who list row piece at native height, scaled uniformly, with only its ends kept out of the stretch."""
    atlas = ui.atlas(name)
    scale = height / NATIVE_ROW_HEIGHT
    density = atlas.image.width / atlas.width
    left, _, right, _ = atlas.slice
    left_px, right_px = round(left * density), round(right * density)
    for source, offset, piece_width in (
        (atlas.image.crop((0, 0, left_px, atlas.image.height)), 0, left * scale),
        (
            atlas.image.crop((left_px, 0, atlas.image.width - right_px, atlas.image.height)),
            left * scale,
            width - (left + right) * scale,
        ),
        (
            atlas.image.crop((atlas.image.width - right_px, 0, atlas.image.width, atlas.image.height)),
            width - right * scale,
            right * scale,
        ),
    ):
        canvas.draw(source, x + offset, y, piece_width, height)


# A deterministic quest log for the render: eight live commission assignments with their QuestieDB objectives, and
# the held materials that belong to no active assignment: 13 rows with the pickup below, filling the list. The
# model and the client sort and format them, so the screenshots follow Core/Model.lua and UI/Window.lua rather than a
# hand-written list.
OBJECTIVES = """{
    { questID = 1001, questName = "Bandages for the Field", sourceItemID = 20806, itemID = 14529, required = 30 },
    { questID = 1002, questName = "Feathers for Nafien", itemID = 21377, required = 5 },
    { questID = 1003, questName = "Beads for Salfa", itemID = 21383, required = 5 },
    { questID = 1004, questName = "Morrowgrain", itemID = 11040, required = 10 },
    { questID = 1005, questName = "Un'Goro Soil", itemID = 11018, required = 20 },
    { questID = 1006, questName = "Favor Amongst the Brotherhood", itemID = 11370, required = 10 },
    { questID = 1007, questName = "Favor Amongst the Brotherhood", itemID = 17012, required = 2 },
    { questID = 1008, questName = "Favor Amongst the Brotherhood", itemID = 11382, required = 1 },
}"""
# The category QuestieDB would give each synthetic quest ID.
CATEGORIES = """{
    [1001] = "cenarionCircle", [1002] = "timbermawHold", [1003] = "timbermawHold", [1004] = "morrowgrain",
    [1005] = "morrowgrain", [1006] = "thoriumBrotherhood", [1007] = "thoriumBrotherhood", [1008] = "thoriumBrotherhood",
}"""
# The client's standing and QuestieDB's reward per quest: every faction below Exalted, and
# one Argent Dawn commission not yet picked up.
REPUTATION = """{
    standings = {
        [609] = { name = "Cenarion Circle", value = 6650, toNext = 2350, nextLabel = "Honored" },
        [576] = { name = "Timbermaw Hold", value = 3400, toNext = 5600, nextLabel = "Honored" },
        [59] = { name = "Thorium Brotherhood", value = 12100, toNext = 8900, nextLabel = "Revered" },
        [69] = { name = "Darnassus", value = 24500, toNext = 17500, nextLabel = "Exalted" },
        [529] = { name = "Argent Dawn", value = 4200, toNext = 4800, nextLabel = "Honored" },
    },
    factionIDs = {
        CENARION_CIRCLE = 609, TIMBERMAW_HOLD = 576, THORIUM_BROTHERHOOD = 59, DARNASSUS = 69, ARGENT_DAWN = 529,
    },
    rewards = {
        [1001] = { { factionID = 609, amount = 250 } }, [1002] = { { factionID = 576, amount = 300 } },
        [1003] = { { factionID = 576, amount = 300 } }, [1004] = { { factionID = 69, amount = 50 } },
        [1006] = { { factionID = 59, amount = 75 } }, [1007] = { { factionID = 59, amount = 500 } },
        [1008] = { { factionID = 59, amount = 300 } }, [2001] = { { factionID = 529, amount = 25 } },
    },
    pickups = {
        {
            questID = 2001, name = "Minion's Scourgestones", category = "argentDawn", itemIDs = { 12840 },
            giverIDs = { 1 },
        },
    },
    giver = "Duke Nicholas Zverenhoff",
}"""
BAGS = """{
    [14529] = 22, [21377] = 5, [21383] = 2, [11040] = 12, [11018] = 7, [11370] = 4,
    [17012] = 6, [11382] = 1, [17010] = 2, [17011] = 1, [20741] = 1, [20742] = 1, [12840] = 14,
}"""


def sample_rows(quests=True):
    """Use the same sorting, active-assignment merge and bag-only filtering as the client.

    With quests, the model gets the quest log, the client's standings, QuestieDB's rewards and a pickup, and each row
    carries the two second lines UI/Window.lua's Describe writes from them. Without, it only has the bags.
    """
    result = subprocess.run(
        [
            "luajit",
            "-e",
            f"""local ns = {{}}
assert(loadfile("Data/TurnIns.lua"))("CommissionsForever", ns)
local bags = {BAGS}
local objectives = {OBJECTIVES if quests else "{}"}
local categories = {CATEGORIES}
-- The scene is synthetic, so QuestieDB's answer per quest ID comes from CATEGORIES.
ns.Questie = {{
    CommissionCategory = function(questID)
        return categories[questID]
    end,
}}
assert(loadfile("Core/Model.lua"))("CommissionsForever", ns)
local reputation = {REPUTATION if quests else "nil"}
local context = reputation and {{
    pickups = reputation.pickups,
    rewards = function(questID) return reputation.rewards[questID] or {{}} end,
    standing = function(factionID) return reputation.standings[factionID] end,
    factionID = function(name) return reputation.factionIDs[name] end,
}}
-- Describe's second lines, in its phrases: the giver or the distance to the next standing, and the reward.
local function Lines(row)
    local detail, reward = row.pickup and ("Not picked up: " .. reputation.giver) or "", {{}}
    for _, entry in ipairs(row.reputation or {{}}) do
        reward[#reward + 1] = ("+%d %s"):format(entry.amount, entry.name)
        if detail == "" and entry.nextLabel and entry.toNext > 0 then
            detail = ("%d to %s"):format(entry.toNext, entry.nextLabel)
        end
    end
    return detail, table.concat(reward, ", ")
end
for _, row in ipairs(ns.Model.Inventory(function(id) return bags[id] or 0 end, objectives, context)) do
    local detail, reward = Lines(row)
    print(row.itemID .. "\\t" .. row.count .. "\\t" .. (row.need and tostring(row.need) or row.pickup and "?" or "-")
        .. "\\t" .. row.turnIn.faction .. "\\t" .. detail .. "\\t" .. reward)
end""",
        ],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=True,
    )
    rows = []
    for line in result.stdout.splitlines():
        item_id, count, need, source, detail, reward = line.split("\t")
        rows.append(
            {
                "itemID": int(item_id),
                "count": int(count),
                "need": need,
                "source": source,
                "detail": detail,
                "reward": reward,
            }
        )
    return rows


def empty_reason(key):
    """The line UI/Window.lua's EMPTY_REASONS shows for a reason."""
    table = re.search(r"local EMPTY_REASONS = \{(.*?)\n\}", SOURCE, re.DOTALL)[1]
    return re.search(rf'^\t{key} = L\["(.*?)"\],', table, re.MULTILINE)[1]


def window(ui, *, query="", bag_only=False, route_reason=None, empty=None):
    # A route reason is pressed with no commission in the log, so only bag materials are listed.
    rows = [] if empty else sample_rows(quests=not (bag_only or route_reason))
    if query:
        needle = query.lower()
        rows = [row for row in rows if needle in ui.item(row["itemID"]).name.lower() or needle in row["source"].lower()]
    canvas = ui.canvas(765, 642)
    canvas.draw(ui.atlas("Profession-Background-Overview"), X + 2, Y + 21, WIDTH - 4, HEIGHT - 23)
    canvas.draw(ui.atlas("Profession-Background-Template2"), X + 3, Y + 21)
    wowmock.portrait_frame_art(canvas, X, Y, WIDTH, HEIGHT, 136241, "Professions")
    wowmock.side_tab(canvas, X + WIDTH, Y + 60, 136241)
    wowmock.side_tab(canvas, X + WIDTH, Y + 116, COMMISSIONS_ICON, selected=True)
    px, py = X + 4, Y + 28  # page TOPLEFT
    canvas.text(px + 74, py + 12, "Commissions Forever", wowmock.FONTS["GameFontNormalLarge"])
    # Window.total: 240 wide, TOPRIGHT (-22,-16) on the page, right-justified; 12 is a sample count.
    canvas.text(
        px + WIDTH - 8 - 22 - 240,
        py + 16,
        "Turn-ins recorded on this character: 12",
        wowmock.FONTS["GameFontHighlightSmall"],
        justify="RIGHT",
        width=240,
    )
    wowmock.search_box(canvas, px + 22, py + 48, 250, instructions="" if query else "Search")
    if bag_only:
        canvas.text(
            px + 288,
            py + 52,
            "Install QuestieDB to see your active turn-ins.",
            wowmock.FONTS["GameFontDisableSmall"],
            width=350,
        )
    if query:
        canvas.text(
            px + 22 + 16,
            py + 48,
            query,
            wowmock.FONTS["GameFontHighlight"],
            box_height=20,
        )
    ix, iy = px + 14, py + 78
    iw, ih = WIDTH - 8 - 28, HEIGHT - 32 - 78 - 44
    canvas.draw(ui.atlas("common-insideframe"), ix + 2, iy + 2, iw - 4, ih - 4)
    columns = re.findall(r'\{ L\["(Material|Turn-in|Have|Need)"\], (\d+), (\d+) \}', SOURCE)
    for label, offset, width in columns:
        canvas.text(ix + int(offset), iy + 10, label, wowmock.FONTS["GameFontNormalSmall"], width=int(width))
    if not rows:
        canvas.text(
            ix + 12,
            iy + 42,
            empty or "No material or turn-in matches your search. Clear it to see every row.",
            wowmock.FONTS["GameFontDisableSmall"],
            width=560,
        )
    view_height = ih - 36
    for index, row in enumerate(rows):
        # The scroll frame clips at its height, so a row past it is not drawn.
        if (index + 1) * ROW_HEIGHT > view_height:
            break
        # Scroll content TOPLEFT (4,-32), each row TOPLEFT (4,-index*ROW_HEIGHT).
        rx, ry = ix + 8, iy + 32 + index * ROW_HEIGHT
        row_atlas(canvas, ui, "common-button-list-large", rx, ry, ROW_WIDTH, ROW_HEIGHT)
        item = ui.item(row["itemID"])
        canvas.draw(ui.texture(item.icon), rx + 4, ry + 3, 24, 24)
        # Window.Refresh: a row with a second line puts its first lines 3 from the top, the second at 18.
        top = 3 if row["detail"] or row["reward"] else 8
        for offset, dy, text, font, width in [
            (36, top, item.name, "GameFontHighlight", 218),
            (260, top + 1, row["source"], "GameFontHighlightSmall", 170),
            (440, 8, str(row["count"]), "GameFontHighlight", 64),
            (510, 8, row["need"], "GameFontHighlight", 64),
            (36, 18, row["detail"], "GameFontDisableSmall", 218),
            (260, 18, row["reward"], "GameFontDisableSmall", 170),
        ]:
            if text:
                canvas.text(rx + offset, ry + dy, text, wowmock.FONTS[font], width=width)
    content_height = max(len(rows) * ROW_HEIGHT, 1)
    wowmock.minimal_scrollbar(
        canvas,
        ix + iw - 22,
        iy + 32,
        view_height,
        visible=min(1, view_height / content_height),
    )
    bx, by = px + WIDTH - 8 - 14 - 190, Y + HEIGHT - 4 - 10 - 24
    wowmock.ui_panel_button(canvas, bx, by, 190, 24, "Open turn-in route")
    if route_reason:
        # Window.routeStatus: 410 wide, its RIGHT 12 left of the button's LEFT, right-justified.
        canvas.text(
            bx - 12 - 410,
            by,
            route_reason,
            wowmock.FONTS["GameFontHighlightSmall"],
            box_height=24,
            justify="RIGHT",
            width=410,
        )
    layout = {
        "frame": {"x": X, "y": Y, "w": WIDTH, "h": HEIGHT},
        "widgets": [
            {"name": "search", "role": "input", "x": px + 22, "y": py + 48, "w": 250, "h": 20},
            {"name": "ledger", "role": "list", "x": ix, "y": iy, "w": iw, "h": ih},
            {"name": "route", "role": "button", "x": bx, "y": by, "w": 190, "h": 24},
            {"name": "page tab", "role": "tabs", "x": X + WIDTH, "y": Y + 116, "w": 55, "h": 55},
        ],
    }
    return canvas, layout


UI_ART_BUILD = "1.60.1.70124"


def main():
    ui = wowmock.Ui(build=UI_ART_BUILD, scale=2)
    output = ROOT / "docs" / "screenshots"
    output.mkdir(parents=True, exist_ok=True)
    variants = {
        "window.png": window(ui),
        "window-search.png": window(ui, query="Favor"),
        "window-bags.png": window(ui, bag_only=True),
        "window-route.png": window(
            ui, route_reason="No quest in your log is a commission. Accept one, then try again."
        ),
        "window-empty.png": window(ui, empty=empty_reason("earlier")),
    }
    scene_layouts = {}
    for name, (canvas, layout) in variants.items():
        wowmock.scene(ui, [(canvas, 0, 0)], margin=8).save(output / name)
        layout["canvas"] = {"width": canvas.width, "height": canvas.height, "scale": ui.scale}
        scene_layouts[name] = layout
        print(output / name)
    lead = scene_layouts["window.png"]
    manifest = {
        "canvas": lead["canvas"],
        "frame": lead["frame"],
        "widgets": lead["widgets"],
        "scenes": list(variants),
        "scene_layouts": scene_layouts,
    }
    (output / "layout.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    main()
