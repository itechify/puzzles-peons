local ADDON, ns = ...
-- 1.0 (#119): the How to play topics as data. Pure: no WoW API, no numbers.
--
-- Every number in this text is a {placeholder} that UI/Data/Help.lua (D.helpTopics) fills from the core at runtime
-- (Combat, Orbs, Economy, Draws, Progression and the rest), so the page cannot drift from the rules. Keep it that way:
-- a number typed here is a number that will one day be wrong.
--
-- A topic: { key, title, blocks }. A block is one of:
--   { text = "..." }                    a paragraph
--   { head = "...", text = "..." }      a paragraph with a gold heading
--   gate = "<name>"                     the block is about a system the save may not have opened yet: until it opens the
--                                       page shows the heading and the gate ("Opens when you clear Westfall.") instead of
--                                       the text, so Help names what is coming without listing it as available
--   only = "<name>"                     the block shows only when the build has the thing (a command another ticket adds)
--   { chart = "attributes" }            the drawn attribute chart (UI/Screens/Help.lua)
--   { command = "/pp ...", text = "..." }   a slash command and what it does
--   { action = "finale" }               a button (the ending, once it has been seen)
-- Player text: ASCII only, no dashes, short sentences (AGENTS.md).

ns.HelpTopics = {
  {
    key = "moving", title = "Moving orbs",
    blocks = {
      { text = "Hold the left mouse button on any orb and move it. It swaps places with every orb it passes, diagonals included." },
      { text = "The timer starts on your first swap, so you can pick an orb up and plan. You have {moveTime} seconds. Some leaders and skills give you more." },
      { text = "Let go to end the move. If you let go before any swap, nothing happens and no turn passes." },
      { head = "Enemies", text = "Each enemy shows a countdown and what it will do next. At 0 it acts. Click an enemy to focus every attack on it, and click it again to clear the focus." },
    },
  },
  {
    key = "combos", title = "Matches and combos",
    blocks = {
      { text = "Three or more orbs of one kind in a row or column match and clear. New orbs fall in, and any matches they make count too." },
      { text = "Matches of one kind that touch count as one combo. Each combo after the first adds {comboPct}% to every attack that move." },
      { text = "Each creature attacks when orbs of its attribute match. A combo of {massMin} or more orbs makes that creature hit every enemy." },
      { head = "Heal and Blight", text = "Heal orbs heal your team. Blight orbs come from enemies: they match and clear like any orb, but do nothing." },
    },
  },
  {
    key = "attributes", title = "Attributes",
    blocks = {
      { chart = "attributes" },
      { text = "{cycle} {mutual}" },
      { text = "An attack does {strong} damage to an enemy it beats. Among {cycleNames}, it does {weak} to an enemy that beats it." },
      { text = "While you hold an orb, an arrow over each enemy shows {strong} or {weak} for that orb's attribute." },
    },
  },
  {
    key = "team", title = "Your team",
    blocks = {
      { text = "A team is up to {teamSize} of your own creatures. Slot 1 is the leader, and only the leader's leader skill counts." },
      { head = "Helper", gate = "helper", text = "Slot {helperSlot} holds a creature you borrow for one run from a friend, a guildmate or a wandering adventurer. Its leader skill counts too, on top of your leader's." },
      { head = "Skills", text = "When a creature's card glows, its skill is ready. Click the card to use it. Using a skill doesn't use up your move." },
      { head = "Supplies", text = "Buy supplies with gold under Supplies on the Dungeons screen, and take them into a run. Using one doesn't use up your move either." },
      { head = "Saved teams", text = "The Team screen keeps up to {maxTeams} teams.{teamsMore} You can't change a team during a run." },
      { head = "Team badges", gate = "badges", text = "Each saved team can wear one badge, which gives it a small bonus. Clearing dungeons unlocks more." },
      { head = "Assists", gate = "assists", text = "Lend one creature's skill to a team member. The lent skill's cooldown is {assistCd} turns longer." },
    },
  },
  {
    key = "growing", title = "Growing creatures",
    blocks = {
      { text = "Every creature on the team earns XP from a run. The rest of your collection gets {campPct}% of it." },
      { head = "Train", text = "On the Team screen, gold buys a level at once. A creature far behind your best one trains cheaply." },
      { head = "Evolve", text = "Some creatures can evolve into a stronger form. It takes a set level, gold, and a trophy or materials. A mark on the Team button shows when one is ready." },
      { head = "Duplicates", text = "Recruiting a creature you already own lowers its skill's cooldown by 1, up to {skillMax} times, and unlocks its next awakening." },
      { head = "Upgrades", gate = "upgrades", text = "Materials raise a creature's level cap by up to {limitMax} levels and buy extra HP, ATK and RCV." },
      { head = "Awakenings", gate = "awaken", text = "Each creature has bonuses that unlock one at a time. Use an Idol of Awakening in Upgrades, or recruit a duplicate." },
      { head = "Latent slots", gate = "latents", text = "Fit latent tokens into the squares under a creature's portrait for small bonuses." },
      { head = "Tomes of Knowledge", gate = "tomes", text = "Feed a Tome to any creature in Upgrades for XP, bench included." },
    },
  },
  {
    key = "dungeons", title = "Dungeons",
    blocks = {
      { text = "Each win opens the next dungeon. Most dungeons have stages that lead up to the boss, and each stage you win opens the next one." },
      { text = "If your team falls or you abandon a run, you keep {defeatPct}% of the XP and gold from the floors you cleared." },
      { head = "Medals", text = "Cleared is for a win. Swift is for a win in few turns without a continue. Restricted is for a win under the rule on the dungeon's card. Each medal pays gold and a Candle, once." },
      { head = "Heroic", gate = "heroic", text = "A harder version of a dungeon, with a twist. It opens with that dungeon's Cleared medal and has a medal of its own. A Heroic win pays {heroicCandles} Candles, once a week for each dungeon." },
      { head = "Daily dungeon", gate = "daily", text = "A different dungeon each day, with its own rewards." },
      { head = "Zones", gate = "zones", text = "Areas with their own stages. Each stage pays a Candle the first time you win it." },
      { head = "Holidays", gate = "holidays", text = "During WoW's holidays, an event opens with stages of its own." },
      { head = "Bounty Board", gate = "bounties", text = "Every week brings {bountyCount} wanted posters, each with a reward. Find them under Bounties." },
      { head = "Feats", gate = "feats", text = "Goals for the long run, each with a reward. They are under Bounties too." },
      { head = "The Proving Grounds", gate = "proving", text = "Every win here is scored. A new best score pays a Candle, once a week." },
      { head = "Ranking Tournament", gate = "tournament", text = "A scored dungeon that changes each week, with prizes by grade. Your place on the board pays nothing. Right-click a name on the board to hide that player." },
      { head = "Innkeeper's Ledger", gate = "ledger", text = "A gift for each day you stop by." },
    },
  },
  {
    key = "candles", title = "Candles",
    blocks = {
      { text = "Candles buy recruit draws, a continue after a defeat, and items in the shop. You earn them by playing. They are never sold." },
      { head = "From WoW", text = "Kills, quests, new levels and new areas fill a meter, and each full meter pays a Candle. Dungeon bosses, raid bosses and battlegrounds pay at once. Most sources have a weekly cap." },
      { head = "From this game", text = "First clears, medals and stages pay Candles once. Your first win each day pays {dailyWin}." },
      { head = "Recruit draws", text = "A draw costs {drawPrice} Candles. It brings a 3-star {rate3}% of the time, and the {pityNth} draw since your last 3-star always does." },
      { head = "Continue", text = "If your team falls, you can pay {continuePrice} Candles to fight on with full HP on the same floor, up to {maxContinues} times a run. A run you continue can't earn Swift." },
      { head = "Shop", text = "Materials, supplies and more, for when you'd rather spend Candles than time. It is on the Recruit screen." },
      { head = "Quartermaster", gate = "quartermaster", text = "Release spare creatures for Commendations, then spend them at the Quartermaster, under Recruit." },
    },
  },
  {
    key = "commands", title = "Commands",
    blocks = {
      { command = "/pp", text = "Open or close the window. /peons works too." },
      { command = "/pp guide", text = "Open this page." },
      { command = "/pp reset window", text = "Put the window back in the middle at its default size." },
      { command = "/pp candles", text = "Show your Candles and how full the meter is." },
      { command = "/pp check", text = "Test this client and save a report." },
      { command = "/pp report", only = "report", text = "Show details to copy and send with a bug report." },
      { command = "/pp help", text = "List these in chat." },
      { head = "Key binding", only = "binding", text = "Set a key to open the window under Options, Keybindings, AddOns." },
      { text = "Esc closes the window. Your run is saved after every move, so you can close the window, reload or log out at any time." },
    },
  },
  {
    key = "credits", title = "Credits",
    blocks = {
      { text = "Puzzles & Peons is a fan-made orb puzzle game that runs inside World of Warcraft, in the style of Puzzle & Dragons." },
      { text = "Made by egberticus on Discord (itechify on GitHub)." },
      { text = "Creature models, icons and sounds come from the World of Warcraft client." },
      { text = "Thanks for playing." },
      { action = "finale" },
    },
  },
}
