-- lce.player.state().gamemode is a NAME ("survival", "creative", "adventure", "spectator"; modules/script/lce_script.c kGameModes).
-- Comparing it with 1 or 3 never matches, so a creative or spectator player used to count as a survival one. The numbers are still
-- accepted here for older hosts.
local M = {}
function M.creative(ps) return ps ~= nil and (ps.gamemode == "creative" or ps.gamemode == 1) end
function M.spectator(ps) return ps ~= nil and (ps.gamemode == "spectator" or ps.gamemode == 3) end
-- Java EntitySelector.NO_SPECTATORS on a living player
function M.present(ps) return ps ~= nil and ps.alive ~= false and not M.spectator(ps) end
-- Java EntitySelector.NO_CREATIVE_OR_SPECTATOR on a living player
function M.prey(ps) return M.present(ps) and not M.creative(ps) end
return M
