local _, ns = ...

ns.PROF_ORDER = { "tailoring", "engineering", "blacksmithing", "jewelcrafting", "alchemy" }
ns.PROFESSIONS = {
    tailoring     = { icon = 4620681 },
    engineering   = { icon = 4620673 },
    blacksmithing = { icon = 4620670 },
    jewelcrafting = { icon = 4620677 },
    alchemy       = { icon = 4620669 },
}

ns.ENTRIES = {
    -- Tailoring
    { prof = "tailoring", item = 44554, icon = 236236, ing = {
        { 41511, 237024, 6 }, { 42253, 237430, 4 }, { 2605, 134743, 4 }, { 8343, 132906, 5 } } },

    -- Engineering
    { prof = "engineering", item = 34060, icon = 132240, ing = {
        { 23782, 133010, 2 }, { 23781, 133593, 20 }, { 23783, 133008, 20 }, { 11291, 135437, 8 } } },
    { prof = "engineering", item = 34061, icon = 132241, ing = {
        { 23784, 133004, 4 }, { 23786, 133018, 8 }, { 23787, 133012, 8 }, { 34249, 134511, 1 } } },
    { prof = "engineering", item = 44413, icon = 134248, faction = "Alliance", ing = {
        { 37663, 237046, 12 }, { 39681, 237292, 40 }, { 44128, 237423, 2 },
        { 44499, 133877, 1 }, { 44501, 237444, 8 }, { 44500, 133025, 1 } } },
    { prof = "engineering", item = 41508, icon = 134240, faction = "Horde", ing = {
        { 37663, 237046, 12 }, { 39681, 237292, 40 }, { 44128, 237423, 2 },
        { 44499, 133877, 1 }, { 44501, 237444, 8 }, { 44500, 133025, 1 } } },
    { prof = "engineering", item = 95416, icon = 894222, ing = {
        { 72104, 612100, 30 }, { 94113, 132488, 30 } } },
    { prof = "engineering", item = 153594, icon = 1712097, recipe = 158886, recipeIcon = 2115321, ing = {
        { 152512, 2037638, 100 }, { 152579, 2037640, 50 }, { 163569, 133243, 25 }, { 160502, 2115309, 12 } } },
    { prof = "engineering", item = 87250, icon = 657936, ing = {
        { 72104, 612100, 12 }, { 72093, 576650, 200 }, { 83092, 463853, 3 },
        { 77468, 635469, 12 }, { 76061, 636335, 12 }, { 77467, 633439, 20 } } },
    { prof = "engineering", item = 87251, icon = 657937, ing = {
        { 72104, 612100, 12 }, { 72095, 612063, 12 }, { 76061, 636335, 12 },
        { 77467, 633439, 20 }, { 83092, 463853, 3 } } },
    { prof = "engineering", item = 221967, icon = 5768150, ing = {
        { 227769, 2437250, 1000 }, { 227770, 2115321, 200 }, { 227771, 4497604, 80 },
        { 227772, 4624647, 50 }, { 227773, 4548884, 20 }, { 227774, 134490, 1 } } },

    -- Blacksmithing
    { prof = "blacksmithing", item = 137686, icon = 236926, ing = {
        { 124461, 1416159, 100 }, { 124444, 1394959, 10 }, { 124116, 1377085, 10 } } },
    { prof = "blacksmithing", item = 153594, icon = 1712097, recipe = 158887, recipeIcon = 2010759, ing = {
        { 152512, 2037638, 75 }, { 152579, 2037640, 65 }, { 152513, 2037639, 30 }, { 18567, 135839, 20 } } },

    -- Jewelcrafting
    { prof = "jewelcrafting", item = 83090, icon = 617130, ing = {
        { 83092, 463853, 1 }, { 76138, 629522, 20 }, { 72104, 612100, 4 }, { 76734, 512960, 2 } } },
    { prof = "jewelcrafting", item = 83088, icon = 772765, ing = {
        { 83092, 463853, 1 }, { 76139, 629523, 20 }, { 72104, 612100, 4 }, { 76734, 512960, 2 } } },
    { prof = "jewelcrafting", item = 83087, icon = 617131, ing = {
        { 83092, 463853, 1 }, { 76131, 629526, 20 }, { 72104, 612100, 4 }, { 76734, 512960, 2 } } },
    { prof = "jewelcrafting", item = 83089, icon = 617132, ing = {
        { 83092, 463853, 1 }, { 76142, 629527, 20 }, { 72104, 612100, 4 }, { 76734, 512960, 2 } } },
    { prof = "jewelcrafting", item = 82453, icon = 603364, ing = {
        { 83090, 617130, 1 }, { 83088, 772765, 1 }, { 83087, 617131, 1 }, { 83089, 617132, 1 } } },

    -- Alchemy
    { prof = "alchemy", item = 65891, icon = 236886, ing = {
        { 65892, 132378, 1 }, { 65893, 133853, 8 }, { 58480, 466847, 12 },
        { 58087, 463927, 8 }, { 58088, 463931, 8 }, { 56850, 464024, 8 } } },
}

local GOLD = 10000
ns.FIXED_PRICES = {
    [44499] = 3000 * GOLD,
    [44501] = 1000 * GOLD,
    [44500] = 1500 * GOLD,
    [83092] = 20000 * GOLD,
    [65892] = 5000 * GOLD,
    [65893] = 3000 * GOLD,
}
ns.FIXED_IN_SHOPPING_LIST = true

ns.EXTRA_CRAFTS = {
    [94113] = { { 72096, 538438, 10 } },
}

ns.CRAFTS = {}
for id, list in pairs(ns.EXTRA_CRAFTS) do ns.CRAFTS[id] = list end
for i, e in ipairs(ns.ENTRIES) do
    e.key = e.recipe and (e.item .. ":" .. e.recipe) or tostring(e.item)
    e.order = i
    if not e.faction and not e.recipe and not ns.CRAFTS[e.item] then ns.CRAFTS[e.item] = e.ing end
end
