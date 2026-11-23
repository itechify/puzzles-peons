local ADDON, ns = ...
-- What Gizzik's Prize-o-Matic says on the strip under its sign (#55), by moment. ASCII only, and short: the strip
-- is about 190 units wide at window scale 1 (tools/qa textfit checks every line). UI.Data.drawQuip picks one line
-- per moment from the draw count, never by chance.
--   first   no draw yet          near    the luck dial is close to its gold end
--   star    after a 3-star       dupe    after a creature the player owned
--   broke   not enough Candles   idle    anything else
--   pull    while the crank is down and the machine runs
ns.PrizeQuips = {
  first = { "Step right up! Crank it down!", "First pull! Make it a good one!" },
  idle = { "Every capsule a winner!", "Crank it! What could go wrong?", "Could be gold in this one!",
    "No refunds, no returns!" },
  near = { "The luck dial is nearly full!", "That dial's itching for gold!" },
  star = { "Gold! Gizzik is a genius!", "Tell your friends about Gizzik!" },
  dupe = { "A familiar face! Still counts!", "A spare copy makes it stronger!" },
  broke = { "No Candles, no capsules, pal.", "Gizzik only takes Candles!" },
  pull = { "Whirr, clunk, here it comes!", "Hold on to your hat!" },
}
