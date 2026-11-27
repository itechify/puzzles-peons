# WoW UI emulator (`tools/emulator/`)

The emulator runs the addon's real Lua files on [Fengari](https://fengari.io) (Lua 5.3 in JavaScript) against an emulated
subset of the WoW Forever client's UI API (12.x / Retail style). It renders frames to the DOM so you can see and drag the UI
in a browser, and it exposes the same world headlessly to Node for tests and agents.

It is for layout, flow, input logic and catching Lua errors early. It does not prove the addon behaves the same in the
client. Anything that depends on exact client behaviour belongs in `docs/CLIENT_CHECKS.md`.

## Quick start

```sh
cd tools/emulator && pnpm install && cd ../..        # once: fengari + esbuild
python -I tools/extract/export_fonts.py               # once: the client's fonts, for real text metrics (optional)
node tools/emulator/build.mjs                         # writes tools/emulator/dist/
# open tools/emulator/dist/index.html directly (file://), no server needed
node --test tools/emulator/test/                      # headless smoke tests
```

- `build.mjs` bundles `PuzzlesPeons/` (if `PuzzlesPeons.toc` exists) and every `tools/emulator/fixtures/*/` addon.
  Lua sources are embedded at build time, so rebuild after editing Lua. The build takes well under a second.
  - `--default fixtures/grid`: the addon the page opens by default.
  - `--only fixtures/grid`: bundle a single addon.
  - `--watch`: rebuild when Lua, TOC, art or emulator sources change.
- Page URL options: `index.html?addon=fixtures/grid&scale=0.64&res=1920x1080`. The page remembers the last choice.
- Art is referenced with relative URLs (`../client-art/...`, `../../../PuzzlesPeons/Media/...`), not copied. Keep
  `dist/` where it is. The page has been checked over `file://` with headless Chrome. Vertex-color tinting uses inline
  SVG filters, so it needs no image fetches that `file://` would block.
- For readable screenshots (for example when an agent drives the page), use `?res=1280x720&scale=1`. At 1920x1080 and
  scale 0.64, the addon window is small in a narrow viewport.
- Browsers throttle `requestAnimationFrame` in hidden or background tabs, which stops the emulated clock. When
  scripting a background tab, drive it with `window.emu.world.advance(ms)`.

## The page

| Control | What it does |
|---|---|
| Addon | Switch between the bundled addons. |
| Reload | `/reload`: fires `PLAYER_LOGOUT`, writes the TOC's `## SavedVariables` (WTF-style Lua text) to `localStorage`, then rebuilds the UI with a fresh Lua state. |
| Reset SV | Deletes this addon's saved data and boots fresh (no logout save). |
| Enter / Leave combat | Fires `PLAYER_REGEN_DISABLED` (before `InCombatLockdown()` turns true, like the client) and `PLAYER_REGEN_ENABLED`. |
| World event... | Fires the client events of ordinary play: a kill with its experience line (one or fifty), a grey kill, a quest turn-in, a level-up, a discovered area, a dungeon or raid boss, a finished battleground, or moves the server clock a day or a week. |
| UI scale, Screen | `UIParent` scale (0.64 is the client minimum) and the emulated resolution. Fires `UI_SCALE_CHANGED` and `DISPLAY_SIZE_CHANGED`. |
| Slash box | Runs slash commands (`/pp`, `/run`, `/dump`, `/reload`). Enter in the page focuses it. |
| Guild message box | Injects a `CHAT_MSG_ADDON` from a player named Guildmate on channel GUILD, with the first prefix the addon registered (`prefix|text` names another). Any size, so malformed and oversized messages can be tried. |
| Compartment | Calls the TOC's `AddonCompartmentFunc`. Hovering calls `...OnEnter` / `...OnLeave`. |
| Inspector | Outlines every visible frame (gold = mouse enabled). Hover shows the top-most frame under the cursor, including frames that are not mouse enabled. Click pins it in the Frame tab, which shows the rect, anchors, strata/level, scripts and regions. |
| Pause / Step | Freezes the clock and advances one 1/60 s frame. |
| Side tabs | Errors (BugSack-style, deduplicated with counts and tracebacks), Chat (`print`, `DEFAULT_CHAT_FRAME`), Sounds (every `PlaySound`/`PlaySoundFile`; nothing is played), Warnings (unsupported templates or types, nil reads of API-like globals, missing art). |

Keyboard goes to the emulated client: Escape closes `UISpecialFrames`, keys reach `EnableKeyboard` frames, and typing
goes to a focused EditBox. For browser agents, `window.emu.world` is the same `World` object the headless API returns
(`dumpTree()`, `lua()`, `click()` and so on). Named frames also carry `data-name` attributes in the DOM.

## Headless API

```js
import { createWorld } from './tools/emulator/src/node/index.js';

const w = createWorld({ toc: 'PuzzlesPeons' });            // or { addon: { name, toc, files } }
w.getErrors();                                             // [] if loading was clean
w.runSlash('/pp');
w.advance(500);                                            // ms; fixed 1/60 s steps: timers, OnUpdate, animations
const [x, y] = w.centerOf('PuzzlesPeonsFrame');            // UIParent coordinates
w.mouseDown(x, y); w.mouseMove(x + 40, y); w.mouseUp(x + 40, y);
w.lua('return PuzzlesPeonsDB.version');                    // run Lua in the addon's state and get the results
w.reload();                                                // PLAYER_LOGOUT -> save -> fresh state -> load
console.log(w.dumpTree({ visibleOnly: true }));
```

`createWorld(options)`:

- `toc`: a `.toc` path or addon folder. Defaults to `<repo>/PuzzlesPeons`. Or pass `addon: { name, toc, files }`.
- `savedVariables`: starting saved data, as Lua text or `{ VarName: jsValue }`.
- `store`: `{ get(addon), set(addon, text) }`. Defaults to in memory. `savedVariablesFile: 'x.json'` persists to disk.
- `uiScale` (default 0.64), `screen: { width, height }` (default 1920x1080), `frameMs` (default 1000/60).
- `fonts: 'approx'` measures text with the old approximate width table instead of the client's fonts. `kerning: true`
  applies the fonts' pair kerning. See "Text metrics".
- `printErrors: true` logs Lua errors to stderr as they happen. `onLog(kind, payload)` receives error, warning, chat and sound events.

World methods:

- `fireEvent(name, ...args)`, `advance(ms)`, `step(seconds)`, `setCombat(bool)`, `setUIScale(s)`, `setScreenSize(w, h)`
- `mouseMove(x, y)`, `mouseDown(x, y, button)`, `mouseUp(x, y, button)`, `click(x, y, button)`, `mouseWheel(delta)`
  - Coordinates are in UIParent units. `GetCursorPosition()` returns them multiplied by `UIParent:GetEffectiveScale()`.
- `clickFrame(frameOrName)`, `hover(frameOrName)`, `centerOf(frameOrName)`, `uiRect(region)`
- `keyDown(key)` (`'Escape'`, `'ENTER'`, `'A'`, ...), `keyUp(key)`, `typeText(str)`, `setModifiers({ shift, ctrl, alt })`
- `runSlash(text)`, `reload()`, `logout()`, `saveVariables()`, `lua(code)`
- The world outside the UI, for addons that react to ordinary play. Each helper fires the events the client fires for that moment, with the
  documented payloads:
  - `killUnit({ name, xp = 45, guid, xpFirst, bonus })`: `PARTY_KILL`, then the `CHAT_MSG_COMBAT_XP_GAIN` line (`xp: 0` is a grey kill with no
    line; `xpFirst` sends the line first; `bonus` adds the rested suffix). `gainExperience(xp)` is the unnamed line of a quest.
  - `turnInQuest(questID, xp, money)`, `levelUp(level?)`, `discoverArea(name, xp?)`, `infoMessage(text)`.
  - `killBoss(encounterID, name, { level, success, difficulty, size })`: `ENCOUNTER_START`, `ENCOUNTER_END` and, on a kill, `BOSS_KILL`;
    `UnitLevel("boss1")` is `level` meanwhile (-1 = skull). `finishMatch(winner)`: `PVP_MATCH_COMPLETE`.
  - `setInstance('party' | 'raid' | 'pvp' | 'arena' | null)` (`IsInInstance`), `setPlayer({ guid, name, level })` (another character of the
    same account), `setServerTime(t)` / `advanceServerTime(seconds)` (`GetServerTime`; `createWorld({ serverTime })` pins it from the start).
- `getErrors()`, `clearErrors()`, `getWarnings()`, `getChat()`, `getSounds()`, `getMissingGlobals()`, `getMissingArt()`
- `textFit({ tightPct })`: the visible strings the client would cut off (see "Text metrics")
- `getFrame(name)`, `findFrames(pred)`, `findRegions(pred)`, `findText(substring)`, `dumpTree({ visibleOnly, regions })`
- `animEffects`: a `Map` of region to the current `{ alpha, matrix }` animation effect.

The predicates receive the emulator's JS widget objects. Their WoW methods are callable from JS (`f.GetName()`,
`f.IsVisible()`, `fs.GetText()`).

CLI:

```sh
node tools/emulator/run.mjs --tree                                   # load PuzzlesPeons, print the visible tree
node tools/emulator/run.mjs --eval "return GetScreenWidth()" --addon tools/emulator/fixtures/grid
node tools/emulator/run.mjs my-check.mjs                             # export default async ({ createWorld }) => { ... }
```

`run.mjs` exits with status 1 if any Lua error was recorded.

## Tests

`node --test tools/emulator/test/` runs every `tools/emulator/test/*.test.mjs`. Node resolves the directory to
`test/index.js`, which imports them. The tests cover:

- loading the fixture
- dragging across grid cells with `OnUpdate` cursor polling
- `OnMouseUp` when the mouse is released outside the frame
- a reload round trip of SavedVariables (numbers, strings with escapes, booleans, nested tables, a moved window)
- Escape and `UISpecialFrames`
- slash commands, combat events and the compartment function
- tooltip anchoring and button clicks
- C_Timer timing (`After`, `NewTimer:Cancel`, ticker iterations, `After(0)` within a callback running next frame)
- OnUpdate elapsed time
- Alpha, Translation, Scale and looping animations
- anchor math with nested `SetScale` at UI scale 0.64 and 1.0
- anchor errors
- client-style error messages
- Lua 5.3-only syntax being rejected
- font objects from the client XML, advance widths and kerning from the client fonts, the approximate fallback, and
  the text-fit audit (`fonts.test.mjs`; the metric tests are skipped if the fonts are not extracted)

`lua51-oracle.test.mjs` runs `test/lua/numeric-probe.lua` under the repo's real Lua 5.1 (`_scratch/lua`, see
`scripts/setup-lua.sh`) and under the emulator, and requires identical output. It is skipped if no Lua 5.1 binary exists.

The fixture addon `tools/emulator/fixtures/grid/` is a 6x5 draggable orb grid. It has a BackdropTemplate window, a
UIPanelButton, a close button, an alpha pulse animation, a tooltip, a slash command, combat auto-hide, SavedVariables and
a Park-Miller RNG.

## Lua dialect: making Fengari behave like WoW's Lua 5.1

Fengari is Lua 5.3 with 32-bit integers, so `seed * 16807` would silently wrap. The emulator makes it behave like 5.1:

- Every addon chunk is lexed before loading. Integer literals become floats (`16807` becomes `16807.0`), line numbers are
  preserved, and 5.3-only syntax is a load error: `//`, `&`, `|`, `~`, `<<`, `>>`, `goto`, `::label::`.
- `LUA_COMPAT_FLOATSTRING` is on. The prelude makes `math.floor/ceil/abs/max/min/random`, `tonumber`, `select('#')`,
  `string.len/byte`, `time` and `table.getn` return floats. JS pushes every number as a float.
- 5.1 conversions where an integer is expected (`("x"):rep(2.5)`, `s:sub(1.5)`, `select(1.5, ...)`, `table.concat`,
  `unpack`) truncate. `table.insert` and `table.remove` use 5.1 semantics, so an out-of-range position is not an
  error. `string.format("%s", nil/true/{})` raises an error as in 5.1. `%x`, `%X` and `%o` work up to 2^32.
- `tostring` and `print` use C `%.14g`, so `1e+15` prints as in the client. `string.format` uses C-style `%g`/`%e`.
  `%d` truncates non-integral values, and out-of-range values give `-2147483648`, as the client's MSVC conversion does.
- 5.3-only library pieces are removed: `table.unpack/pack/move`, `math.type`, `utf8`, `os`, `io`, `require`, `load`,
  `rawlen`. WoW extras are added: `unpack`, `table.getn`, `loadstring`, `math.mod`, `strsplit`, `strjoin`, `strtrim`,
  `tinsert`, `tremove`, `wipe`, `format`, `floor`, `ceil`, `abs`, `min`, `max`, `random`, `date`, `time`, `bit.*`, `string.trim/split/join`.
- The oracle test proves the Park-Miller and LCG sequences, `%`, `tostring` and `format` match real 5.1.

## Supported API

**Frame types:** Frame, Button, CheckButton, StatusBar, Slider, EditBox (minimal), Cooldown, ScrollFrame, GameTooltip,
PlayerModel, Model, DressUpModel, CinematicModel and ModelScene. Models draw a labelled placeholder with the display ID and
animation. Unknown model methods are no-ops with a one-time warning. Other types warn once and become a plain Frame.

**Templates:**

- BackdropTemplate (`SetBackdrop`, `SetBackdropColor`, `SetBackdropBorderColor`, `backdropInfo` + `ApplyBackdrop`)
- TooltipBackdropTemplate
- UIPanelButtonTemplate
- UIPanelCloseButton and its NoScripts and DefaultAnchors variants
- UICheckButtonTemplate
- OptionsSliderTemplate, MinimalSliderTemplate
- InputBoxTemplate, SearchBoxTemplate
- UIPanelScrollFrameTemplate, ScrollFrameTemplate (wheel only, no bar)
- BasicFrameTemplate(WithInset), PortraitFrameTemplate, ButtonFrameTemplate, DefaultPanelTemplate (`TitleText`, `CloseButton`, `SetTitle`)
- InsetFrameTemplate

Unknown templates warn once and are ignored. XML is not loaded.

Calling `SetBackdrop` on a frame without BackdropTemplate fails as in the modern client.

**Region API:**

- Anchors: `SetPoint` (all forms, relativeTo by object, name or nil = parent), `SetAllPoints`, `ClearAllPoints`,
  `ClearPoint`, `GetPoint(i)`, `GetNumPoints`, `AdjustPointsOffset`.
- Size and geometry: `SetSize/Width/Height`, `GetWidth/Height/Size` (derived from anchors when two edges are set),
  `GetLeft/Right/Top/Bottom/Center/Rect/ScaledRect` in the region's own scale, `IsRectValid`.
- Scale: `SetScale`, `GetScale`, `GetEffectiveScale`, `SetIgnoreParentScale`.
- Alpha: `SetAlpha`, `GetAlpha`, `GetEffectiveAlpha`, `SetIgnoreParentAlpha`.
- Visibility: `Show`, `Hide`, `SetShown`, `IsShown`, `IsVisible`, with OnShow/OnHide propagating to shown children.
- Other: `IsMouseOver(t, b, l, r)`, `SetParent`, `GetParent`, `GetName`, `GetObjectType`, `IsObjectType`,
  `CreateAnimationGroup`.
- Named frames, textures and font strings, including `$parent` names, become globals as in the client.
- Anchoring errors: anchoring to itself and dependency loops raise the client's errors.

**Frame API:**

- Regions: `CreateTexture`, `CreateFontString`, `CreateMaskTexture`, `GetChildren`, `GetRegions`.
- Strata and level: `Set/GetFrameStrata`, `Set/GetFrameLevel` (children follow their parent), `Raise`, `Lower`, `SetToplevel`.
- Mouse: `EnableMouse` (Buttons, EditBoxes and Sliders are enabled by default), `EnableMouseWheel`, `SetHitRectInsets`.
- Keyboard: `EnableKeyboard`, `SetPropagateKeyboardInput`.
- Events: `RegisterEvent`, `RegisterUnitEvent`, `UnregisterEvent`, `UnregisterAllEvents`.
- Moving and sizing: `SetMovable`, `StartMoving`, `StartSizing`, `StopMovingOrSizing`, `SetResizable`, `SetResizeBounds`,
  `SetUserPlaced`, `SetClampedToScreen`, `SetClampRectInsets`, `RegisterForDrag`.
- Other: `SetID`, `SetAttribute`, `SetClipsChildren`.
- Scripts: `SetScript`, `GetScript` and `HookScript` reject unknown script names like the client. Supported scripts:
  OnUpdate, OnShow, OnHide, OnEvent, OnMouseDown, OnMouseUp, OnEnter, OnLeave, OnClick, PreClick, PostClick, OnDragStart,
  OnDragStop, OnReceiveDrag, OnSizeChanged, OnKeyDown, OnKeyUp, OnChar, OnMouseWheel, OnValueChanged, OnEnable,
  OnDisable, OnCooldownDone, the EditBox scripts and the animation scripts.

**Button API:**

- Text: `SetText` and `SetFormattedText`, `GetFontString`, and the normal, highlight and disabled font objects.
- State textures: normal, pushed, highlight and disabled (as textures, paths or atlases), swapped by state.
- Clicks: `RegisterForClicks` (`AnyUp`, `LeftButtonDown`, ...), `Click`, `Enable`, `Disable`, `SetButtonState`, `LockHighlight`.
- CheckButton: `SetChecked` (toggled before OnClick).

**Texture:**

- `SetTexture`: a path or file ID. The removed `(r, g, b)` form raises an error.
- `SetColorTexture`, `SetAtlas`.
- `SetTexCoord`: 4 or 8 arguments. The 8-argument form uses the bounding box, plus flips.
- `SetVertexColor`, `SetDesaturated`, `SetDesaturation`.
- `SetBlendMode`: ADD uses `plus-lighter`, MOD uses `multiply`.
- `SetRotation`, `SetGradient` with color objects.
- Masks: `AddMaskTexture` / `SetMask`. Paths containing TempPortraitAlphaMask or CircleMask become a circle.
- Draw layers BACKGROUND, BORDER, ARTWORK, OVERLAY and HIGHLIGHT with sublevels -8..7.
- HIGHLIGHT draws only while the frame has mouse focus and is not a disabled button.

**FontString and Font:**

- `SetText`: errors with "Font not set" like the client when no font is set. `SetFormattedText`, `SetFont`, `SetFontObject`.
- Style: `SetTextColor`, `SetJustifyH/V`, `SetWordWrap`, `SetMaxLines`, `SetSpacing`, `SetShadowOffset/Color`, `SetTextScale`.
- Measuring: `GetStringWidth`, `GetStringHeight`, `GetNumLines`, `IsTruncated`.
- Markup: `|cAARRGGBB...|r`, `|T path:h:w|t`, `|A atlas|a`, `|n`, `||` and hyperlinks.
- The client's 427 global font objects (GameFont*, NumberFont*, SystemFont_*, GameTooltipText, Fancy*, Game<N>Font
  and so on) with the file, height, flags, colour, shadow and justification from the client's XML (see "Text
  metrics"), plus `CreateFont`.

**Animations:** AnimationGroup and these animation types:

- Alpha
- Scale (`SetScaleFrom/To`, `SetOrigin`)
- Translation (`SetOffset`)
- Rotation (`SetDegrees`, `SetOrigin`)
- FlipBook, VertexColor and TextureCoordTranslation

Supported controls:

- Durations and delays: `SetDuration`, `SetStartDelay`, `SetEndDelay`, `SetOrder`.
- Easing and targets: `SetSmoothing` (IN, OUT, IN_OUT), `SetTarget`, `SetChildKey`.
- Playback: `Play`, `Stop`, `Pause`, `Restart`, `Finish`, `IsPlaying`, `SetLooping` (REPEAT, BOUNCE).
- Group-level `SetToFinalAlpha`.
- Scripts: OnPlay, OnFinished, OnLoop, OnStop and OnUpdate.

**Globals:**

- Root frames and chat: `UIParent`, `WorldFrame`, `Minimap`, `DEFAULT_CHAT_FRAME`/`ChatFrame1`, `UIErrorsFrame`.
- Tooltips: `GameTooltip` (SetOwner with every `ANCHOR_*`, SetText, AddLine, AddDoubleLine, ClearLines, NumLines;
  `<Name>TextLeftN` regions), `ItemRefTooltip`.
- Frames and screen: `CreateFrame`, `CreateFont`, `GetScreenWidth/Height`, `GetPhysicalScreenSize`.
- Cursor and keys: `GetCursorPosition`, `GetScaledCursorPosition`, `IsMouseButtonDown`, `GetMouseFoci`,
  `IsShift/Control/Alt/ModifierKeyDown`.
- Time: `GetTime` (driven by the emulated clock), `GetTimePreciseSec`, `debugprofilestart/stop`, `GetServerTime` (the real clock, or the
  pinned one), `C_DateAndTime.GetSecondsUntilWeeklyReset/DailyReset` (a fixed grid: daily 15:00 UTC, weekly Tuesday 15:00 UTC),
  `C_Timer.After/NewTimer/NewTicker` (handles with `Cancel` and `IsCancelled`), `RunNextFrame`.
- Combat: `InCombatLockdown`, `UnitAffectingCombat`.
- Addon messages: `C_ChatInfo.RegisterAddonMessagePrefix` (result codes as the client's enum: 0 registered, 1 duplicate, 2 an
  empty or over-16-character prefix), `IsAddonMessagePrefixRegistered`, `SendAddonMessage` (0 success; 1 unregistered prefix;
  2 empty or over 255 bytes; 4 unknown chat type; 5 PARTY/RAID with no group; 6 a whisper without a target; 10 GUILD when the
  world was created with `inGuild: false`; 11 while `world.chatLockdown` is set; 12 a whisper to nobody linked; 3 past a burst
  of 10 sends, refilled one per second), `InChatMessagingLockdown`. Worlds joined with `world.link(other)` are guildmates: a
  GUILD send reaches every peer and echoes back to the sender, a WHISPER reaches the peer whose first name matches, each as
  `CHAT_MSG_ADDON(prefix, text, channel, sender, target, 0, 0, "", 0)` on the receiver's next frame, and only for a prefix
  that session registered. `world.receiveAddonMessage(prefix, text, channel, sender)` injects a raw message with no checks.
  `createWorld({ playerName, realmName, inGuild })` names the player (`UnitName`, `UnitFullName`, `GetRealmName`, `IsInGuild`).
  The throttle numbers and the echo are modelling choices, not client facts (docs/CLIENT_CHECKS.md).
- Sound: `PlaySound`, `PlaySoundFile`, `StopSound`, `SOUNDKIT`.
- UI glue: `UISpecialFrames`, `SlashCmdList`/`SLASH_*`, `CloseSpecialWindows`, `StaticPopupDialogs`/`StaticPopup_Show`.
- Addon info: `C_AddOns` (`GetAddOnMetadata` from the TOC, `IsAddOnLoaded`, ...), `GetAddOnMetadata`,
  `GetBuildInfo` (`"1.60.1", "70959", "Nov 2026", 16001`).
- Settings stubs: `Settings.RegisterCanvasLayoutCategory/RegisterAddOnCategory/OpenToCategory`.
- CVars: `C_CVar`, `GetCVar`, `SetCVar`.
- Mixins and pools: `Mixin`, `CreateFromMixins`, `CreateAndInitFromMixin`, `CreateFramePool`, `CreateTexturePool`,
  `CreateFontStringPool`, `CreateObjectPool`.
- Colors: `CreateColor`, `ColorMixin`, `WrapTextInColorCode`, `*_FONT_COLOR`, `ITEM_QUALITY_COLORS`.
- Utilities: `Clamp`, `Lerp`, `Round`, `Saturate`, `tContains`, `tInvert`, `tIndexOf`, `CopyTable`, `MergeTable`.
- Secure-call and error helpers: `hooksecurefunc`, `securecall`, `issecretvalue` (always false), `geterrorhandler`.
- Debugging: `DevTools_Dump` (`/dump`).
- Event helpers: `EventUtil.ContinueOnAddOnLoaded`.
- Tooltip helpers: `GameTooltip_SetDefaultAnchor` and the `GameTooltip_Add*` helpers.
- Player info: `UnitName`, `UnitClass`, `UnitLevel` and `UnitGUID` describe `world.player` (a level 60 "Peon" by default), `IsInInstance`
  follows `world.instance`, plus `GetLocale` and `GetRealmName`.
- Client strings: `COMBATLOG_XPGAIN_FIRSTPERSON` (and `_UNNAMED`, `_EXHAUSTION1`), `ERR_ZONE_EXPLORED`, `ERR_ZONE_EXPLORED_XP` (enUS).
- Events: `ADDON_LOADED(addon)` fires after the files run and SavedVariables are assigned. `PLAYER_LOGIN` follows, then
  `PLAYER_ENTERING_WORLD(isInitialLogin, isReloadingUi)`. `PLAYER_LOGOUT` fires on reload and when the page unloads.
  `GLOBAL_MOUSE_DOWN(button)` and `GLOBAL_MOUSE_UP(button)` fire on every press and release, before the frame under the cursor gets
  its OnMouseDown or OnMouseUp. The client's order is unverified, so code should not depend on it.

**Missing APIs:** a call to an API the emulator lacks fails at the call site with Lua's own message, plus a note naming the
missing global or method. For example: `attempt to call a nil value (global 'GetSpellTexture') [emulator: global ... is not
defined here...]`. Nil reads of API-like globals are listed in Warnings and in `getMissingGlobals()`. Reads never throw, so
`X = X or {}` and `if C_Foo then` keep working.

## Art

Texture paths are lowercased, given forward slashes and stripped of the extension. They are then looked up in
`tools/emulator/client-art/<path>.png`, which the extraction tools fill.

- File IDs resolve through `client-art/fileid/<id>.png` or a `client-art/fileids.json` map (`{ "123456": "interface/icons/x" }`).
- Atlases resolve through `client-art/atlas/<name lowercased>.png`.
- Addon media (`Interface\AddOns\PuzzlesPeons\Media\x.tga`) resolves to `PuzzlesPeons/Media/x.png` when a PNG twin exists.
- Solid textures (`WHITE8x8`, `ChatFrameBackground`) need no file.

Missing files draw a magenta checkerboard labelled with the file name. Missing atlases draw a colored box labelled with the
atlas name. Both are listed under Warnings.

## Text metrics

When the client's fonts have been extracted, text is measured and drawn with them, so you can judge whether text fits
without the client.

### Fonts and font objects

`python -I tools/extract/export_fonts.py` reads the fonts read-only from the install's CASC storage. It writes them to
`tools/emulator/client-art/fonts/` (gitignored), with a `fonts.json` manifest. The client's `_forever_/Fonts/*.slug`
files are a compiled glyph cache, not fonts. Blizzard fonts get `<FileDataID>.slug` and `.slugo` (outlined), and fonts
that addons load from their own folders get `override_<hash>.slugo`.

| Font file | FileDataID | Emulator family | Used by |
|---|---|---|---|
| `Fonts\FRIZQT__.TTF` | 615960 | `friz` | GameFont*, SystemFont_*, GameTooltip*, the addon's `SetFont` calls |
| `Fonts\ARIALN.TTF` | 615958 | `narrow` | NumberFont*, ChatFont* |
| `Fonts\MORPHEUS.TTF` | 615962 | `morpheus` | Fancy*, QuestTitleFont, the quest fonts |
| `Fonts\SKURRI.TTF` | 615961 | `skurri` | CombatTextFont and other damage-text fonts |

`FRIZQT___CYR.ttf` and `NIM_____.ttf` are exported as well, but nothing measures with them yet. A font path the emulator
does not know is measured as `friz`.

The global font objects are generated from Blizzard's `Blizzard_Fonts_Shared` XML. The generator follows the TOC's load
order for the in-game client and takes the roman member of each FontFamily. Its output, `src/core/fontdefs.generated.js`,
is checked in, so the UI source is not needed at run time. To regenerate it (the defaults read
`../bispector/_scratch/extract/interface/`):

```sh
node tools/emulator/scripts/gen-fontdefs.mjs [<ui-source dir>] [<globalcolors.json>]
```

No name is defined twice in that XML. The hand-written list in `fonts.js` now only covers names the XML lacks. The font
objects the addon uses:

| Font object | File | Height | Flags | Shadow | Colour |
|---|---|---|---|---|---|
| GameFontNormal | FRIZQT__ | 12 | | 1,-1 black | NORMAL_FONT_COLOR (1, 0.82, 0) |
| GameFontHighlight | FRIZQT__ | 12 | | 1,-1 black | white |
| GameFontDisable | FRIZQT__ | 12 | | 1,-1 black | grey 0.5 |
| GameFontNormalSmall | FRIZQT__ | 10 | | 1,-1 black | NORMAL_FONT_COLOR |
| GameFontHighlightSmall | FRIZQT__ | 10 | | 1,-1 black | white |
| GameFontDisableSmall | FRIZQT__ | 10 | | 1,-1 black | DISABLED_FONT_COLOR (grey 0.5) |
| GameFontNormalLarge | FRIZQT__ | 16 | | 1,-1 black | 1, 0.82, 0 |
| GameFontHighlightLarge | FRIZQT__ | 16 | | 1,-1 black | white |
| GameFontNormalHuge | FRIZQT__ | 20 | | 1,-1 black | 1, 0.82, 0 |
| NumberFontNormal | ARIALN | 14 | OUTLINE | none | white |

### How width is computed

`src/core/ttf.js` reads each TTF's `cmap`, `hmtx` and pair kerning (the `kern` table, or GPOS PairPos).
`src/core/fontmetrics.js` turns them into a single `measureText(str, height, family)`:

```
width = sum over characters of (advance + kerning with the previous character, if on) / unitsPerEm * height
```

Headless runs (`createWorld`) and the page use the same tables. `build.mjs` embeds the fonts (base64, about 470 KB) and
their tables in `dist/fonts.js`. Browsers block fonts loaded from `file://` URLs as cross-origin, so the page registers
them with `FontFace` as "WoW friz", "WoW narrow" and so on. The renderer draws the line breaks the core computed, not the
browser's own wrapping, so a screenshot wraps exactly where a headless check measured. In headless Edge, canvas
`measureText` with the loaded face matches the tables to three decimals. CSS kerning and ligatures are off to match.

Wrapping breaks at spaces. Line height is the font height plus `SetSpacing`.

### Not verified against the client

- The font's height (the XML `height` or the `SetFont` size) is taken as its em size.
- Kerning is off by default. The fonts carry kern tables (FRIZQT__ has about 1000 pairs, all negative), so leaving them
  out measures slightly wide, the safe side for "does it fit". Kerning makes strings 0 to 4% narrower. Turn it on with
  `PP_EMU_KERNING=1`, `createWorld({ kerning: true })` or `?kerning=1` on the page.
- Line height equals the font height. The font's own ascender plus descender is 1.215 em for FRIZQT__.
- Outlines add no width.
- Truncation is drawn as a CSS ellipsis.

Two lines in the client settle all of these. The emulator's output is in the comment:

```
/run F=F or UIParent:CreateFontString(nil,nil,"GameFontNormal")F:SetPoint("CENTER")F:SetText("AVATAR Ty To Wa 1234567890")print(F:GetStringWidth(),F:GetLineHeight())
/run F:SetWidth(60)F:SetText("Hello World again")print(F:GetStringHeight(),F:GetNumLines())F:Hide()
-- emulator, no kerning: 184.632 12, then 36 3. With kerning: 176.94 12, then 36 3.
```

If the client prints about 176.9, it kerns. If it prints another width, the em scale differs: multiply `EM_PER_HEIGHT`
in `fontmetrics.js` by the client's width divided by 184.632. If the height for 3 lines is not 36, a third of it is the
line height.

### Fallback

Without extracted fonts, text is measured with the old per-character table and Node prints a warning once. The page then
measures and draws with fallback CSS fonts on a canvas. `PP_EMU_FONTS=approx`, `createWorld({ fonts: 'approx' })` and
`?fonts=approx` force the same thing. The font tests skip when the fonts are absent.

### Text-fit sweep

```sh
node tools/qa/textfit.mjs [scenario ...] [--tight=5] [--kerning] [--approx] [--json=path]
```

This runs `tools/qa/scenarios.mjs` with an audit hooked into every emulated client: `createWorld` calls
`globalThis.__EMU_ON_WORLD` when it is set. The audit runs after an emulated frame, at most every 100 ms of game time and
only when layout or text changed. It checks every visible FontString (`src/core/textfit.js`) and reports:

- **width**: a line that does not wrap (or has no space to break at) is wider than its box, so the client cuts it off.
- **height**: the wrapped lines are taller than the box, or there are more of them than `SetMaxLines` allows.
- **word**: a single word is wider than its wrapping box.
- **outside**: the drawn text goes past its parent frame. This covers auto-sized strings, button labels and boxes wider
  than their panel. Parents narrower than 24 units count as anchors and are skipped. Some of these are by design, so
  review them by hand.
- **tight**: the string fits now but would not if every glyph were `--tight` percent wider (default 5). The axis says
  what would happen: `width` (cut off), `height` (one more line than the box holds), or `parent` (past the parent's
  edge). Auto-sized boxes grow with the text. Tooltip lines are skipped, because a tooltip sizes itself to its lines.

A cut-off finding is marked **marginal** when it would fit with glyphs `--tight` percent narrower. Its verdict depends
on the calibration (kerning, em scale), so check those in the client first.

Each finding names the screen (`PP_NS.UI.current`) and the key path (for example `team.leaderLine` or
`results.camp.levels`). It also gives the font, the space needed against the space available, the box size and the
scenarios that reached it. The report goes to stdout and to `_scratch/textfit/report.json`. The exit status is 1 if
anything is cut off. The sweep covers only the screens and states the scenarios reach.

## Known fidelity gaps

These are emulator choices, not verified client facts. Check anything that matters in the client.

- **Lua:**
  - `..` concatenation of floats of 1e15 or more prints every digit; only `tostring`, `print` and `format` use `%.14g`.
  - Library functions the prelude does not wrap (`string.gsub` repl counts, `math.fmod`, ...) still raise an error
    for non-integral floats where 5.1 would truncate.
  - `pairs` order differs from the client.
  - `xpcall` accepts extra arguments.
  - Errors carry the same `file:line:` prefix, but tracebacks are Fengari's.
- **No XML, no secure or protected frames.** Combat lockdown is only a flag. Taint and secure templates do nothing.
  `RegisterEvent` does not check event names.
- **Text metrics:** see "Text metrics: not verified against the client". Without extracted fonts, widths come from an
  approximate table.
- **Drawing:**
  - Backdrop edges are CSS borders, not the 8-piece edge files.
  - `SetTexCoord` with 8 arguments uses the bounding box, so it cannot rotate.
  - Masks only handle circles and rectangles.
  - Tiling only works for backdrops and `SetHorizTile`.
  - Template skins are CSS approximations.
- **Input semantics (chosen, not verified):**
  - Order:
    - On release the order is `OnMouseUp`, then `OnClick`. No `OnClick` fires after a drag started.
    - The drag threshold is 3 screen units.
    - OnShow/OnHide fire on the parent before its children.
  - Disabled buttons:
    - They swallow the mouse but run no click or mouse-down scripts.
    - They run no motion scripts unless `SetMotionScriptsWhileDisabled` is set.
  - Mouse enabling:
    - Plain Frames need `EnableMouse`. `SetScript` does not enable the mouse.
    - The HIGHLIGHT layer shows for any frame with mouse focus.
  - Moving: `StopMovingOrSizing` re-anchors to one point chosen by the screen third the frame's center is in, relative
    to the screen (`GetPoint` returns relativeTo `nil`).
  - Focus: Escape asks the keyboard frames first, then `CloseSpecialWindows`. Clicking empty space clears EditBox focus.
    An EditBox with autoFocus (the default) takes focus when shown.
- **Animations:**
  - Alpha animations replace the region's own alpha while they play.
  - An animation has no effect before its start delay.
  - Groups only advance while their owner is visible.
  - Effects are visual only (`GetLeft()` ignores them, as in the client).
- **Performance:** on the real battle screen (69 frames, 205 visible regions), a full re-layout and render takes about
  1 ms. One emulated frame plus a render takes about 1.2 ms in Chromium.
- **Models** are placeholders. **Sounds** are logged, never played. **Tooltips** wrap at about 200 units.
  **Scroll frames** have no scroll bar.
- `dist/` uses relative art URLs, so it must stay inside the repository. There is no other server dependency.

## Lua 5.1 strictness and old saves
- The emulator behaves like stock Lua 5.1 where Fengari (5.3) would be more forgiving: `\x`/`\z`/`\u{}` escapes are load errors,
  `string.rep` ignores a separator, `math.log`/`math.atan` ignore a second argument, `ipairs`/`pairs` use raw access, `__len`/`__pairs`
  metamethods are refused, and `xpcall` passes extra arguments as this client does. `test/lua/stdlib-probe.lua` is compared line by line
  with the repo's real Lua 5.1 (`test/lua51-oracle.test.mjs`, `test/lua51-strict.test.mjs`). The 200-local and 60-upvalue limits are
  enforced only by `luac5.1 -p` in `scripts/test.sh` (Fengari allows 255 upvalues).
- Old-save migration: `node tools/qa/oldsaves.mjs [v1 ...]` extracts each historical save version from git, plays it through its own UI
  to mid-run, and loads that SavedVariables text at HEAD (zero errors, identical state, the run resumes and finishes once).
