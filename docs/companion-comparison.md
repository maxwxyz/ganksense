# Companion features and controls

## Where to look

Open the **display icon** in the menu bar popover to keep a resizable window on any screen. **Settings → Overlay → Second display** opens an additional panel automatically for detected League drafts, matches and TFT sessions. It hides when it cannot identify another display. Move the regular window yourself if you want to keep it open between games.

| Phase | Companion window | In or above League | Changes you control |
| --- | --- | --- | --- |
| Lobby and queue | Goal, recent form, history, Swiftplay picks when available | Ready notification if enabled | Prepare a rune page per Swiftplay pick, configure ready checks and notifications under General |
| Draft | Local pick history, ban ideas, opponent selection, rune page, spells, skill order, item plan and matchup notes | Banner changes with ban, pick or finalization. A local pick intent or active pick can preview a champion before lock-in. | Choose a revealed opponent or keep Automatic. Use the matchup page when available or select standard. Click Apply after lock-in. Flash preference is in General. |
| Live | Teams, spell loadouts, keystones, KDA, CS, items, pace targets, purchase queue, components and contextual tips | Tab for detail, automatic death panel, optional persistent pace, goal or tip, quiet event highlights | Add up to six available suggestions to a local purchase queue. Purchases leave the list. The overlay skips unavailable choices and respects starter items. The queue resets each game. |
| Review | Open the last game or browse history, role comparisons, goals and notes | Post-game review | Change the next goal or record a private reminder |
| TFT | [Manual economy, shop, formation, trait, item and augment planner](teamfight-tactics.md) | One click-through reference pin | Choose the pin, side and catalog refresh preference. Check the [data limitations](tft-planning.md). |

**The League shop** has its own Item Sets tab. Applying a set in draft updates the ganksense set for that map and champion. The local purchase queue never clicks, buys, changes the shop tab or edits the client's current shopping queue.

**A hover** means League sent a champion ID. Moving the pointer across icons without declaring an intent may send nothing. Built-in role examples cover a few common choices. They filter known bans, locked picks and allied intents, but cannot establish ownership, counter win rates or patch strength. Use the actual League selection screen for availability. A confirmed live role supersedes draft estimates.

## If OP.GG appears inactive

1. Check **Settings → General → Builds**. When enabled, the setting allows online requests. Individual recommendations can still use built-in templates. Check the build label in the companion window.
2. Open **Status**. Request attempts and cache hits are separate counts since app launch. Cache entries are patch-specific and normally reused for a day. A failed refresh can reuse an older entry. An unusable response can mean a missing recommendation or a changed response format.
3. Select **Test OP.GG** for an uncached Jinx ADC item query with no summoner information. This checks connectivity and item parsing. A successful response cannot establish matchup coverage. **Retry OP.GG** in the companion window retries the current selection or live build.
4. If the test works but both counts stay unchanged through another new pick, check the client and live connection rows in Status. A missing draft selection, unsupported game mode or unknown player can prevent advice requests. Copy diagnostics excludes the player name and provider response.

## Comparison research

The comparison uses publisher documentation, package metadata and product reports available for this review. No competing app was installed or tested here. Windows coverage can differ from macOS. Direct vendor pages were inaccessible during the review.

| Product | Overlay | Separate window and setup | Evidence |
| --- | --- | --- | --- |
| Rift Companion | Pinned build and matchup panels, shop shortcut, Tab comparisons and layout controls | Setup, study, local history, patch comparison, confirmed runes and item import or export | [Publisher repository](https://github.com/mgiu96411/rift-companion), [Mac layout notes](https://github.com/mgiu96411/rift-companion/releases/tag/v1.5.2), [history](https://github.com/mgiu96411/rift-companion/releases/tag/v1.7.0) |
| Warden | Lane HUD, purchase shortfall, additional information on Tab, death and shop | Role-aware imports, Flash slot, draft, scout, review, trends and history | [Publisher](https://github.com/snacbot/warden-releases), [Windows HUD](https://github.com/snacbot/warden-releases/releases/tag/v0.64.13), [role checks](https://github.com/snacbot/warden-releases/releases/tag/v0.68.19) |
| Blitz | Live benchmarking reported by other developers | Reports mention builds, spells and rune imports. Exact fields and Mac availability are unverified. | [Reports on benchmarking](https://github.com/ilyanfraimbault/TrueMain/issues/1912), [imports](https://github.com/5phc78tgzt-ctrl/ganksense/issues/17) |
| OP.GG Desktop | Reports mention Tab expansion and lane comparisons | Game records, champion analysis, compact positioning and imports are reported. The public data API documents analysis and matchup tools. | [Window report](https://github.com/ilyanfraimbault/TrueMain/issues/1914), [import report](https://github.com/ilyanfraimbault/TrueMain/issues/1908), [publisher API](https://github.com/opgginc/opgg-mcp) |

The [Live Client Data API](https://developer.riotgames.com/docs/lol) supplies equipped spell names. It does not expose a reliable enemy cast timestamp and remaining cooldown. GankSense never assumes a spell is ready. See also the cooldown tracking restrictions discussed in [patch 25.17](https://www.leagueoflegends.com/en-us/news/game-updates/patch-25-17-notes/) and [the upstream comparison](https://github.com/5phc78tgzt-ctrl/ganksense/issues/24). Neither public kill events nor assigned roles establish a player's current location.
