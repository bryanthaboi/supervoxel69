local ShaderCompat = {}

ShaderCompat.SHADE_ATTRIBUTE = [[
#ifdef SV69_ATTRIBUTE_LOCATION
layout (location = 3) attribute float VertexShade;
#else
attribute float VertexShade;
#endif
]]

function ShaderCompat.locations()
  local ok, major = pcall(function() return love.getVersion() end)
  if ok and type(major) == "number" and major >= 12 then return { true, false } end
  return { false }
end

function ShaderCompat.newShader(src)
  local errors = {}
  for _, located in ipairs(ShaderCompat.locations()) do
    local head = located and "#define SV69_ATTRIBUTE_LOCATION 1\n" or ""
    local ok, sh = pcall(love.graphics.newShader, head .. src)
    if ok and sh then return sh end
    errors[#errors + 1] = ok and "newShader returned nil" or tostring(sh)
  end
  return nil, table.concat(errors, " | ")
end

return ShaderCompat
