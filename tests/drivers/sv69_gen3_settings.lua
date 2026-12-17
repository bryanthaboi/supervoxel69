local U = require("tests.drivers.util")
local DIR = os.getenv("POKEPORT_SHOT_DIR") or "shots"

local failures = 0
local function check(ok, label)
  print((ok and "PASS " or "FAIL ") .. label)
  if not ok then failures = failures + 1 end
  return ok
end

local function finish()
  print((failures == 0 and "PASS" or "FAIL") .. " sv69 gen3 settings failures=" .. failures)
  love.event.quit(failures == 0 and 0 or 1)
end

local function settle(game)
  local Warp = require("src.core.game3.warp")
  local Message = require("src.ui.game3.message")
  for _ = 1, 600 do
    local busy = Warp.isBusy() or (Message.isOpen and Message.isOpen())
    if not busy then break end
    if Message.isOpen and Message.isOpen() then U.tap(game, "b") end
    U.wait(1)
  end
end

local function goTo(game, const, x, y)
  local MapIds = require("src.core.game3.map_ids")
  local Map = require("src.core.game3.map")
  local Player = require("src.core.game3.player")
  local Runtime = require("src.core.game3.runtime")
  settle(game)
  pcall(Map.load, nil, game, MapIds.forConst(const), { x = x, y = y, facing = "down" })
  local s = Runtime.getSession()
  if s then s.x, s.y, s.facing = x, y, "down" end
  Player.cellX, Player.cellY = x, y
  Player.px, Player.py = x * 16, y * 16
  Player.targetX, Player.targetY = x, y
  Player.facing = "down"
  U.wait(60)
  settle(game)
  return s
end

local function pagesOf(menu)
  if menu._st then return menu._st.pages end
  return menu._pages
end

local function findRow(rows, id)
  for i, row in ipairs(rows or {}) do
    if row.id == id then return i, row end
  end
end

local function moveTo(game, menu, target)
  for _ = 1, 80 do
    local pages = pagesOf(menu)
    local p = pages and pages[#pages]
    if not p or p.index == target then return true end
    U.tap(game, p.index < target and "down" or "up")
    U.wait(1)
  end
  local pages = pagesOf(menu)
  local p = pages and pages[#pages]
  return p and p.index == target
end

local function waitOpen(menu)
  for _ = 1, 180 do
    if menu._state == nil or menu._state == "input" then break end
    U.wait(1)
  end
  U.wait(4)
end

local function rowIds(page)
  local ids = {}
  for _, r in ipairs(page.rows or {}) do ids[#ids + 1] = tostring(r.id) end
  return table.concat(ids, ",")
end

return function(game)
  local GameVersion = require("src.core.GameVersion")
  local Profile = require("src.core.game3.profile")
  local Stack = require("src.ui.game3.stack")
  local Screens3 = require("src.ui.game3.screens")
  local Pipelines = require("src.render.Pipelines")
  local version = GameVersion.get()

  for _ = 1, 900 do
    if game.phase == "boot" and game.boot then break end
    U.wait(1)
  end
  local loaded = {}
  for _, m in ipairs((game.mods and game.mods.loaded) or {}) do loaded[m.manifest.id] = true end
  if not check(loaded.supervoxel69, version .. " supervoxel69 loaded") then return finish() end

  pcall(game._handleBootAction, game, { action = "new_game", name = "RED", gender = 0 })
  U.wait(60)
  local rse = Profile.family() == "rse"
  local session = goTo(game, rse and "MAP_LITTLEROOT_TOWN" or "MAP_PALLET_TOWN", 10, 10)
  check(Pipelines.level("supervoxel69") > 0, version .. " supervoxel69 pipeline is active")

  local Option = Screens3.get("option", session)
  Option.show({ session = session, game = game })
  waitOpen(Option)
  local pages = pagesOf(Option)
  local top = pages and pages[1]
  local idx = findRow(top and top.rows, "supervoxel69:settings")
  if not check(idx ~= nil, version .. " VOXEL SETTINGS row on the OPTION page") then return finish() end
  check(moveTo(game, Option, idx), version .. " cursor on VOXEL SETTINGS")

  for pass = 1, 2 do
    local ok, err = pcall(U.tap, game, "a")
    check(ok, version .. " A on VOXEL SETTINGS raises nothing (open " .. pass .. "): " .. tostring(err))
    U.wait(8)
    pages = pagesOf(Option)
    local page = pages and pages[#pages]
    check(pages and #pages == 2 and page.title == "VOXEL SETTINGS",
      version .. " VOXEL SETTINGS opens as an OPTION page (open " .. pass .. ")")
    check(Stack.has("option") and Stack.top().id == "option",
      version .. " OPTION stays the top layer (open " .. pass .. ")")
    print("INFO " .. version .. " page rows " .. (page and rowIds(page) or "-"))
    check(page and rowIds(page):find("pipeline:supervoxel69", 1, true) ~= nil,
      version .. " the page lists the VOXEL row (open " .. pass .. ")")
    U.still(game, DIR .. "/01_" .. version .. "_voxel_settings_open" .. pass .. ".png")
    if pass == 1 and page then
      local aa = findRow(page.rows, "supervoxel69:aa")
      if aa then
        moveTo(game, Option, aa)
        local before = page.rows[aa].value({ game = game })
        U.tap(game, "right")
        U.wait(3)
        local after = page.rows[aa].value({ game = game })
        check(before ~= after, version .. " right steps AA (" .. tostring(before) .. " -> " .. tostring(after) .. ")")
        U.tap(game, "left")
        U.wait(3)
      end
    end
    U.tap(game, "b")
    U.wait(8)
    pages = pagesOf(Option)
    check(pages and #pages == 1 and Stack.has("option"),
      version .. " B returns to the OPTION page (back " .. pass .. ")")
    if pass == 1 then
      U.still(game, DIR .. "/01_" .. version .. "_option_after_back.png")
      check(moveTo(game, Option, idx), version .. " cursor back on VOXEL SETTINGS")
    end
  end
  U.tap(game, "b")
  U.wait(30)
  finish()
end
