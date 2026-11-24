// Global WoW API functions installed into the Lua state.
import { ApiError, multi, LuaFunction } from '../lua/vm.js';
import { Frame, GameTooltip } from './frames.js';
import { Region, ScriptObject } from './regions.js';
import { createFontObject } from './fonts.js';
import { formatFloat, formatUint, luaNumberToString } from './text.js';

export class TimerHandle extends ScriptObject {
  static luaType = 'TimerHandle';
  constructor(world, entry) { super(world, null); this.entry = entry; }
  Cancel() { this.entry.cancelled = true; }
  IsCancelled() { return !!this.entry.cancelled; }
  Invoke(...args) { this.world.invoke(this.entry.cb, args, 'C_Timer callback'); }
}

const BUILD = ['1.60.1', '70959', 'Nov 2026', 16001, '1.60.1', 16001];

// Client format strings (enUS, from the Forever client's GlobalStrings) that addons read to recognise chat
// and info lines. world.js formats its emulated events with the same strings.
export const GLOBAL_STRINGS = {
  COMBATLOG_XPGAIN_FIRSTPERSON: '%s dies, you gain %d experience.',
  COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED: 'You gain %d experience.',
  COMBATLOG_XPGAIN_EXHAUSTION1: '%s dies, you gain %d experience. (%s exp %s bonus)',
  ERR_ZONE_EXPLORED: 'Discovered: %s',
  ERR_ZONE_EXPLORED_XP: 'Discovered %s: %d experience gained',
};

export const SOUNDKIT = {
  IG_MAINMENU_OPEN: 850, IG_MAINMENU_CLOSE: 851, IG_MAINMENU_OPTION: 852, IG_MAINMENU_OPTION_CHECKBOX_ON: 856,
  IG_MAINMENU_OPTION_CHECKBOX_OFF: 857, IG_CHARACTER_INFO_OPEN: 839, IG_CHARACTER_INFO_CLOSE: 840, IG_CHARACTER_INFO_TAB: 841,
  IG_SPELLBOOK_OPEN: 829, IG_SPELLBOOK_CLOSE: 830, IG_QUEST_LOG_OPEN: 844, IG_QUEST_LOG_CLOSE: 845, U_CHAT_SCROLL_BUTTON: 1115,
  IG_PLAYER_INVITE: 880, LOOT_WINDOW_COIN_SOUND: 120, IG_QUEST_LIST_COMPLETE: 878, IG_ABILITY_PAGE_TURN: 836,
  UI_EPICLOOT_TOAST: 31578, LEVELUPSOUND: 888, READY_CHECK: 8960, RAID_WARNING: 8959, ALARM_CLOCK_WARNING_3: 12889,
  IG_BACKPACK_OPEN: 862, IG_BACKPACK_CLOSE: 863, PUT_DOWN_SMALL_CHAIN: 1212, MONEY_FRAME_OPEN: 891, MONEY_FRAME_CLOSE: 892,
  UI_GARRISON_COMMAND_TABLE_SELECT_FOLLOWER: 44293, UI_70_ARTIFACT_FORGE_TRAIT_GOLD_TRAIT: 83681,
};

export function installApi(world) {
  const vm = world.vm;
  const G = (name, fn) => vm.setGlobal(name, fn);
  const NS = (name, fns) => vm.setGlobal(name, fns);
  const startReal = typeof performance !== 'undefined' ? () => performance.now() : () => Date.now();

  // ---- frames & fonts
  G('CreateFrame', (type, name, parent, template, id) => world.createFrame(type, name, parent, template, id));
  G('CreateFont', (name) => createFontObject(world, name));
  G('GetFonts', () => [...world.fonts.keys()]);

  // ---- time
  G('GetTime', () => world.time);
  G('GetTimePreciseSec', () => world.time);
  G('GetServerTime', () => world.serverTime());
  NS('C_DateAndTime', {
    GetSecondsUntilWeeklyReset: () => world.secondsUntilReset('week'),
    GetSecondsUntilDailyReset: () => world.secondsUntilReset('day'),
  });
  G('GetGameTime', () => { const d = new Date(); return multi(d.getHours(), d.getMinutes()); });
  G('GetFramerate', () => 1000 / world.frameMs);
  let profileStart = startReal();
  G('debugprofilestart', () => { profileStart = startReal(); });
  G('debugprofilestop', () => startReal() - profileStart);
  G('GetTickTime', () => world.frameMs / 1000);

  // ---- cursor / input
  G('GetCursorPosition', () => multi(world.cursor.x, world.cursor.y));
  G('GetScaledCursorPosition', () => { const [x, y] = world.toUI(world.cursor.x, world.cursor.y); return multi(x, y); });
  G('IsMouseButtonDown', (b) => {
    if (b === undefined) return world.buttonsDown.size > 0;
    const map = { 1: 'LeftButton', 2: 'RightButton', 3: 'MiddleButton', 4: 'Button4', 5: 'Button5' };
    return world.buttonsDown.has(map[b] || b);
  });
  G('GetMouseFoci', () => (world.mouseFocus ? [world.mouseFocus] : []));
  G('GetMouseButtonClicked', () => undefined);
  G('IsShiftKeyDown', () => world.modifiers.shift);
  G('IsLeftShiftKeyDown', () => world.modifiers.shift);
  G('IsRightShiftKeyDown', () => false);
  G('IsControlKeyDown', () => world.modifiers.ctrl);
  G('IsLeftControlKeyDown', () => world.modifiers.ctrl);
  G('IsRightControlKeyDown', () => false);
  G('IsAltKeyDown', () => world.modifiers.alt);
  G('IsLeftAltKeyDown', () => world.modifiers.alt);
  G('IsRightAltKeyDown', () => false);
  G('IsMetaKeyDown', () => world.modifiers.meta);
  G('IsModifierKeyDown', () => world.modifiers.shift || world.modifiers.ctrl || world.modifiers.alt);
  G('IsModifiedClick', () => false);
  G('GetCurrentKeyBoardFocus', () => world.focusedEditBox || undefined);
  G('CursorHasItem', () => false);
  G('ClearCursor', () => {});
  G('SetCursor', () => true);
  G('ResetCursor', () => {});

  // ---- screen
  G('GetScreenWidth', () => world.UIParent.GetWidth());
  G('GetScreenHeight', () => world.UIParent.GetHeight());
  G('GetPhysicalScreenSize', () => multi(world.screen.width, world.screen.height));
  G('GetScreenDPIScale', () => 1);
  G('GetUIScale', () => world.uiScale);

  // ---- combat / unit
  G('InCombatLockdown', () => world.combat);
  G('UnitAffectingCombat', (unit) => (unit === 'player' ? !!world.playerInCombat : false));
  G('UnitName', (unit) => (unit === 'player' ? multi(world.playerName, undefined) : undefined));
  G('UnitFullName', (unit) => (unit === 'player' ? multi(world.playerName, world.realmName) : undefined));
  G('UnitClass', (unit) => (unit === 'player' ? multi('Warrior', 'WARRIOR', 1) : undefined));
  G('UnitRace', (unit) => (unit === 'player' ? multi('Orc', 'Orc', 2) : undefined));
  G('UnitLevel', (unit) => (unit === 'player' ? world.player.level : (world.units[unit] ? world.units[unit].level : 0)));
  G('UnitGUID', (unit) => (unit === 'player' ? world.player.guid : undefined));
  G('UnitExists', (unit) => unit === 'player' || !!world.units[unit]);
  G('UnitIsDeadOrGhost', () => false);
  G('UnitFactionGroup', (unit) => (unit === 'player' ? multi('Horde', 'Horde') : undefined));
  G('UnitHealth', () => 100);
  G('UnitHealthMax', () => 100);
  G('GetRealmName', () => world.realmName);
  G('GetNormalizedRealmName', () => world.realmName.replace(/[\s-]/g, ''));
  G('RegionalUniqueNamesEnabled', () => world.regionalNames);
  NS('Constants', { CharacterNameSeparatorConsts: { CHARACTERNAME_SURNAME_SEPARATOR: '-' } });
  G('IsInGuild', () => world.inGuild);

  NS('C_FriendList', {
    GetNumFriends: () => world.wowFriends.length,
    GetFriendInfoByIndex: (index) => world.wowFriends[index - 1],
    ShowFriends: () => {},
  });
  NS('Menu', { ModifyMenu: (tag, callback) => { world.menuModifiers.set(tag, callback); } });
  NS('UnitPopupSharedUtil', { GetFullPlayerName: (context) => context.fullName || context.name });

  // ---- addon messages (world.js: link(), sendAddonMessage(), receiveAddonMessage())
  NS('C_ChatInfo', {
    RegisterAddonMessagePrefix: (prefix) => {
      if (prefix === undefined || prefix === null) throw new ApiError('C_ChatInfo.RegisterAddonMessagePrefix(): Usage: RegisterAddonMessagePrefix("prefix")');
      return world.registerAddonPrefix(String(prefix));
    },
    IsAddonMessagePrefixRegistered: (prefix) => world.addonPrefixes.has(String(prefix)),
    SendAddonMessage: (prefix, message, chatType, target) => {
      if (prefix === undefined || prefix === null || message === undefined || message === null) {
        throw new ApiError('C_ChatInfo.SendAddonMessage(): Usage: SendAddonMessage("prefix", "message"[, "chatType"[, "target"]])');
      }
      return world.sendAddonMessage(String(prefix), typeof message === 'string' ? message : String(message), chatType, target);
    },
    InChatMessagingLockdown: () => !!world.chatLockdown,
  });
  G('GetLocale', () => 'enUS');
  G('GetBuildInfo', () => multi(...BUILD));
  G('IsLoggedIn', () => world.loggedIn);
  G('IsInInstance', () => multi(!!world.instance, world.instance || 'none'));
  G('IsInGroup', () => false);
  G('IsInRaid', () => false);

  // ---- sound
  let soundHandle = 1;
  G('PlaySound', (id, channel) => {
    if (id === undefined || id === null) throw new ApiError('PlaySound(): soundKitID must be a number (did you mean a SOUNDKIT constant that does not exist?)');
    const h = soundHandle++;
    world.addSound({ kind: 'PlaySound', id, channel: channel || 'SFX', handle: h });
    return multi(true, h);
  });
  G('PlaySoundFile', (file, channel) => {
    if (file === undefined || file === null) throw new ApiError('PlaySoundFile(): file must be a path or file ID');
    const h = soundHandle++;
    world.addSound({ kind: 'PlaySoundFile', id: file, channel: channel || 'SFX', handle: h });
    return multi(true, h);
  });
  G('PlayMusic', (file) => { world.addSound({ kind: 'PlayMusic', id: file }); });
  G('StopMusic', () => { world.addSound({ kind: 'StopMusic' }); });
  G('StopSound', (handle, fade) => { world.addSound({ kind: 'StopSound', id: handle, fade }); });
  vm.setGlobal('SOUNDKIT', SOUNDKIT);

  // ---- timers
  const timerHandle = (entry) => {
    const h = new TimerHandle(world, entry);
    entry.handle = h;
    return h;
  };
  NS('C_Timer', {
    After: (seconds, cb) => { world.addTimer(seconds, cb); },
    NewTimer: (seconds, cb) => timerHandle(world.addTimer(seconds, cb)),
    NewTicker: (seconds, cb, iterations) => timerHandle(world.addTimer(seconds, cb, { ticker: true, iterations: iterations === undefined ? null : iterations })),
  });
  G('RunNextFrame', (cb) => { world.addTimer(0, cb); });

  // ---- addons / metadata
  const meta = world.toc.meta;
  const isSelf = (n) => n === 1 || (typeof n === 'string' && n.toLowerCase() === world.addonName.toLowerCase());
  const getMeta = (name, field) => {
    if (!isSelf(name)) return undefined;
    const k = Object.keys(meta).find((key) => key.toLowerCase() === String(field).toLowerCase());
    return k ? meta[k] : undefined;
  };
  const addonInfo = (n) => (isSelf(n) ? multi(world.addonName, meta.Title || world.addonName, meta.Notes || '', true, undefined, 'INSECURE', false) : undefined);
  NS('C_AddOns', {
    GetAddOnMetadata: getMeta,
    IsAddOnLoaded: (n) => (isSelf(n) ? multi(!!world.addonLoaded, !!world.addonLoaded) : multi(false, false)),
    GetNumAddOns: () => 1,
    GetAddOnInfo: addonInfo,
    LoadAddOn: (n) => (isSelf(n) ? true : multi(false, 'MISSING')),
    EnableAddOn: () => {},
    DisableAddOn: () => {},
    GetAddOnEnableState: (n) => (isSelf(n) ? 2 : 0),
    IsAddOnLoadOnDemand: () => false,
    DoesAddOnExist: (n) => isSelf(n),
  });
  G('GetAddOnMetadata', getMeta);
  G('IsAddOnLoaded', (n) => (isSelf(n) ? multi(!!world.addonLoaded, !!world.addonLoaded) : multi(false, false)));

  // ---- cvars
  const cvars = { uiScale: String(world.uiScale), useUiScale: '1', scriptErrors: '1', Sound_EnableSFX: '1' };
  const getCVar = (k) => (cvars[k] !== undefined ? cvars[k] : undefined);
  G('GetCVar', getCVar);
  G('SetCVar', (k, v) => { cvars[k] = String(v); return true; });
  G('GetCVarBool', (k) => cvars[k] === '1');
  NS('C_CVar', { GetCVar: getCVar, SetCVar: (k, v) => { cvars[k] = String(v); return true; }, GetCVarBool: (k) => cvars[k] === '1', GetCVarDefault: () => undefined });

  // ---- settings (stubs)
  let catId = 1;
  const category = (frame, name) => {
    const id = catId++;
    return { ID: id, name, frame, GetID: () => id, GetName: () => name };
  };
  NS('Settings', {
    RegisterCanvasLayoutCategory: (frame, name) => category(frame, name),
    RegisterCanvasLayoutSubcategory: (parent, frame, name) => category(frame, name),
    RegisterVerticalLayoutCategory: (name) => category(null, name),
    RegisterVerticalLayoutSubcategory: (parent, name) => category(null, name),
    RegisterAddOnCategory: () => {},
    OpenToCategory: (id) => { world.addChat(`(Settings.OpenToCategory(${id}): the client would open the AddOns settings panel)`, [0.6, 0.6, 0.6]); },
    RegisterAddOnSetting: () => ({}),
    RegisterProxySetting: () => ({}),
    CreateCheckbox: () => ({}),
    CreateSlider: () => ({}),
    CreateDropdown: () => ({}),
    GetCategory: () => undefined,
  });

  // ---- UI panels
  G('ShowUIPanel', (f) => { if (f instanceof Frame) f.Show(); });
  G('HideUIPanel', (f) => { if (f instanceof Frame) f.Hide(); });
  G('ToggleFrame', (f) => { if (f instanceof Frame) { if (f.shown) f.Hide(); else f.Show(); } });
  G('ReloadUI', () => { world.pendingReload = true; });
  NS('C_UI', { Reload: () => { world.pendingReload = true; } });

  // ---- textures/atlases
  NS('C_Texture', { GetAtlasInfo: (name) => world.atlasInfo(name) || undefined });
  G('GetAtlasInfo', (name) => world.atlasInfo(name) || undefined);

  // ---- chat-ish frames (simple objects with AddMessage)
  const chatFrame = world.createFrame('Frame', 'DEFAULT_CHAT_FRAME', world.UIParent);
  chatFrame.shown = false;
  world.mixinFunctions(chatFrame, { AddMessage: (self, text, r, g, b) => world.addChat(text, r !== undefined ? [r, g, b] : null) });
  vm.setGlobal('ChatFrame1', chatFrame);
  const errorsFrame = world.createFrame('Frame', 'UIErrorsFrame', world.UIParent);
  errorsFrame.shown = false;
  world.mixinFunctions(errorsFrame, { AddMessage: (self, text) => world.addChat(`[UIErrorsFrame] ${text}`, [1, 0.1, 0.1]), AddExternalErrorMessage: (self, text) => world.addChat(`[UIErrorsFrame] ${text}`, [1, 0.1, 0.1]) });
  const minimap = world.createFrame('Frame', 'Minimap', world.UIParent);
  minimap.SetSize(140, 140); minimap.SetPoint('TOPRIGHT', world.UIParent, 'TOPRIGHT', -20, -20);
  minimap.skin = 'minimap';
  world.createFrame('GameTooltip', 'GameTooltip', world.UIParent);
  world.createFrame('GameTooltip', 'ItemRefTooltip', world.UIParent);

  // ---- helpers handed to the prelude (not globals)
  const bitop = (fn) => (...a) => fn(...a.map((v) => (Number(v) >>> 0))) >>> 0;
  return {
    chat: (s) => world.addChat(s),
    numstr: (v) => luaNumberToString(v),
    fmtuint: (flags, width, prec, conv, v) => formatUint(v, conv, prec, flags, width),
    fmtfloat: (flags, width, prec, conv, v) => formatFloat(v, conv, prec === '' ? 6 : Number(prec.replace('.', '') || 0), flags, Number(width || 0)),
    warn: (s) => world.warnOnce(`lua:${s}`, s),
    reportError: (msg) => {
      const m = msg === undefined ? 'nil' : String(msg);
      const cut = m.indexOf('\nstack traceback:');
      world.recordError({ message: cut >= 0 ? m.slice(0, cut) : m, stack: cut >= 0 ? m.slice(cut + 1) : '', label: 'reported error' });
    },
    debugstack: () => '(debugstack is not available in the emulator)',
    loadstring: (src, name) => {
      const r = vm.load(String(src), name ? String(name) : '=(loadstring)');
      if (r.error) return multi(undefined, r.error);
      return r.fn;
    },
    band: bitop((...a) => a.reduce((x, y) => x & y, 0xffffffff)),
    bor: bitop((...a) => a.reduce((x, y) => x | y, 0)),
    bxor: bitop((...a) => a.reduce((x, y) => x ^ y, 0)),
    bnot: (a) => (~(Number(a) >>> 0)) >>> 0,
    lshift: (a, n) => ((Number(a) >>> 0) << n) >>> 0,
    rshift: (a, n) => (Number(a) >>> 0) >>> n,
    arshift: (a, n) => ((Number(a) | 0) >> n),
    allowNilGlobals: (k) => !isApiLike(world, k),
    nilGlobal: (k) => world.nilGlobals.set(k, (world.nilGlobals.get(k) || 0) + 1),
  };
}

function isApiLike(world, k) {
  if (!/^[A-Z]|^C_/.test(k)) return false;
  if (k.startsWith('SLASH_') || k.startsWith('BINDING_')) return false;
  if (k.startsWith(world.addonName)) return false;
  if (world.toc.savedVariables.includes(k) || world.toc.savedVariablesPerCharacter.includes(k)) return false;
  return true;
}

// FrameXML pieces written in Lua on top of the emulated widgets.
export const POST_PRELUDE = String.raw`
function GameTooltip_SetDefaultAnchor(tooltip, parent)
  tooltip:SetOwner(parent, "ANCHOR_NONE")
  tooltip:ClearAllPoints()
  tooltip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -104, 80)
end
function GameTooltip_Hide() GameTooltip:Hide() end
function GameTooltip_SetTitle(tt, text, color, wrap) local r, g, b = 1, 1, 1 if color then r, g, b = color:GetRGB() end tt:SetText(text, r, g, b, 1, wrap) end
function GameTooltip_AddNormalLine(tt, text, wrap) tt:AddLine(text, 1, 0.82, 0, wrap) end
function GameTooltip_AddHighlightLine(tt, text, wrap) tt:AddLine(text, 1, 1, 1, wrap) end
function GameTooltip_AddInstructionLine(tt, text, wrap) tt:AddLine(text, 0.1, 1, 0.1, wrap) end
function GameTooltip_AddErrorLine(tt, text, wrap) tt:AddLine(text, 1, 0.1, 0.1, wrap) end
function GameTooltip_AddColoredLine(tt, text, color, wrap) local r, g, b = color:GetRGB() tt:AddLine(text, r, g, b, wrap) end
function GameTooltip_AddBlankLineToTooltip(tt) tt:AddLine(" ") end

EventUtil = {}
function EventUtil.ContinueOnAddOnLoaded(name, cb)
  if C_AddOns.IsAddOnLoaded(name) then cb() return end
  local f = CreateFrame("Frame")
  f:RegisterEvent("ADDON_LOADED")
  f:SetScript("OnEvent", function(self, _, loaded) if loaded == name then self:UnregisterAllEvents() cb() end end)
end
function EventUtil.RegisterOnceFrameEventAndCallback(event, cb)
  local f = CreateFrame("Frame")
  f:RegisterEvent(event)
  f:SetScript("OnEvent", function(self, ...) self:UnregisterAllEvents() cb(...) end)
end

STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
COMBATLOG_XPGAIN_FIRSTPERSON = "${GLOBAL_STRINGS.COMBATLOG_XPGAIN_FIRSTPERSON}"
COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = "${GLOBAL_STRINGS.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED}"
COMBATLOG_XPGAIN_EXHAUSTION1 = "${GLOBAL_STRINGS.COMBATLOG_XPGAIN_EXHAUSTION1}"
ERR_ZONE_EXPLORED = "${GLOBAL_STRINGS.ERR_ZONE_EXPLORED}"
ERR_ZONE_EXPLORED_XP = "${GLOBAL_STRINGS.ERR_ZONE_EXPLORED_XP}"
UNIT_NAME_FONT = "Fonts\\FRIZQT__.TTF"
DAMAGE_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
NAMEPLATE_FONT = "Fonts\\FRIZQT__.TTF"
WOW_PROJECT_ID = 1
WOW_PROJECT_MAINLINE = 1
LE_EXPANSION_LEVEL_CURRENT = 0
OKAY, CANCEL, YES, NO, ACCEPT, DECLINE, CLOSE = "Okay", "Cancel", "Yes", "No", "Accept", "Decline", "Close"
Enum = rawget(_G, "Enum") or {}

-- StaticPopup (simplified): one dialog at a time, button1/button2, OnAccept/OnCancel/OnShow/OnHide, timeout, hideOnEscape.
StaticPopupDialogs = {}
local popup
local function getPopup()
  if popup then return popup end
  popup = CreateFrame("Frame", "StaticPopup1", UIParent, "BackdropTemplate")
  popup:SetFrameStrata("DIALOG")
  popup:SetSize(320, 100)
  popup:SetPoint("TOP", UIParent, "TOP", 0, -135)
  popup:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
  popup:EnableMouse(true)
  popup.text = popup:CreateFontString("StaticPopup1Text", "ARTWORK", "GameFontHighlight")
  popup.text:SetPoint("TOP", 0, -16)
  popup.text:SetWidth(290)
  popup.button1 = CreateFrame("Button", "StaticPopup1Button1", popup, "UIPanelButtonTemplate")
  popup.button1:SetSize(128, 21)
  popup.button2 = CreateFrame("Button", "StaticPopup1Button2", popup, "UIPanelButtonTemplate")
  popup.button2:SetSize(128, 21)
  popup.button1:SetScript("OnClick", function() local d = popup.which and StaticPopupDialogs[popup.which] popup:Hide() if d and d.OnAccept then d.OnAccept(popup, popup.data, popup.data2) end end)
  popup.button2:SetScript("OnClick", function() local d = popup.which and StaticPopupDialogs[popup.which] popup:Hide() if d and d.OnCancel then d.OnCancel(popup, popup.data, "clicked") end end)
  popup:SetScript("OnHide", function(self) local d = self.which and StaticPopupDialogs[self.which] if d and d.OnHide then d.OnHide(self) end end)
  tinsert(UISpecialFrames, "StaticPopup1")
  return popup
end
function StaticPopup_Show(which, text1, text2, data)
  local d = StaticPopupDialogs[which]
  if not d then return nil end
  local p = getPopup()
  p.which, p.data = which, data
  p.text:SetText(string.format(d.text or "", text1 or "", text2 or ""))
  p.button1:SetText(d.button1 or OKAY)
  p.button1:ClearAllPoints()
  if d.button2 then
    p.button2:SetText(d.button2)
    p.button2:Show()
    p.button1:SetPoint("BOTTOMRIGHT", p, "BOTTOM", -6, 16)
    p.button2:ClearAllPoints()
    p.button2:SetPoint("LEFT", p.button1, "RIGHT", 13, 0)
  else
    p.button2:Hide()
    p.button1:SetPoint("BOTTOM", p, "BOTTOM", 0, 16)
  end
  p:SetHeight(math.max(100, p.text:GetStringHeight() + 70))
  p:Show()
  if d.OnShow then d.OnShow(p, data) end
  if d.timeout and d.timeout > 0 then C_Timer.After(d.timeout, function() if p:IsShown() and p.which == which then p:Hide() end end) end
  return p
end
function StaticPopup_Hide(which) if popup and popup.which == which then popup:Hide() end end
function StaticPopup_Visible(which) if popup and popup:IsShown() and popup.which == which then return "StaticPopup1", popup end end
`;

export { LuaFunction, Region, GameTooltip };
