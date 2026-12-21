-- Deepslate redstone ore against Java 26.3 RedStoneOreBlock (bytecode of net.minecraft.world.level.block.RedStoneOreBlock):
--   stepOn 2-11: isSteppingCarefully() (sneaking) skips interact; useItemOn 1-60: interact, then PASS for a BlockItem that can be placed,
--   else SUCCESS; randomTick 1-32: LIT off, no other way to dim; Blocks 10691-10696: randomTicks, litBlockEmission(9).
package.path = "mods/backport/scripts/?.lua;" .. package.path
local world, h, calls = {}, {}, {particles = {}, schedule = 0}
local function k(x, y, z) return x .. "," .. y .. "," .. z end
local players = {
  P = {name = "P", x = 2.5, y = 9, z = 4.5, sneaking = false, selected_slot = 0, dimension = "overworld", held = {item_id = 0, aux = 0}},
  Q = {name = "Q", x = 300, y = 9, z = 4.5, sneaking = false, selected_slot = 0, dimension = "overworld", held = {item_id = 0, aux = 0}},
}
lce = {
  resolve_item = function() return 0 end, resolve_block = function() return 0 end,
  block_state = function(level, x, y, z) assert(level == "L"); local b = world[k(x, y, z)]; return b and b.key and b or nil end,
  get_block = function(_, x, y, z) local b = world[k(x, y, z)]; return b and b.stock or 0 end,
  set_block = function(_, x, y, z, key, data) world[k(x, y, z)] = {key = key, data = data} end,
  schedule = function() calls.schedule = calls.schedule + 1 end,
  spawn_particles = function(...) calls.particles[#calls.particles + 1] = {...} end,
  player = {state = function(p) return players[p] end, get_slot = function(p) return players[p].held end, list = function() return {"P", "Q"} end},
}
local def = require("updates.caves_cliffs_1.deepslate_ores")
def.behaviour({live = function() return true end, on = function(n, f) h[n] = f end})
local DARK, LIT = "backport:deepslate_redstone_ore", "backport:deepslate_redstone_ore_lit"
local blocks = {}
for _, b in ipairs(def.blocks) do blocks[b.key] = b end
local b = assert(blocks[LIT], "a lit state is registered")
assert(b.light_emission == 9 and b.random_tick and b.no_item and b.texture == DARK, "light 9, random ticks, the same picture, no item")
assert(not blocks[DARK].random_tick and not blocks[DARK].light_emission, "the unlit ore neither ticks nor glows")
assert(b.hardness_milli == 4500 and b.resistance_milli == 3000 and b.harvest_tier == 3, "strength(4.5, 3)")
assert(b.loot[1].item == DARK and b.loot[1].when == "silk" and b.loot[2].item == "minecraft:redstone" and b.loot[2].when == "no_silk", "the ore's loot")
assert(def.XP[LIT] == def.XP[DARK], "1..5 experience in both states")

local function ore(key) world[k(2, 8, 4)] = {key = key or DARK, data = 0}; calls.particles = {} end
local function key() return world[k(2, 8, 4)].key end
local function at(t) t.level, t.x, t.y, t.z = "L", 2, 8, 4; return t end

assert(h.BlockEntityInside == nil, "a full cube is never entered: contact is not the trigger")
ore(); h.BlockStepOn(at{entity = "P", player = "P"})
assert(key() == LIT and calls.schedule == 0, "stepping on it lights it, with no timer")
assert(#calls.particles == 6, "one dust per open face")
players.P.sneaking = true
ore(); h.BlockStepOn(at{entity = "P", player = "P"})
assert(key() == DARK and #calls.particles == 0, "sneaking players do not light it")
players.P.sneaking = false
ore(); h.BlockStepOn(at{entity = "COW", player = "COW"})
assert(key() == LIT and #calls.particles == 0, "a mob lights it; only a client's own player draws the dust")
h.BlockTick(at{})
assert(key() == DARK, "a random tick dims it")
h.BlockTick(at{})
assert(key() == DARK, "a dark ore stays dark")
ore(LIT); h.BlockStepOn(at{entity = "P", player = "P"})
assert(key() == LIT and #calls.particles == 6, "a lit ore only draws dust")

-- the dust: 0.5625 from the centre along the face's axis, anywhere on the other two; hidden faces draw none
world[k(2, 7, 4)] = {stock = 1}              -- stone below
world[k(3, 8, 4)] = {stock = 20}             -- glass to the east is not a solid render block
ore(LIT); h.BlockStepOn(at{entity = "P", player = "P"})
assert(#calls.particles == 5, "no dust through stone, but through glass")
local up
for _, p in ipairs(calls.particles) do
  assert(p[1] == "L" and p[2] == 11 and p[6] == 0, "red dust with no velocity")
  if p[4] == 8 + 0.5 + 0.5625 then up = p end
end
assert(up and up[3] >= 2 and up[3] < 3 and up[5] >= 4 and up[5] < 5, "the dust above the ore")
world[k(2, 7, 4)], world[k(3, 8, 4)] = nil, nil

-- use
local function use(id, aux, sneak)
  ore(); players.P.held, players.P.sneaking = {item_id = id, aux = aux or 0}, sneak or false
  return h.BlockUse(at{player = "P"})
end
assert(use(0) == true and key() == LIT, "an empty hand lights it")
assert(use(259) == true and key() == LIT, "flint and steel lights the ore instead of a fire")
assert(use(1) == nil and key() == LIT, "stone lights it and is placed")
for _, id in ipairs({331, 324, 1128, 0x7000 + 400}) do assert(use(id) == nil and key() == LIT, "a block item is placed: " .. id) end
assert(use(351, 3) == nil and use(351, 15) == true, "cocoa beans are placed, bone meal is not used")
assert(use(259, 0, true) == nil and key() == DARK, "sneaking with an item in hand skips the ore")
assert(use(0, 0, true) == true and key() == LIT, "sneaking with an empty hand does not")
players.P.sneaking = false

-- display ticks (ClientLevel.animateTick 29-54): 667 tries in 16 and 667 in 32 blocks
local R = require("lib.redstone_ore")
assert(math.abs(R.display_rate(0, 0, 0) - 667 * (1 / 4096 + 1 / 32768)) < 1e-12)
assert(R.display_rate(16, 0, 0) > 0 and R.display_rate(32, 0, 0) == 0)
ore(); h.BlockStepOn(at{entity = "COW", player = "COW"}); calls.particles = {}
local random = math.random
math.random = function(...) return select("#", ...) > 0 and random(...) or 0 end
h.PlayerTick({player = "Q"}); assert(#calls.particles == 0, "a far player sees nothing")
h.PlayerTick({player = "P"}); assert(#calls.particles == 6, "a lit ore near a player shows dust")
math.random = function(...) return select("#", ...) > 0 and random(...) or 0.999 end
h.PlayerTick({player = "P"}); assert(#calls.particles == 6)
math.random = function(...) return select("#", ...) > 0 and random(...) or 0 end
h.BlockTick(at{}); h.PlayerTick({player = "P"}); assert(#calls.particles == 6, "none once it is dark")
math.random = random
-- another block in the cell is never touched
world[k(2, 8, 4)] = {key = "backport:tuff", data = 0}
h.BlockStepOn(at{entity = "P", player = "P"}); h.BlockTick(at{})
assert(key() == "backport:tuff" and h.BlockUse(at{player = "P"}) == nil)
print("Deepslate redstone ore: RedStoneOreBlock triggers, light, dust and dimming passed")
