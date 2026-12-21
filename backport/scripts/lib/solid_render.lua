-- BlockState.isSolidRender (Java 26.3, dumped from every state of the running game) for the blocks a cell can hold: true when the block hides
-- the face of its neighbour completely.
local M = {}
local SOLID = {}
for _, id in ipairs({
  1, 2, 3, 4, 5, 7, 12, 13, 14, 15, 16, 17, 19, 21, 22, 23, 24, 25, 35, 41, 42, 43, 45, 46, 47, 48, 49, 56, 57, 58, 61, 62, 73, 74, 80, 82,
  84, 86, 87, 88, 89, 91, 97, 98, 99, 100, 103, 110, 112, 121, 123, 124, 125, 129, 133, 137, 152, 153, 155, 158, 159, 162, 168, 169, 170,
  172, 173, 174, 179, 181, 201, 202, 206, 210, 211, 213, 214, 215, 216, 218, 235, 236, 237, 238, 239, 240, 241, 242, 243, 244, 245, 246, 247,
  248, 249, 250, 251, 252, 257, 259, 269, 273, 295, 296, 297, 298, 299, 300, 311, 313, 322, 350, 352, 355, 357, 358, 362, 364}) do SOLID[id] = true end

function M.stock(state)
  local id, data = state & 0xfff, state >> 12
  if id == 29 or id == 33 then return data & 8 == 0 end   -- a piston, unless it is extended
  if id == 78 then return data & 7 == 7 end               -- eight layers of snow
  return SOLID[id] == true
end

function M.at(level, x, y, z)
  local st = lce.block_state(level, x, y, z)
  if st then   -- a mod block: the engine's own answer (API 1.34)
    local info = lce.block_info and lce.block_info(st.key)
    local faces = info and info.solid_faces and info.solid_faces[((st.data or 0) & 15) + 1]
    return faces == 63 and not info.transparent
  end
  local state = lce.get_block(level, x, y, z)
  return type(state) == "number" and state > 0 and M.stock(state)
end
return M
