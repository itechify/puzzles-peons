// Whole-game review 2: the player who has finished. A save the economy model dumped at its end (tools/qa/review78_economy.lua,
// DUMP=<dir>: every chain dungeon cleared, Blackrock Depths included) is opened at HEAD one day and one week after its clock.
// (1) Headless: everything such a player can still do and what it pays, from the core's own reads (Heroics, medals, the
//     Proving Grounds, the tournament, holidays, the Bounty Board, Feats, the Creature Book, limit breaks and plus points,
//     Tomes, the Quartermaster, the Candle shop, the Prize-o-Matic), the currencies held, and the Next line.
// (2) In the browser: every screen that player would look at, one screenshot each.
// The economy model's own bookkeeping keys (profile._r78*) are dropped and its Candle log is marked told (the UI would have
// shown it), and every one-time hint is marked seen (the player has played 45 hours), so only what HEAD itself would show
// a returning finished player is left.
// Usage (repo root): node tools/emulator/build.mjs && node tools/qa/review2_finished.mjs <save.lua> [outDir] [--days=1,7] [--headless]
import fs from 'node:fs';
import path from 'node:path';
import { QA, REPO_ROOT } from './lib.mjs';
import { open, plain } from './review78_lib.mjs';

const ARGS = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith('--')).map((a) => { const i = a.indexOf('='); return i < 0 ? [a.slice(2), true] : [a.slice(2, i), a.slice(i + 1)]; }));
const POS = process.argv.slice(2).filter((a) => !a.startsWith('--'));
if (!POS[0]) throw new Error('usage: node tools/qa/review2_finished.mjs <save.lua> [outDir]');
const SAVE = path.resolve(REPO_ROOT, POS[0]);
const NAME = path.basename(SAVE, '.lua');
const OUT = path.resolve(REPO_ROOT, POS[1] || `_scratch/r2/finished/${NAME}`);
fs.mkdirSync(OUT, { recursive: true });
const CLOCK = Number(fs.readFileSync(SAVE.replace(/\.lua$/, '.time'), 'utf8').split(/\s+/)[0]);
const DAYS = String(ARGS.days || '1,7').split(',').map(Number);
const lines = [];
const say = (s) => { lines.push(s); console.log(s); };

// Played-it state: what 45 hours on HEAD's own UI would have left in the save (runs in HEAD's world before the first /pp).
const SEASON = `local ns = PP_NS; local db = PuzzlesPeonsDB; local p = db.profile; local D = ns.UI and ns.UI.Data
  local dropped = 0
  for k in pairs(p) do if type(k) == "string" and k:find("^_r78") then p[k] = nil; dropped = dropped + 1 end end
  p.tutorial = type(p.tutorial) == "table" and p.tutorial or {}
  local t = p.tutorial
  if D and D.featureStates then for name in pairs(D.featureStates()) do if D.featureOpen(name) then D.featureHintDone(name) end end end
  if D and D.systemStates then for name in pairs(D.systemStates()) do if D.systemOpen(name) then D.systemVisited(name); if D.featureIntroduced then D.featureIntroduced(name) end end end end
  t.helperHint, t.hint_crank, t.drag, t.active, t.target = true, true, true, true, true
  if ns.Onboarding and ns.Onboarding.AWAY then t["away_" .. ns.Onboarding.AWAY] = true end
  if ns.Economy and ns.Economy.markSeen then ns.Economy.markSeen(db, 1e9) end
  return dropped`;

// Everything still to do, section by section; each section is guarded so one failure leaves the rest.
const INVENTORY = (now) => `local ns = PP_NS; local db = PuzzlesPeonsDB; local p = db.profile; local now = ${now}
  local fi = ns.Util.fmtInt
  local out = {}
  local function say(s) out[#out + 1] = s end
  local function sec(name, fn) local ok, err = pcall(fn); if not ok then say(name .. ": ERROR " .. tostring(err)) end end
  local function nm(key) local c = ns.Creatures[key]; return c and c.name or tostring(key) end
  local function dn(key) local d = ns.Dungeons[key]; return d and d.name or tostring(key) end

  sec("wallet", function()
    local e = {}
    for _, k in ipairs({ "fire_essence", "frost_essence", "nature_essence", "holy_essence", "shadow_essence" }) do e[#e + 1] = k:gsub("_essence", "") .. " " .. fi(p.items[k] or 0) end
    local other = {}
    for k, v in pairs(p.items or {}) do
      if not k:find("_essence$") and k ~= "idol_of_awakening" and not (ns.Tomes and ns.Tomes.isTome(k)) and (tonumber(v) or 0) > 0 then other[#other + 1] = k .. " " .. fi(v) end
    end
    table.sort(other)
    local tomes = {}
    if ns.Tomes then for _, k in ipairs(ns.Tomes.order()) do tomes[#tomes + 1] = k .. " " .. fi(ns.Tomes.held(p, k)) end end
    local bag = {}
    for k, v in pairs(p.bag or {}) do bag[#bag + 1] = k .. " " .. fi(v) end
    table.sort(bag)
    say("WALLET gold " .. fi(p.gold) .. "; Candles " .. fi(ns.Economy.balance(db)) .. "; Commendations " .. fi(ns.Commendations.balance(db))
      .. "; Idols " .. fi(p.items.idol_of_awakening or 0) .. "; essences " .. table.concat(e, ", "))
    say("  tomes: " .. table.concat(tomes, ", ") .. " (Tomes open " .. tostring(ns.Tomes and ns.Tomes.isOpen(p)) .. ", tome rank " .. tostring(ns.Tomes and ns.Tomes.rank(p)) .. ")")
    say("  other items: " .. table.concat(other, ", "))
    say("  supplies: " .. (#bag > 0 and table.concat(bag, ", ") or "none"))
    local rk = ns.Rank.summary(p)
    say("  rank " .. fi(rk.rank) .. " (" .. fi(rk.xp) .. " / " .. fi(rk.nextXp) .. "), rested runs " .. fi(rk.restedRuns))
  end)

  sec("next", function()
    local clock = ns.UI and ns.UI.Data and ns.UI.Data.clock and ns.UI.Data.clock() or now
    local g = ns.Goals.next(db, clock)
    say("NEXT [" .. tostring(g.source) .. "/" .. tostring(g.kind) .. "] " .. tostring(g.text))
  end)

  sec("chain", function()
    local notCleared, stagesLeft, heroicsLeft, heroicsDone, medalsMissing, medalsHave = {}, {}, {}, 0, {}, 0
    local kinds = {}
    for _, key in ipairs(ns.DungeonOrder) do
      local d, prog = ns.Dungeons[key], p.dungeons[key]
      local clears = prog and tonumber(prog.clears) or 0
      if d and not d.kind and clears == 0 then notCleared[#notCleared + 1] = key end
      if d and ns.Stages then
        for _, s in ipairs(ns.Stages.list(key)) do if not ns.Stages.cleared(p, key, s.key) then stagesLeft[#stagesLeft + 1] = key .. "/" .. s.key end end
      end
      if d and d.heroic then
        if prog and (tonumber(prog.heroicClears) or 0) > 0 then heroicsDone = heroicsDone + 1 else heroicsLeft[#heroicsLeft + 1] = key end
      end
      local m = p.medals and p.medals[key] or {}
      for _, kind in ipairs({ "cleared", "swift", "restricted", "heroic" }) do
        local exists = d and ((d.medals and d.medals[kind]) or (kind == "heroic" and d.heroic))
        if d and not d.kind and exists then
          kinds[kind] = kinds[kind] or { have = 0, all = 0, miss = {} }
          kinds[kind].all = kinds[kind].all + 1
          if m[kind] then kinds[kind].have = kinds[kind].have + 1; medalsHave = medalsHave + 1 else table.insert(kinds[kind].miss, key) end
        end
      end
    end
    say("CHAIN not cleared (" .. #notCleared .. "): " .. table.concat(notCleared, " "))
    say("  stages not won (" .. #stagesLeft .. "): " .. table.concat(stagesLeft, " "))
    say("  Heroics won " .. heroicsDone .. "; not won (" .. #heroicsLeft .. "): " .. table.concat(heroicsLeft, " "))
    for _, kind in ipairs({ "cleared", "swift", "restricted", "heroic" }) do
      local k = kinds[kind]
      if k then say("  medal " .. kind .. ": " .. k.have .. "/" .. k.all .. (#k.miss > 0 and (" missing " .. table.concat(k.miss, " ")) or "")) end
    end
  end)

  sec("proving", function()
    local r = p.ranked and p.ranked.proving_grounds
    say("PROVING GROUNDS: " .. (r and ("best " .. tostring(r.best) .. ", rank " .. tostring(r.bestRank) .. ", claimed " .. (function() local o = {} for k in pairs(r.claimed or {}) do o[#o + 1] = k end table.sort(o) return table.concat(o, "") end)()) or "never scored"))
  end)

  sec("tournament", function()
    local t = p.tournament
    local g = {}
    for _, gr in ipairs(ns.TournamentGrades) do g[#g + 1] = gr.id .. " >= " .. gr.min .. ": " .. gr.commendations .. " Comm" .. (gr.candles and (", " .. gr.candles .. " Candle") or "") end
    say("TOURNAMENT open " .. tostring(ns.Tournament.isOpen(p)) .. "; saved: " .. (type(t) == "table" and ("week " .. tostring(t.week) .. ", best " .. tostring(t.best) .. ", grade " .. tostring(t.grade) .. ", champion weeks " .. tostring(t.champion)) or "none"))
    say("  grades: " .. table.concat(g, "; ") .. (ns.TournamentTop and ("; top of a 5+ board: " .. ns.TournamentTop.gold .. " gold, " .. ns.TournamentTop.commendations .. " Comm") or "; no prize for a place (1.0)"))
  end)

  sec("events", function()
    local clock = ns.UI and ns.UI.Data and ns.UI.Data.clock and ns.UI.Data.clock() or now
    local cur = ns.Events.current(clock)
    local o = {}
    for _, key in ipairs(ns.Events.dungeons and ns.Events.dungeons() or {}) do
      local d = ns.Dungeons[key]
      local won, all = 0, 0
      for _, s in ipairs(ns.Stages.list(key)) do all = all + 1; if ns.Stages.cleared(p, key, s.key) then won = won + 1 end end
      o[#o + 1] = key:gsub("^event_", "") .. " " .. won .. "/" .. all
    end
    say("HOLIDAYS live now: " .. tostring(cur and (cur.key or (cur.spec and cur.spec.key))) .. "; stages won per event: " .. table.concat(o, ", ") .. "; Candles a year " .. tostring(ns.Events.yearCandles and ns.Events.yearCandles()))
    local up = ns.Events.upcoming and ns.Events.upcoming(clock)
    if type(up) == "table" then say("  next holiday: " .. tostring(up.key) .. " in " .. tostring(up.daysUntil) .. " days") end
  end)

  sec("bounties", function()
    local b = ns.Bounties.board(db, now)
    local o = {}
    for _, x in ipairs(type(b) == "table" and b.rows or {}) do
      local spec = ns.BountyDefs and ns.BountyDefs[x.id] or (ns.Bounties.SPECS and ns.Bounties.SPECS[x.id]) or {}
      o[#o + 1] = tostring(x.id) .. " " .. tostring(x.progress) .. "/" .. tostring(spec.need or "?") .. (x.done and " done" or "")
    end
    say("BOUNTIES: " .. table.concat(o, "; "))
  end)

  sec("feats", function()
    local rows = ns.Feats.list(db)
    local left, done = {}, 0
    for _, r in ipairs(rows) do if r.earned then done = done + 1 else left[#left + 1] = tostring(r.title) .. " (" .. tostring(r.text) .. ") " .. tostring(r.progress) .. "/" .. tostring(r.need) end end
    say("FEATS earned " .. done .. "/" .. #rows .. "; left (" .. #left .. "): " .. table.concat(left, "; "))
  end)

  sec("book", function()
    local c = ns.Book.counts(p)
    say("BOOK owned " .. c.owned .. "/" .. c.total .. ", seen " .. c.seen)
    local pool = {}
    for _, e in ipairs(ns.Draws.pool().list) do pool[e.key] = e.rate end
    local qm = {}
    for _, row in ipairs((ns.Commendations.shop(db, now))) do if row.kind == "creature" then qm[row.key] = row.price end end
    local by = {}
    for _, e in ipairs(ns.Book.entries(p)) do
      if e.state ~= "owned" and e.state ~= "branch" then
        local cr = ns.Creatures[e.key]
        local how = {}
        if cr.limited then how[#how + 1] = "holiday" end
        if cr.contractOnly then how[#how + 1] = "contract" end
        if cr.evolvedFrom then how[#how + 1] = "evolve " .. tostring(cr.evolvedFrom) .. (ns.Profile.lineEntry(p, cr.evolvedFrom) and " (base owned)" or " (base not owned)") end
        if pool[e.key] then how[#how + 1] = string.format("draw %.2f%%", pool[e.key] * 100) end
        if qm[e.key] then how[#how + 1] = "Quartermaster " .. qm[e.key] end
        local drops = {}
        for _, place in ipairs(ns.Book.appearances(e.key)) do if place.drop then drops[#drops + 1] = tostring(place.dungeon or place.key or "?") end end
        if #drops > 0 then how[#how + 1] = "drops in " .. table.concat(drops, "/") end
        if #how == 0 then how[#how + 1] = "no source" end
        local kind = cr.limited and "holiday" or cr.contractOnly and "contract" or cr.evolvedFrom and "evolved" or "base"
        by[kind] = by[kind] or {}
        table.insert(by[kind], nm(e.key) .. " " .. (cr.rarity or 1) .. "* [" .. table.concat(how, ", ") .. "]")
      end
    end
    for _, kind in ipairs({ "base", "contract", "evolved", "holiday" }) do
      if by[kind] then say("  unowned " .. kind .. " (" .. #by[kind] .. "): " .. table.concat(by[kind], "; ")) end
    end
  end)

  sec("draw", function()
    local pool = ns.Draws.pool()
    local w, own, n = 0, { [2] = 0, [3] = 0 }, { [2] = 0, [3] = 0 }
    for _, e in ipairs(pool.list) do n[e.rarity] = n[e.rarity] + 1; if ns.Profile.lineEntry(p, e.key) then w = w + e.rate; own[e.rarity] = own[e.rarity] + 1 end end
    local d = p.draws or {}
    say(string.format("PRIZE-O-MATIC pool %d (2-star %d owned of %d, 3-star %d of %d): a draw is a duplicate %.1f%% of the time; draws made %s, pity %s", #pool.list, own[2], n[2], own[3], n[3], w * 100, tostring(d.count), tostring(d.pity)))
  end)

  sec("team", function()
    local o = {}
    for _, uid in ipairs(ns.Profile.teamUids(p)) do
      local e = p.collection[uid]
      local sinks = ns.Game.capSinks and ns.Game.capSinks(db, uid)
      local s = {}
      for _, x in ipairs(type(sinks) == "table" and sinks or {}) do s[#s + 1] = tostring(x.kind) .. (x.stat and (" " .. x.stat) or "") .. (x.to and (" to " .. tostring(x.to)) or "") .. " " .. fi(x.gold or 0) .. "g" .. (x.item and (" + " .. tostring(x.count or 1) .. " " .. tostring(x.item) .. " (have " .. tostring(x.have or (p.items or {})[x.item] or 0) .. ")") or "") .. (x.can and " can" or " cannot") end
      o[#o + 1] = nm(e.key) .. " Lv " .. e.level .. "/" .. ns.Progression.levelCap(e) .. ", plus " .. ns.Progression.plusCount(e) .. ", limit " .. tostring(ns.Progression.limitBonus(e)) .. ", skill " .. tostring(e.skill) .. " {" .. table.concat(s, " ") .. "}"
    end
    say("TEAM: " .. table.concat(o, "; "))
    local n, capped = 0, 0
    for _, e in pairs(p.collection) do n = n + 1; if e.level >= ns.Progression.levelCap(e) then capped = capped + 1 end end
    say("  collection " .. n .. " copies, " .. capped .. " at their cap")
  end)

  sec("quartermaster", function()
    local rows = ns.Commendations.shop(db, now)
    local o = {}
    for _, r in ipairs(rows) do o[#o + 1] = tostring(r.key) .. " " .. r.price .. (r.enabled and "" or (" [" .. tostring(r.reason) .. "]")) .. (r.weekly and (" left " .. tostring(r.left)) or "") end
    say("QUARTERMASTER (" .. ns.Commendations.balance(db) .. " Comm): " .. table.concat(o, "; "))
  end)

  sec("candleshop", function()
    local o = {}
    for _, r in ipairs(ns.Shop.list(db)) do o[#o + 1] = tostring(r.key or r.item) .. " " .. tostring(r.price) .. (r.enabled == false and (" [" .. tostring(r.reason) .. "]") or "") end
    say("CANDLE SHOP: " .. table.concat(o, "; "))
  end)
  return table.concat(out, "\\n")`;

function headless(text, when, label) {
  const qa = new QA(`finished-${label}`, { savedVariables: text, ledger: true, serverTime: when, uiScale: 1 });
  say(`== HEAD opens ${NAME} (${label}, ${new Date(when * 1000).toISOString()}): load error ${qa.lua1('return tostring(PP_NS.loadError)')}`);
  qa.lua1(SEASON);
  qa.open();
  qa.advance(600);
  for (const l of String(qa.lua1(INVENTORY(when))).split('\n')) say('   ' + plain(l));
  qa.harvest('finished first open');
  say(`   QA checks ${qa.checks - qa.failed}/${qa.checks}${qa.failures.length ? ' FAILED: ' + qa.failures.join(' | ') : ''}`);
}

async function shots(text, when, tag) {
  const h = await open(path.join(OUT, tag), `r2-fin-${tag}`, { time: when, sv: text });
  let seq = 0;
  const shot = async (label, whole = false) => { const n = `fin-${tag}-${String(++seq).padStart(2, '0')}-${label}`; if (whole) await h.shotScreen(n, 120); else await h.shot(n, 120); return n; };
  const HOME = 'PP_SCREEN.home';
  const cur = () => h.lua(`PP_SCREEN = rawget(_G, "PP_SCREEN") or {}
    for _, c in ipairs({ PP_NS.UI.frame.content:GetChildren() }) do if c:IsShown() and (c.Refresh or c.Present) then PP_SCREEN[PP_NS.UI.current] = c end end
    return PP_NS.UI.current`);
  const step = async (name, fn) => { try { await fn(); } catch (e) { say(`[${tag}] ${name}: EXCEPTION ${e.message}`); try { await h.unhover(); } catch { /* ignore */ } } };
  try {
    await h.grab();
    await h.lua(SEASON);
    await h.adv(1500);
    await h.evaluate(`T.w().runSlash('/pp'); true`);
    for (const [ms, label] of [[150, '0.15s'], [2850, '3s'], [3000, '6s']]) {
      await h.adv(ms);
      const st = await h.lua(`local s = PP_NS.Toasts.State(); local c = type(s) == "table" and s.current
        return "away page " .. tostring(PP_NS.AwayUI ~= nil and PP_NS.AwayUI.IsShown()) .. ", ledger " .. tostring(PP_NS.LedgerUI.IsShown()) .. ", toast " .. (c and (tostring(c.title) .. " / " .. tostring(c.text or c.reward or "")) or "none")`);
      say(`[${tag}] first open +${label}: ${plain(st)}`);
      await shot(`first-open-${label}`, true);
    }
    await cur();
    if (await h.lua('return PP_NS.AwayUI ~= nil and PP_NS.AwayUI.IsShown()')) { await shot('away-page', true); await h.click('PP_NS.AwayUI.frame.panel.ok'); await h.adv(800); }
    if (await h.lua('return PP_NS.LedgerUI.IsShown()')) { await shot('ledger', true); await h.clickText('Continue'); await h.adv(400); }
    await h.unhover(); await h.adv(6000);
    await shot('home', true);
    say(`[${tag}] Home opens at list offset ${await h.lua(`return ${HOME}.list.offset`)} of ${await h.lua(`return #${HOME}.list.items`)}; Next line: ${plain(await h.lua(`local n = ${HOME}.next; return n and n:IsShown() and n.text:GetText() or "(hidden)"`))}`);
    say(`[${tag}] Home strings: ${(await h.texts()).slice(0, 60).join(' / ')}`);
    await step('banners', async () => {
      for (const [name, expr] of [['candles', 'PuzzlesPeonsFrame.candles'], ['rank', 'PuzzlesPeonsFrame.adventurerRank'], ['daily', `${HOME}.dailyBanner`], ['event', `${HOME}.eventBanner`], ['tournament', `${HOME}.tournamentBanner`]]) {
        if (!(await h.lua(`local r = ${expr}; return r ~= nil and r:IsShown()`))) { say(`[${tag}] ${name}: not shown`); continue; }
        await h.hover(expr); say(`[${tag}] tooltip ${name}: ${await h.tip()}`); await shot(`tip-${name}`, true); await h.unhover();
      }
    });
    await step('tournament panel', async () => {
      if (!(await h.lua(`local r = ${HOME}.tournamentBanner; return r ~= nil and r:IsShown()`))) return;
      await h.click(`${HOME}.tournamentBanner`); await h.adv(400); await h.unhover();
      await shot('tournament-panel', true);
      say(`[${tag}] tournament panel: ${(await h.texts()).slice(9, 60).join(' / ')}`);
      await h.click(`${HOME}.tournamentPanel.close`); await h.adv(300);
    });
    await step('event panel', async () => {
      if (!(await h.lua(`local r = ${HOME}.eventBanner; return r ~= nil and r:IsShown()`))) return;
      await h.click(`${HOME}.eventBanner`); await h.adv(400); await h.unhover();
      await shot('event-panel', true);
      say(`[${tag}] event panel: ${(await h.texts()).slice(9, 50).join(' / ')}`);
      await h.click(`${HOME}.eventBanner`); await h.adv(300);
    });
    await step('daily panel', async () => {
      if (!(await h.lua(`local r = ${HOME}.dailyBanner; return r ~= nil and r:IsShown()`))) return;
      await h.click(`${HOME}.dailyBanner`); await h.adv(400); await h.unhover();
      await shot('daily-panel', true);
      say(`[${tag}] daily panel: ${(await h.texts()).slice(9, 50).join(' / ')}`);
      await h.click(`${HOME}.dailyBanner`); await h.adv(300);
    });
    await step('list', async () => {
      await h.wheel(`${HOME}.list`, 1, 40); await h.unhover();
      const total = await h.lua(`return #${HOME}.list.items`);
      for (let off = 0; off < total; off += 3) { await shot(`home-list-${String(off).padStart(2, '0')}`); await h.wheel(`${HOME}.list`, -1, 3); await h.unhover(); }
      await h.wheel(`${HOME}.list`, 1, 40); await h.unhover();
    });
    for (const key of ['bounties', 'recruit', 'team', 'book']) {
      await step(key, async () => {
        await h.nav(key); await cur(); await h.adv(300);
        await shot(`nav-${key}`);
        say(`[${tag}] ${key}: ${(await h.texts()).slice(9, 70).join(' / ')}`);
        if (key === 'bounties') { await h.clickText('Feats'); await h.adv(250); await shot('bounties-feats'); say(`[${tag}] feats: ${(await h.texts()).slice(9, 90).join(' / ')}`); }
        if (key === 'recruit') {
          if (await h.clickText('Pool and rates')) { await h.adv(300); await shot('recruit-pool'); say(`[${tag}] pool: ${(await h.texts()).slice(9, 40).join(' / ')}`); await h.clickText('Close'); await h.adv(200); }
          for (const tab of ['Shop', 'Quartermaster']) { await h.clickText(tab); await h.adv(250); await shot(`recruit-${tab.toLowerCase()}`); say(`[${tag}] ${tab}: ${(await h.texts()).slice(9, 60).join(' / ')}`); }
          await h.clickText('Draw'); await h.adv(200);
        }
        if (key === 'team') {
          for (let k = 0; k < 5 && (await h.hasText('Got it')); k++) { say(`[${tag}] Team hint: ${(await h.texts()).filter((t) => /^New: /.test(t)).join(' / ')}`); await h.clickText('Got it'); await h.adv(200); }
          if (await h.clickText('Upgrades')) {
            await h.adv(300); await shot('team-upgrades'); say(`[${tag}] upgrades: ${(await h.texts()).slice(9, 60).join(' / ')}`);
            // The Tomes button sits inside Upgrades: open it before Upgrades closes.
            const tomesLabel = (await h.texts()).find((t) => /^Tomes( \(\d+\))?$/.test(t));
            if (tomesLabel && (await h.clickText(tomesLabel))) { await h.adv(300); await shot('team-tomes'); say(`[${tag}] tomes: ${(await h.texts()).slice(9, 60).join(' / ')}`); await h.clickText('Done'); await h.adv(200); }
            await h.clickText('Done'); await h.adv(200);
          }
          if (await h.clickText('Release')) { await h.adv(300); await shot('team-release'); await h.clickText('Done'); await h.adv(200); }
        }
      });
    }
    await h.nav('home');
    const errs = await h.evaluate('T.errors()');
    say(`[${tag}] Lua errors: ${errs.length ? errs.join(' | ') : 'none'}`);
  } catch (e) {
    console.log('EXCEPTION ' + e.stack);
    say(`[${tag}] EXCEPTION ${e.message}`);
    h.failed++;
  }
  return h.close();
}

const text = fs.readFileSync(SAVE, 'utf8');
say(`save ${SAVE}: clock ${new Date(CLOCK * 1000).toISOString()}`);
for (const d of DAYS) headless(text, CLOCK + d * 86400, `+${d}d`);
let failed = 0;
if (!ARGS.headless) for (const d of DAYS) failed += await shots(text, CLOCK + d * 86400, `d${d}`);
fs.writeFileSync(path.join(OUT, 'finished.log.txt'), lines.join('\n') + '\n');
process.exit(failed ? 1 : 0);
