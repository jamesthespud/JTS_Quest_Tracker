# 📜 JTS Quest Tracker

**A clean, modern quest tracker for WoW Forever, Retail and Classic.**

JTS Quest Tracker replaces Blizzard's tracker with a tidy list you control: what it shows, how it's sorted, how it looks and where it sits.

Part of the **JTS Suite**.

---

## ✨ New in 3.2

- **EllesmereUI and Naowh Forever skins:** two new looks to sit next to those addons. With either installed, the tracker takes its colours and font from it. Thanks to Ellesmere and Naowh for their palettes
- **Focus button:** a small arrow in front of each quest focuses it with one click
- **Colors page:** every colour in one place, and yours now work in the Modern and Minimal skins too
- **Live resizing** in Edit Mode
- **Fixed:** TomTom's arrow goes away with the focus, and tracked recipes load the profession window first, like WoW's own tracker does

## ✨ New in 3.1

- **More of Retail's tracker:** Delves and scenarios, tracked achievements, tracked recipes and Traveler's Log activities, pinned at the top with your world quests
- **Share with whoever's missing it:** the quest menu and tooltip say who in your group doesn't have a quest, and the header menu can share just those
- **Point to the turn-in when done** (optional): a finished quest leads you to where you hand it in
- **Daily & weekly reset timers** under daily and weekly quests
- **`/jtsqt bug`** opens a bug report that's ready to copy

## 🌍 New in 3.0: Retail and Classic too

One download now works on **WoW Forever**, **Retail (Midnight)**, **Classic Era** (with Hardcore and Season of Discovery), **TBC Anniversary** and **MoP Classic**. The game picks the right version by itself.

The settings and the welcome screen only show what your version of the game can do.

- **World quests and bonus objectives** near you, and the world quests you track from the map, are pinned at the top (Forever and Retail)
- **Quest focus on Classic**, with a TomTom waypoint if you use TomTom
- **Distances on Classic** from Questie, if you have it

### What works where

| Feature | Forever | Retail | Classic versions |
| --- | --- | --- | --- |
| Tracker, skins, sorting, filters, zones, pinned quests, drag to reorder | ✅ | ✅ | ✅ |
| Quest item buttons, hotkey, rewards, notes, timers, XP bar, session stats | ✅ | ✅ | ✅ |
| Party progress, Announce to Party, Share All, Dungeon / Raid Quests Only | ✅ | ✅ | ✅ |
| World quests and bonus objectives | ✅ | ✅ | – |
| Scenarios & Delves, tracked achievements, recipes, Traveler's Log | where the game has them | ✅ | – |
| Quest focus | ✅ WoW's arrow | ✅ WoW's arrow | ✅ marker + TomTom |
| Distance and proximity sorting | ✅ | ✅ | with Questie |
| Quest icons on nameplates | ✅ | ✅ | – |
| Highlight Quest Objects | ✅ | ✅ | where the Interact Key exists |
| Edit Mode | ✅ | ✅ | where the game has it |
| "New in Forever" ∞ marker | ✅ | – | – |

---

## 🎯 Features

### 🎨 Five looks
- **Modern:** dark rounded panel, level badges, quest type labels, rounded progress bars
- **Minimal:** a faint panel and plain text
- **EllesmereUI:** a flat panel with a line along the top, in your EllesmereUI accent colour and font
- **Naowh Forever:** a dark square panel with a thin border, in your Naowh Forever theme's colours and font
- **Classic:** the original look
- Fonts (nine extra ones included), colours, sizes, outlines, spacing and **Tracker Scale**

### 🗡️ Questing made easier
- **Quest item buttons** with charges, cooldown, range and a glow when your target is in range. Masque skins supported.
- **One hotkey** uses the item of your focused quest, or the closest quest that has one
- **XP bar** that turns gold, with **Level up!** in the header, when your turn-ins would level you. Rested XP shows as a faint band; hover it for XP per hour and time to level.
- **Quest focus:** middle-click a quest to point the quest arrow and map waypoint at it
- **Rewards in the tooltip**, turn-in XP in the header, and **quest notes**
- Optional **auto-accept and auto-turn-in** (off by default; hold Shift to do it yourself)
- **Clean Up Quest Log** abandons grey and failed quests in one go (it asks first)

### 👥 Better in a group
- **Party progress** on shared quests (for group members who also use JTS Quest Tracker)
- **Announce to Party** when you finish an objective
- **Share all quests**, or one zone's
- **Dungeon / Raid Quests Only** inside instances

### ⚙️ Your tracker, your way
- Sort by level, progress, recently updated, distance, or **drag into your own order**
- Foldable zones, pinned quests, a **Ready to turn in** section and a **Turned in today** list
- Move it by dragging, from **Edit Mode**, or with exact sliders. **Grow upwards** for trackers near the bottom of the screen.
- Fade or hide in combat, hide in dungeons, raids or PvP, or **fade when idle**
- **Profiles** with import / export, and **searchable settings**

### ♿ Easy to read
- **Color Blind Mode** for all nine types of colour vision deficiency
- Difficulty markers (`!!` `!` `-` `--`) so colour is never the only signal
- A **welcome screen** that shows what's new after each update

---

## ⬇️ Installing

Install with the CurseForge app, or unzip into `Interface/AddOns` so the folder is named exactly `JTS_QuestTracker`. Then type `/jtsqt` in game for the settings.

Run one quest tracker at a time: if Butter Quest Tracker or another quest tracker is installed, disable it.

## ⌨️ Commands and clicks

| Action | What it does |
| --- | --- |
| `/jtsqt` | Open the settings (also the minimap button) |
| `/jtsqt welcome` | Open the welcome screen |
| `/jtsqt toggle` | Show or hide the tracker |
| `/jtsqt collapse` / `expand` | Fold or open every zone |
| `/jtsqt share` | Share all your quests with your group |
| `/jtsqt cleanup` | Abandon grey and failed quests (asks first) |
| `/jtsqt status` | Show which game APIs were found (include this in bug reports) |
| Middle-click a quest | Focus it |
| Right-click a quest | Focus, pin, add a note, share, TomTom waypoint, abandon |
| Right-click the header | Collapse All, Expand All, Share All, Clean Up Quest Log, Settings |

---

## 💡 Good to know

- **WoW Forever:** the world map opens without its quest log panel, because its zones won't fold while the tracker runs. The arrow at the bottom of the map still opens it, or turn this off in **Questing > World Map**.
- The game doesn't let addons move secure buttons in combat, so quest item button changes made in a fight show up when it ends.

## 🐞 Found a bug?

Please report it on **[GitHub](https://github.com/jamesthespud/JTS_Quest_Tracker/issues)** or in the comments here, with:
- the output of `/jtsqt status`
- the full text of any Lua error (BugSack / BugGrabber capture these)
- what you were doing when it happened

---

## 📄 Credits and license

JTS Quest Tracker is my own fork of **[Butter Quest Tracker](https://github.com/butter-cookie-kitkat/ButterQuestTracker)** by Butter Cookie Kitkat, used under its MIT license. It is **not** made, endorsed or supported by Butter Cookie Kitkat, so please report problems here, not to the original author.

- Fork and changes © 2026 James, MIT license. Source code: **[GitHub](https://github.com/jamesthespud/JTS_Quest_Tracker)**
- Ideas for the Minimal skin, the Ready to Turn In section, Turned In Today, Edit Mode support and the Questie location for TomTom came from **Waltrapalo**'s fork (with testing by Torut), written again for this version.
- Ideas for the focus button, the Colors page, colours in the Modern skin, live resizing in Edit Mode, clearing the TomTom arrow and opening recipes in an open profession window came from **YourExBestFriend**'s fork of JTS Quest Tracker (JTS Questie Hook Fix). They were written again for this version.
- The **EllesmereUI** skin's look and colours come from **Ellesmere**'s [EllesmereUI](https://www.curseforge.com/wow/addons/ellesmereui) and its quest tracker: the flat near-black panel, the accent line along the top and the accent colours. With EllesmereUI installed, the colours and font come straight from EllesmereUI through its skinning API.
- The **Naowh Forever** skin's colour palettes (panel, border, text and accent, for each theme) and font come from **Naowh**'s [Naowh Forever](https://github.com/naowh-gaming/NaowhForever). With Naowh Forever installed, they come straight from the theme you picked there.
- Thank you, Ellesmere and Naowh. These skins aren't made, endorsed or supported by either of them, and include none of their code or files, so please report problems with them here.
- Bundled fonts are free fonts under their own licences (SIL Open Font License; Ubuntu Font Licence), included in the download.
- Bundled libraries keep their own licenses: Ace3, LibStub and CallbackHandler.

## 🍴 Forking this addon

You're welcome to fork JTS Quest Tracker. The MIT license has one condition: keep the [`LICENSE`](https://github.com/jamesthespud/JTS_Quest_Tracker/blob/main/LICENSE) file, word for word, with **both** copyright lines (Butter Cookie Kitkat, 2019, and James, 2026) in your fork's source and download. Add your own copyright line below them for your changes; don't replace them.

I'd also ask you to credit and link this project, use a name without "JTS", and keep the credits above. That part is a request, not a license requirement. The details are in **[FORKING.md](https://github.com/jamesthespud/JTS_Quest_Tracker/blob/main/FORKING.md)**, which also has a plain note for AI assistants helping with a fork.
