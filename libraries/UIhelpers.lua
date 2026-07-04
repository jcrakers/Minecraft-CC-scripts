-- ui.lua
local ui = {}

local monitor
local activeTimers = {}

-- Track the current active tab
local currentTab = nil

-- Global items visible on ALL pages (e.g., Tab switches)
local staticObjects = {
    buttons = {},
    boxes = {},
    text = {}
}

-- Dynamic state containers
local tabStates = {}

-- Callback system for tab-specific logic
local tabCallbacks = {
    onTabChange = {},
    onRender = {},
    onPreRender = {},
    onClick = {}
}

function ui.registerTabCallback(tab, eventType, callback)
    tab = tab or "global"
    if not tabCallbacks[eventType] then return false end
    tabCallbacks[eventType][tab] = callback
    return true
end

function ui.makeState(name, customFields)
    if tabStates[name] then
        return false -- State already exists
    end

    local newState = {
        buttons = {},
        boxes = {},
        text = {}
    }

    -- Add custom fields if provided
    if customFields then
        for key, value in pairs(customFields) do
            newState[key] = value
        end
    end

    tabStates[name] = newState
    return true
end

function ui.readStateField(tab, field)
    if tabStates[tab] and tabStates[tab][field] ~= nil then
        return tabStates[tab][field]
    end
    return nil
end

function ui.setStateField(tab, field, value)
    if tabStates[tab] then
        tabStates[tab][field] = value
    end
end

function ui.init(peripheral, defaultTab)
    monitor = peripheral
    if defaultTab and tabStates[defaultTab] then
        currentTab = defaultTab
    end
    ui.render()
end

function ui.getCurrentTab()
    return currentTab
end

function ui.getCurrentState()
    if currentTab then
        return tabStates[currentTab]
    end
    return nil
end

function ui.selectTab(tabName)
    if tabStates[tabName] or tabName == "static" then
        currentTab = tabName
        -- Call global tab change callback if registered
        if tabCallbacks.onTabChange["global"] then
            tabCallbacks.onTabChange["global"](tabName, tabStates[tabName])
        end
        -- Call tab-specific tab change callback if registered
        if tabCallbacks.onTabChange[tabName] and tabStates[tabName] then
            tabCallbacks.onTabChange[tabName](tabStates[tabName])
        end
        ui.render() -- Redraw screen immediately on tab change
    end
end

function ui.makeBox(name, x, y, width, height, color, tab, zIndex, visible)
    local target = (tab == nil or tab == "") and staticObjects.boxes or tabStates[tab].boxes
    table.insert(target, {
        name = name,
        x = x,
        y = y,
        width = width,
        height = height,
        color = color,
        zIndex = zIndex or 0,
        visible = visible ~= false
    })
end

function ui.makeText(name, x, y, text, textColor, bgColor, tab, zIndex, visible)
    local target = (tab == nil or tab == "") and staticObjects.text or tabStates[tab].text
    table.insert(target, {
        name = name,
        x = x,
        y = y,
        text = text,
        textColor = textColor or colors.white,
        bgColor = bgColor or colors.black,
        zIndex = zIndex or 0,
        visible = visible ~= false
    })
end

local function drawBox(box)
    monitor.setBackgroundColor(box.color)
    
    for i = box.x, box.x + box.width - 1 do
        for j = box.y, box.y + box.height - 1 do
            monitor.setCursorPos(i, j)
            monitor.write(" ")
        end
    end
end

local function drawText(textObj)
    monitor.setBackgroundColor(textObj.bgColor)
    monitor.setTextColor(textObj.textColor)
    monitor.setCursorPos(textObj.x, textObj.y)
    monitor.write(textObj.text)
end

-- Helper function to sort objects by z-index
local function sortByZIndex(objects)
    table.sort(objects, function(a, b)
        local zIndexA = a.zIndex or 0
        local zIndexB = b.zIndex or 0
        return zIndexA < zIndexB
    end)
    return objects
end

-- Helper function to collect and sort all objects by z-index
local function collectAndSortObjects(boxes, texts, buttons)
    local allObjects = {}
    
    -- Add boxes with type marker (only if visible)
    for _, box in ipairs(boxes) do
        if box.visible ~= false then
            box.type = "box"
            table.insert(allObjects, box)
        end
    end
    
    -- Add text with type marker (only if visible)
    for _, textObj in ipairs(texts) do
        if textObj.visible ~= false then
            textObj.type = "text"
            table.insert(allObjects, textObj)
        end
    end
    
    -- Add buttons with type marker (only if visible)
    for _, btn in ipairs(buttons) do
        if btn.visible ~= false then
            btn.type = "button"
            table.insert(allObjects, btn)
        end
    end
    
    return sortByZIndex(allObjects)
end

-- A centralized drawing function that any button data object can use
local function drawButtonObject(b, usePushColor)
    local bgColor = usePushColor and b.pushColor or b.color
    monitor.setBackgroundColor(bgColor)
    
    if bgColor == colors.white or bgColor == colors.lightGray then
        monitor.setTextColor(colors.black)
    else
        monitor.setTextColor(colors.white)
    end

    for i = b.x, b.x + b.width - 1 do
        for j = b.y, b.y + b.height - 1 do
            monitor.setCursorPos(i, j)
            monitor.write(" ")
        end
    end
    
    local textX = b.x + math.floor(b.width / 2) - math.floor(#b.text / 2)
    local textY = b.y + math.floor(b.height / 2)
    
    if b.textColor then
        monitor.setTextColor(b.textColor)
    end
    
    monitor.setCursorPos(textX, textY)
    monitor.write(b.text)
end

function ui.render()
    monitor.setBackgroundColor(colors.black)
    monitor.setTextColor(colors.white)
    monitor.clear()

    -- Call global pre-render callback if registered
    if tabCallbacks.onPreRender["global"] then
        tabCallbacks.onPreRender["global"](monitor)
    end

    -- Call custom pre-render callback for current tab if registered
    if currentTab and tabCallbacks.onPreRender[currentTab] then
        tabCallbacks.onPreRender[currentTab](tabStates[currentTab], monitor)
    end

    -- Collect all objects to be rendered
    local allBoxes = {}
    local allText = {}
    local allButtons = {}

    -- Add static objects
    for _, box in ipairs(staticObjects.boxes) do
        table.insert(allBoxes, box)
    end
    for _, textObj in ipairs(staticObjects.text) do
        table.insert(allText, textObj)
    end
    for _, btn in ipairs(staticObjects.buttons) do
        table.insert(allButtons, btn)
    end

    -- Add tab-specific objects if a tab is active
    if currentTab and tabStates[currentTab] then
        local data = tabStates[currentTab]
        for _, box in ipairs(data.boxes) do
            table.insert(allBoxes, box)
        end
        for _, textObj in ipairs(data.text) do
            table.insert(allText, textObj)
        end
        for _, btn in ipairs(data.buttons) do
            table.insert(allButtons, btn)
        end
    end

    -- Sort all objects together by z-index
    local sortedObjects = collectAndSortObjects(allBoxes, allText, allButtons)
    
    -- Draw objects in z-index order
    for _, obj in ipairs(sortedObjects) do
        if obj.type == "box" then
            drawBox(obj)
        elseif obj.type == "text" then
            drawText(obj)
        elseif obj.type == "button" then
            drawButtonObject(obj, obj.isPressed)
        end
    end

    -- Call global render callback if registered
    if tabCallbacks.onRender["global"] then
        tabCallbacks.onRender["global"](monitor)
    end

    -- Call custom render callback for current tab if registered
    if currentTab and tabCallbacks.onRender[currentTab] then
        tabCallbacks.onRender[currentTab](tabStates[currentTab], monitor)
    end

    -- Reset system defaults
    monitor.setBackgroundColor(colors.black)
    monitor.setTextColor(colors.white)
end

function ui.getButton(name)
    for _, btn in ipairs(staticObjects.buttons) do
        if btn.name == name then
            return btn
        end
    end
    for _, tab in pairs(tabStates) do
        for _, btn in ipairs(tab.buttons) do
            if btn.name == name then
                return btn
            end
        end
    end
    return nil
end

function ui.getBox(name)
    for _, b in ipairs(staticObjects.boxes) do
        if b.name == name then
            return b
        end
    end
    for _, tab in pairs(tabStates) do
        for _, b in ipairs(tab.boxes) do
            if b.name == name then
                return b
            end
        end
    end
    return nil
end

function ui.getText(name)
    for _, t in ipairs(staticObjects.text) do
        if t.name == name then
            return t
        end
    end
    for _, tab in pairs(tabStates) do
        for _, t in ipairs(tab.text) do
            if t.name == name then
                return t
            end
        end
    end
    return nil
end

function ui.makeButton(name, x, y, width, height, color, text, targetState, pushColor, textColor, zIndex, visible)
    color = color or colors.white
    if textColor == nil then
        if color == colors.black then
            textColor = colors.white
        else
            textColor = colors.black
        end
    end
    targetState = targetState or "static"
    zIndex = zIndex or 0
    
    if pushColor == nil then
        local darkMap = {
            [colors.white]     = colors.lightGray,
            [colors.lightGray] = colors.gray,
            [colors.gray]      = colors.black,
            [colors.yellow]    = colors.orange,
            [colors.orange]    = colors.red,
            [colors.red]       = colors.brown,
            [colors.lightBlue] = colors.blue,
            [colors.cyan]      = colors.blue,
            [colors.lime]      = colors.green,
            [colors.purple]    = colors.magenta,
            [colors.green]     = colors.lime,
            [colors.black]     = colors.lightGray,
        }
        pushColor = darkMap[color] or color
    end

    local btnData = {
        x = x, y = y, width = width, height = height,
        color = color, text = text, pushColor = pushColor, name = name, textColor = textColor, zIndex = zIndex, visible = visible ~= false
    }

    -- Safely file the button into the correct collection
    if targetState == "static" then
        table.insert(staticObjects.buttons, btnData)
    elseif tabStates[targetState] then
        table.insert(tabStates[targetState].buttons, btnData)
    end
end

function ui.handleButtonPress(buttonName)
    local button = ui.getButton(buttonName)
    
    if button then
        button.isPressed = true
        ui.render() -- Force the render cycle to draw the pushed state
        
        os.queueEvent("button_press", button.name)
        
        local timerId = os.startTimer(0.15)
        activeTimers[timerId] = button.name
    end
end

function ui.handleTimer(timerId)
    local buttonName = activeTimers[timerId]
    if buttonName then
        local button = ui.getButton(buttonName)
        if button then
            button.isPressed = false
            ui.render() -- Force the render cycle to restore the normal state
        end
        activeTimers[timerId] = nil
    end
end

function ui.checkClick(x, y)
    -- Check static buttons first
    for _, button in ipairs(staticObjects.buttons) do
        if button.visible ~= false and x >= button.x and x < button.x + button.width and 
           y >= button.y and y < button.y + button.height then
            ui.handleButtonPress(button.name)
            return true
        end
    end
    
    -- Check current tab's buttons
    if tabStates[currentTab] then
        for _, button in ipairs(tabStates[currentTab].buttons) do
            if button.visible ~= false and x >= button.x and x < button.x + button.width and
               y >= button.y and y < button.y + button.height then
                ui.handleButtonPress(button.name)
                return true
            end
        end
    end

    -- Call custom click callback for current tab if registered
    if currentTab and tabCallbacks.onClick[currentTab] then
        local handled = tabCallbacks.onClick[currentTab](x, y, tabStates[currentTab])
        if handled then
            return true
        end
    end

    return false
end

return ui