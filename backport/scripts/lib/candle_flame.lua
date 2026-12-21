-- What CandleBlock and CandleCakeBlock share through AbstractCandleBlock (Java 26.3).
local P = require("lib.particles")
local M = {}

-- AbstractCandleBlock.onProjectileHit lights an unlit candle when Projectile.isOnFire(). Nothing else about the projectile matters:
-- a snowball, an egg or a cold arrow changes nothing. Entity.isOnFire on the server is remainingFireTicks > 0, saved as "Fire".
function M.burning(projectile)
  if not projectile or not (lce.nbt and lce.nbt.value) then return false end
  local ok, fire = pcall(lce.nbt.value, projectile, "Fire")
  return ok and type(fire) == "number" and fire > 0
end

-- PARTICLE_OFFSETS of CandleBlock (by candle count) and CandleCakeBlock, in sixteenths.
M.OFFSETS = {
  {{8, 8, 8}},
  {{6, 7, 8}, {10, 8, 7}},
  {{8, 5, 10}, {6, 7, 8}, {9, 8, 7}},
  {{7, 5, 9}, {10, 7, 9}, {6, 7, 6}, {9, 8, 6}},
}
M.CAKE_OFFSETS = {{8, 16, 8}}

-- AbstractCandleBlock.extinguish: one smoke particle per flame, moving up at 0.1 (count 0 = the offsets are the velocity).
function M.smoke(level, x, y, z, offsets)
  if not lce.spawn_particles then return end
  for _, o in ipairs(offsets) do
    pcall(lce.spawn_particles, level, P.smoke, x + o[1] / 16, y + o[2] / 16, z + o[3] / 16, 0, 0, 0.1, 0, 1)
  end
end

-- lce.play_sound takes whole blocks. volume above 1 only reaches farther (Java: SoundEngine clamps the gain to 1, the distance is times the volume).
local function sound(level, x, y, z, key, volume, pitch, distance)
  if not lce.play_sound then return end
  volume, pitch = volume or 1, math.max(0.5, math.min(2, pitch or 1))   -- SoundEngine.calculatePitch
  pcall(lce.play_sound, level, x, y, z, key, {volume = math.min(1, volume), pitch = pitch, range = (distance or 16) * math.max(1, volume)})
end
M.sound = sound
local function r() return math.random() end

-- AbstractCandleBlock.extinguish: the smoke, then CANDLE_EXTINGUISH at volume 1, pitch 1. sounds.json gives each of its three files at volume 1 or 0.9 and
-- pitch 1, 0.9 or 1.1; the files are the sound's own variants (backport:candle_extinguish, .v2, .v3).
function M.extinguish(level, x, y, z, offsets)
  M.smoke(level, x, y, z, offsets)
  sound(level, x, y, z, "backport:candle_extinguish", ({1, 0.9})[math.random(2)], ({1, 0.9, 1.1})[math.random(3)])
end
-- FlintAndSteelItem.useOn: FLINTANDSTEEL_USE, pitch random x 0.4 + 0.8; FireChargeItem.playSound: FIRECHARGE_USE, pitch (random - random) x 0.2 + 1
function M.ignite(level, x, y, z, charge)
  if charge then sound(level, x, y, z, "mob.ghast.fireball", 1, (r() - r()) * 0.2 + 1)
  else sound(level, x, y, z, "fire.ignite", 1, r() * 0.4 + 0.8) end
end
-- BlockItem.place: the block's place sound at (volume + 1) / 2 and pitch x 0.8 (SoundType CANDLE: volume 1, pitch 1)
function M.placed(level, x, y, z) sound(level, x, y, z, "backport:candle_break", 1, 0.8) end

-- ---- AbstractCandleBlock.animateTick: every client's random display ticks around its player (lib/redstone_ore.lua has the rate) ------------------------
-- The lit candles are known from the clicks and random ticks that touch them and kept in the world's store, so they burn on after a reload.
-- lit(state) -> the flame offsets of a lit block, nil for anything else.
local STORE, MOST = "lit_candles", 400
local known, order, kinds, dirty, ready = {}, {}, {}, false, false
local function name(d, x, y, z) return d .. ":" .. x .. "," .. y .. "," .. z end
local function slot() local w = lce.world and lce.world.state and lce.world.state(); return w and w.dimension_slot end
local function load()
  if ready then return end
  ready = true
  local ok, text = pcall(function() return lce.store.get(STORE) end)
  for d, x, y, z in (ok and type(text) == "string" and text or ""):gmatch("(%d+):(%-?%d+),(%-?%d+),(%-?%d+);") do
    local k = name(d, x, y, z)
    if not known[k] then known[k] = {d = tonumber(d), x = tonumber(x), y = tonumber(y), z = tonumber(z)}; order[#order + 1] = k end
  end
end
local function save()
  if not dirty then return end
  dirty = false
  local out = {}
  for _, k in ipairs(order) do out[#out + 1] = k .. ";" end
  local text = table.concat(out)
  while #text > 7000 do text = text:gsub("^[^;]*;", "", 1) end
  pcall(function() lce.store.set(STORE, text ~= "" and text or nil) end)
end
local function forget(k)
  if not known[k] then return end
  known[k] = nil; dirty = true
  for i, v in ipairs(order) do if v == k then table.remove(order, i); break end end
end
function M.burning_at(x, y, z)   -- in a server frame of the block's level
  local d = slot()
  if not d then return end
  load()
  local k = name(d, x, y, z)
  if known[k] then return end
  known[k] = {d = d, x = x, y = y, z = z}; order[#order + 1] = k; dirty = true
  if #order > MOST then forget(order[1]) end
end
-- one display tick: per flame smoke at 0.3, the ambient sound at 0.17 (volume 1 + random, pitch random x 0.7 + 0.3, heard from three blocks) and the small flame
function M.animate(level, x, y, z, offsets, rand)
  rand = rand or r
  local MP = require("lib.mod_particles")
  for _, o in ipairs(offsets) do
    local px, py, pz = x + o[1] / 16, y + o[2] / 16, z + o[3] / 16
    local chance = rand()
    if chance < 0.3 then
      if lce.spawn_particles then pcall(lce.spawn_particles, level, P.smoke, px, py, pz, 0, 0, 0, 0, 0) end
      if chance < 0.17 then
        -- sounds.json: each of the nine files as it is, at volume 0.7 and pitch 0.8, and at 0.8 and 0.9
        local k = ({{1, 1}, {0.7, 0.8}, {0.8, 0.9}})[math.min(3, math.floor(rand() * 3) + 1)]
        sound(level, x, y, z, "backport:candle_ambient", (1 + rand()) * k[1], (rand() * 0.7 + 0.3) * k[2], 3)
      end
    end
    local function s() return (rand() - rand()) * 0.05 end   -- RisingParticle spreads its start
    MP.spawn(level, "backport:small_flame", px + s(), py + s(), pz + s(), 0, 0, 0, 0, 0)
  end
end
-- register a block family once: lit(state) as above; wires the display ticks and the store
function M.display(ctx, lit)
  kinds[#kinds + 1] = lit
  local function offsets_of(st) for _, f in ipairs(kinds) do local o = f(st); if o then return o end end end
  ctx.on("BlockTick", function(e)   -- a lit candle this session has not seen (set by a command, or older than the store)
    if ctx.live() and e.level and lit(lce.block_state(e.level, e.x, e.y, e.z)) then M.burning_at(e.x, e.y, e.z) end
  end)
  if #kinds > 1 then return end   -- one loop serves candles and candle cakes
  local rate_of = require("lib.redstone_ore").display_rate
  ctx.on("PlayerTick", function(e)
    if not ctx.live() or not e.player then return end
    load(); save()
    if not next(known) then return end
    local ps, d = lce.player.state(e.player), slot()
    if not ps or not ps.x or not d then return end
    local bx, by, bz = math.floor(ps.x), math.floor(ps.y), math.floor(ps.z)
    local function dist(p, g) return (g.x + 0.5 - p.x) ^ 2 + (g.y + 0.5 - p.y) ^ 2 + (g.z + 0.5 - p.z) ^ 2 end
    local function nearest(g)   -- the server's particles reach every player near them: the nearest one draws
      for _, h in ipairs(lce.player.list and lce.player.list() or {}) do
        local o = lce.player.state(h)
        if o and o.x and o.name ~= ps.name and o.dimension == ps.dimension then
          local a, b = dist(o, g), dist(ps, g)
          if a < b or (a == b and tostring(o.name) < tostring(ps.name)) then return false end
        end
      end
      return true
    end
    local gone
    for k, g in pairs(known) do
      if g.d == d and math.abs(g.x - bx) < 32 and math.abs(g.y - by) < 32 and math.abs(g.z - bz) < 32 then
        local rate = rate_of(g.x - bx, g.y - by, g.z - bz)
        if rate > 0 and r() < rate and nearest(g) then
          local st = lce.block_state(e.level, g.x, g.y, g.z)
          local o = offsets_of(st)
          if o then M.animate(e.level, g.x, g.y, g.z, o)
          else
            local id = lce.get_block(e.level, g.x, g.y, g.z)
            if st or (type(id) == "number" and id >= 0) then gone = gone or {}; gone[#gone + 1] = k end   -- an unloaded cell answers nothing
          end
        end
      end
    end
    for _, k in ipairs(gone or {}) do forget(k) end
  end)
  ctx.on("WorldUnload", function() known, order, dirty, ready = {}, {}, false, false end)
end

-- ---- what puts a flame out from outside: out(level, x, y, z, ask) of every family is asked for the cell; ask = only say whether it burns ----------------------------------------------------
local dousers = {}
local function douse(level, x, y, z) for _, f in ipairs(dousers) do if f(level, x, y, z) then return true end end end
M.douse = douse
-- AbstractThrownPotion.onHitBlock with a potion of #douses_fire (water): the block hit, the one in front of its hit side and the four around that one.
-- 1.95 tells a mod only that the thrown potion is gone; its last step (position - motion .. position, ThrowableEntity's drag 0.99 and gravity 0.05) is walked
-- cell by cell to the block it hit. solid(x, y, z) -> hit?, own box optional {x0, y0, z0, x1, y1, z1} in blocks.
local AXES = {"x", "y", "z"}
function M.potion_hit(p, m, solid)
  local v = {x = m.x / 0.99, y = (m.y + 0.05) / 0.99, z = m.z / 0.99}
  local a = {x = p.x - v.x, y = p.y - v.y, z = p.z - v.z}
  local cell, t, side = {x = math.floor(a.x), y = math.floor(a.y), z = math.floor(a.z)}, 0, nil
  for _ = 1, 16 do
    local next_t, axis = math.huge, nil
    for _, c in ipairs(AXES) do
      if math.abs(v[c]) > 1e-9 then
        local edge = v[c] > 0 and cell[c] + 1 or cell[c]
        local n = (edge - a[c]) / v[c]
        if n < next_t then next_t, axis = n, c end
      end
    end
    if not axis or next_t > 1.05 then return nil end
    cell[axis] = cell[axis] + (v[axis] > 0 and 1 or -1); t = next_t; side = {axis, v[axis] > 0 and -1 or 1}
    if solid(cell.x, cell.y, cell.z) then return cell, side end
  end
end
function M.splash(level, cell, side)
  local front = {x = cell.x, y = cell.y, z = cell.z}
  front[side[1]] = front[side[1]] + side[2]
  douse(level, front.x, front.y, front.z)
  douse(level, cell.x, cell.y, cell.z)
  for _, d in ipairs({{0, -1}, {1, 0}, {0, 1}, {-1, 0}}) do douse(level, front.x + d[1], front.y, front.z + d[2]) end
end
function M.dousable(ctx, out)
  dousers[#dousers + 1] = out
  if #dousers > 1 then return end
  -- AbstractCandleBlock.onExplosionHit: an explosion that triggers blocks (wind charges, the mace's Wind Burst)
  require("lib.wind").on_burst(function(level, reach)
    if not ctx.live() then return end
    reach(function(x, y, z) for _, f in ipairs(dousers) do if f(level, x, y, z, true) then return true end end end, function(x, y, z) douse(level, x, y, z) end)
  end)
  local flying = {}
  ctx.on("EntitySpawn", function(e)
    if not ctx.live() or not e.entity or not tostring(e.type or ""):find("potion", 1, true) then return end
    flying[e.entity] = true
  end)
  ctx.on("EntityDespawn", function(e)
    if not e.entity or not flying[e.entity] then return end
    flying[e.entity] = nil
    if not ctx.live() or not (lce.nbt and lce.nbt.value) then return end
    local function v(path) local ok, n = pcall(lce.nbt.value, e.entity, path); return ok and n or nil end
    if not tostring(v("Potion/tag/Potion") or ""):find("^minecraft:water$") then return end
    local p, m = {x = v("Pos[0]"), y = v("Pos[1]"), z = v("Pos[2]")}, {x = v("Motion[0]"), y = v("Motion[1]"), z = v("Motion[2]")}
    if not (type(p.x) == "number" and type(p.y) == "number" and type(p.z) == "number" and type(m.x) == "number" and type(m.y) == "number" and type(m.z) == "number") then return end
    local cell, side = M.potion_hit(p, m, function(x, y, z) local id = lce.get_block(e.level, x, y, z); return type(id) == "number" and id > 0 and id & 0xfff ~= 8 and id & 0xfff ~= 9 end)
    if cell then M.splash(e.level, cell, side) end
  end)
  ctx.on("WorldUnload", function() flying = {} end)
end

function M.creative(player)
  local s = lce.player.state(player)
  return s ~= nil and (s.gamemode == "creative" or s.gamemode == 1)
end

return M
