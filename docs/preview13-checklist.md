# Preview 13 · League checks on a Mac

## Setup and privacy

Open the gear during play and choose **HUD → Minimap & League settings**. Settings → Overlay → Display has the same switches. At the start of League games the local reader checks common application and support directories. It reads supported keys from PersistedSettings.json, game.cfg and input.ini in that order. Quitting and starting the next game reloads them. The file reader can be disabled. Custom install locations, modifier chords, radial choices and nonstandard keyboard layouts may require manual setup. Check that the gear's Keys page matches your physical keyboard. Explicit GankSense assignments take precedence for the shop and held scoreboard. Use **Use League keys for shop and scoreboard** to remove those two overrides.

The display settings describe the side and scale of the map. The pixel bounds are an estimate. Use **Check border** for five seconds. If the rectangle misses the map, use **Set two corners** and click two opposite inside corners of the actual minimap within ten seconds. These two clicks go to the setup panel. Right-click cancels. Set the gold button separately by clicking it within eight seconds of choosing **Set gold button**.

Gold and minimap calibrations use the display, game-window dimensions, map and HUD profile. Moving a window within one display keeps the points relative to the game. A changed resolution, a display without a stable ID or a new HUD scale can require recalibration. Forget individual points under the gear. Restoring the HUD preserves them. Resetting the overlay deletes them.

Hold the scoreboard key or use the detected toggle key. Click the small schematic on the side opposite the League map. Choose JG, Ward, SS, danger or vision. Right-click removes the nearest mark. A timestamp measures the age of a note. Temporary reminders expire after 8 seconds for danger, 30 for SS and 90 for other notes. These intervals are display preferences and do not estimate ward lifetime. The enemy jungler's death clears the sighting. The next match starts empty.

Optional direct ping recognition samples your configured keys only during foreground play. Move the pointer over the real minimap and press a directly bound key such as H. League handles its own input. The app can remember the key and map position without knowing whether the game accepted a ping. It cannot observe teammates' pings, read the board, locate hidden enemies or send a second ping. Keep this option off if the inferred rectangle or bindings are wrong. No click history, config file, map note or player identity is included in HUD diagnostics.

## Manual test plan

1. Test fullscreen and borderless on the external display with the companion on the Mac. Switch out while loading, return through the Dock and switch Spaces. Confirm the last active game window remains the anchor.
2. Check names during loading with a visible roster and with withheld fields. Champion or role is the fallback. Inspect the rank, W/L strip, actual sample counts and short streaks. Zero reported season losses must leave the season rate blank.
3. Check CS, KDA, purchases, spells and item-value differences for the highlighted player and lane opponent. Test a mode without assigned roles. Confirm the team view returns to the previous view after Tab.
4. Open **Gear → HUD → Test HUD**. Test Lane, Shop, Death and Tab on the same display. Wait five seconds after each. Check the original live state returns. Restart the HUD with a card dragged to a custom location.
5. Check P, Escape, chat, shop search, the calibrated gold counter and **Shop now**. Hold Tab over the shop. Die, hold Tab and respawn. Check the matching companion pages. Verify the support alternative is a separate basket and never exceeds the wallet. League exposes no shop-open flag. A merchant click or mouse close can go unnoticed. Escape and a 20-second timeout clear shopping.
6. In Settings → Status, copy the last 60 seconds immediately after a missed transition. Compare the input, chosen view and mounted views. A persistent mismatch causes one automatic rebuild until recovery. This checks AppKit state and cannot certify visibility over a fullscreen game.
7. Test both map sides, different Retina scales and a second match on the same display. Check JG, Ward, SS, removal, keyboard marks and the companion. Verify ARAM and TFT never open the Rift map.
8. Check the post-game table against saved games in that role and queue. Missing metrics, aborted games and the current game must stay out of reference averages. Try both English and German clients.
