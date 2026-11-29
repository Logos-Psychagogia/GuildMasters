# GuildMasters

Godot 4.6 digital playtest build

A hot-seat, 2-player digital version of GuildMasters, built from the Rulebook, Card Library, Player Aid and Tokens sheets (Nov 23, 2026 versions). Placeholder visuals; rules fidelity first.

## Open and run

1. Use Godot **4.6** (standard build, no .NET needed). Earlier 4.x versions will likely work but were not tested.
2. In the Godot Project Manager choose **Import**, select `project.godot` in this folder, then **Import & Edit**.
3. Press **F5** (or the ▶ Run button).

From a terminal you can also run: `godot --path Guild-Masters`.

## How to play

- On the setup panel, type both names and press **Start game**. Guilds, legendary quests and the priority token are dealt at random. Nobody starts with a location: the n+1 locations dealt at the start (never restocked) can be worked by anyone (1 mercenary per player each while unowned) and are owned by buying or conquering them; they stay in the location row with the owner's guild and name. Tick "Player 2 is a random bot" to learn the interface alone.
- **Left:** legendary quests, the quest, location and mercenary rows (n+1 cards each; mercenaries sit in Might, Skill, Intellect and wild slots), and the item deck. **Centre:** both guild panels side by side, always on top (resources, buildings, relics, kept bonuses). Below them is one guild's team: its mercenaries in two rows (level, XP, stat, wages and orders); long rows scroll sideways (scrollbar or Shift+wheel). Click a guild panel to show that guild's team; the board switches back to your own team when you give orders or build. **Right:** the game log, which narrates every resolution step. **Bottom:** whatever the current player has to decide. Each guild shows its expected production (+N/night) above every resource, and any underlined card name can be hovered to preview that card.
- **Morning is secret:** in hot-seat play a "Pass the device" screen hides the board between players. Click one of your mercenaries to open its order menu (Activate, Quest, Attack, Defend). For Quest and Attack, the valid targets light up and everything else dims, so click a quest or rival guild. To work, click a location, choose "Send a mercenary to work here", then click the mercenary. Click a mercenary or location for sale to place, change or remove a bid. Then press **Confirm orders and bids**, or **Pass** to give no orders and place no bids. Orders stay hidden until both players have confirmed. Auctions are sealed second-price: the highest bid wins and pays the second-highest bid.
- **Dimmed cards** are ones you can't act on right now. Greyed-out menu lines are actions you can't take (no ability, can't afford).
- Noon, Evening and Night resolve automatically in rule order. When someone must choose (which location to conquer, retreat offers, Trading Post sales, Forge or Old Shrine items, War Horn, Ancient Map, fame tiles), the bottom bar asks that player by name.
- **Quests:** in the Morning, quests that some of your mercenaries could complete light up. Click one, then click your mercenaries to build the team; **Confirm team** only unlocks when the team meets every requirement.
- **Space** presses the main button of the step: confirm orders and bids, confirm the team, confirm the bid, done building, or "I'm ready".
- **The bot** plans each turn: the smallest team that completes the most valuable quest, a conquest when a small group is strong enough, a defender when it owns locations, the most productive Work or Activate for everyone else, value bids that keep gold for wages, and production buildings.
- **Night** runs: XP from card effects (there is no automatic nightly XP), then your **Build** step, then Production, then Wages (if you can't pay everyone, you pick who stays). After Wages you may fire any of your mercenaries to free guild space, for 1 fame per level (fame never goes below 0). The bot fires its weakest level I mercenary only when its guild is full and the market has a better one.
- **Build:** click your locations to upgrade them or build walls, click your guild panel to raise the guild a level (10 / 20 gold: up to 5 / 7 mercenaries, stronger guild ability) or construct guild buildings, and click a mercenary to equip or unequip items. Press **Done building** when you're finished. With two human players the Build is secret too: you plan on your own copy of the board, and everyone's builds happen together, in turn order, once all players are done.
- Legendary quests (n+1, so 3 with 2 players) are never restocked; the game ends after the Night of the round in which the last one is completed, and final scoring is shown. **End game now & score** (top right) stops a playtest early and applies final scoring.

## Play online (web version)

The web build adds **Play online with a friend** to the start screen. One player types a name and presses
**Host a game**, gets a 5-letter room code and sends it to the friend; the friend opens the same link, types
a name and the code and presses **Join**. Each player only sees and answers their own decisions. Morning
orders and bids, the Round 1 hire bid and the Night Build are made by both players at the same time, each on their own screen, and stay
secret until both have confirmed ("waiting for your opponent" shows after you confirm), and the game runs in the host's browser, so the host
must keep the page open (a dropped connection reconnects by itself). Moves travel through free public relay servers (MQTT over secure websockets), so it works on any
network, including mobile data.

To rebuild it: `git rev-parse --short HEAD > build_commit.txt`, `godot --headless --export-release Web build/web/index.html`, then `cp web/*.js build/web/`,
and upload `build/web` to any static host. The bottom-right corner of every screen shows the version and that commit (`v0.1a · abc1234`), so both online players can check they run the same build.

## Files

- `src/game/cards.gd`: every card transcribed (18 mercenaries, 18 locations, 18 items, 28 quests, 4 legendaries, buildings, walls, fame tiles). Edit numbers here to test balance changes.
- `src/game/game.gd`: the rules engine (no UI code).
- `src/scenes/main/`: the hot-seat interface (main scene).
- `assets/icons/`: SVG icons for resources, stats and orders.
- `tools/sim_check.gd`: rule checks plus 40 bot-vs-bot games. `godot --headless --path . --script res://tools/sim_check.gd`
- `tools/ui_smoke.gd`: clicks through 8 rounds of the real interface. Run it the same way.
- `docs/rules-gaps.md`: design changes made since the rulebook, how this build reads the ambiguous rules, and balance flags.

## Rulebook

Click **Rules** on the start screen or in the top bar during a game. It covers the goal, setup, a round, orders, each kind of card (with example cards and numbered callouts), attacks, bids and retreat offers, the Night, the fame track, scoring and controls. Numbers and example cards are read from the card tables, so editor changes show up there too. Esc or Back closes it.

## Card editor

Click **Editor** next to Start game. There is one tab per kind of card (mercenaries, guilds, items, locations, quests, legendary quests, buildings, walls, fame track tiles, kept bonuses) plus **Rules numbers** (location defense, fame spaces). You can search, filter by guild, and see how many quests and locations are available each round. Each card can be edited, duplicated, deleted or restored to its default.

- Every change is saved at once to `data/card_edits.txt` when you run the game from the Godot editor (`user://card_edits.txt` in an exported build). That file is only what differs from the defaults in `src/game/cards.gd`, so you can commit it.
- **Export edits** copies all edits to the clipboard, and **Import edits** loads them back in. **Reset all edits** goes back to the defaults.
- **Mercenary and equipment abilities are built from blocks:** Trigger → Effect → Amount, each picked from a menu. The amount is a fixed number or "N per X" (Might, Skill, Intellect, relics you own, equipment carried, other mercenaries in the group, every D). The card text is written from the blocks. Four abilities stay in code and are picked as **Special**: work again (Fenwick), cheaper builds (Mira, two versions), and two equipment slots (Ulfgar).
- For relics, location work effects, kept bonuses and fame tiles, card text is only what players read: the rules run on the numbers and the "rules data" fields, so changing an effect's text alone does not change what it does. Use **Edit as text** in the edit window to add or remove fields.
