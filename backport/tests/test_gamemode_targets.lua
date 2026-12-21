-- Mobs and trial blocks against the player's game mode. lce.player.state().gamemode is a name (modules/script/lce_script.c kGameModes), so the
-- former comparisons with 1 and 3 never matched and creative players were hunted.
-- Java 26.3: EntitySelector.NO_CREATIVE_OR_SPECTATOR in Warden.canTargetEntity (23-27); Creaking.checkCanMove -> canAttack (79);
-- PlayerDetector.NO_CREATIVE_PLAYERS for trial spawners (lambda 13, 20), INCLUDING_CREATIVE_PLAYERS for vaults (VaultConfig 23).
package.path = "mods/backport/scripts/?.lua;mods/backport/tests/?.lua;" .. package.path
local GM = require("lib.gamemode")
for mode, want in pairs({survival = {true, true}, adventure = {true, true}, creative = {false, true}, spectator = {false, false}}) do
  assert(GM.prey({gamemode = mode}) == want[1] and GM.present({gamemode = mode}) == want[2], mode)
end
assert(not GM.prey({gamemode = "survival", alive = false}) and not GM.prey(nil))
assert(not GM.prey({gamemode = 1}) and not GM.present({gamemode = 3}) and GM.prey({gamemode = 0}), "numbers of older hosts")

local mode, targets
local function world(key)
  targets = {}
  lce = {
    world = {nearby = function() return {{entity = "MOB", key = key, x = 0, y = 64, z = 0}} end, state = function() return {dimension = "overworld"} end},
    player = {list = function() return {"P"} end, state = function() return {name = "Pat", x = 4, y = 64, z = 0, yaw = 180, pitch = 0, alive = true, gamemode = mode} end},
    entity = {set_target = function(_, p) targets[#targets + 1] = p; return 0 end, set_attribute = function() return 0 end},
    get_block = function() return 0 end, resolve_item = function() return 0 end, store = {get = function(_, d) return d end, set = function() return true end},
  }
end
for path, key in pairs({["garden_awakens.creaking"] = "backport:creaking", ["tricky_trials.breeze"] = "backport:breeze"}) do
  for m, want in pairs({survival = 1, adventure = 1, creative = 0, spectator = 0}) do
    mode = m
    world(key)
    local def, h = require("updates." .. path), {}
    def.behaviour({live = function() return true end, on = function(n, f) h[n] = h[n] or f end})
    h.EntityTick({entity = "MOB", level = 1, x = 0, y = 64, z = 0})
    assert(#targets == want, key .. " and a " .. m .. " player: " .. #targets)
  end
end

-- a vault opens for a creative player but not for a spectator; a trial spawner wakes for neither
local mock = require("mock_lce")
local T = require("updates.tricky_trials.trial_chamber")
local levels = require("lib.levels")
local function block_after(key, m)
  local game = mock.new()
  lce = game.lce
  game.place(4, 64, 6, key, 0)
  lce.player.state = function() return {name = "Alex", selected_slot = 0, x = 4, y = 64, z = 6, gamemode = m} end
  lce.player.list = function() return {11} end
  lce.get_block = function() return 0 end
  local h = {}
  levels.forget_all()
  T.behaviour({live = function() return true end, on = function(n, f) h[n] = f end})
  h.BlockTick({level = 1, x = 4, y = 64, z = 6})
  for i = 1, 60 do game.game_time = i; h.ServerTick() end
  return lce.block_state(1, 4, 64, 6).key
end
for m, open in pairs({survival = true, creative = true, spectator = false}) do
  assert(block_after(T.vault_key("inactive", false), m) == T.vault_key(open and "active" or "inactive", false), "vault for " .. m)
end
for m, wakes in pairs({survival = true, creative = false, spectator = false}) do
  local waiting = T.sp_key("waiting_for_players", false)
  assert((block_after(waiting, m) ~= waiting) == wakes, "trial spawner for " .. m)
end

-- no script may compare the mode with a number only
local files = assert(io.popen("ls mods/backport/scripts/lib/*.lua mods/backport/scripts/updates/*/*.lua"))
for path in files:lines() do
  local n = 0
  for line in io.lines(path) do
    n = n + 1
    if line:match("gamemode%s*[=~]=%s*%d") then
      assert(line:match('gamemode%s*[=~]=%s*"'), path .. ":" .. n .. " compares the game mode with a number only")
    end
  end
end
files:close()
print("Backport game modes: creative and spectator players are not hunted")
