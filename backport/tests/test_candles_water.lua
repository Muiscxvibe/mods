-- candles and the fluid layer (API 1.32 / world_access 1.12): water puts a lit candle out and blocks lighting; run from modloader-sdk
package.path = "mods/backport/scripts/?.lua;" .. package.path
local world, fluid, handlers = {}, {}, {}
local function k(x, y, z) return x .. "," .. y .. "," .. z end
lce = {
  block_state = function(_, x, y, z) return world[k(x, y, z)] end,
  get_block = function(_, x, y, z) return world[k(x, y, z)] and 1 or 0 end,
  set_block = function(_, x, y, z, key, d) world[k(x, y, z)] = key ~= "minecraft:air" and {key = key, data = d} or nil end,
  drop_item = function() end, resolve_item = function(key) return key == "minecraft:snowball" and 332 or 0 end, resolve_block = function() return 0 end,
  damage_held_item = function() end, consume_held_item = function() end,
  player = {state = function(p) return p end, get_slot = function(p) return p.held end},
  world = {get_fluid = function(x, y, z) return fluid[k(x, y, z)] end},
}
local candles = require("updates.caves_cliffs_1.candles")
candles.behaviour({live = function() return true end, on = function(n, f) handlers[n] = f end})
local lit_key, lit_d = candles.key_of("", 2, true)
local out_key = candles.key_of("", 2, false)
world[k(0, 4, 0)] = {key = "minecraft:stone"}
world[k(0, 5, 0)] = {key = lit_key, data = lit_d}
handlers.BlockNeighbor({level = 0, x = 0, y = 5, z = 0})
assert(world[k(0, 5, 0)].key == lit_key, "no water: stays lit")
fluid[k(0, 5, 0)] = 9
handlers.BlockNeighbor({level = 0, x = 0, y = 5, z = 0})
assert(world[k(0, 5, 0)].key == out_key, "still water puts the candle out: " .. tostring(world[k(0, 5, 0)].key))
-- Java 26.3 AbstractCandleBlock.onProjectileHit (bytecode 0-33): `if (!level.isClientSide() && projectile.isOnFire() && canBeLit(state)) setLit(level,
-- state, pos, true)`. It lights; it never puts out, whatever the projectile. CandleBlock.canBeLit (0-29) adds !WATERLOGGED.
do
  local burning, smoke = {ARROW = 100, COLD = 0}, {}
  lce.nbt = {value = function(p, path) assert(path == "Fire"); return burning[p], 0 end}
  lce.spawn_particles = function(...) smoke[#smoke + 1] = {...} end
  local lk, ld = candles.key_of("", 3, true)
  local ok, od = candles.key_of("", 3, false)
  local function hit(key, data, projectile, item, entity)
    world[k(2, 5, 0)] = {key = key, data = data}
    handlers.ProjectileHit({level = 0, x = 2, y = 5, z = 0, item_id = item, projectile = projectile, entity = entity})
    return world[k(2, 5, 0)].key
  end
  assert(hit(lk, ld, "COLD", 332) == lk, "a snowball leaves a lit candle lit")
  assert(hit(lk, ld, "COLD", 262) == lk and hit(lk, ld, "ARROW", 262) == lk, "so does an arrow")
  assert(hit(ok, od, "ARROW", 262) == lk and world[k(2, 5, 0)].data == ld, "a burning arrow lights all three candles")
  assert(hit(ok, od, "COLD", 262) == ok and hit(ok, od, nil, 262) == ok, "a cold one does not")
  assert(hit(ok, od, "ARROW", 262, "MOB") == ok, "an entity hit is not a block hit")
  fluid[k(2, 5, 0)] = 9
  assert(hit(ok, od, "ARROW", 262) == ok, "not under water")
  fluid[k(2, 5, 0)] = nil
  assert(#smoke == 0)
  -- CandleBlock.useItemOn 0-46 + AbstractCandleBlock.extinguish 28-35: an empty hand puts it out with one smoke per flame, rising at 0.1
  world[k(2, 5, 0)] = {key = lk, data = ld}
  assert(handlers.BlockUse({level = 0, x = 2, y = 5, z = 0, player = {selected_slot = 0, gamemode = "survival"}}) == true)
  assert(world[k(2, 5, 0)].key == ok and #smoke == 3 and smoke[1][3] == 2.5 and smoke[1][4] == 5 + 5 / 16 and smoke[1][5] == 10 / 16)
  assert(smoke[1][2] == 1 and smoke[1][6] == 0 and smoke[1][8] == 0.1 and smoke[1][10] == 1)
  -- the player state names the game mode: a creative player keeps the candle
  local used = 0
  local held_ids, consume = lce.resolve_item, lce.consume_held_item
  lce.resolve_item = function(key) return key == "backport:candle" and 900 or 0 end
  lce.consume_held_item = function() used = used + 1 end
  local H = {}
  candles.behaviour({live = function() return true end, on = function(n, f) H[n] = f end})
  for mode, want in pairs({creative = 0, survival = 1}) do
    used = 0
    world[k(2, 5, 0)] = {key = "backport:candle", data = 0}
    assert(H.BlockUse({level = 0, x = 2, y = 5, z = 0, player = {selected_slot = 0, gamemode = mode, held = {item_id = 900}}}) == true)
    assert(world[k(2, 5, 0)].data == 1 and used == want, "candle used in " .. mode)
  end

  -- the candle cake: the same rule; candleHit (hit y above 0.5) puts it out, a click on the cake eats it
  local cakes = require("updates.caves_cliffs_1.candle_cakes")
  local C, food, drops = {}, nil, 0
  cakes.behaviour({live = function() return true end, on = function(n, f) C[n] = f end})
  lce.set_food = function(_, f) food = f end
  local drop = lce.drop_item
  lce.drop_item = function() drops = drops + 1 end
  local cl, cld = cakes.key_of(1, true)
  local co, cod = cakes.key_of(1, false)
  world[k(2, 5, 0)] = {key = co, data = cod}
  C.ProjectileHit({level = 0, x = 2, y = 5, z = 0, item_id = 262, projectile = "ARROW"})
  assert(world[k(2, 5, 0)].key == cl and world[k(2, 5, 0)].data == cld, "a burning arrow lights the candle cake")
  C.ProjectileHit({level = 0, x = 2, y = 5, z = 0, item_id = 332, projectile = "COLD"})
  assert(world[k(2, 5, 0)].key == cl)
  local hungry = {selected_slot = 0, gamemode = "survival", food = 10, saturation = 0}
  assert(C.BlockUse({level = 0, x = 2, y = 5, z = 0, player = hungry, hit_y = 0.8}) == true and world[k(2, 5, 0)].key == co, "a click on the candle puts it out")
  world[k(2, 5, 0)] = {key = cl, data = cld}
  assert(C.BlockUse({level = 0, x = 2, y = 5, z = 0, player = hungry, hit_y = 0.3}) == true)
  assert(world[k(2, 5, 0)].key == "minecraft:cake" and food == 12 and drops == 1, "a click on a lit cake's side eats it")
  -- Player.canEat 0-29: abilities.invulnerable eats without being hungry
  world[k(2, 5, 0)] = {key = co, data = cod}
  assert(not C.BlockUse({level = 0, x = 2, y = 5, z = 0, player = {selected_slot = 0, gamemode = "survival", food = 20}, hit_y = 0.3}))
  assert(C.BlockUse({level = 0, x = 2, y = 5, z = 0, player = {selected_slot = 0, gamemode = "creative", food = 20}, hit_y = 0.3}) == true)
  lce.resolve_item, lce.consume_held_item, lce.drop_item, lce.nbt, lce.spawn_particles = held_ids, consume, drop, nil, nil
end
fluid[k(0, 5, 0)] = 8 | (2 << 12)
assert(candles.waterlogged(0, 5, 0), "flowing water counts")
fluid[k(0, 5, 0)] = 0
assert(not candles.waterlogged(0, 5, 0), "empty layer")
lce.world.get_fluid = nil
assert(not candles.waterlogged(0, 5, 0), "no fluid API (server): never waterlogged")
-- Verify what reaches the SDK rather than inspecting the authors' input.
-- Retail glass-like transparent blocks displace water unless explicitly opted in.
local D, registry = require("lib.blockdef"), require("lib.registry")
local defs, blocks = {}, {}
for _, path in ipairs({"caves_cliffs_1.candles", "caves_cliffs_1.tinted_glass", "caves_cliffs_1.dripleaf",
                        "tricky_trials.copper_grate", "wild.mangrove_wood", "nether.chain_soul_lantern",
                        "copper_age.copper_lantern_chain"}) do
  local def = require("updates." .. path)
  defs[#defs + 1] = {id = def.id, blocks = def.blocks}
end
defs[#defs + 1] = {id = "dry_probe", blocks = {D.block("backport:dry_probe", "Dry", {no_fluid = true})}}
local report = registry.apply({register_block = function(b) blocks[b.key] = b; return true, 0 end}, defs, {})
assert(#report.refused == 0)
for _, b in ipairs(candles.blocks) do
  assert(blocks[b.key].waterloggable == true, "candle fluid flag lost: " .. b.key)
end
local function wet(key)
  local b = assert(blocks["backport:" .. key], key)
  assert(b.waterloggable and not b.no_fluid, key)
  return b
end
for _, stage in ipairs({"", "exposed_", "weathered_", "oxidized_"}) do
  for _, wax in ipairs({"", "waxed_"}) do
    local prefix = wax .. stage .. "copper_"
    assert(wet(prefix .. "grate").transparent)
    assert(wet(prefix .. "lantern").light_emission == 15)
    assert(wet(prefix .. "chain").placement == 2)
  end
end
assert(wet("soul_lantern").light_emission == 10 and wet("iron_chain").placement == 2)
for _, key in ipairs({"mangrove_roots", "big_dripleaf", "big_dripleaf_unstable", "big_dripleaf_partial",
                      "big_dripleaf_full", "big_dripleaf_stem"}) do assert(wet(key).transparent) end
assert(blocks["backport:dry_probe"].no_fluid and not blocks["backport:dry_probe"].waterloggable)
local tinted = blocks["backport:tinted_glass"]
assert(tinted.transparent and tinted.blocks_light and not tinted.waterloggable, "tinted glass must remain see-through but block light")
for key, b in pairs(blocks) do
  if key ~= "backport:tinted_glass" then assert(not b.blocks_light, key) end
end
assert(not blocks["backport:muddy_mangrove_roots"].waterloggable)
print("Candle extinguishing and registered waterlogging flags passed")
