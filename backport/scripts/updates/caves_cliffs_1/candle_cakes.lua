-- Java 1.17 candle cakes (CandleCakeBlock): a candle (any of the 17 colours) placed on an uneaten cake makes a candle cake, lit or not. 17 x 2 blocks,
-- Java's template_cake_with_candle model (the cake's body with the candle on top, wick planes included), light 3 when lit, the cake's strength 0.5.
--   * click an uneaten cake with a candle: the candle sits on it (one candle used);
--   * flint and steel or a fire charge on the unlit candle lights it; an empty hand puts a lit one out (CandleBlock rules);
--   * eating it (any other click, hungry): 2 food, the candle drops as an item and what is left is the cake with one bite gone.
--   * a burning projectile lights it (AbstractCandleBlock.onProjectileHit). Water bottles and wind bursts put it out (lib/candle_flame.lua). Not done: the comparator output (14).
local art = require("lib.art")
local D = require("lib.blockdef")
local Flame = require("lib.candle_flame")
local A = art.c
local CAKE_ID = 92   -- 1.95 minecraft:cake

local COLOURS = {"", "white_", "orange_", "magenta_", "light_blue_", "yellow_", "lime_", "pink_", "gray_", "light_gray_", "cyan_", "purple_",
                 "blue_", "brown_", "green_", "red_", "black_"}
local NAMES = {"", "White ", "Orange ", "Magenta ", "Light Blue ", "Yellow ", "Lime ", "Pink ", "Gray ", "Light Gray ", "Cyan ", "Purple ",
               "Blue ", "Brown ", "Green ", "Red ", "Black "}
local function solid_pic(rgb)
  local rows = {}
  for y = 0, 15 do rows[#rows + 1] = string.rep("m", 16) end
  return art.paint(rows, {m = A(rgb)})
end
local CAKE = {top = "backport:cake_top", side = "backport:cake_side", bottom = "backport:cake_bottom"}
local TEMPLATE = [[{"textures": {"bottom": "%s", "top": "%s", "side": "%s", "candle": "%s"}, "elements": [
  {"from": [1, 0, 1], "to": [15, 8, 15], "faces": {
    "down": {"texture": "#bottom", "cullface": "down"}, "up": {"texture": "#top"}, "north": {"texture": "#side"},
    "south": {"texture": "#side"}, "west": {"texture": "#side"}, "east": {"texture": "#side"}}},
  {"from": [7, 8, 7], "to": [9, 14, 9], "faces": {
    "north": {"uv": [0, 8, 2, 14], "texture": "#candle"}, "east": {"uv": [0, 8, 2, 14], "texture": "#candle"},
    "south": {"uv": [0, 8, 2, 14], "texture": "#candle"}, "west": {"uv": [0, 8, 2, 14], "texture": "#candle"},
    "up": {"uv": [0, 6, 2, 8], "texture": "#candle"}, "down": {"uv": [0, 14, 2, 16], "texture": "#candle", "cullface": "down"}}},
  {"from": [7.5, 14, 8], "to": [8.5, 15, 8], "rotation": {"angle": -45, "axis": "y", "origin": [8, 14, 8]},
   "faces": {"north": {"uv": [0, 5, 1, 6], "texture": "#candle"}, "south": {"uv": [0, 5, 1, 6], "texture": "#candle"}}},
  {"from": [7.5, 14, 8], "to": [8.5, 15, 8], "rotation": {"angle": 45, "axis": "y", "origin": [8, 14, 8]},
   "faces": {"north": {"uv": [0, 5, 1, 6], "texture": "#candle"}, "south": {"uv": [0, 5, 1, 6], "texture": "#candle"}}}]}]]

local def = {
  id = "candle_cakes", update = "caves_cliffs_1", java = "1.17", title = "Candle cakes", default = true,
  needs = {"candles"},
  textures = {D.tex(CAKE.top, solid_pic(0xf4e8d0)), D.tex(CAKE.side, solid_pic(0xe9d9c0)), D.tex(CAKE.bottom, solid_pic(0xb98f5f))},
  blocks = {}, models = {},
}
-- Block ids: 1.95 reads block ids above 1024 as item aliases, so the colour is the data value (Java: block per colour; the light is
-- per block, and every lit cake gives 3): unlit 17 colours = 2 blocks (16 + 1), lit = 2 blocks. 4 block ids for 34 Java blocks.
local KIND = {}   -- block key -> {[data] = {colour index, lit}}
local function group_key(lit, g) return "backport:candle_cake" .. (lit and "_lit" or "") .. (g == 1 and "_b" or "") end
local function key_of(i, lit) return group_key(lit, (i - 1) >> 4), (i - 1) & 15 end   -- -> key, data
for _, lit in ipairs({false, true}) do
  for g = 0, 1 do
    local first, last = g * 16 + 1, math.min(#COLOURS, g * 16 + 16)
    local key = group_key(lit, g)
    local function tex(i) return "backport:" .. COLOURS[i] .. "candle" .. (lit and "_lit" or "") end
    local b = D.block(key, NAMES[first] .. "Candle Cake", {hardness = 500, resistance = 500, tool = false, material = 7, sound = 6,
      light = lit and 3 or nil, texture = tex(first), tab = "minecraft:decorations"})
    b.random_tick = lit or nil   -- see candles.lua
    b.no_item, b.no_drop, b.drop = true, true, "backport:" .. COLOURS[first] .. "candle"   -- the real drop: BlockBroken below
    KIND[key] = {}
    if last > first then
      b.variants, b.variant_boxes = {}, {}
      for i = first, last do
        local v = i - first
        b.variants[v + 1] = v == 0 and {} or {name = NAMES[i] .. "Candle Cake", texture = tex(i)}
        b.variant_boxes[v + 1] = {{1, 0, 1, 15, 8, 15}, {7, 8, 7, 9, 14, 9}}
        def.models[#def.models + 1] = {block = key, layer = "cutout", variant = v, json = TEMPLATE:format(CAKE.bottom, CAKE.top, CAKE.side, tex(i))}
        KIND[key][v] = {colour = i, lit = lit}
      end
    else
      b.boxes = {{1, 0, 1, 15, 8, 15}, {7, 8, 7, 9, 14, 9}}
      def.models[#def.models + 1] = {block = key, layer = "cutout", json = TEMPLATE:format(CAKE.bottom, CAKE.top, CAKE.side, tex(first))}
      KIND[key][0] = {colour = first, lit = lit}
    end
    def.blocks[#def.blocks + 1] = b
  end
end
local function kind_of(st) local t = st and KIND[st.key]; return t and t[(st.data or st.variant or 0) & 15] end
def.KIND, def.key_of, def.kind_of = KIND, key_of, kind_of

function def.lit(kind) if not kind.lit then return key_of(kind.colour, true) end end   -- -> key, data
function def.out(kind) if kind.lit then return key_of(kind.colour, false) end end

function def.behaviour(ctx)
  local ids
  local function item_ids()
    if not ids then
      ids = {steel = lce.resolve_item("minecraft:flint_and_steel"), charge = lce.resolve_item("minecraft:fire_charge"), candle = {}}
      for i, c in ipairs(COLOURS) do local n = lce.resolve_item("backport:" .. c .. "candle"); if n and n > 0 then ids.candle[n] = i end end
    end
    return ids
  end
  local creative = Flame.creative
  ctx.on("ItemUseOn", function(e)   -- a candle on an uneaten cake
    if not ctx.live() then return end
    local i = item_ids().candle[e.item_id]
    if not i then return end
    local v = lce.get_block(e.level, e.x, e.y, e.z)
    if not v or v < 0 or (v & 0xfff) ~= CAKE_ID or (v >> 12) ~= 0 then return end
    local k, d = key_of(i, false)
    lce.set_block(e.level, e.x, e.y, e.z, k, d)
    Flame.sound(e.level, e.x, e.y, e.z, "backport:cake_add_candle")   -- CakeBlock.useItemOn: CAKE_ADD_CANDLE
    if e.player and not creative(e.player) then lce.consume_held_item(e.player, 1) end
    return true
  end)
  local by_id
  ctx.on("BlockBroken", function(e)   -- Java: a broken candle cake drops its candle (the cake is lost)
    if not ctx.live() then return end
    if not by_id then
      by_id = {}
      for key in pairs(KIND) do local id = lce.resolve_block(key); if id and id > 0 then by_id[id] = key end end
    end
    local key = by_id[e.block_id]
    local kind = key and KIND[key][(e.aux or 0) & 15]
    if not kind then return end
    if e.player and creative(e.player) then return end
    lce.drop_item(e.level, e.x, e.y, e.z, "backport:" .. COLOURS[kind.colour] .. "candle", 1)
  end)
  ctx.on("BlockUse", function(e)
    if not ctx.live() or not e.player then return end
    local st = lce.block_state(e.level, e.x, e.y, e.z)
    local kind = kind_of(st)
    if not kind then return end
    local ps = lce.player.state(e.player)
    local held = ps and lce.player.get_slot(e.player, ps.selected_slot)
    local i = item_ids()
    local id = held and held.item_id or 0
    if id ~= 0 and (id == i.steel or id == i.charge) and not kind.lit then
      local k, d = def.lit(kind)
      lce.set_block(e.level, e.x, e.y, e.z, k, d)
      Flame.ignite(e.level, e.x, e.y, e.z, id == i.charge)
      Flame.burning_at(e.x, e.y, e.z)
      if id == i.steel then lce.damage_held_item(e.player, 1) elseif not creative(e.player) then lce.consume_held_item(e.player, 1) end
      return true
    elseif id == 0 and kind.lit and (e.hit_y == nil or e.hit_y > 0.5) then   -- candleHit: only a click on the candle, above the cake
      local k, d = def.out(kind)
      lce.set_block(e.level, e.x, e.y, e.z, k, d)
      Flame.extinguish(e.level, e.x, e.y, e.z, Flame.CAKE_OFFSETS)
      return true
    end
    if ps and ps.food and (ps.food < 20 or creative(e.player)) then   -- eat: 2 food, the candle drops, the cake keeps one bite gone
      local food = math.min(20, ps.food + 2)
      lce.set_food(e.player, food, math.min(food, (ps.saturation or 0) + 0.4))   -- Java cake bite: 2 food, 0.1 saturation modifier (+0.4)
      lce.set_block(e.level, e.x, e.y, e.z, "minecraft:cake", 1)
      lce.drop_item(e.level, e.x, e.y, e.z, "backport:" .. COLOURS[kind.colour] .. "candle", 1)
      return true
    end
  end)
  ctx.on("ProjectileHit", function(e)   -- AbstractCandleBlock.onProjectileHit
    if not ctx.live() or e.entity or not e.level then return end
    local kind = kind_of(lce.block_state(e.level, e.x, e.y, e.z))
    if not kind or kind.lit or not Flame.burning(e.projectile) then return end
    lce.set_block(e.level, e.x, e.y, e.z, def.lit(kind))
    Flame.burning_at(e.x, e.y, e.z)
  end)
  Flame.display(ctx, function(st) local k = kind_of(st); return k and k.lit and Flame.CAKE_OFFSETS or nil end)
  Flame.dousable(ctx, function(level, x, y, z, ask)
    local kind = kind_of(lce.block_state(level, x, y, z))
    if not (kind and kind.lit) then return false end
    if ask then return true end
    lce.set_block(level, x, y, z, def.out(kind))
    Flame.extinguish(level, x, y, z, Flame.CAKE_OFFSETS)
    return true
  end)
end

return def
