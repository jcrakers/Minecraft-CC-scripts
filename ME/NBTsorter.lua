-- Initialize peripherals
local Barrels = peripheral.find("inventory")
local MEsystem = peripheral.find("me_bridge")

PreviousItem = ""

TotalMEimportQuantity = 0
TotalBarrelImportQuantity = 0

redstone.setOutput("top", true)
sleep(0.1)

local importItemBlacklist = {
    name = {
        "tombstone:magic_scroll",
        "computercraft:turtle_normal",
        "computercraft:turtle_advanced",
    }
}

local function importItemBlacklistCheck(item)
    for _, name in pairs(importItemBlacklist.name) do
        if item.name == name then
            return false
        end
    end
    return true
end

local function sortBarrels()
    local importQuantity = 0
    for slot, item in pairs(Barrels.list()) do
        local itemDetail = Barrels.getItemDetail(slot)
        if item.nbt == nil and itemDetail.enchantments == nil and importItemBlacklistCheck(item) then
            local itemsToImport = item.count

            if PreviousItem == "" then
                PreviousItem = item.name
            end

            if item.name ~= PreviousItem then
                print("Imported " .. importQuantity .. " " .. PreviousItem)
                PreviousItem = item.name
                importQuantity = 0
            end

            while itemsToImport > 0 do
                local importCount = math.min(itemsToImport, 64)
                MEsystem.importItem({name = item.name, count = importCount},"back")
                itemsToImport = itemsToImport - importCount
                importQuantity = importQuantity + importCount
                TotalMEimportQuantity = TotalMEimportQuantity + importCount
            end
        end
    end
    if importQuantity > 0 then
        print("Imported " .. importQuantity .. " " .. PreviousItem)
    end
    PreviousItem = ""
end
sortBarrels()

local function sortME()
    local exportQuantity = 0
    for slot, item in pairs(MEsystem.getItems()) do
        if item.components and next(item.components) ~= nil then
            local itemsToExport = item.count

            if PreviousItem == "" then
                PreviousItem = item.name
            end

            if item.name ~= PreviousItem then
                print("Exported " .. exportQuantity .. " " .. PreviousItem)
                PreviousItem = item.name
                exportQuantity = 0
            end

            while itemsToExport > 0 do
                local exportCount = math.min(itemsToExport, 64)
                MEsystem.exportItem({name = item.name, count = exportCount},"back")
                itemsToExport = itemsToExport - exportCount
                exportQuantity = exportQuantity + exportCount
                TotalBarrelImportQuantity = TotalBarrelImportQuantity + exportCount
            end
        end
    end
    if exportQuantity > 0 then
        print("Exported " .. exportQuantity .. " " .. PreviousItem)
    end
    PreviousItem = ""
end
sortME()

if TotalMEimportQuantity > 0 then
    print("Total NBT items imported into ME system: " .. TotalMEimportQuantity)
end
if TotalBarrelImportQuantity > 0 then
    print("Total NBT items exported into barrels: " .. TotalBarrelImportQuantity)
end
if TotalMEimportQuantity == 0 and TotalBarrelImportQuantity == 0 then
    print("No NBT items imported or exported")
end
redstone.setOutput("top", false)