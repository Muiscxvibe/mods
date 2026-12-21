-- Is this held item a Java BlockItem (its use places a block)? 1.95 item ids: a stock block's item is its block id, or id + 768 from
-- block 256 on; a mod block's item is its block id + 0x7000 (loader/retail195/id_space_195.h); the rest are items of their own that place a
-- block (string, seeds, doors, signs, beds, redstone ...; Java 26.3 registry, BlockItem and its subclasses).
local M = {}
local PLACERS = {}
for _, id in ipairs({287, 295, 323, 324, 330, 331, 338, 354, 355, 356, 361, 362, 372, 379, 380, 390, 391, 392, 397, 404, 425, 427, 428, 429, 430,
                     431, 435, 457, 466, 467, 468, 469, 470, 473}) do PLACERS[id] = true end
local own
local function placer(id)
  if not own then
    own = {}
    local C = require("lib.catalog")
    for _, path in ipairs(C.FEATURES) do
      for _, it in ipairs(C.load(path).items or {}) do
        if it.place_block or it.sign then
          local n = lce.resolve_item(it.key)
          if n and n > 0 then own[n] = true end
        end
      end
    end
  end
  return own[id] == true
end
function M.is(id, aux)
  if not id or id <= 0 then return false end
  if id < 256 or (id >= 1024 and id <= 1133) or id >= 0x7000 or PLACERS[id] then return true end
  if id == 351 then return aux == 3 end   -- cocoa beans
  return placer(id)
end
return M
