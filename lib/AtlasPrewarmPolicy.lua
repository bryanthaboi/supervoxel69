local AtlasPrewarmPolicy = {}

function AtlasPrewarmPolicy.maps(current, neighbors)
  return current and current.id and { current } or {}
end

return AtlasPrewarmPolicy
