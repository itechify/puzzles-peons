-- Loads the addon's pure files (Core\ and Content\ entries of the TOC, in TOC order) into a fresh
-- namespace, inside a sandbox that exposes only standard Lua. A WoW API call in a pure file fails here.
local root = ...

local SAFE = {
  "assert", "error", "ipairs", "next", "pairs", "pcall", "select", "setmetatable", "getmetatable",
  "tonumber", "tostring", "type", "unpack", "rawget", "rawset", "rawequal", "xpcall",
  "math", "string", "table",
}

local function tocFiles()
  local files = {}
  local f = assert(io.open(root .. "/PuzzlesPeons/PuzzlesPeons.toc", "r"))
  for line in f:lines() do
    line = line:gsub("\r", ""):gsub("%s+$", "")
    if line ~= "" and not line:find("^#") then
      local path = line:gsub("%s*%[.*%]$", "")
      if path:find("^Core\\") or path:find("^Content\\") then files[#files + 1] = path end
    end
  end
  f:close()
  return files
end

local function makeEnv()
  local env = {}
  for _, k in ipairs(SAFE) do env[k] = _G[k] end
  setmetatable(env, {
    __index = function(_, k) error("pure file read a non-standard global: " .. tostring(k), 2) end,
    __newindex = function(_, k) error("pure file wrote a global: " .. tostring(k), 2) end,
  })
  return env
end

return function()
  local ns = {}
  local env = makeEnv()
  for _, rel in ipairs(tocFiles()) do
    local path = root .. "/PuzzlesPeons/" .. rel:gsub("\\", "/")
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk("PuzzlesPeons", ns)
  end
  return ns
end
