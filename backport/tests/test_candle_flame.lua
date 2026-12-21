-- AbstractCandleBlock / CandleBlock / CandleCakeBlock of Java 26.3 beyond lighting: what puts a flame out, the display ticks and the sounds. Run from modloader-sdk.
package.path = "mods/backport/scripts/?.lua;" .. package.path
local world, handlers, sounds, smoke, flames, store = {}, {}, {}, {}, {}, {}
local function k(x, y, z) return x .. "," .. y .. "," .. z end
local function at(x, y, z) return world[k(x, y, z)] end
local me = {name = "A", x = 0.5, y = 64, z = 0.5, selected_slot = 0, gamemode = "survival", dimension = "overworld"}
local nbt, items = {}, {["minecraft:flint_and_steel"] = 259, ["minecraft:fire_charge"] = 385, ["backport:candle"] = 900}
lce = {
  block_state = function(_, x, y, z) return at(x, y, z) end, get_block = function(_, x, y, z) local b = at(x, y, z); return b and (b.id or 1) or 0 end,
  set_block = function(_, x, y, z, key, d) world[k(x, y, z)] = key ~= "minecraft:air" and {key = key, data = d} or nil end,
  drop_item = function() end, resolve_item = function(key) return items[key] or 0 end, resolve_block = function() return 0 end,
  damage_held_item = function() end, consume_held_item = function() end,
  play_sound = function(_, x, y, z, key, o) assert(math.type(x) == "integer" and math.type(y) == "integer" and math.type(z) == "integer"); sounds[#sounds + 1] = {key = key, at = k(x, y, z), o = o or {}}; return 0 end,
  spawn_particles = function(_, id, x, y, z, n, dx, dy, dz, s) smoke[#smoke + 1] = {id = id, x = x, y = y, z = z, dy = dy * s} return 0 end,
  register_particle_type = function(s) return 1 end, spawn_particle = function(_, key, x, y, z) flames[#flames + 1] = {key = key, x = x, y = y, z = z}; return 0 end,
  player = {state = function() return me end, get_slot = function() return me.held end, list = function() return {me} end},
  store = {get = function(key) return store[key] end, set = function(key, v) store[key] = v; return true end},
  world = {get_fluid = function() return 0 end, state = function() return {dimension_slot = 0} end},
  nbt = {value = function(e, path) return nbt[e] and nbt[e][path] end},
}
require("lib.mod_particles").register()
local ctx = {live = function() return true end, on = function(n, f) handlers[n] = handlers[n] or {}; table.insert(handlers[n], f) end}
local function fire(n, e) local out; for _, f in ipairs(handlers[n] or {}) do out = f(e) or out end return out end
local candles, cakes, Flame, W = require("updates.caves_cliffs_1.candles"), require("updates.caves_cliffs_1.candle_cakes"), require("lib.candle_flame"), require("lib.wind")
candles.behaviour(ctx); cakes.behaviour(ctx)
local function put(x, y, z, count, lit) local key, d = candles.key_of("", count, lit); world[k(x, y, z)] = {key = key, data = d} end
local function lit(x, y, z) local c = candles.kind_of(at(x, y, z)) or cakes.kind_of(at(x, y, z)); return c and c.lit end
local function reset() world, sounds, smoke, flames = {}, {}, {}, {} end

-- AbstractThrownPotion.onHitBlock (69-123): the hit block, the one in front of its side, the four around that one; a floor hit beside the candles
local function throw(potion, px, py, pz, mx, my, mz)
  nbt.P = {["Potion/tag/Potion"] = potion, ["Pos[0]"] = px, ["Pos[1]"] = py, ["Pos[2]"] = pz, ["Motion[0]"] = mx, ["Motion[1]"] = my, ["Motion[2]"] = mz}
  fire("EntitySpawn", {entity = "P", type = "thrown_potion"}); fire("EntityDespawn", {entity = "P", level = "L"})
end
local function floor()
  reset()
  for x = -3, 3 do for z = -3, 3 do world[k(x, 63, z)] = {key = "minecraft:stone"} end end
  put(1, 64, 0, 3, true); put(-1, 64, 0, 1, true); put(0, 64, 1, 1, true); put(1, 64, 1, 1, true); put(2, 64, 0, 1, true)
end
floor(); throw("minecraft:water", 0.5, 63.6, 0.5, 0, -0.6, 0)
assert(not lit(1, 64, 0) and not lit(-1, 64, 0) and not lit(0, 64, 1), "the four around the landing go out")
assert(lit(1, 64, 1) and lit(2, 64, 0), "a diagonal one and one two away burn on")
assert(#smoke == 5 and smoke[1].dy == 0.1 and #sounds == 3 and sounds[1].key == "backport:candle_extinguish", "one smoke a flame and one sound a block (extinguish)")
for _, s in ipairs(sounds) do assert(s.o.volume >= 0.9 and s.o.volume <= 1 and s.o.pitch >= 0.9 and s.o.pitch <= 1.1 and s.o.range == 16) end
for _, other in ipairs({"minecraft:awkward", "minecraft:swiftness", "minecraft:strong_harming"}) do floor(); throw(other, 0.5, 63.6, 0.5, 0, -0.6, 0); assert(lit(1, 64, 0), other .. " is not in #douses_fire") end
floor(); throw(nil, 0.5, 63.6, 0.5, 0, -0.6, 0); assert(lit(1, 64, 0))
-- a wall: hit side west of the block at x = 2 -> front cell x = 1
floor(); world[k(2, 64, 0)] = {key = "minecraft:stone"}; put(1, 64, -1, 1, true); throw("minecraft:water", 2.3, 64.5, 0.5, 0.8, -0.05, 0)
assert(not lit(1, 64, 0) and not lit(1, 64, 1) and not lit(1, 64, -1) and lit(-1, 64, 0), "around the cell in front of the wall")

-- AbstractCandleBlock.onExplosionHit with Explosion.canTriggerBlocks: the player's wind charge (radius 1.2) reaches 1.8 blocks at most, cells behind bedrock never
local function burst(radius) W.burst("L", 0.5, 64.5, 0.5, radius) end
reset(); put(1, 64, 0, 2, true); put(4, 64, 0, 1, true); world[k(0, 64, 1)] = {key = cakes.key_of(1, true)}; put(0, 65, 0, 1, false)
burst(1.2); assert(not lit(1, 64, 0) and not lit(0, 64, 1) and lit(4, 64, 0) and not lit(0, 65, 0), "wind charge")
put(1, 64, 0, 2, true); burst(3.0); assert(not lit(1, 64, 0), "the breeze's")
reset(); for dy = -1, 1 do for dz = -1, 1 do world[k(1, 64 + dy, dz)] = {key = "minecraft:bedrock", id = 7} end end
put(2, 64, 0, 1, true); burst(1.2); assert(lit(2, 64, 0), "bedrock stops the rays (#blocks_wind_charge_explosions)")
local n = 0; for _ in pairs(W.exploded(0.5, 0.5, 0.5, 1.2, nil, function() return 1 end)) do n = n + 1 end
assert(n > 27 and n < 125, "1.56 of power: seven steps of 0.3")

-- the clicks' sounds: placing one more, flint and steel, a fire charge, the empty hand
reset(); put(0, 64, 0, 1, false); me.held = {item_id = 900}
local ev = {level = "L", x = 0, y = 64, z = 0, player = "A"}
assert(fire("BlockUse", ev) and sounds[1].key == "backport:candle_break" and sounds[1].o.pitch == 0.8, "BlockItem.place: the place sound at pitch 0.8")
me.held = {item_id = 259}; fire("BlockUse", ev); assert(lit(0, 64, 0) and sounds[2].key == "fire.ignite" and sounds[2].o.pitch >= 0.8 and sounds[2].o.pitch <= 1.2)
me.held = nil; fire("BlockUse", ev); assert(not lit(0, 64, 0) and sounds[3].key == "backport:candle_extinguish")
me.held = {item_id = 385}; fire("BlockUse", ev); assert(sounds[4].key == "mob.ghast.fireball" and sounds[4].o.pitch >= 0.8 and sounds[4].o.pitch <= 1.2, "FIRECHARGE_USE")
world[k(5, 64, 5)] = {key = "minecraft:cake", id = 92}
assert(fire("ItemUseOn", {level = "L", x = 5, y = 64, z = 5, item_id = 900, player = "A"}) and sounds[5].key == "backport:cake_add_candle")
local ST = require("lib.sound_types")
assert(ST.for_key("backport:white_candle")["break"] == "backport:candle_break#dig.cloth" and ST.for_key("backport:lit_candles_3_b").step == "backport:candle_step#step.cloth" and ST.for_key("backport:candle_cake_lit") == nil)

-- AbstractCandleBlock.animateTick: smoke under 0.3, the ambient sound under 0.17, the small flame always
local function seq(...) local v, i = {...}, 0; return function() i = i + 1; return v[i] or 0.5 end end
smoke, sounds, flames = {}, {}, {}
Flame.animate("L", 0, 64, 0, Flame.OFFSETS[1], seq(0.5)); assert(#smoke == 0 and #sounds == 0 and #flames == 1 and flames[1].key == "backport:small_flame" and flames[1].y == 64.5)
Flame.animate("L", 0, 64, 0, Flame.OFFSETS[1], seq(0.2)); assert(#smoke == 1 and smoke[1].dy == 0 and #sounds == 0 and #flames == 2)
Flame.animate("L", 0, 64, 0, Flame.OFFSETS[1], seq(0.1, 0, 0.5, 0.9)); assert(#smoke == 2 and #sounds == 1 and #flames == 3)
assert(sounds[1].key == "backport:candle_ambient" and sounds[1].o.volume == 1 and sounds[1].o.range == 4.5 and math.abs(sounds[1].o.pitch - 0.93) < 1e-9, "volume 1.5 is heard from 3 x 1.5 blocks")
Flame.animate("L", 0, 64, 0, Flame.OFFSETS[4], seq()); assert(#flames == 7, "a flame for each candle")
-- around the player, near the rate of ClientLevel.animateTick; stored with the world; gone when the candle is
flames = {}
for _ = 1, 4000 do fire("PlayerTick", {player = "A", level = "L"}) end
local want = 4000 * require("lib.redstone_ore").display_rate(0, 0, 0) * 2
assert(math.abs(#flames - want) < want * 0.25, ("two flames a display tick: %d, expected about %.0f"):format(#flames, want))
assert(store.lit_candles == "0:0,64,0;", "kept with the world: " .. tostring(store.lit_candles))
fire("WorldUnload", {}); flames = {}
for _ = 1, 400 do fire("PlayerTick", {player = "A", level = "L"}) end
assert(#flames > 0, "burns on after a reload")
world[k(0, 64, 0)] = {key = "minecraft:stone"}; for _ = 1, 400 do fire("PlayerTick", {player = "A", level = "L"}) end
flames = {}; assert(store.lit_candles == nil, "forgotten when it is gone")
put(3, 64, 0, 1, true); fire("BlockTick", {level = "L", x = 3, y = 64, z = 0}); for _ = 1, 400 do fire("PlayerTick", {player = "A", level = "L"}) end
assert(#flames > 0, "a candle lit by other means is found by its random tick")
print("candle flame: dousing, wind bursts, display ticks and sounds OK")
