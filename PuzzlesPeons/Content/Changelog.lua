local ADDON, ns = ...
-- The player-facing release notes (#120), newest first. The What's new page (UI/Away.lua, through
-- UI/Data/Finale.lua D.releaseNotes) shows the top entry: "New in <version>:" and its lines. CHANGELOG.md keeps the full
-- notes; this is its top entry in short.
--   { version = "1.0.0", lines = { "..." } }   at most six lines (D.RELEASE_NOTES_MAX), each short enough for one line
--   of the page (about 50 characters). Plain ASCII: no dashes, curly quotes or ellipsis characters.
ns.Changelog = {
  {
    version = "1.0.0",
    lines = {
      "How to play: press ? in the title bar, or /pp guide.",
      "Clear Blackrock Depths to see the ending.",
      "/pp report makes a bug report you can copy.",
      "Esc closes the top panel first. The window has a key bind.",
      "Move time is 6 seconds for everyone.",
      "Creature tooltips are split into sections.",
    },
  },
}
