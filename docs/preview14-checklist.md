# Preview 14 on a Mac

These are manual checks. CI uses examples on a macOS runner. It cannot verify interactions with a full-screen game.

## League of Legends

1. Set League to the external Dell in fullscreen, GankSense on the other screen. Repeat in borderless and windowed mode. Switch apps during loading. Hold Tab, release it, die, respawn and change the focus again. Check both panels stay on the game screen.
2. In Gear → HUD turn on shopping tips and choose Set gold button. Click the middle of League's gold counter. Close with Escape. Reopen using different points on the counter, then use P. Repeat in another game. Check the last shop trigger in the gear and diagnostics. The hit area is ±56 by ±16 points from the calibration. It tolerates a 2-point change of the game rectangle. League exposes no shop-open flag. Clicks on merchants and clicking to close the shop can still be missed. Shop now is a manual fallback.
3. On Tab mark the jungler, SS, vision and a ward. Check that the marks appear over the real minimap after releasing Tab. Test both sides and different HUD sizes. Adjust the two corners under Minimap & League settings. The map layer ignores clicks. The Tab sketch accepts clicks. Markers are personal observations with ages, never tracked routes.
4. Choose a camp, then its location. For red and blue choose Shared only when a pickup has dropped. Compare the 60-second pickup reminder with the longer respawn timer. For camps without a verified respawn rule, set the seconds yourself first. Compare Dragon, Elder and Baron against Tab. Test Swiftplay separately. No automatic detection of ordinary camp clears or pickup drops is assumed.
5. Turn on local recap storage before using ★. Check the recap timeline, death locations and event layers. Zero shows the whole game. A selected time shows nearby events within 45 seconds. Death locations need a matching timeline. Approximate pit locations are schematic. Disable storage and verify new games do not retain marks.
6. In Gear → Cards add more than two lane cards, switch through Shop, Death and Tab and check that presets impose no count limit. Move and resize cards, try a lower resolution and review warnings. In Guides and focus choose Support, add the CC examples on Tab and new items in Shop. Put a guide on the companion only. Configure the focus subset before switching it on. Toggle focus off, restore automatic role selection and try another role.
7. Check imported and fallback boots with German and English clients. Exercise missing inventories, ADC quest boots, a sale, ARAM Mayhem and a role change. Newly visible purchases require continuous complete samples. Component replacements and gaps are excluded. Compare effective HP at full health with flat item stats only. The CC examples are partial. No bounty or quest progress number is inferred.

## Teamfight Tactics

1. Load a catalog and public comps before play. Compare locked and unconfirmed standalone sessions, lobby, game, reconnect and post-game. Test the gear with and without a pinned comp. Check the compact pin follows only a confirmed game. Test Control + Option + G, Option + T and custom bindings.
2. Select several champions and traits, switch All and Any, compare a favorite with a second team, change the comp and confirm that the second screen and pin update together.
3. Try Board → Compare with a full bench, repeated units, different star levels, missing items, an emblem and a mirrored formation. Check recipes with repeated components. Compare gold and roll estimates with empty inputs, zero budget and manual rates.
4. Configure two cards with different phases and displays. Switch phases manually. Reopen the gear and check its saved position. Verify results keep only the local player's board. Delete local results. Use the planner for hypothetical examples. Read the [data and policy limits](teamfight-tactics.md) before use.
