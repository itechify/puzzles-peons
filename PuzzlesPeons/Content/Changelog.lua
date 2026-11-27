local ADDON, ns = ...
-- The player-facing release notes (#120), newest first. The What's new page (UI/Away.lua, through
-- UI/Data/Finale.lua D.releaseNotes) shows the top entry: "New in <version>:" and its lines. CHANGELOG.md keeps the full
-- notes; this is its top entry in short.
--   { version = "1.0.0", lines = { "..." } }   at most four lines, each short enough for one line of the page
--   (about 50 characters). Plain ASCII: no dashes, curly quotes or ellipsis characters.
ns.Changelog = {
  {
    version = "1.0.0",
    lines = {
      "An ending for the road to Blackrock Depths.",
      "How to play: every rule, in one place.",
      "Report a problem straight from Settings.",
      "Esc closes the top panel before the window.",
    },
  },
}
