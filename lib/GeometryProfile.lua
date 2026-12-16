local GeometryProfile = {}

local FIELDS = { "ROUND_RING", "HULL_BILLBOARDS", "BILLBOARD_CROSS", "TREE_TIER" }

GeometryProfile.TIERS = { full = true, half = true, stack = true }

local function valid(profile)
  return type(profile) == "table"
     and type(profile.ROUND_RING) == "number"
     and profile.ROUND_RING >= 0
     and profile.ROUND_RING % 1 == 0
     and type(profile.HULL_BILLBOARDS) == "boolean"
     and type(profile.BILLBOARD_CROSS) == "boolean"
     and (profile.TREE_TIER == nil or GeometryProfile.TIERS[profile.TREE_TIER] == true)
end

function GeometryProfile.capture(structures)
  local profile = {}
  for _, field in ipairs(FIELDS) do profile[field] = structures[field] end
  profile.TREE_TIER = profile.TREE_TIER or "full"
  assert(valid(profile), "invalid live geometry profile")
  return profile
end

function GeometryProfile.apply(structures, profile)
  if not valid(profile) then return false, "invalid geometry profile" end
  local changed = false
  for _, field in ipairs(FIELDS) do
    local value = profile[field]
    if field == "TREE_TIER" then value = value or "full" end
    if structures[field] ~= value then changed = true end
    structures[field] = value
  end
  if changed and structures.invalidate then structures.invalidate() end
  return true
end

return GeometryProfile
