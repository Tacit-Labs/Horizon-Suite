# Changelog

All notable changes to Horizon Suite are documented here.

---

## [Unreleased]

<!-- Changelog entries are generated from merged main PRs (enriched with referenced issues) at release time. -->

---

## [6.18.0] – 2026-12-15

### ✨ New Features
- **(Vista) Server and local time** — The minimap clock can show your local time, the server's time, or both at once, and hovering it always lists both. Choose under Vista → Text → Clock.
- **(Echo) Shift-click to close** — Shift-click a conversation tile to close it, as a middle-click does, or Shift-click a pop-up to dismiss it without opening the conversation.

### 🔧 Improvements
- **(Vista) Zone name on its own row** — The zone name gets the first row under the minimap to itself, with the clock, coordinates and FPS moving down, so a long zone name or a second clock never overlaps them. Turn it off under Vista → Text → Zone for the old layout.

### 🐛 Fixes
- **(Echo)** Guild messages from your guild's linked Discord channel show in the Guild tab, not only in All.

---

## [6.17.1] – 2026-12-06

### 🐛 Fixes
- **(Echo)** Long messages in the conversation card no longer get a bubble one line tall with the rest of the text cut off.

---

## [6.17.0] – 2026-12-02

### ✨ New Features
- **(Vista) Ctrl-click to place a map pin** — Ctrl-click the minimap to drop the game's map pin on that spot and track it, as on the world map. It's on by default; turn it off under Vista → General → Behaviour.
- **(Axis) Class and Resource colours** — Every colour picker can now follow your class colour or your resource colour (energy, rage, mana and so on) instead of a fixed colour, and keeps following it across characters, forms and specs.
- **(Focus) Follow auto-focus** — With Auto-focus closest on, the TomTom arrow moves to each quest it picks as you move. Turn it on under Interactions → TomTom, next to Quest waypoint.
- **(Focus) Item button side** — Quest item buttons beside each quest can sit on the left or the right. Choose under Buttons & tooltips.
- **(Echo) Pop-up lines** — New-message pop-ups can wrap a long message over up to six lines, so you can read it without opening Echo. Set it under Pop-ups.

### 🔧 Improvements
- **(Echo) Channel names** — Channel lines in the All view can show the full channel name, short initials such as [G], [T] and [LFG], or no name at all.
- **(Echo) 12-hour clock** — Echo's times can read 3:05 pm instead of 15:05. Set it under Look → Card → Clock.
- **(Echo) Close in combat** — A new switch keeps the conversation card open through a fight. With Auto-close after set to 0 as well, the card stays open until you close it.
- **(Focus) Ready at bottom** — With Group by zone on, quests ready to turn in can be listed after the rest of their zone.
- **(Focus) Floating item only in its zone** — The floating quest item can show only for quests in your current zone, dungeon or raid.
- **(Augment) Stop names on flight routes** — Each dot on the flight tracker's route line shows a short name for its flight point, such as BB for Booty Bay. Turn it off under Flight tracker → What it shows.

---

## [6.16.0] – 2026-11-25

### ✨ New Features
- **(Augment) Flight path tracker** — While you're on a flight path, a banner shows where you're heading, where you left from, each stop along the route and the time left, then names the place when you land. Times are learned from your own flights; routes you haven't flown yet show an estimate marked "est.". Settings are under Augment, and `/h flight` has a demo.
- **(Focus) Count when collapsed** — A collapsed section's title shows how many entries it holds, such as "The Barrens (2)". It's on by default; you can turn it off under Sections.

### 🔧 Improvements
- **(Axis) Free dashboard resizing** — The corner grip now resizes the dashboard's width and height separately, so the window no longer has to stay 16:9. It remembers its size between sessions.
- **(Focus) Failed quests stand out** — A failed quest, such as an escort whose NPC died, gets a red title and one red "Failed" line in place of its objectives.

---

## [6.15.1] – 2026-11-20

### 🐛 Fixes
- **(Core · Forever)** Your settings and enabled modules now survive a reload now that the game no longer reports which realm you're on.
- **(Focus)** Quest level tags change to their new difficulty colour as soon as you level up, including on quests whose objectives haven't changed.

---

## [6.15.0] – 2026-11-18

### ✨ New Features
- **(Focus) Run tracker in scenarios** — The run tracker now also runs in Delves, Labyrinths and Ritual Sites. Turn off the new Scenarios switch under Run tracker to keep it to party dungeons.

### 🐛 Fixes
- **(Focus)** With the Ready to Turn In section off, completed quests use the Ready to Turn In colours in whichever section they appear, and the compact checkmark stays with the last word of a long title.
- **(Focus)** The last line of a quest no longer loses the bottoms of letters like g, y and p at larger scales.
- **(Vista)** Rotate minimap stays on across logins instead of resetting to off.

---

## [6.14.0] – 2026-11-15

### ✨ New Features
- **(Focus) Compact completed quests** — A new option under Objectives shows quests that are ready to turn in on a single line, with a green checkmark after the title; quests you complete by clicking them keep their instructions.
- **(Vista) Rotate minimap** — Turn minimap rotation on or off under Size & shape, and it stays in step with the game's own Toggle Minimap Rotation keybind.

---

## [6.13.0] – 2026-11-13

### ✨ New Features
- **(Focus) Group by zone** — A new Group by zone switch under Grouping splits the Quests section into one section per zone, so quests spread across the world are listed under the zone they belong to.
- **(Focus) Quest sounds** — Choose a sound for completed objectives and another for quests that are ready to turn in, from any LibSharedMedia sound, including ones added by other addons.
- **(Focus) Level before title** — A new Level position choice shows the quest level in front of the title instead of after it.

### 🔧 Improvements
- **(Echo) Muted conversations stay closed** — Close a muted conversation and new messages no longer reopen it; they still appear in All, and it opens again when you message it or start it from Echo.

### 🐛 Fixes
- **(Focus)** The Pointer highlight stays just left of the focused quest instead of drifting across the title.

---

## [6.12.1] – 2026-10-27

### 🐛 Fixes
- **(Echo)** Chat lines from other players show who said them again during boss fights and Mythic+, in conversations and in the All feed, and boss yells name the boss.

---

## [6.12.0] – 2026-10-23

### ✨ New Features
- **(Insight) Cursor, fixed in combat** — A new Tooltip Anchor choice follows the cursor out of combat and moves tooltips to your fixed anchor while you are in combat.

---

## [6.11.1] – 2026-10-20

### 🐛 Fixes
- **(Focus)** Tracked achievements now list only the criteria you still need by default, as Blizzard's tracker does. Turn off Missing Criteria Only to see every criterion.
- **(Focus)** In Minimal mode the header chevron and Options text stay hidden after a reload, and they disappear again when the cursor leaves the tracker.

---

## [6.11.0] – 2026-10-19

### ✨ New Features
- **(Focus) Reverse sort order** — A new Reverse order switch under Sorting flips the Quest level, Alphabetical and Zone sorts, so you can work through your lowest-level quests first or read your list Z to A. Quests that tie stay in A to Z order.

### 🐛 Fixes
- **(Axis)** The bottom of a settings page is no longer cut off after it opens; Focus → Layout scrolls all the way down to the Spacing options again.

---

## [6.10.0] – 2026-10-18

### ✨ New Features
- **(Focus) Focused quest highlights** — Active quest highlight now offers Left bar, Right bar, Gradient fade, Pointer, Coloured title and None, and none of them push your quests out of line. Each style keeps its own colour and turns green when the quest is ready to turn in, and with Show progress on the bars light up in four steps as you complete objectives.

### 🔧 Improvements
- **(Focus) Fewer, cleaner highlight styles** — Top bar, Bottom bar, Outline, Glow, Dual bars, Pill accent and Highlight have been retired. If you used one, you're moved to Left bar or Gradient fade automatically.

---

## [6.9.0] – 2026-10-16

### ✨ New Features
- **(Augment) Faster auto-loot** — With auto-loot on, every item on a corpse is taken at once; anything that won't fit in your bags stays behind and the loot window opens straight away showing just those. Off by default: turn it on under Augment → Loot Frame → Loot window.
- **(Augment) Recipe learned alerts** — The "new recipe learned" pop-up can show in your Horizon alert style, and Train all at a trainer shows one "12 Recipes Learned" alert instead of one per recipe. Off by default: turn on Recipe learned in Augment Alerts.

### 🐛 Fixes
- **(Axis)** Hovering Reset loot window position no longer raises a Lua error, and settings search no longer shows "function: 0x…" as a setting's description.

---

## [6.8.1] – 2026-10-14

### 🐛 Fixes
- **(Augment)** Gold, currency and reputation toasts no longer play the friend-online chime: gold plays the coin clink, currency and reputation play the loot toast sound, and the durability, bags and mail alerts play a neutral chime.
- **(Focus)** Quest items the game can't look up no longer flood chat with a warning every second, and their cooldown shows on the quest item button again.
- **(Axis)** The Integrations page shows an installed add-on built for a different game version as "Out of date" instead of calling it missing.

---

## [6.8.0] – 2026-10-12

### ✨ New Features
- **(Vista) Map icon size** — A new slider under Layout → Size & shape resizes the inn, repair and herb icons on the minimap without switching Vista off. Both it and Minimap size now redraw as you drag.

### 🐛 Fixes
- **(Focus)** Lock position now only controls the lock: it can be turned off with Shrink to fit on, and both the header and the body obey it.
- **(Focus)** Turning on Shrink to fit redraws every quest in full instead of cutting entries off half-way with gaps between sections.
- **(Augment)** The money, currency and reputation toast sounds play the toast chime again, and the durability, bags and mail alerts do too.

---

## [6.7.1] – 2026-10-11

### 🐛 Fixes
- **(Focus · Forever)** Group quests no longer show a group finder eye that does nothing when clicked; its option is greyed out until Forever supports group search.
- **(Echo)** Long messages stay inside their chat bubble instead of spilling their last word into the next one.

---

## [6.7.0] – 2026-10-09

### ✨ New Features
- **(Axis) Rebuilt settings dashboard** — Every on-screen element now has one card, with its switch at the top and everything for it underneath, across every module. Related settings sit under topic headings inside each card.
- **(Axis) Smarter settings search** — Search forgives typos, understands synonyms, highlights what matched, remembers recent searches and takes you straight to the setting.
- **(Axis) New Welcome and News pages** — Welcome shows every module at a glance with its on or off state, and News carries what's new in each version, with stories you can open.
- **(Echo) Choose what Enter opens** — Pressing Enter to talk can open All chat instead of Nearby. It stays on Nearby unless you change it.

### 🔧 Improvements
- **(Axis) A cleaner settings window** — A modern look, a matching icon for every module, shorter labels, and smooth animation as sub-settings appear and disappear.
- **(Axis) See what you've changed** — A marker shows which settings differ from their defaults, each with a reset arrow, and every card shows how many of its settings you've changed.
- **(Axis)** Font, size and outline now sit together on one row.

### 🐛 Fixes
- **(Axis)** Settings that did nothing now work, and settings that can't apply right now are greyed out instead of silently ignored.

---

## [6.6.0] – 2026-10-05

### ✨ New Features
- **(Presence) Move the zone and quest text anywhere** — Drag the zone-entry and quest text from the settings page or Blizzard's Edit Mode, or set its position with two sliders, which helps on multi-monitor setups. Opening Edit Mode shows an empty box to drag, and Shift-clicking it plays a sample.
- **(Echo) Timestamps on conversations** — A new switch shows the time beside each message, just outside its bubble. It starts off, so nothing changes unless you turn it on.

### 🐛 Fixes
- **(Augment)** Opening Edit Mode no longer fills the screen with sample loot rolls and alerts; Shift-click a loot box to see a sample.
- **(Augment)** With Blizzard's controller interface on, Blizzard's loot window no longer flashes up beside Augment's loot toast when auto-looting.
- **(Echo)** Long messages sent in dungeons and fights fit inside their chat bubble instead of spilling into the next message.

---

## [6.5.1] – 2026-10-04

### ✨ New Features
- **(Focus) Hide the group finder button** — A new Focus option hides the group finder eye beside group quests, and the quest text uses the space it leaves. It starts on, so nothing changes unless you turn it off.

### 🐛 Fixes
- **(Augment)** With auto-loot on, items you can't pick up, such as when your bags are full, show in the loot window straight away instead of after several clicks.
- **(Augment)** With Blizzard's controller interface on, taking loot no longer triggers a "blocked action" warning; the loot window keeps Blizzard's own look in that mode.
- **(Core)** With Blizzard's controller interface on, the Escape menu no longer triggers a "blocked action" warning. Horizon Suite's button is left off that menu in controller mode, and `/horizon` still opens the settings.

---

## [6.5.0] – 2026-10-03

### ✨ New Features
- **(Augment) Separate switches for loot toasts and the loot window**: The Loot Frame page has two new switches, Loot Toasts and Loot Window Skin, so you can keep Augment's toasts with Blizzard's loot window, or the skinned loot window with Blizzard's loot alerts. Both start on, so nothing changes unless you turn one off.

### 🐛 Fixes
- **(Vista)** The queue eye and the Omnium Folio button sit behind the World Map instead of drawing on top of it.
- **(Augment)** With auto-loot on, Blizzard's loot window no longer flashes up beside Augment's loot toast. Looting by hand opens it as before.

---

## [6.4.1] – 2026-10-02

### 🐛 Fixes
- **(Core · Forever)** Horizon Suite recognises World of Warcraft: Forever again after the October 1 beta update, so dungeons and zones are no longer labelled as Delves, and settings for systems Forever does not have stay hidden.

---

## [6.4.0] – 2026-10-01

### ✨ New Features
- **(Augment) Ribbon and Rail toast styles**: Two new looks for loot toasts, alerts, loot rolls, Echo pop-ups and the loot window. Ribbon is a colour wash fading away from the icon, and Rail is a dark bar with a thin coloured stripe along the icon's edge.
- **(Augment) Card toast style**: A larger icon in a framed box, with a second line on loot toasts showing the item level and slot for gear, the type for other items, and your new total for gold and currencies. It can be picked anywhere the other styles can.

---

## [6.3.1] – 2026-09-30

### 🐛 Fixes
- **(Focus)** Quest level colours match the game's own quest log again, so a quest a few levels below you shows green instead of yellow.
- **(Insight)** Tooltip level colours match the game's target frame again, so a mob a few levels below you shows green instead of yellow.

---

## [6.3.0] – 2026-09-30

### ✨ New Features
- **(Augment) Square Framed border**: The Framed look for loot toasts, alerts, loot rolls and the loot window can use square corners instead of rounded ones, with a border thickness set in screen pixels so it stays crisp at any UI scale. Rounded stays the default.
- **(Focus) Quest level colours**: With Quest Level on, each quest's level is coloured by how hard it is for you (grey, green, yellow, orange or red), matching the game's quest log. It has its own switch, and it starts on.

### 🐛 Fixes
- **(Presence)** Boss emotes show once again, in Presence's style only, instead of also appearing in the game's own red text. Raid leader warnings are unaffected.

---

## [6.2.0] – 2026-09-29

### ✨ New Features
- **(Echo) Combat log in Echo**: With Blizzard's chat hidden, the combat log moves into Echo on its own tile. Opening it shows Blizzard's combat log, filter buttons and all, and it stays open when a fight starts. The new Combat log setting keeps it in Blizzard's own tab or hides it instead.

---

## [6.1.0] – 2026-09-28

### ✨ New Features
- **(Insight) Grow direction for fixed tooltips**: When tooltips are anchored to a fixed spot, choose whether they grow up and right, up and left, down and right, or down and left from the anchor. Automatic keeps the current behaviour and stays the default.
- **(Insight) Difficulty and target colours**: A creature's level is coloured by how hard it is for you, matching the game's nameplates, and the name on the Targeting line is coloured by class for players or by reaction for everything else. Each colour has its own switch, and both start on.

### 🔧 Improvements
- **(Echo)** Echo's highlight colour follows your class colour when you turn it on in Axis, and the "all modules" switch now includes Echo. Other people's colours stay their own.

### 🐛 Fixes
- **(Echo)** Right-clicking a player's line in the All feed offers Whisper and Invite as well as Pin, including on WoW: Forever.
- **(Echo)** On WoW: Forever, Echo uses your full name with surname in emotes, the All feed and pinned messages, and group members with surnames show their class colour.
- **(Axis)** The Discord button in the dashboard footer links to the current server again.

---

## [6.0.0] – 2026-09-27

### ✨ New Features
- **(Echo) New module**: Echo gives every conversation its own tile on the edge of your screen: each person you whisper, Battle.net friends, party, raid, guild, your channels, and feeds for loot, progress and system messages. Hover a tile to peek at the latest messages and reply, or click it to read the whole conversation as a thread. Whispers and guild chat are kept between sessions, any message can be pinned, and channels can share one tile with a tab for each. While Echo is on it takes the place of Blizzard's chat windows, with Blizzard's own input line docked beneath it so slash commands and replies work as before, and the combat log stays where it is. Echo starts switched off: turn it on under Axis → Modules and reload.

### 🔧 Improvements
- **(Augment)** Loot roll frames follow your loot toast style unless you have already chosen a style for them, and Match Loot Toasts now heads the roll frame style list.
- **(Augment)** The Modules page no longer labels Augment as a Preview module.

---

## Older versions

Changes from 5.11.0 and earlier are in [the changelog archive](Docs/Changelog/CHANGELOG-5.x-and-earlier.md).
