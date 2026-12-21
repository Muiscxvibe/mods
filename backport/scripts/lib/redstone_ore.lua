-- RedStoneOreBlock (Java 26.3) for ores that cannot keep LIT as a state: 1.95 light belongs to the block, so lit is a block of its own.
--   attack / stepOn (not isSteppingCarefully) / useItemOn -> interact: LIT on, light 9
--   randomTick: LIT off (only the lit state ticks); there is no timer
--   spawnParticles: one redstone dust just outside each face whose neighbour is not a solid render block
--   animateTick: a lit ore does the same whenever the client's random display tick picks it
-- Not here: attack (starting to break the ore). The SDK has no event for it; LCE_EV_BLOCK_BREAK comes when the block is already going.
local P = require("lib.particles")
local Solid = require("lib.solid_render")
local BlockItems = require("lib.block_items")
local M = {}
M.LIGHT = 9

local FACES = {{0, -1, 0}, {0, 1, 0}, {0, 0, -1}, {0, 0, 1}, {-1, 0, 0}, {1, 0, 0}}   -- Direction.values()
-- the dust of one spawnParticles call: {x, y, z} per open face
function M.dust(x, y, z, solid, rand)
  local out = {}
  for _, d in ipairs(FACES) do
    if not solid(x + d[1], y + d[2], z + d[3]) then
      local function at(step) return step ~= 0 and 0.5 + 0.5625 * step or rand() end
      out[#out + 1] = {x + at(d[1]), y + at(d[2]), z + at(d[3])}
    end
  end
  return out
end
-- ClientLevel.animateTick: 667 tries within 16 blocks and 667 within 32, each axis offset nextInt(r) - nextInt(r). The expected number of
-- hits per tick on one block at this offset from the player's block.
function M.display_rate(dx, dy, dz)
  local n = 0
  for _, r in ipairs({16, 32}) do
    local p = 667
    for _, d in ipairs({dx, dy, dz}) do p = p * math.max(0, r - math.abs(d)) / (r * r) end
    n = n + p
  end
  return n
end

-- pairs_ = {[unlit key] = lit key}
function M.behaviour(ctx, pairs_)
  local unlit_of = {}
  for dark, lit in pairs(pairs_) do unlit_of[lit] = dark end
  local glowing = {}   -- lit ores seen this session, for the display ticks: "level:x,y,z" -> {level, x, y, z}
  local function name(level, x, y, z) return tostring(level) .. ":" .. x .. "," .. y .. "," .. z end
  local function particles(level, x, y, z)
    if not lce.spawn_particles then return end
    for _, p in ipairs(M.dust(x, y, z, function(a, b, c) return Solid.at(level, a, b, c) end, math.random)) do
      lce.spawn_particles(level, P.reddust, p[1], p[2], p[3], 0, 0, 0, 0, 0)
    end
  end
  -- by_player: Level.addParticle draws only on a client, and a client runs interact only for its own player
  local function interact(e, by_player)
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    if not st or not (pairs_[st.key] or unlit_of[st.key]) then return false end
    if by_player then particles(e.level, e.x, e.y, e.z) end
    if pairs_[st.key] then lce.set_block(e.level, e.x, e.y, e.z, pairs_[st.key], st.data or 0) end
    glowing[name(e.level, e.x, e.y, e.z)] = {level = e.level, x = e.x, y = e.y, z = e.z}
    return true
  end

  ctx.on("BlockStepOn", function(e)
    if not ctx.live() or not e.level then return end
    local ps = e.entity and lce.player.state(e.entity)
    if ps and ps.sneaking then return end
    interact(e, ps ~= nil and ps ~= false)
  end)
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.level or not e.player then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    local id = held and held.item_id or 0
    if ps and ps.sneaking and id ~= 0 then return end   -- isSecondaryUseActive with something in hand skips the block
    if not interact(e, true) then return end
    if BlockItems.is(id, held and held.aux) then return end   -- PASS: the held block is placed
    return true                                            -- SUCCESS: any other item is not used
  end)
  ctx.on("BlockTick", function(e)
    if not ctx.live() or not e.level then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local dark = st and unlit_of[st.key]
    if not dark then return end
    lce.set_block(e.level, e.x, e.y, e.z, dark, st.data or 0)
    glowing[name(e.level, e.x, e.y, e.z)] = nil
  end)
  -- animateTick, from the nearest player's own tick (each client shows what is around its player)
  ctx.on("PlayerTick", function(e)
    if not ctx.live() or not e.player or not next(glowing) then return end
    local ps = lce.player.state(e.player)
    if not ps or not ps.x then return end
    local function dist(p, g) return (g.x + 0.5 - p.x) ^ 2 + (g.y + 0.5 - p.y) ^ 2 + (g.z + 0.5 - p.z) ^ 2 end
    -- the server's particles reach every player near them, so one player only draws an ore: the nearest
    local function nearest(g)
      for _, h in ipairs(lce.player.list and lce.player.list() or {}) do
        local o = lce.player.state(h)
        if o and o.x and o.name ~= ps.name and o.dimension == ps.dimension then
          local a, b = dist(o, g), dist(ps, g)
          if a < b or (a == b and tostring(o.name) < tostring(ps.name)) then return false end
        end
      end
      return true
    end
    for k, g in pairs(glowing) do
      local rate = M.display_rate(g.x - math.floor(ps.x), g.y - math.floor(ps.y), g.z - math.floor(ps.z))
      if rate > 0 and math.random() < rate and nearest(g) then
        local st = lce.block_state(g.level, g.x, g.y, g.z)   -- nil too when this player is in another dimension
        if st and unlit_of[st.key] then particles(g.level, g.x, g.y, g.z) elseif st then glowing[k] = nil end
      end
    end
  end)
  ctx.on("WorldUnload", function() glowing = {} end)
end
return M
