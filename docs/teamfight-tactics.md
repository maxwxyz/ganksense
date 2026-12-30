# Teamfight Tactics

Open Teamfight Tactics from the menu bar. A second window can be moved to another display. Settings → Overlay → Second display can also follow confirmed League-client TFT sessions.

## Choose a reference before playing

1. By default the public set and icons load automatically. Use General to disable automatic TFT updates or images. Set data offers a manual retry. Colored initials and symbols stand in for unavailable art.
2. With Use OP.GG builds enabled, Comps loads public teams. Expand **Build by champions and traits**. Select one or more units and active traits. Exclude units, filter by budget, tempo, difficulty or damage type, then compare matches. By default all selected champions and active traits are required. Enable Any to include partial matches after exact matches. Shared traits counts matching decks, not games. A small sample means fewer than 1,000 games. Use the star to save a favorite or My plans to save a named selection for this set.
3. In the builder, Items shows recipes for each selected champion. Override the role to compare carry, support and tank examples. Set a team size, enable Fill team and select Use example for a local roster. Local examples have no OP.GG statistics.
4. Select a comp to pin it. The cost-sorted endboard lists target stars and marks core units. Review recipes, component priorities, item alternatives and other teams sharing core items. With OP.GG on, selecting a public deck outside play requests alternatives for its core units. During a match you can browse cached comps, select another one and edit the example formation. Formation and leveling are editable or illustrative plans.
5. Choose the overlay edge. Toggle Show pin in TFT to hide or restore the reference. In a confirmed foreground game, Option + T cycles through Board, Items, Plan, Formation and the collapsed header. Change the key in Settings → Overlay. The panel ignores clicks. Only the chosen key and modifiers are sampled while the pinned comp is visible over a foreground TFT match.
6. Items offers a recipe grid and personal notes. Pinning one replaces the selected comp. Practice uses only your hypothetical inputs. Its calculated rows cannot be pinned.

## Results and privacy

GankSense uses the local League session and final stats only when a game ID and placement match. Results stores up to 500 of your own finishes in a separate tft-results.json file. Each entry holds the game ID, recording date, available set and plan patch, selected comp, placement, final team, items, missing stars and core choices. New entries support grouping by plan patch, damage style and cost category. No opponent boards, augment statistics or account identifiers are saved. The patch belongs to the selected plan and can be unknown. Results → Delete results and Settings → Delete history and caches remove the file.

A confirmed TFT lobby opens the planner without taking focus if no second display is configured. With automatic updates enabled, a standalone client is also checked for a local TFT session. Only an explicit TFT mode and phase can enable automatic pin display or a matching result. A running process is insufficient. Use Settings → Status → Check TFT for diagnostic response codes. If the client does not expose a compatible session, prepare the comp before starting the client and leave the reference window open on the other display. No live board, shop, gold, pings or opponent data is read.

See [data sources](tft-planning.md) and [Riot's TFT policy](https://developer.riotgames.com/docs/tft).

## Board and in-game tools

Control + Option + G opens Board in a confirmed foreground game. Rebind TFT board under Overlay. Drag the TFT gear to move it. When a standalone TFT process is recognized but its phase cannot be verified, the gear can also open the local workspace. The automatic pin and result tracking require confirmed game data.

- Add a unit to the bench. Select its tile and click a destination to swap or move. Click stars to change tier. + adds another copy. You can undo the last board edit. Selecting another comp keeps this draft intact.
- Add components under Items. Build consumes the selected recipe in the draft. Click a loose item with a unit selected to equip it. Compare keeps equipped items and tries loose items on the selected comp's carriers, then on role examples. A greedy search compares cost, stars, items, frontline, core units and trait thresholds. It can miss better combinations.
- Gold compares saving, one purchase, rolls and buying the remaining XP you entered. Enter a per-round income for a multi-round estimate. Enter tier odds and remaining pool yourself. The binomial approximation assumes independent slots, constant pool and no cost to buy hits. Special rules, other players and streaks are excluded.
- Pivot compares two selected plans. The early and mid examples use the first four or six cost-sorted units. The late plan uses the full roster. HUD assigns individual cards to the game or second display. The player selects the phase. The draft stays in memory and clears for a different confirmed match.
- These local experiments do not read your current board, shop, bench, gold or opponent boards. They do not operate the client. Riot restricts in-game tools and suggestions based on current game state. Use the planner for hypothetical comparisons and keep live references static. No Riot approval has been established. Review the policy linked above before using this preview.
