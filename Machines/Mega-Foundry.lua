local ui = require("UIhelpers")

local me = peripheral.find("me_bridge")
local monitor = peripheral.find("monitor")

local blockTank = peripheral.wrap("mob_grinding_utils:jumbo_tank_4")
local ingotTank = peripheral.wrap("mob_grinding_utils:jumbo_tank_6")
local gemTank = peripheral.wrap("mob_grinding_utils:jumbo_tank_5")
local nuggetTank = peripheral.wrap("mob_grinding_utils:jumbo_tank_3")

-- Create states dynamically
ui.makeState("drain", {
    currentPage = 1,
    itemsPerPage = 10,
    selectedItem = "",
    selectedItemAmount = 0,
    block = true,
    output = "false",
    nugget = false,
    outputAmount = 0,
    validOutput = false,
    currentlyOutputting = false,
    fluids = {},
    blockMb = 810,
    typeMb = 90,
    nuggetMb = 10
})

ui.makeState("cast", {
    selectedPattern = ""
})

-- Register tab change callbacks
ui.registerTabCallback("drain", "onTabChange", function(state)
    state.currentPage = 1
    state.selectedItem = ""
end)

ui.registerTabCallback("cast", "onTabChange", function(state)
    state.selectedPattern = ""
end)

-- Register render callbacks
ui.registerTabCallback("drain", "onPreRender", function(data, monitor)
    -- Draw fluid list
    local startIndex = ((data.currentPage - 1) * data.itemsPerPage) + 1
    local endIndex = math.min(startIndex + data.itemsPerPage - 1, #data.fluids)

    monitor.setBackgroundColor(colors.black)
    monitor.setTextColor(colors.white)

    for i = startIndex, endIndex do
        local fluid = data.fluids[i]
        local y = 8 + (i - startIndex) * 2
        monitor.setCursorPos(2, y)

        -- CHECK SELECTION STATE
        if data.selectedItem == fluid.name then
            monitor.setBackgroundColor(colors.gray)   -- Gray highlight bar
            monitor.setTextColor(colors.yellow)       -- Pop color for text
        else
            monitor.setBackgroundColor(colors.black)  -- Default look
            monitor.setTextColor(colors.white)
        end

        local name = fluid.name
        local _, endPos = string.find(name, ":")
        if endPos then
            name = string.sub(name, endPos + 1)
        end
        if #name > 20 then
            name = string.sub(name, 1, 17) .. "..."
        end
        name = string.gsub(name, "_", " ")
        name = string.upper(string.sub(name, 1, 1)) .. string.lower(string.sub(name, 2))
        monitor.write(name)
        monitor.setCursorPos(19, y)
        monitor.write(fluid.count .. "mb")
    end

    -- Update output estimates
    data.validOutput = data.outputAmount > 0

    if data.validOutput then
        data.validOutput = not data.currentlyOutputting
    end

    local outputText = ""
    local outputColor = 0
    local pushColor = colors.red
    if data.validOutput then
        outputText = "!!!OUTPUT!!!"
        outputColor = colors.green
        pushColor = colors.lime
    else
        outputText = "Invalid"
        outputColor = colors.red
        pushColor = colors.red
    end

    local outputBtn = ui.getButton("output_button")
    if outputBtn then
        outputBtn.color = outputColor
        outputBtn.text = outputText
        outputBtn.pushColor = pushColor
    end

    -- Update type button text and color based on current state
    local typeBtn = ui.getButton("output_type")
    if typeBtn then
        if data.output == "false" then
            typeBtn.color = colors.red
            typeBtn.text = "Type: None"
        else
            typeBtn.color = colors.green
            typeBtn.text = "Type: " .. data.output
        end
    end

    local outputBorder = ui.getBox("output_border")
    local outputBox = ui.getBox("output_box")
    local outputTitle = ui.getText("output_title")
    local outputText = ui.getText("output_text")
    local outputProgressBorder = ui.getBox("output_progress_border")
    local outputProgress = ui.getBox("output_progress")
    local outputDrainProgress = ui.getBox("output_drain_progress")

    if data.currentlyOutputting then
        -- Show output progress elements
        if outputBorder then outputBorder.visible = true end
        if outputBox then outputBox.visible = true end
        if outputTitle then outputTitle.visible = true end
        if outputText then outputText.visible = true end
        if outputProgressBorder then outputProgressBorder.visible = true end
        if outputProgress then outputProgress.visible = true end
        if outputDrainProgress then outputDrainProgress.visible = true end
    else
        -- Hide output progress elements
        if outputBorder then outputBorder.visible = false end
        if outputBox then outputBox.visible = false end
        if outputTitle then outputTitle.visible = false end
        if outputText then outputText.visible = false end
        if outputProgressBorder then outputProgressBorder.visible = false end
        if outputProgress then outputProgress.visible = false end
        if outputDrainProgress then outputDrainProgress.visible = false end
    end
end)

-- Application-specific pagination functions
local function updatePageInfo()
    local state = ui.getCurrentState()
    if state and ui.getCurrentTab() == "drain" then
        local pageInfo = ui.getText("page_info")
        if pageInfo then
            pageInfo.text = "Page " .. tostring(state.currentPage) .. " of " .. tostring(math.ceil(#state.fluids / state.itemsPerPage))
        end
    end
end

local function nextPage()
    local state = ui.getCurrentState()
    if state and ui.getCurrentTab() == "drain" then
        state.currentPage = state.currentPage + 1
        if state.currentPage > math.ceil(#state.fluids / state.itemsPerPage) then
            state.currentPage = 1
        end
        updatePageInfo()
        ui.render()
    end
end

local function prevPage()
    local state = ui.getCurrentState()
    if state and ui.getCurrentTab() == "drain" then
        state.currentPage = state.currentPage - 1
        if state.currentPage < 1 then
            state.currentPage = math.max(1, math.ceil(#state.fluids / state.itemsPerPage))
        end
        updatePageInfo()
        ui.render()
    end
end

local function changeOutput(outputType)
    local state = ui.getCurrentState()
    if state and ui.getCurrentTab() == "drain" then
        if outputType == "block" then
            state.block = not state.block
            local blockBtn = ui.getButton("output_block")
            if blockBtn then
                blockBtn.color = state.block and colors.green or colors.red
            end
            local blockField = ui.getText("output_block_field")
            if blockField then
                blockField.text = "Block: " .. tostring(state.block)
            end
        elseif outputType == "type" then
            -- Toggle between the detected type and false
            if state.output ~= "false" then
                state.output = "false"
            else
                -- Auto-detect gem vs ingot based on selected fluid
                if isGemFluid(state.selectedItem) then
                    state.output = "Gem"
                else
                    state.output = "Ingot"
                end
            end
            
            -- Update the single type button
            local typeBtn = ui.getButton("output_type")
            if typeBtn then
                if state.output == "false" then
                    typeBtn.color = colors.red
                    typeBtn.text = "Type: None"
                else
                    typeBtn.color = colors.green
                    typeBtn.text = "Type: " .. state.output
                end
            end
            
            local typeField = ui.getText("output_type_field")
            if typeField then
                typeField.text = "Type:  " .. state.output
            end
        elseif outputType == "nugget" then
            state.nugget = not state.nugget
            local nuggetBtn = ui.getButton("output_nugget")
            if nuggetBtn then
                nuggetBtn.color = state.nugget and colors.green or colors.red
            end
            local nuggetField = ui.getText("output_nugget_field")
            if nuggetField then
                nuggetField.text = "Nugget:" .. tostring(state.nugget)
            end
        end
        ui.render()
    end
end


local overrideList = {
    ["create:chocolate"] = {nuggetMb = 0, typeMb = 250, blockMb = 0},
    ["productivemetalworks:molten_netherite"] = {nuggetMb = 0, typeMb = 90, blockMb = 810},
    ["productivemetalworks:molten_ancient_debris"] = {nuggetMb = 0, typeMb = 100, blockMb = 0},
    ["pneumaticcraft:plastic"] = {nuggetMb = 0, typeMb = 1000, blockMb = 0},
    ["integrateddynamics:liquid_chorus"] = {nuggetMb = 1000, typeMb = 0, blockMb = 0},
    ["integrateddynamics:menril_resin"] = {nuggetMb = 100, typeMb = 0, blockMb = 0},
    -- Add more overrides as needed
    -- Example: ["fluid:name"] = {nuggetMb = 10, typeMb = 90, blockMb = 810}
    -- Note: Keys should be lowercase for case-insensitive matching
}

-- Array of gem fluids for automatic type detection
local gemFluids = {
    "oritech:still_biofuel",
    "productivemetalworks:molten_emerald",
    "productivemetalworks:molten_diamond",
    "productivemetalworks:molten_lapis",
    "productivemetalworks:molten_quartz",
    "productivemetalworks:molten_ender",
    "productivemetalworks:molten_aquamarine",
    "productivemetalworks:molten_ruby",
    "productivemetalworks:molten_peridot",
    "productivemetalworks:molten_garnet",
    "productivemetalworks:molten_rose_quartz",
    "productivemetalworks:molten_moldavite",
    "productivemetalworks:molten_amethyst",
    "productivemetalworks:molten_carnelian",
    "productivemetalworks:molten_ammonlite",
    "productivemetalworks:molten_black_diamond",
    "productivemetalworks:molten_fluxite",
    "productivemetalworks:molten_tanzanite",
    "productivemetalworks:molten_heliodor",
    "productivemetalworks:molten_alexandrite",
    "productivemetalworks:molten_citrine",
    "productivemetalworks:molten_topaz",
    "productivemetalworks:molten_pearl",
    "productivemetalworks:molten_sapphire",
    "productivemetalworks:molten_iolite",
    "productivemetalworks:molten_kyanite",
    "productivemetalworks:molten_white_diamond",
    "productivemetalworks:molten_turquoise",
    "productivemetalworks:molten_opal",
}

local function checkOverride()
    local state = ui.getCurrentState()
    if not state or not state.selectedItem then return false end
    
    -- Check if the selected fluid has an override in the overrideList
    return overrideList[string.lower(state.selectedItem)] ~= nil
end

-- Function to check if a fluid is a gem fluid
local function isGemFluid(fluidName)
    if not fluidName then return false end
    
    local lowerName = string.lower(fluidName)
    for _, gemFluid in ipairs(gemFluids) do
        if string.lower(gemFluid) == lowerName then
            return true
        end
    end
    return false
end

-- Function to auto-detect and set the type based on selected fluid
local function autoDetectType()
    local state = ui.getCurrentState()
    if not state or not state.selectedItem then return end
    
    -- Auto-detect gem vs ingot based on selected fluid
    if isGemFluid(state.selectedItem) then
        state.output = "Gem"
    else
        state.output = "Ingot"
    end
    
    -- Update the single type button
    local typeBtn = ui.getButton("output_type")
    if typeBtn then
        typeBtn.color = colors.green
        typeBtn.text = "Type: " .. state.output
    end
    
    local typeField = ui.getText("output_type_field")
    if typeField then
        typeField.text = "Type:  " .. state.output
    end
end

local function setOverride()
    local state = ui.getCurrentState()
    if not state or not state.selectedItem then return 10, 90, 810 end
    
    local override = overrideList[string.lower(state.selectedItem)]
    if not override then return 10, 90, 810 end
    
    -- Return nuggetMb, typeMb, blockMb in that order
    return override.nuggetMb, override.typeMb, override.blockMb
end

local function changeOutputAmount(option, amount)
    local state = ui.getCurrentState()
    if not state then return end
    
    -- Get the selected fluid's available MB
    local selectedFluid = nil
    for _, fluid in ipairs(state.fluids) do
        if fluid.name == state.selectedItem then
            selectedFluid = fluid
            break
        end
    end
    
    if not selectedFluid then return end
    
    local maxOutputMb = selectedFluid.count


    -- Define MB values based on output type
    state.blockMb = 810
    state.typeMb = 90
    state.nuggetMb = 10

    if state.output == "Gem" then
        state.typeMb = 100
        state.blockMb = 900
    elseif state.output == "false" then
        -- Default to ingot values when type is not set
        state.typeMb = 90
        state.blockMb = 810
    end

    if checkOverride() then
        state.nuggetMb, state.typeMb, state.blockMb = setOverride()
    end
    
    -- Local function to update display text
    local function updateText(blocks, types, nuggets, mbAmount)
        -- Update display text
        local typeText = state.output
        if typeText == "Gem" then
            typeText = "Gems:   "
        elseif typeText == "Ingot" then
            typeText = "Ingots: "
        elseif typeText == "false" then
            typeText = "Type:   "
        end
        
        local blocksText = ui.getText("output_set_blocks")
        if blocksText then
            blocksText.text = state.blockMb > 0 and "Blocks: " .. blocks or "Blocks: N/A"
        end

        local ingotsText = ui.getText("output_set_ingots")
        if ingotsText then
            ingotsText.text = state.typeMb > 0 and typeText .. types or typeText .. "N/A"
        end

        local nuggetsText = ui.getText("output_set_nuggets")
        if nuggetsText then
            nuggetsText.text = state.nuggetMb > 0 and "Nuggets:" .. nuggets or "Nuggets:N/A"
        end

        local amountText = ui.getText("output_amount")
        if amountText then
            amountText.text = mbAmount .. "mb"
        end
        
        ui.render()
    end
    
    -- Handle max option - set to maximum available
    if option == "max" then
        state.outputAmount = maxOutputMb
        
        -- Recalculate amounts for display
        local remainingAfterBlocks = maxOutputMb
        local blocks, types, nuggets
        
        if state.blockMb > 0 then
            blocks = math.floor(maxOutputMb / state.blockMb)
            remainingAfterBlocks = maxOutputMb % state.blockMb
        else
            blocks = 0
        end

        if state.typeMb > 0 then
            types = math.floor(remainingAfterBlocks / state.typeMb)
            remainingAfterBlocks = remainingAfterBlocks % state.typeMb
        else
            types = 0
        end

        if state.nuggetMb > 0 then
            nuggets = math.floor(remainingAfterBlocks / state.nuggetMb)
        else
            nuggets = 0
        end
        
        updateText(blocks, types, nuggets, maxOutputMb)
        return
    end
    
    -- Handle min option - set to zero
    if option == "min" then
        state.outputAmount = 0
        updateText(0, 0, 0, 0)
        return
    end
    
    -- Calculate ratios (how many of each fit in the next tier)
    -- Handle cases where certain tiers might not be supported (0 MB)
    local nuggetsPerType = (state.nuggetMb > 0 and state.typeMb > 0) and (state.typeMb / state.nuggetMb) or 0
    local typesPerBlock = (state.typeMb > 0 and state.blockMb > 0) and (state.blockMb / state.typeMb) or 0
    
    -- Calculate current amounts from state.outputAmount
    -- Handle cases where certain tiers might not be supported (0 MB)
    local currentMb = state.outputAmount
    local blocks, types, nuggets, remainingAfterBlocks
    
    if state.blockMb > 0 then
        blocks = math.floor(currentMb / state.blockMb)
        remainingAfterBlocks = currentMb % state.blockMb
    else
        blocks = 0
        remainingAfterBlocks = currentMb
    end

    if state.typeMb > 0 then
        types = math.floor(remainingAfterBlocks / state.typeMb)
        remainingAfterBlocks = remainingAfterBlocks % state.typeMb
    else
        types = 0
    end

    if state.nuggetMb > 0 then
        nuggets = math.floor(remainingAfterBlocks / state.nuggetMb)
    else
        nuggets = 0
    end
    
    -- Handle increment/decrement based on option
    if option == "nugget" then
        if state.nuggetMb > 0 then
            nuggets = nuggets + amount
            -- Loop nuggets: if they reach nuggetsPerType, reset to 0 and increment types
            if nuggetsPerType > 0 and nuggets >= nuggetsPerType then
                nuggets = 0
                types = types + 1
                -- Loop types: if they reach typesPerBlock, reset to 0 and increment blocks
                if typesPerBlock > 0 and types >= typesPerBlock then
                    types = 0
                    blocks = blocks + 1
                end
            elseif nuggets < 0 then
                -- Handle negative nuggets by borrowing from types
                if types > 0 then
                    nuggets = nuggetsPerType - 1
                    types = types - 1
                elseif blocks > 0 then
                    -- No types to borrow from, but have blocks
                    nuggets = nuggetsPerType - 1
                    types = typesPerBlock - 1
                    blocks = blocks - 1
                else
                    -- Nothing to borrow from, just set to 0
                    nuggets = 0
                end
            end
        end
    elseif option == "type" then
        if state.typeMb > 0 then
            types = types + amount
            -- Loop types: if they reach typesPerBlock, reset to 0 and increment blocks
            if typesPerBlock > 0 and types >= typesPerBlock then
                types = 0
                blocks = blocks + 1
            elseif types < 0 then
                -- Handle negative types by borrowing from blocks
                if blocks > 0 then
                    types = typesPerBlock - 1
                    blocks = blocks - 1
                else
                    -- No blocks to borrow from, just set to 0
                    types = 0
                end
            end
        end
    elseif option == "block" then
        if state.blockMb > 0 then
            blocks = blocks + amount
        end
    end
    
    -- Clamp all values between 0 and their maximums
    blocks = math.max(0, blocks)
    types = math.max(0, types)
    nuggets = math.max(0, nuggets)
    
    -- Calculate new total MB
    -- Handle cases where certain tiers might not be supported (0 MB)
    local newOutputMb = 0
    if state.blockMb > 0 then newOutputMb = newOutputMb + blocks * state.blockMb end
    if state.typeMb > 0 then newOutputMb = newOutputMb + types * state.typeMb end
    if state.nuggetMb > 0 then newOutputMb = newOutputMb + nuggets * state.nuggetMb end
    
    -- Clamp output amount between 0 and available MB
    newOutputMb = math.max(0, math.min(newOutputMb, maxOutputMb))
    
    -- Round to nearest smallest enabled tier increment
    local smallestIncrement = nil
    if state.nugget and state.nuggetMb > 0 then
        smallestIncrement = state.nuggetMb
    elseif (state.output == "Ingot" or state.output == "Gem" or state.output == "false") and state.typeMb > 0 then
        smallestIncrement = state.typeMb
    elseif state.block and state.blockMb > 0 then
        smallestIncrement = state.blockMb
    end
    
    if smallestIncrement then
        newOutputMb = math.floor(newOutputMb / smallestIncrement) * smallestIncrement
    end
    
    -- Recalculate amounts after clamping
    -- Handle cases where certain tiers might not be supported (0 MB)
    local remainingAfterBlocks = newOutputMb

    if state.blockMb > 0 then
        blocks = math.floor(newOutputMb / state.blockMb)
        remainingAfterBlocks = newOutputMb % state.blockMb
    else
        blocks = 0
    end

    if state.typeMb > 0 then
        types = math.floor(remainingAfterBlocks / state.typeMb)
        remainingAfterBlocks = remainingAfterBlocks % state.typeMb
    else
        types = 0
    end

    if state.nuggetMb > 0 then
        nuggets = math.floor(remainingAfterBlocks / state.nuggetMb)
    else
        nuggets = 0
    end
    
    -- Update state with MB value
    state.outputAmount = newOutputMb
    
    updateText(blocks, types, nuggets, newOutputMb)
end

-- Register click callback for fluid list selection
ui.registerTabCallback("drain", "onClick", function(x, y, state)
    local startIndex = ((state.currentPage - 1) * state.itemsPerPage) + 1
    local endIndex = math.min(startIndex + state.itemsPerPage - 1, #state.fluids)

    -- Loop through the screen rows where fluids are actually drawn
    for i = startIndex, endIndex do
        local targetY = 8 + (i - startIndex) * 2

        -- If the user clicked this specific Y row (adjust width boundaries if needed)
        if y == targetY and x >= 2 and x <= 27 then
            local fluid = state.fluids[i]

            state.selectedItem = fluid.name
            state.selectedItemAmount = fluid.amount

            -- Clear output amount when selecting a new fluid
            state.outputAmount = 0
            changeOutputAmount("nugget", 0)
            
            -- Auto-detect type based on selected fluid
            autoDetectType()
            
            ui.render() -- Redraw immediately to update the highlight bar
            return true
        end
    end
    
    return false
end)

local REFRESH_RATE = 3.0
local dataTimer = os.startTimer(REFRESH_RATE)

-- Application-specific functions
local function importFluids(fluids)
    ui.setStateField("drain", "fluids", fluids)
end

local function output()
    local state = ui.getCurrentState() 
    
    if state and state.validOutput and state.selectedItem ~= "" and state.outputAmount > 0 then
        state.currentlyOutputting = true
        ui.render()

        local outputProgressBox = ui.getBox("output_progress")
        local outputDrainProgressBox = ui.getBox("output_drain_progress")

        local maxBarWidth = 26 -- matches boxWidth - 6
        outputProgressBox.width = 0
        outputDrainProgressBox.width = 0

        -- 1. Parse your exact total state amount down to individual batch demands
        local remaining = state.outputAmount
        local jobs = {}

        if state.block and state.blockMb > 0 then
            local blockCount = math.floor(remaining / state.blockMb)
            if blockCount > 0 then
                table.insert(jobs, {
                    tank = blockTank,
                    name = "mob_grinding_utils:jumbo_tank_4",
                    amount = blockCount * state.blockMb
                })
                remaining = remaining % state.blockMb
            end
        end

        if state.output ~= "false" and state.typeMb > 0 then
            local typeCount = math.floor(remaining / state.typeMb)
            if typeCount > 0 then
                local targetTank = (state.output == "Gem") and gemTank or ingotTank
                local targetName = (state.output == "Gem") and "mob_grinding_utils:jumbo_tank_5" or "mob_grinding_utils:jumbo_tank_6"
                table.insert(jobs, {
                    tank = targetTank,
                    name = targetName,
                    amount = typeCount * state.typeMb
                })
                remaining = remaining % state.typeMb
            end
        elseif state.output == "false" and state.typeMb > 0 then
            -- When type is false, default to ingot tank
            local typeCount = math.floor(remaining / state.typeMb)
            if typeCount > 0 then
                table.insert(jobs, {
                    tank = ingotTank,
                    name = "mob_grinding_utils:jumbo_tank_6",
                    amount = typeCount * state.typeMb
                })
                remaining = remaining % state.typeMb
            end
        end

        if state.nugget and state.nuggetMb > 0 then
            local nuggetCount = math.floor(remaining / state.nuggetMb)
            if nuggetCount > 0 then
                table.insert(jobs, {
                    tank = nuggetTank,
                    name = "mob_grinding_utils:jumbo_tank_3",
                    amount = nuggetCount * state.nuggetMb
                })
                remaining = remaining % state.nuggetMb
            end
        end

        -- 2. Track total operations metrics across all designated tanks
        local totalAmountToExport = state.outputAmount
        local totalExported = 0
        local totalDrained = 0
        local chunkSize = 1000

        -- 3. Execute tasks sequentially per tank type
        for _, job in ipairs(jobs) do
            local jobExported = 0
            local jobDrained = 0
            
            -- Take an initial reading of this job's specific target tank
            local tankData = job.tank.tanks()[1]
            local initialTankAmount = tankData and tankData.amount or 0

            while true do
                -- A. Export to current target tank
                if jobExported < job.amount then
                    local amountToExport = math.min(chunkSize, job.amount - jobExported)
                    local success, err = me.exportFluid({
                        name = state.selectedItem,
                        count = amountToExport
                    }, job.name)
                    
                    if success then
                        jobExported = jobExported + amountToExport
                        totalExported = totalExported + amountToExport
                    else
                        print("Export halted: " .. (err or "Unknown error"))
                        break 
                    end
                end

                -- B. Dynamic Drain calculation for current target tank
                local currentTankData = job.tank.tanks()[1]
                local currentTankAmount = currentTankData and currentTankData.amount or 0

                local currentJobDrained = initialTankAmount + jobExported - currentTankAmount
                currentJobDrained = math.max(0, math.min(currentJobDrained, job.amount))
                
                -- Calculate progress widths based on historical job baselines
                local liveTotalDrained = totalDrained + currentJobDrained

                -- C. Update Live Progress Bars
                outputProgressBox.width = math.ceil((totalExported / totalAmountToExport) * maxBarWidth)
                outputDrainProgressBox.width = math.ceil((liveTotalDrained / totalAmountToExport) * maxBarWidth)
                ui.render()

                -- D. Move to next tank when this one is fully exported and cleared out
                if jobExported >= job.amount and currentTankAmount <= initialTankAmount then
                    totalDrained = totalDrained + job.amount
                    break
                end

                -- os.sleep(0.05)
            end
        end

        -- 4. Reset calculations and clear UI text values back to 0
        state.outputAmount = 0
        changeOutputAmount("nugget", 0)
        state.currentlyOutputting = false
        importFluids(me.getFluids())
        dataTimer = os.startTimer(REFRESH_RATE)
        ui.render()
    end
end

local fluids = me.getFluids()
importFluids(fluids)

-- Initialize UI
local title = "--- Mega-Foundry controller ---"
local width, height = monitor.getSize()

ui.makeButton("drain", 2, 3, 23, 3, colors.white, "Drain resources", nil, nil, nil, 2)
ui.makeButton("cast", 27, 3, 23, 3, colors.white, "Cast parts", nil, nil, nil, 2)

ui.makeBox("header", 1, 1, width, 6, colors.yellow)
ui.makeText("title", math.floor(width/2) - math.floor(#title/2), 1, title, colors.black, colors.yellow, nil, 2)

ui.makeBox("footer", 1, 29, 50, 5, colors.yellow)

ui.makeText("fluid_total", 2, 33, "Total fluids: " .. tostring(me.getUsedExternalFluidStorage()) .. "mb", colors.black, colors.yellow)


-- Drain tab
ui.makeButton("prev_page", 2, 30, 5, 3, colors.white, "<<<", "drain", nil, nil, 2)
ui.makeButton("next_page", 8, 30, 5, 3, colors.white, ">>>", "drain", nil, nil, 2)
ui.makeText("page_info", 15, 30, "Page " .. tostring(ui.readStateField("drain", "currentPage")) .. " of " .. tostring(math.ceil(#ui.readStateField("drain", "fluids") / ui.readStateField("drain", "itemsPerPage"))), colors.black, colors.white, "drain", 2)

ui.makeBox("options_border", 29, 7, 22, 22, colors.yellow, "drain")
ui.makeBox("options_box", 30, 8, 20, 20, colors.white, "drain", 1)
ui.makeText("options_title", 30, 7, "Options", colors.black, colors.white, "drain", 1)

ui.makeButton("output_block", 31, 9, 18, 2, colors.green, "Block", "drain", colors.gray, nil, 2)
ui.makeButton("output_type", 31, 12, 18, 2, colors.red, "Type: None", "drain", colors.gray, nil, 2)
ui.makeButton("output_nugget", 31, 15, 18, 2, colors.red, "Nugget", "drain", colors.gray, nil, 2)

ui.makeText("output_settings", 31, 18, "  Output settings ", colors.black, colors.lightGray, "drain", 2)
ui.makeText("output_block_field", 33, 19, "Block: true", colors.black, colors.white, "drain", 2)
ui.makeText("output_type_field", 33, 20, "Type:  false", colors.black, colors.white, "drain", 2)
ui.makeText("output_nugget_field", 33, 21, "Nugget:false", colors.black, colors.white, "drain", 2)

ui.makeText("output_estimate", 31, 23, "  Output amount   ", colors.black, colors.lightGray, "drain", 2)
ui.makeText("output_set_blocks", 33, 24, "Blocks: " .. 0, colors.black, colors.white, "drain", 2)
ui.makeText("output_set_ingots", 33, 25, "Ingot:  " .. 0, colors.black, colors.white, "drain", 2)
ui.makeText("output_set_nuggets", 33, 26, "Nuggets:" .. 0, colors.black, colors.white, "drain", 2)

ui.makeButton("increment_blocks", 48, 24, 1, 1, colors.black, "+", "drain", nil, nil, 2)
ui.makeButton("decrement_blocks", 31, 24, 1, 1, colors.black, "-", "drain", nil, nil, 2)
ui.makeButton("increment_ingots", 48, 25, 1, 1, colors.black, "+", "drain", nil, nil, 2)
ui.makeButton("decrement_ingots", 31, 25, 1, 1, colors.black, "-", "drain", nil, nil, 2)
ui.makeButton("increment_nuggets", 48, 26, 1, 1, colors.black, "+", "drain", nil, nil, 2)
ui.makeButton("decrement_nuggets", 31, 26, 1, 1, colors.black, "-", "drain", nil, nil, 2)
ui.makeButton("max_output", 47, 27, 3, 1, colors.black, "Max", "drain", nil, nil, 2)
ui.makeButton("min_output", 30, 27, 3, 1, colors.black, "Min", "drain", nil, nil, 2)

ui.makeText("output_amount", 33, 27, ui.readStateField("drain", "outputAmount") .. "mb", colors.black, colors.white, "drain", 2)

ui.makeButton("output_button", 31, 29, 18, 4, colors.green, "!!!OUTPUT!!!", "drain", nil, nil, 2)

-- Output box
local boxWidth = 32
local boxHeight = 10
ui.makeBox("output_border", math.floor((width - boxWidth) / 2), math.floor((height - boxHeight) / 2), boxWidth, boxHeight, colors.cyan, nil, 3)
ui.makeBox("output_box", math.floor((width - boxWidth) / 2) + 1, math.floor((height - boxHeight) / 2) + 1, boxWidth - 2, boxHeight - 2, colors.white, nil, 4)
ui.makeText("output_title", math.floor((width - boxWidth) / 2) + 1, math.floor((height - boxHeight) / 2), "Output", colors.black, colors.white, nil, 4)

ui.makeText("output_text", math.floor((width - boxWidth) / 2) + 2, math.floor((height - boxHeight) / 2) + 2, "Outputting progress...", colors.black, colors.white, nil, 5)
ui.makeBox("output_progress_border", math.floor((width - boxWidth) / 2) + 2, math.floor((height - boxHeight) / 2) + 4, boxWidth - 4, 4, colors.gray, nil, 6)
ui.makeBox("output_progress", math.floor((width - boxWidth) / 2) + 3, math.floor((height - boxHeight) / 2) + 5, 0, 1, colors.green, nil, 7)
ui.makeBox("output_drain_progress", math.floor((width - boxWidth) / 2) + 3, math.floor((height - boxHeight) / 2) + 6, 0, 1, colors.blue, nil, 7)

ui.init(monitor, "drain")

while true do
    -- Pull ANY event in the main loop
    local event, p1, p2, p3 = os.pullEvent()

    if event == "monitor_touch" then
        -- Pass x and y to the UI helper to see if a button was hit
        if ui.readStateField("drain", "currentlyOutputting") then
            -- Do nothing
        else
            ui.checkClick(p2, p3)
        end

    elseif event == "timer" then
        -- Pass the timer ID to the UI helper to handle the button release
        ui.handleTimer(p1)
        if p1 == dataTimer then
            local fluids = me.getFluids()
            importFluids(fluids)
            ui.render()
            dataTimer = os.startTimer(REFRESH_RATE)
        end

    elseif event == "button_press" then
        -- Handle your custom button logic safely here!
        local buttonName = p1
        if buttonName == "drain" then
            ui.selectTab("drain")
        elseif buttonName == "cast" then
            ui.selectTab("cast")
        elseif buttonName == "next_page" then
            nextPage()
        elseif buttonName == "prev_page" then
            prevPage()
        elseif buttonName == "output_block" then
            changeOutput("block")
        elseif buttonName == "output_type" then
            changeOutput("type")
        elseif buttonName == "output_nugget" then
            changeOutput("nugget")
        elseif buttonName == "increment_blocks" then
            changeOutputAmount("block", 1)
        elseif buttonName == "decrement_blocks" then
            changeOutputAmount("block", -1)
        elseif buttonName == "increment_ingots" then
            changeOutputAmount("type", 1)
        elseif buttonName == "decrement_ingots" then
            changeOutputAmount("type", -1)
        elseif buttonName == "increment_nuggets" then
            changeOutputAmount("nugget", 1)
        elseif buttonName == "decrement_nuggets" then
            changeOutputAmount("nugget", -1)
        elseif buttonName == "max_output" then
            changeOutputAmount("max")
        elseif buttonName == "min_output" then
            changeOutputAmount("min")
        elseif buttonName == "output_button" then
            output()
        end
    end
end