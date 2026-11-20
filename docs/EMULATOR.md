# WoW UI emulator (`tools/emulator/`)

The emulator runs the addon's real Lua files on [Fengari](https://fengari.io) (Lua 5.3 in JavaScript) against an emulated
subset of the WoW Forever client's UI API (12.x / Retail style). It renders frames to the DOM so you can see and drag the UI
in a browser, and it exposes the same world headlessly to Node for tests and agents.

It is for layout, flow, input logic and catching Lua errors early. It does not prove the addon behaves the same in the
client. Anything that depends on exact client behaviour belongs in `docs/CLIENT_CHECKS.md`.

## Quick start

```sh
cd tools/emulator && pnpm install && cd ../..        # once: fengari + esbuild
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
| UI scale, Screen | `UIParent` scale (0.64 is the client minimum) and the emulated resolution. Fires `UI_SCALE_CHANGED` and `DISPLAY_SIZE_CHANGED`. |
| Slash box | Runs slash commands (`/pp`, `/run`, `/dump`, `/reload`). Enter in the page focuses it. |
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
- `printErrors: true` logs Lua errors to stderr as they happen. `onLog(kind, payload)` receives error, warning, chat and sound events.

World methods:

- `fireEvent(name, ...args)`, `advance(ms)`, `step(seconds)`, `setCombat(bool)`, `setUIScale(s)`, `setScreenSize(w, h)`
- `mouseMove(x, y)`, `mouseDown(x, y, button)`, `mouseUp(x, y, button)`, `click(x, y, button)`, `mouseWheel(delta)`
  - Coordinates are in UIParent units. `GetCursorPosition()` returns them multiplied by `UIParent:GetEffectiveScale()`.
- `clickFrame(frameOrName)`, `hover(frameOrName)`, `centerOf(frameOrName)`, `uiRect(region)`
- `keyDown(key)` (`'Escape'`, `'ENTER'`, `'A'`, ...), `keyUp(key)`, `typeText(str)`, `setModifiers({ shift, ctrl, alt })`
- `runSlash(text)`, `reload()`, `logout()`, `saveVariables()`, `lua(code)`
- `getErrors()`, `clearErrors()`, `getWarnings()`, `getChat()`, `getSounds()`, `getMissingGlobals()`, `getMissingArt()`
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
- About 150 global font objects (GameFontNormal/Highlight/Disable in every size, NumberFont*, GameTooltipText,
  SystemFont_*, Fancy*, Game<N>Font), plus `CreateFont`.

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
- Time: `GetTime` (driven by the emulated clock), `GetTimePreciseSec`, `debugprofilestart/stop`, `GetServerTime`,
  `C_Timer.After/NewTimer/NewTicker` (handles with `Cancel` and `IsCancelled`), `RunNextFrame`.
- Combat: `InCombatLockdown`, `UnitAffectingCombat`.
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
- Player info: `UnitName`, `UnitClass`, `UnitLevel` and `UnitGUID` return a fixed "Peon", plus `GetLocale` and `GetRealmName`.
- Events: `ADDON_LOADED(addon)` fires after the files run and SavedVariables are assigned. `PLAYER_LOGIN` follows, then
  `PLAYER_ENTERING_WORLD(isInitialLogin, isReloadingUi)`. `PLAYER_LOGOUT` fires on reload and when the page unloads.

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
- **Text metrics:**
  - The browser measures with fallback fonts (Friz Quadrata if installed, else Palatino or Georgia; Arial Narrow for
    `ARIALN`). Headless measuring uses a per-character width table, so string widths differ slightly between the two
    and from the client.
  - Line height equals font size.
  - Truncation uses CSS ellipsis.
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
