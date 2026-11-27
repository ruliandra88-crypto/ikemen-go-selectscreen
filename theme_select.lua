-- Category-based select grid.
--
-- The engine still owns character loading, portraits, palettes, team mode,
-- variant slots, stage selection and confirmation. This module only presents
-- existing select.def slots as category rows and changes the cursor window.

if rawget(_G, '__select_rebuild_installed') then
    return
end
__select_rebuild_installed = true

-- Folder this motif lives in (taken from the loaded system.def, so the folder
-- can be renamed freely). Falls back to the usual install path.
local motifDir = 'data/select-rebuild/'
do
    local def = rawget(_G, 'motif') and motif.def
    if type(def) == 'string' then
        local dir = def:gsub('\\', '/'):match('^(.*/)')
        if dir ~= nil then motifDir = dir end
    end
end

local config = {}
local chunk, err
for _, path in ipairs({motifDir .. 'theme_roster.lua', 'data/select-rebuild/theme_roster.lua'}) do
    chunk, err = loadfile(path)
    if chunk ~= nil then break end
end
if chunk ~= nil then
    local ok, result = pcall(chunk)
    if ok and type(result) == 'table' then
        config = result
    else
        print('[select-rebuild] config error: ' .. tostring(result))
    end
elseif err ~= nil then
    print('[select-rebuild] config not found: ' .. tostring(err))
end

if config.enabled == false then
    return
end

local rows = math.max(1, tonumber(motif.select_info.rows) or 1)
local columns = math.max(1, tonumber(motif.select_info.columns) or 1)
local physicalCells = rows * columns
local wrap = config.wrapping == true or motif.select_info.wrapping

local function trim(value)
    return tostring(value or ''):gsub('^%s+', ''):gsub('%s+$', '')
end

local function key(value)
    return trim(value):gsub('\\', '/'):lower()
end

local function validChar(ch)
    return ch ~= nil and ch.char ~= nil and ch.char ~= 'dummyslot' and ch.skip ~= 1
end

-- Keep the real cells, including all variant entries in each slot.
local sourceGrid = {}
for i, cell in ipairs(main.t_selGrid or {}) do
    sourceGrid[i] = cell
end

local function validCell(index)
    local cell = sourceGrid[index]
    if cell == nil or cell.chars == nil or #cell.chars == 0 then
        return false
    end
    for _, ref in ipairs(cell.chars) do
        if validChar(main.t_selChars[ref]) then
            return true
        end
    end
    return false
end

local function firstChar(index)
    local cell = sourceGrid[index]
    if cell == nil then return nil end
    for _, ref in ipairs(cell.chars or {}) do
        local ch = main.t_selChars[ref]
        if validChar(ch) then return ch end
    end
    return nil
end

local function resolveSlot(value)
    if type(value) == 'number' then
        return validCell(value) and value or nil
    end
    if type(value) == 'table' then
        value = value.slot or value.char or value.name or value.def
    end
    local wanted = key(value)
    if wanted == '' then return nil end
    for slot = 1, #sourceGrid do
        local cell = sourceGrid[slot]
        for _, ref in ipairs((cell and cell.chars) or {}) do
            local ch = main.t_selChars[ref]
            if validChar(ch) and (key(ch.char) == wanted or key(ch.def) == wanted or key(ch.name) == wanted) then
                return slot
            end
        end
    end
    print('[select-rebuild] slot not found: ' .. tostring(value))
    return nil
end

-- Row colours. Every category row uses one preset (banner, panel behind the fighter and
-- the name bar take its colour). Pick with `color = 'red'` (or a number 1-8) in
-- theme_roster.lua; colours may repeat between series. Without it they are handed out in order.
local PRESETS = {'red', 'blue', 'orange', 'purple', 'yellow', 'green', 'magenta', 'cyan'}
local PRESET_INK = {   -- bright tone of each preset (name text on the black bars)
    {255, 107, 122}, {106, 160, 255}, {255, 192, 106}, {192, 138, 255},
    {255, 240, 122}, {123, 227, 154}, {255, 122, 232}, {127, 232, 255},
}
local PRESET_INDEX = {}
for i, name in ipairs(PRESETS) do PRESET_INDEX[name] = i end

local function presetFor(spec, ordinal)
    local c = type(spec) == 'table' and spec.color or nil
    if type(c) == 'number' and c >= 1 then
        return ((math.floor(c) - 1) % #PRESETS) + 1
    elseif type(c) == 'string' and PRESET_INDEX[c:lower()] ~= nil then
        return PRESET_INDEX[c:lower()]
    end
    return ((ordinal - 1) % #PRESETS) + 1
end

local categories = {}
local assigned = {}

local function appendSlot(list, seen, value)
    local slot = resolveSlot(value)
    if slot ~= nil and not seen[slot] then
        seen[slot] = true
        list[#list + 1] = slot
        return true
    end
    return false
end

local function addCategory(name, spec, markAssigned)
    spec = spec or {}
    local slots = {}
    local seen = {}
    local values = spec.slots or spec.chars or spec.characters or {}

    if type(values) == 'table' and values.from ~= nil then
        local from = math.max(1, math.floor(tonumber(values.from) or 1))
        local to = math.max(from, math.floor(tonumber(values.to) or from))
        for slot = from, to do
            appendSlot(slots, seen, slot)
        end
    elseif type(values) == 'table' then
        for _, value in ipairs(values) do
            if type(value) == 'table' and value.from ~= nil then
                local from = math.max(1, math.floor(tonumber(value.from) or 1))
                local to = math.max(from, math.floor(tonumber(value.to) or from))
                for slot = from, to do appendSlot(slots, seen, slot) end
            else
                appendSlot(slots, seen, value)
            end
        end
    end

    if #slots > 0 then
        categories[#categories + 1] = {
            name = tostring(name or ('TEMA ' .. #categories + 1)),
            slots = slots,
            preset = presetFor(spec, #categories + 1),
        }
        if markAssigned then
            for _, slot in ipairs(slots) do assigned[slot] = true end
        end
        return true
    end
    return false
end

local configured = config.categories or config.themes
if type(configured) == 'table' then
    for i, spec in ipairs(configured) do
        if type(spec) == 'table' then
            addCategory(spec.name or spec.label or ('TEMA ' .. i), spec, true)
        end
    end
end

if #categories > 0 then
    local other = {}
    for slot = 1, #sourceGrid do
        if validCell(slot) and not assigned[slot] then
            other[#other + 1] = slot
        end
    end
    if #other > 0 then
        addCategory(config.other_name or 'LAINNYA', {slots = other}, false)
    end
end

-- Safe fallback when no category file is present: preserve select.def order.
if #categories == 0 then
    local current = {}
    for slot = 1, #sourceGrid do
        if validCell(slot) then
            current[#current + 1] = slot
            if #current == columns then
                addCategory('TEMA ' .. string.format('%02d', #categories + 1), {slots = current}, false)
                current = {}
            end
        end
    end
    if #current > 0 then
        addCategory('TEMA ' .. string.format('%02d', #categories + 1), {slots = current}, false)
    end
end

if #categories == 0 then
    print('[select-rebuild] no selectable slots found; module disabled')
    return
end

local state = {active = false, categoryOffset = 0, offsets = {}}
for i = 1, #categories do state.offsets[i] = 0 end

local function maxOffset(category)
    return math.max(0, #categories[category].slots - columns)
end

local function categoryAt(row)
    return categories[state.categoryOffset + row + 1]
end

local function slotAt(row, col)
    local categoryIndex = state.categoryOffset + row + 1
    local category = categories[categoryIndex]
    if category == nil then return nil end
    local offset = state.offsets[categoryIndex] or 0
    return category.slots[offset + col + 1]
end

local function selectable(slot, side)
    local ch = firstChar(slot)
    if not validChar(ch) or ch.hidden == 2 then return false end
    if ch.char == 'randomselect' then return true end
    if not gameOption('Options.Team.Duplicates') and t_reservedChars ~= nil and t_reservedChars[side] ~= nil then
        return not t_reservedChars[side][ch.char_ref]
    end
    return true
end

local function copyCell(cell)
    local copy = {chars = {}, slot = cell and cell.slot or 1}
    for k, value in pairs(cell or {}) do
        if k ~= 'chars' then copy[k] = value end
    end
    for i, ref in ipairs((cell and cell.chars) or {}) do copy.chars[i] = ref end
    return copy
end

local function applyWindow()
    local virtual = {}
    for row = 0, rows - 1 do
        for col = 0, columns - 1 do
            local index = row * columns + col + 1
            local source = slotAt(row, col)
            virtual[index] = source and copyCell(sourceGrid[source]) or {chars = {}, slot = 1}
        end
    end
    main.t_selGrid = virtual
    for row = 0, rows - 1 do
        for col = 0, columns - 1 do
            local index = row * columns + col + 1
            local box = start.t_grid and start.t_grid[row + 1] and start.t_grid[row + 1][col + 1]
            if box ~= nil then
                local current = start.f_selGrid(index)
                box.char = current and current.char or nil
                box.char_ref = current and current.char_ref or nil
                box.hidden = current and current.hidden or 2
                box.skip = virtual[index].skip
                for _, ref in ipairs(virtual[index].chars) do
                    local ch = main.t_selChars[ref]
                    if ch ~= nil then ch.row, ch.col = row + 1, col + 1 end
                end
            end
        end
    end
    start.needUpdateDrawList = true
end

local function ensureCursor(side)
    local cursor = start.c and start.c[side]
    if cursor == nil then return end
    if selectable(slotAt(cursor.selY or 0, cursor.selX or 0), side) then return end
    for row = 0, rows - 1 do
        for col = 0, columns - 1 do
            if selectable(slotAt(row, col), side) then
                cursor.selX, cursor.selY = col, row
                cursor.cell = col + columns * row
                return
            end
        end
    end
end

local function findHorizontal(x, y, side, step)
    local categoryIndex = state.categoryOffset + y + 1
    local category = categories[categoryIndex]
    if category == nil then return x, false end
    local offset = state.offsets[categoryIndex] or 0
    local current = offset + x + 1
    for _ = 1, #category.slots do
        local nextIndex = current + step
        if nextIndex < 1 or nextIndex > #category.slots then
            if not wrap then return x, false end
            nextIndex = nextIndex < 1 and #category.slots or 1
        end
        if selectable(category.slots[nextIndex], side) then
            if nextIndex < offset + 1 then offset = nextIndex - 1 end
            if nextIndex > offset + columns then offset = nextIndex - columns end
            state.offsets[categoryIndex] = math.max(0, math.min(maxOffset(categoryIndex), offset))
            return nextIndex - state.offsets[categoryIndex] - 1, true
        end
        current = nextIndex
    end
    return x, false
end

local function findVertical(x, y, side, step)
    local categoryIndex = state.categoryOffset + y + 1
    local candidate = categoryIndex + step
    for _ = 1, #categories do
        if candidate < 1 or candidate > #categories then
            if not wrap then return x, y, false end
            candidate = candidate < 1 and #categories or 1
        end
        local category = categories[candidate]
        local offset = state.offsets[candidate] or 0
        local wanted = math.min(#category.slots, offset + x + 1)
        if selectable(category.slots[wanted], side) then
            if candidate < state.categoryOffset + 1 then
                state.categoryOffset = candidate - 1
            elseif candidate > state.categoryOffset + rows then
                state.categoryOffset = candidate - rows
            end
            state.categoryOffset = math.max(0, math.min(math.max(0, #categories - rows), state.categoryOffset))
            local newY = candidate - state.categoryOffset - 1
            return wanted - (state.offsets[candidate] or 0) - 1, newY, true
        end
        candidate = candidate + step
    end
    return x, y, false
end

local originalMovement = start.f_cellMovement
start.f_cellMovement = function(selX, selY, cmd, side, snd, dir)
    if not state.active then return originalMovement(selX, selY, cmd, side, snd, dir) end
    local direction = dir
    if direction == nil and cmd ~= nil then
        if getInput(cmd, motif.select_info.cell.up.key) then direction = 'U'
        elseif getInput(cmd, motif.select_info.cell.down.key) then direction = 'D'
        elseif getInput(cmd, motif.select_info.cell.left.key) then direction = 'B'
        elseif getInput(cmd, motif.select_info.cell.right.key) then direction = 'F' end
    end
    if direction == nil then return selX, selY end

    local nextX, nextY, changed
    if direction == 'B' then nextX, changed = findHorizontal(selX, selY, side, -1); nextY = selY
    elseif direction == 'F' then nextX, changed = findHorizontal(selX, selY, side, 1); nextY = selY
    elseif direction == 'U' then nextX, nextY, changed = findVertical(selX, selY, side, -1)
    else nextX, nextY, changed = findVertical(selX, selY, side, 1) end

    if changed then
        applyWindow()
        if dir == nil and snd ~= nil then sndPlay(motif.Snd, snd[1], snd[2]) end
        return nextX, nextY
    end
    return selX, selY
end

local originalReset = start.f_selectReset
start.f_selectReset = function(...)
    state.active = false
    main.t_selGrid = sourceGrid
    state.categoryOffset = 0
    for i = 1, #categories do state.offsets[i] = 0 end
    local result = originalReset(...)
    state.active = true
    applyWindow()
    ensureCursor(1)
    ensureCursor(2)
    return result
end


local originalScreen = start.f_selectScreen
start.f_selectScreen = function(...)
    state.active = true
    applyWindow()
    ensureCursor(1)
    ensureCursor(2)
    return originalScreen(...)
end



-- ===========================================================================
-- Visual layer (BlazBlue-style layout)
--
-- Presentation only. Art lives in selectui.sff (series bands, banners, side panels,
-- name bars, streaks) and in system.sff (the cursors).
--
-- Draw order, back to front:
--   layer -1  (drawn first)  base screen, the two coloured panels, light streaks
--   layer  0                 big fighters (engine), then the grid: band backing ->
--                            engine portraits -> frame mask -> empty gems -> banners,
--                            then the engine cursors, then name bars and dimming
--   layer  2                 all text
--
-- If anything in here fails it is reported once and skipped, so the select screen
-- itself keeps working.
-- ===========================================================================
local lc = (motif.info and motif.info.localcoord) or {1280, 720}
local gridX, gridY = motif.select_info.pos[1], motif.select_info.pos[2]
local cellW, cellH = motif.select_info.cell.size[1], motif.select_info.cell.size[2]
local gapX = motif.select_info.cell.spacing[1] or 0
local gapY = motif.select_info.cell.spacing[2] or 0
local pitchX, pitchY = cellW + gapX, cellH + gapY

-- Offsets of the row art relative to the grid (see geom_bx.py in the art sources).
local ART = {
    bandX = gridX - 158, bandY = -6,        -- band / mask / dim sprites (top-left)
    bannerX = gridX - 160, bannerY = -10,   -- banner sprite (10px padding around the 150x84 plate)
    nameX = gridX - 128, nameMaxW = 116,    -- series name block
    nameCY = 36,                            -- name block centre (relative to the row top)
    barX = gridX - 128, barW = 100, barH = 6, barCY = 60,
    countX = gridX - 128, countCY = 74,
    streakX = 90, streakY = -14,            -- streak sprite top-left relative to the row centre
}

-- Fixed spots of the screen.
local FRAME = {
    panelX = {0, 800},                      -- left / right colour panel
    barY = 616,                             -- top of the name bar sprites
    nameX1 = 96, nameX2 = 1184, nameCY = 658,
    nameMaxW = 450,
    scrollX = gridX + cellW * columns + 30, -- vertical series scroll bar
    infoX = lc[1] / 2, infoY = 700,
}

-- Fighter display: base scale and the soft height limit (see README). Heights are in screen
-- pixels measured from the feet up. Above `knee` extra height only counts `ratio`.
local FIGHT = {scale = 1.15, knee = 470, ratio = 0.5, cap = 570}
if type(config.fighter) == 'table' then
    for k, v in pairs(config.fighter) do
        if FIGHT[k] ~= nil and tonumber(v) then FIGHT[k] = tonumber(v) end
    end
end

local ui = {ready = false, failed = false, back = {}, mask = {}, banner = {}, streak = {}, panel = {{}, {}}, bar = {{}, {}}}
local reported = {}
local function report(tag, err)
    if not reported[tag] then
        reported[tag] = true
        print('[select-rebuild] ' .. tag .. ': ' .. tostring(err))
    end
end

local function newAnim(sff, group, item, layerno)
    local a = animNew(sff, string.format('%d,%d, 0,0, -1', group, item))
    animSetLocalcoord(a, lc[1], lc[2])
    -- animSetLocalcoord does not rescale an anim that already exists; without
    -- this the sprite would be drawn 3x too large at 1280x720.
    animSetScale(a, 1, 1)
    animSetLayerno(a, layerno or 0)
    return a
end

local function loadUi()
    if ui.ready or ui.failed then return ui.ready end
    local ok, err = pcall(function()
        local sff = sffNew(motifDir .. 'selectui.sff')
        for i = 1, #PRESETS do
            local g = 1000 + i - 1
            ui.back[i] = newAnim(sff, g, 0, 0)
            ui.mask[i] = newAnim(sff, g, 1, 0)
            ui.banner[i] = newAnim(sff, g, 2, 0)
            ui.streak[i] = newAnim(sff, g, 3, -1)
            ui.panel[1][i] = newAnim(sff, g, 4, -1)
            ui.panel[2][i] = newAnim(sff, g, 5, -1)
            ui.bar[1][i] = newAnim(sff, g, 6, 0)
            ui.bar[2][i] = newAnim(sff, g, 7, 0)
        end
        ui.empty = newAnim(sff, 2000, 0, 0)
        ui.random = newAnim(sff, 2000, 1, 0)
        ui.dim = newAnim(sff, 2000, 2, 0)
        ui.base = newAnim(sff, 2000, 3, -1)
    end)
    if ok then
        ui.ready = true
    else
        ui.failed = true
        report('selectui.sff not loaded (art will not be drawn)', err)
    end
    return ui.ready
end

-- ---- draw list: band backing under the portraits, the rest above ------------
local function item(anim, x, y)
    return {anim = anim, x = x, y = y, facing = 1, scale = {1, 1}, layerno = 0}
end

local function decorate(list)
    local behind, above = {}, {}
    for row = 0, rows - 1 do
        local category = categoryAt(row)
        if category ~= nil then
            local p = category.preset
            local top = gridY + row * pitchY
            behind[#behind + 1] = item(ui.back[p], ART.bandX, top + ART.bandY)
            above[#above + 1] = item(ui.mask[p], ART.bandX, top + ART.bandY)
            for col = 0, columns - 1 do
                local slot = slotAt(row, col)
                local cx = gridX + col * pitchX + cellW / 2
                local cy = top + cellH / 2
                if slot == nil then
                    above[#above + 1] = item(ui.empty, cx, cy)
                else
                    local ch = firstChar(slot)
                    if ch ~= nil and ch.char == 'randomselect' then
                        above[#above + 1] = item(ui.random, cx, cy)
                    end
                end
            end
            above[#above + 1] = item(ui.banner[p], ART.bannerX, top + ART.bannerY)
        end
    end
    local out = {}
    for _, v in ipairs(behind) do out[#out + 1] = v end
    for _, v in ipairs(list) do out[#out + 1] = v end
    for _, v in ipairs(above) do out[#out + 1] = v end
    return out
end

-- Current Ikemen GO builds can expose the cell draw list as updateDrawList();
-- older ones as f_updateDrawList(). Wrap whichever is present (wrapping the wrong
-- name silently leaves all the row art out of the draw list).
local drawListFunction = type(start.updateDrawList) == 'function'
    and 'updateDrawList' or 'f_updateDrawList'
local originalDrawList = start[drawListFunction]
if type(originalDrawList) == 'function' then
    start[drawListFunction] = function(...)
        local list = originalDrawList(...)
        if type(list) == 'table' and state.active and loadUi() then
            local ok, result = pcall(decorate, list)
            if ok and type(result) == 'table' then
                return result
            end
            report('draw list', result)
        end
        return list
    end
else
    report('draw list hook unavailable', 'start.updateDrawList is missing')
end

-- ---- fighter height fitting ---------------------------------------------------
-- The big fighter is the character's own stand animation, so tiny and giant characters differ
-- a lot. Measure the first frame (feet up to the top of the sprite) and keep tall ones inside
-- the screen: heights up to `knee` stay natural, extra height above it counts only `ratio`,
-- and nothing exceeds `cap`. Small characters are never enlarged.
local function isFaceParams(params)
    if type(params) ~= 'table' then return false end
    for n = 1, 4 do
        local cfg = motif.select_info['p' .. n]
        if cfg ~= nil and cfg.face == params then return true end
    end
    return false
end

local function fitFighter(a, ref, params)
    local info = animGetSpriteInfo(a)
    if info == nil or info.Size == nil or info.Offset == nil then return end
    local data = start.f_getCharData(ref)
    local k = (data.portraitscale or 1) * lc[1] / (data.localcoord or lc[1])
    local csx = data.cns_scale and data.cns_scale[1] or 1
    local csy = data.cns_scale and data.cns_scale[2] or 1
    local sx, sy = params.scale[1] * k * csx, params.scale[2] * k * csy      -- what the engine just applied
    if sy <= 0 or sx <= 0 then return end
    local above = info.Offset[2]
    if above == nil or above <= 0 or above > info.Size[2] * 1.5 then above = info.Size[2] end
    local base = FIGHT.scale / params.scale[2]                                -- bring system.def scale to FIGHT.scale
    local height = above * sy * base
    if height <= 0 then return end
    local target = height
    if height > FIGHT.knee then target = FIGHT.knee + (height - FIGHT.knee) * FIGHT.ratio end
    if target > FIGHT.cap then target = FIGHT.cap end
    local f = base * target / height
    animSetScale(a, sx * f, sy * f)
    animUpdate(a)
end

local originalAnimGet = start.f_animGet
if type(originalAnimGet) == 'function' and animGetSpriteInfo ~= nil then
    start.f_animGet = function(ref, side, member, params, ...)
        local a = originalAnimGet(ref, side, member, params, ...)
        if a ~= nil and state.active and isFaceParams(params) then
            local ok, err = pcall(fitFighter, a, ref, params)
            if not ok then report('fighter fit', err) end
        end
        return a
    end
end

-- ---- text -------------------------------------------------------------------
-- Preferred: the bundled rounded font. Then the stock Open Sans, then the
-- pixel font, so the labels always show something.
local FONT_H = tonumber(config.font_height) or 17
local TEXT_DY = tonumber(config.text_dy) or 0     -- nudge labels up/down if your build places TrueType text differently
local textScale = (lc[1] * 3 > lc[2] * 4) and (320 / (lc[2] * 4 / 3)) or (320 / lc[1])

local function loadFont(candidates, height)
    for _, name in ipairs(candidates) do
        local ok, font = pcall(fontNew, name, height)
        if ok and font ~= nil then return font, name end
    end
    return nil
end

local texts = {}
local function makeText(name, color, height)
    if fontNew == nil or textImgNew == nil then return end
    local font, used = loadFont({'sufont.def', 'Open_Sans.def', 'f-4x6.def'}, height)
    if font == nil then return end
    local t = textImgNew()
    textImgSetFont(t, font)
    textImgSetAlign(t, 1)       -- 1 = left; right/center alignment clipped near the screen edges
    textImgSetColor(t, color[1], color[2], color[3], color[4] or 255)
    if textImgSetLocalcoord ~= nil then textImgSetLocalcoord(t, lc[1], lc[2]) end
    if textImgSetLayerno ~= nil then textImgSetLayerno(t, 2) end
    local scale = 1
    if used == 'f-4x6.def' then scale = 0.9 end    -- pixel fallback is much smaller than TrueType
    textImgSetScale(t, scale, scale)
    texts[name] = {img = t, scale = scale, pixel = (used == 'f-4x6.def'), height = height}
end

local function textWidth(entry, value)
    -- Width in motif pixels. TrueType width comes back in the engine's 320-wide
    -- text space, so convert; fall back to an estimate if that looks wrong.
    local est = #value * (entry.pixel and 11 or 0.57 * entry.height) * entry.scale
    if textImgGetTextWidth ~= nil then
        local ok, w = pcall(textImgGetTextWidth, entry.img, value)
        if ok and type(w) == 'number' and w > 0 then
            local px = w / textScale
            if px > est * 0.4 and px < est * 2.5 then return px end
        end
    end
    return est
end

local function drawText(name, value, x, y, scaleMul, color)
    local entry = texts[name]
    if entry == nil then return end
    local s = entry.scale * (scaleMul or 1)
    if color ~= nil then textImgSetColor(entry.img, color[1], color[2], color[3], 255) end
    textImgSetScale(entry.img, s, s)
    textImgSetText(entry.img, value)
    textImgSetPos(entry.img, x, y + TEXT_DY)
    textImgDraw(entry.img)
end

-- ---- plain rects (scroll bars) --------------------------------------------------
local rects = {}
local function makeRect(name, color)
    if rectNew == nil then return end
    local r = rectNew()
    rectSetLocalcoord(r, lc[1], lc[2])
    rectSetColor(r, color[1], color[2], color[3])
    rectSetAlpha(r, 255, 0)
    rectSetWindow(r, 0, 0, 0, 0)
    if rectSetLayerno ~= nil then rectSetLayerno(r, 2) end
    rects[name] = r
end

local function placeRect(name, x1, y1, x2, y2, color)
    local r = rects[name]
    if r == nil then return end
    if color ~= nil then rectSetColor(r, color[1], color[2], color[3]) end
    rectSetWindow(r, math.floor(x1 + 0.5), math.floor(y1 + 0.5), math.floor(x2 + 0.5), math.floor(y2 + 0.5))
    rectUpdate(r)
    rectDraw(r, 2)
end

local function shade(c, k)
    return {c[1] * k, c[2] * k, c[3] * k}
end

local OUTLINE = {10, 11, 24}
local WHITE = {255, 255, 255}
local INFO_INK = {190, 200, 240}
local function setupVisuals()
    makeText('banner', WHITE, 15)
    makeText('shadow', OUTLINE, 15)
    makeText('count', WHITE, 11)
    makeText('name', WHITE, 30)
    makeText('info', INFO_INK, 13)
    makeRect('vOut', OUTLINE)
    makeRect('vTrack', {44, 50, 82})
    makeRect('vThumb', {235, 240, 255})
    for row = 1, rows do
        makeRect('barOut' .. row, OUTLINE)
        makeRect('barTrack' .. row, {20, 22, 44})
        makeRect('barThumb' .. row, {255, 255, 255})
    end
end

-- ---- which rows have a player on them -------------------------------------------
-- focus[row] = true for every visible row holding the cursor of a player who is still choosing
local function focusState()
    local focus, any = {}, false
    local p = start.p
    for side = 1, 2 do
        local cursor = start.c and start.c[side]
        local choosing = not (p ~= nil and p[side] ~= nil and p[side].selEnd == true)
        if cursor ~= nil and cursor.selY ~= nil and choosing then
            focus[cursor.selY] = true
            any = true
        end
    end
    return focus, any
end

local function rowOfSide(side)
    local cursor = start.c and start.c[side]
    local row = cursor and cursor.selY or 0
    local category = categoryAt(row) or categoryAt(0)
    return row, category
end

local function cursorIndexOnRow(row)
    for side = 1, 2 do
        local cursor = start.c and start.c[side]
        if cursor ~= nil and cursor.selY == row then
            return (state.offsets[state.categoryOffset + row + 1] or 0) + (cursor.selX or 0) + 1
        end
    end
    return nil
end

local function stageSelecting()
    local p = start.p
    return p ~= nil and p[1] ~= nil and p[2] ~= nil and p[1].selEnd == true and p[2].selEnd == true
end

local function put(anim, x, y)
    animSetPos(anim, x, y)
    animUpdate(anim)
    animDraw(anim)
end

-- ---- backdrop (layer -1: under the fighters and the grid) ------------------------
local function drawBackdrop(focus)
    put(ui.base, 0, 0)
    for side = 1, 2 do
        local _, category = rowOfSide(side)
        if category ~= nil then put(ui.panel[side][category.preset], FRAME.panelX[side], 0) end
    end
    for row = 0, rows - 1 do
        local category = categoryAt(row)
        if category ~= nil and focus[row] then
            put(ui.streak[category.preset], ART.streakX, gridY + row * pitchY + cellH / 2 + ART.streakY)
        end
    end
end

-- ---- dimming of rows nobody is on ----------------------------------------------------
local function drawDim(focus, any)
    if not any then return end
    for row = 0, rows - 1 do
        if categoryAt(row) ~= nil and not focus[row] then
            put(ui.dim, ART.bandX, gridY + row * pitchY + ART.bandY)
        end
    end
end

-- ---- series banners: name, scroll position inside the series ----------------------------
local function splitName(name)
    -- two lines at the space closest to the middle, if there is one
    local best, bestDist
    for i = 1, #name do
        if name:sub(i, i) == ' ' then
            local d = math.abs(i - #name / 2)
            if bestDist == nil or d < bestDist then best, bestDist = i, d end
        end
    end
    if best == nil then return {name} end
    return {name:sub(1, best - 1), name:sub(best + 1)}
end

local function drawRows(focus, any)
    for row = 0, rows - 1 do
        local category = categoryAt(row)
        if category ~= nil then
            local index = state.categoryOffset + row + 1
            local total = #category.slots
            local top = gridY + row * pitchY
            local k = (any and not focus[row]) and 0.45 or 1
            local entry = texts.banner
            if entry ~= nil then
                local name = category.name:upper()
                local lines = {name}
                if textWidth(entry, name) > ART.nameMaxW then lines = splitName(name) end
                local widest = 0
                for _, l in ipairs(lines) do widest = math.max(widest, textWidth(entry, l)) end
                local mul = widest > ART.nameMaxW and ART.nameMaxW / widest or 1
                local lineH = 17 * mul
                local y0 = top + ART.nameCY - (#lines - 1) * lineH / 2
                for i, l in ipairs(lines) do
                    local by = y0 + (i - 1) * lineH + 0.35 * FONT_H * entry.scale * mul
                    drawText('shadow', l, ART.nameX + 1.5, by + 1.5, mul)
                    drawText('banner', l, ART.nameX, by, mul, shade(WHITE, k))
                end
            end
            local shown = cursorIndexOnRow(row) or ((state.offsets[index] or 0) + 1)
            local c = texts.count
            if c ~= nil then
                drawText('count', string.format('%d/%d', shown, total), ART.countX, top + ART.countCY + 4, 1, shade(WHITE, k))
            end
            local bx1, bx2 = ART.barX, ART.barX + ART.barW
            local by1, by2 = top + ART.barCY - ART.barH / 2, top + ART.barCY + ART.barH / 2
            placeRect('barOut' .. (row + 1), bx1 - 2, by1 - 2, bx2 + 2, by2 + 2, OUTLINE)
            placeRect('barTrack' .. (row + 1), bx1, by1, bx2, by2, shade({60, 66, 100}, k))
            local span = math.max(1, total - columns)
            local thumbW = math.max(10, ART.barW * math.min(1, columns / total))
            local offset = state.offsets[index] or 0
            local tx = bx1 + (ART.barW - thumbW) * (offset / span)
            placeRect('barThumb' .. (row + 1), tx, by1, tx + thumbW, by2, shade(WHITE, k))
        end
    end
end

-- ---- vertical scroll bar for the series list (only with more series than rows) -----------
local function drawSeriesScroll()
    local total = #categories
    if total <= rows then return end
    local x1, x2 = FRAME.scrollX, FRAME.scrollX + 6
    local y1, y2 = gridY, gridY + rows * cellH + (rows - 1) * gapY
    placeRect('vOut', x1 - 2, y1 - 2, x2 + 2, y2 + 2, OUTLINE)
    placeRect('vTrack', x1, y1, x2, y2, {44, 50, 82})
    local span = math.max(1, total - rows)
    local thumbH = math.max(14, (y2 - y1) * rows / total)
    local ty = y1 + ((y2 - y1) - thumbH) * (state.categoryOffset / span)
    placeRect('vThumb', x1, ty, x2, ty + thumbH, {235, 240, 255})
end

-- ---- name bars: selected fighter of each side ---------------------------------------------
local function drawNames()
    local entry = texts.name
    for side = 1, 2 do
        local sel = start.p and start.p[side] and start.p[side].t_selTemp
        if sel ~= nil and #sel > 0 then
            local _, category = rowOfSide(side)
            local ink = category and PRESET_INK[category.preset] or WHITE
            local name = start.f_getName(sel[#sel].ref, side)
            if entry ~= nil and type(name) == 'string' and name ~= '' then
                name = name:upper()
                local w = textWidth(entry, name)
                local mul = w > FRAME.nameMaxW and FRAME.nameMaxW / w or 1
                local width = w * mul
                local x = side == 1 and FRAME.nameX1 or (FRAME.nameX2 - width)
                local y = FRAME.nameCY + 0.35 * entry.height * entry.scale * mul
                drawText('name', name, x, y, mul, ink)
            end
        end
    end
end

local function drawRosterInfo()
    local entry = texts.info
    if entry == nil then return end
    local fighters = 0
    for _, category in ipairs(categories) do fighters = fighters + #category.slots end
    local label = string.format('%d FIGHTERS', fighters)
    local w = textWidth(entry, label)
    drawText('info', label, FRAME.infoX - w / 2, FRAME.infoY + 0.35 * entry.height * entry.scale)
end

local function drawBars()
    for side = 1, 2 do
        local _, category = rowOfSide(side)
        if category ~= nil then put(ui.bar[side][category.preset], FRAME.panelX[side] == 0 and 0 or 640, FRAME.barY) end
    end
end

local function drawOverlay()
    if not loadUi() then return end
    local ok, err = pcall(function()
        local focus, any = focusState()
        drawBackdrop(focus)
        drawDim(focus, any)
        drawBars()
        drawNames()
        if not stageSelecting() then drawRosterInfo() end
        drawSeriesScroll()
        drawRows(focus, any)
    end)
    if not ok then report('overlay', err) end
end

local okSetup, errSetup = pcall(setupVisuals)
if not okSetup then report('setup', errSetup) end
hook.add('start.f_selectScreen', 'select-rebuild.overlay', drawOverlay)

print('[select-rebuild] active: ' .. tostring(#categories) .. ' categories, ' .. tostring(columns) .. ' columns x ' .. tostring(rows) .. ' visible')

return {categories = categories, state = state}
