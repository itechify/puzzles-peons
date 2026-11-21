local ADDON, ns = ...
-- The dungeon list lives on the home screen, so "dungeons" is the same screen under a second name.
-- MainFrame keys built screens by definition table, so both names share one frame.

ns.Screens = ns.Screens or {}
ns.Screens.dungeons = ns.Screens.home
