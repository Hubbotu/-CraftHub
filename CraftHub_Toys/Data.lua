local _, ns = ...

ns.PROF_ORDER = { "leatherworking", "jewelcrafting", "enchanting", "inscription", "tailoring", "engineering" }
ns.PROFESSIONS = {
    leatherworking = { icon = 4620678 },
    jewelcrafting  = { icon = 4620677 },
    enchanting     = { icon = 4620672 },
    inscription    = { icon = 4620676 },
    tailoring      = { icon = 4620681 },
    engineering    = { icon = 4620673 },
}

-- Ingredient format: { itemID, iconID, quantity }
-- Entry: prof, item, icon, ing, optional faction ("Alliance"/"Horde"), optional recipe/recipeIcon
ns.ENTRIES = {
    -- Leatherworking
    { prof = "leatherworking", item = 129958, icon = 1392562, ing = {
        { 124113, 1377086, 50 }, { 124116, 1377085, 1 } } },
    { prof = "leatherworking", item = 129960, icon = 1392561, ing = {
        { 124113, 1377086, 50 }, { 124116, 1377085, 5 } } },
    { prof = "leatherworking", item = 129956, icon = 1392559, ing = {
        { 124113, 1377086, 50 }, { 124116, 1377085, 10 } } },
    { prof = "leatherworking", item = 129961, icon = 1392558, ing = {
        { 124113, 1377086, 50 }, { 124116, 1377085, 5 } } },
    { prof = "leatherworking", item = 186985, icon = 133718, ing = {
        { 172092, 3586015, 18 }, { 183951, 132880, 3 } } },
    { prof = "leatherworking", item = 186702, icon = 1928595, ing = {
        { 172092, 3586015, 20 }, { 177062, 3528459, 3 } } },
    { prof = "leatherworking", item = 186686, icon = 134420, ing = {
        { 172092, 3586015, 14 } } },
    { prof = "leatherworking", item = 193478, icon = 133639, ing = {
        { 193053, 132923, 100 }, { 193208, 4559245, 200 }, { 193216, 4559256, 30 } } },
    { prof = "leatherworking", item = 193476, icon = 4624631, ing = {
        { 201399, 3386337, 1 }, { 193208, 4559245, 200 }, { 193216, 4559256, 20 },
        { 193222, 4559238, 15 } } },
    { prof = "leatherworking", item = 197719, icon = 4072784, ing = {
        { 198615, 134909, 4 }, { 193254, 134348, 5 }, { 193216, 4559256, 2 },
        { 194862, 4632799, 4 } } },
    -- Jewelcrafting
    { prof = "jewelcrafting", item = 130251, icon = 1379202, ing = {
        { 130178, 1379199, 3 }, { 130179, 1379197, 3 }, { 130180, 1379200, 3 },
        { 130181, 1379196, 3 }, { 130182, 1379195, 3 }, { 130183, 1379198, 3 },
        { 124444, 1394959, 10 } } },
    { prof = "jewelcrafting", item = 130254, icon = 1379222, ing = {
        { 130172, 1379193, 10 }, { 130175, 1379190, 10 },
        { 124124, 1417744, 1 } } },
    { prof = "jewelcrafting", item = 193032, icon = 133302, ing = {
        { 193053, 132923, 75 }, { 201405, 237419, 2 }, { 192852, 4555569, 1 },
        { 193368, 1003598, 15 }, { 193929, 4549301, 10 } } },
    { prof = "jewelcrafting", item = 193033, icon = 4644001, ing = {
        { 201406, 348545, 1 }, { 192869, 4555582, 1 }, { 192887, 4554441, 1 },
        { 193029, 4548913, 1 } } },
    { prof = "jewelcrafting", item = 205045, icon = 978470, ing = {
        { 204463, 4555570, 1 }, { 192866, 4555567, 15 }, { 192883, 135252, 200 },
        { 193368, 1003598, 150 } } },
    { prof = "jewelcrafting", item = 215147, icon = 134139, ing = {
        { 213219, 134386, 40 }, { 213759, 4548916, 5 } } },
    { prof = "jewelcrafting", item = 215145, icon = 236399, ing = {
        { 210939, 5976940, 4 }, { 3423, 133939, 1 }, { 210930, 5728051, 50 },
        { 210933, 5704419, 30 }, { 210936, 5735005, 30 }, { 213756, 442737, 200 } } },
    -- Enchanting
    { prof = "enchanting", item = 128536, icon = 425951, ing = {
        { 124442, 1379176, 1 }, { 124440, 1379175, 100 },
        { 124124, 1417744, 5 } } },
    { prof = "enchanting", item = 186973, icon = 3528282, ing = {
        { 172230, 3528445, 2 }, { 172231, 3528446, 2 } } },
    { prof = "enchanting", item = 200469, icon = 1379181, ing = {
        { 194123, 4549111, 12 }, { 194124, 4549120, 6 }, { 200113, 4549099, 3 } } },
    -- Inscription
    { prof = "inscription", item = 129211, icon = 1392951, ing = {
        { 39354, 237132, 1 }, { 129034, 1392950, 24 }, { 129032, 1392949, 50 } } },
    -- Tailoring
    { prof = "tailoring", item = 194052, icon = 348543, ing = {
        { 190331, 4554436, 5 }, { 192095, 4549287, 4 }, { 193929, 4549301, 12 } } },
    { prof = "tailoring", item = 194060, icon = 4624633, ing = {
        { 201404, 3586022, 4 }, { 192095, 4549287, 20 }, { 193926, 4549299, 40 } } },
    { prof = "tailoring", item = 194056, icon = 4048817, ing = {
        { 193053, 132923, 75 }, { 192095, 4549287, 8 }, { 193929, 4549301, 6 } } },
    { prof = "tailoring", item = 194057, icon = 4624628, ing = {
        { 193053, 132923, 25 }, { 201401, 2103817, 5 }, { 192095, 4549287, 5 },
        { 193935, 4549302, 1 } } },
    { prof = "tailoring", item = 194058, icon = 4624623, ing = {
        { 193053, 132923, 25 }, { 201401, 2103817, 5 }, { 192095, 4549287, 5 },
        { 193938, 4549303, 1 } } },
    { prof = "tailoring", item = 194059, icon = 4624629, ing = {
        { 192095, 4549287, 20 }, { 193929, 4549301, 50 } } },
    -- Engineering
    { prof = "engineering", item = 23767, icon = 134231, ing = {
        { 23784, 133004, 1 }, { 23782, 133010, 2 }, { 10558, 132489, 1 },
        { 23783, 133008, 2 } } },
    { prof = "engineering", item = 132518, icon = 1405804, ing = {
        { 123918, 1394960, 50 }, { 123919, 1394961, 50 }, { 124444, 1394959, 5 } } },
    { prof = "engineering", item = 18660, icon = 133866, ing = {
        { 10561, 133021, 1 }, { 15994, 132998, 2 }, { 10558, 132489, 1 },
        { 10560, 132488, 1 }, { 3864, 134117, 1 } } },
    { prof = "engineering", item = 60854, icon = 986491, ing = {
        { 53039, 463522, 5 }, { 67749, 465875, 5 } } },
    { prof = "engineering", item = 17716, icon = 135863, ing = {
        { 3860, 133220, 8 }, { 4389, 134377, 4 }, { 17202, 132387, 4 },
        { 3829, 134800, 1 } } },
    { prof = "engineering", item = 40768, icon = 463542, ing = {
        { 36913, 237049, 8 }, { 35623, 237007, 8 } } },
    { prof = "engineering", item = 40727, icon = 133880, ing = {
        { 67749, 465875, 6 }, { 53039, 463522, 3 } } },
    { prof = "engineering", item = 18986, icon = 133870, ing = {
        { 3860, 133220, 12 }, { 18631, 135155, 2 }, { 7075, 135231, 4 },
        { 7079, 134333, 2 }, { 7909, 134088, 4 }, { 9060, 134535, 1 } } },
    { prof = "engineering", item = 18984, icon = 133873, ing = {
        { 3860, 133220, 10 }, { 18631, 135155, 1 }, { 7077, 135819, 4 },
        { 7910, 134129, 2 }, { 10586, 133712, 1 } } },
    { prof = "engineering", item = 30544, icon = 321487, ing = {
        { 23784, 133004, 1 }, { 22451, 132845, 2 }, { 23787, 133012, 2 },
        { 23783, 133008, 4 }, { 23786, 133018, 1 } } },
    { prof = "engineering", item = 30542, icon = 133865, ing = {
        { 23784, 133004, 1 }, { 21884, 132847, 2 }, { 23826, 133036, 2 },
        { 23783, 133008, 4 }, { 23786, 133018, 1 } } },
    { prof = "engineering", item = 48933, icon = 135778, ing = {
        { 41163, 237045, 8 }, { 35627, 237011, 2 }, { 35622, 237012, 2 },
        { 36860, 237009, 2 }, { 35623, 237007, 2 } } },
    { prof = "engineering", item = 87215, icon = 651094, ing = {
        { 72095, 612063, 12 }, { 76061, 636335, 2 } } },
    { prof = "engineering", item = 151652, icon = 237560, ing = {
        { 151564, 1693994, 30 }, { 136633, 1405812, 2 } } },
    { prof = "engineering", item = 168808, icon = 2000840, ing = {
        { 152512, 2037638, 15 }, { 152579, 2037640, 25 }, { 160502, 2115309, 5 },
        { 163569, 133243, 50 } } },
    { prof = "engineering", item = 168807, icon = 2000841, ing = {
        { 152512, 2037638, 15 }, { 152579, 2037640, 25 }, { 160502, 2115309, 5 },
        { 163569, 133243, 50 } } },
    { prof = "engineering", item = 172924, icon = 3610528, ing = {
        { 172937, 3610506, 3 }, { 172936, 3610504, 7 }, { 172934, 3610501, 20 },
        { 171833, 3749971, 3 }, { 171829, 3731242, 10 }, { 171830, 3608331, 10 },
        { 171831, 3537032, 10 }, { 171832, 3616941, 10 } } },
    { prof = "engineering", item = 192443, icon = 132262, ing = {
        { 190321, 4554438, 10 }, { 190327, 4554434, 5 }, { 198183, 4548876, 5 },
        { 198189, 4549107, 20 }, { 198195, 4548867, 2 }, { 198198, 4548881, 1 },
        { 198228, 4548857, 15 } } },
    { prof = "engineering", item = 198173, icon = 2902390, ing = {
        { 198183, 4548876, 20 }, { 198186, 4548890, 6 }, { 198192, 4548874, 4 },
        { 198195, 4548867, 2 }, { 198198, 4548881, 2 } } },
    { prof = "engineering", item = 275683, icon = 4235634, ing = {
        { 274777, 7816887, 125 }, { 243574, 7548994, 75 }, { 243576, 7548996, 50 },
        { 243581, 7548991, 80 } } },
    { prof = "engineering", item = 198227, icon = 133023, ing = {
        { 192862, 4555565, 2 }, { 192876, 4631357, 2 }, { 198183, 4548876, 6 },
        { 198186, 4548890, 3 }, { 198195, 4548867, 2 }, { 198198, 4548881, 1 } } },
    { prof = "engineering", item = 198156, icon = 4548860, ing = {
        { 190324, 4554442, 3 }, { 198183, 4548876, 2 }, { 198186, 4548890, 1 },
        { 198192, 4548874, 2 }, { 198195, 4548867, 3 }, { 198198, 4548881, 1 } } },
    { prof = "engineering", item = 204818, icon = 135627, ing = {
        { 198183, 4548876, 60 }, { 198186, 4548890, 6 }, { 198192, 4548874, 8 },
        { 198195, 4548867, 2 }, { 198198, 4548881, 2 } } },
    { prof = "engineering", item = 207092, icon = 669452, ing = {
        { 197768, 237358, 10 }, { 198183, 4548876, 60 }, { 198192, 4548874, 12 },
        { 198195, 4548867, 6 }, { 198198, 4548881, 5 } } },
    { prof = "engineering", item = 219387, icon = 986484, ing = {
        { 221853, 4548875, 50 }, { 221856, 2437247, 24 }, { 221859, 6031069, 10 },
        { 221865, 6031071, 8 }, { 221868, 6031074, 3 } } },
    { prof = "engineering", item = 221966, icon = 4548859, ing = {
        { 221853, 4548875, 125 }, { 221856, 2437247, 8 }, { 221859, 6031069, 16 },
        { 221865, 6031071, 4 }, { 221868, 6031074, 4 } } },
    { prof = "engineering", item = 221962, icon = 252187, ing = {
        { 221853, 4548875, 75 }, { 221856, 2437247, 10 }, { 221859, 6031069, 16 },
        { 221862, 6031072, 6 }, { 221868, 6031074, 2 } } },
    { prof = "engineering", item = 219403, icon = 971281, ing = {
        { 221853, 4548875, 32 }, { 221856, 2437247, 6 }, { 221859, 6031069, 12 },
        { 221868, 6031074, 2 } } },
    { prof = "engineering", item = 221964, icon = 1109101, ing = {
        { 221853, 4548875, 100 }, { 221856, 2437247, 6 }, { 221859, 6031069, 8 },
        { 221862, 6031072, 1 }, { 221868, 6031074, 1 } } },
    { prof = "engineering", item = 248485, icon = 4548858, ing = {
        { 253303, 6383560, 3 }, { 243574, 7548994, 1 }, { 243581, 7548991, 1 } } },
}

-- Fixed prices (in copper). They replace the auction price when costing an ingredient.
-- Set a value to nil / remove the line to go back to the auction price.
local GOLD, SILVER = 10000, 100
ns.FIXED_PRICES = {
    [198615] = 7 * GOLD + 50 * SILVER,   -- 7g 50s
}
-- Keep fixed-price items in the Auctionator shopping list? (false = only items bought on the AH)
ns.FIXED_IN_SHOPPING_LIST = true

-- Soulbound (character-bound) reagents. They cannot be bought on the AH, so they are
-- NOT counted in the production cost (unless you also give them a fixed price above),
-- are marked "bound" in the ingredient list, and are never added to Auctionator shopping lists.
ns.BOUND = {
    [124124] = true,
}

-- Intermediate crafts that are not products themselves (produces 1 per craft):
-- [itemID] = { { ingredientID, iconID, qty }, ... }
ns.EXTRA_CRAFTS = {}

-- Derived: unique keys + "item is craftable from these ingredients" map.
-- An ingredient that is itself a product above is costed as min(auction price, craft cost).
ns.CRAFTS = {}
for id, list in pairs(ns.EXTRA_CRAFTS) do ns.CRAFTS[id] = list end
for i, e in ipairs(ns.ENTRIES) do
    e.key = e.recipe and (e.item .. ":" .. e.recipe) or tostring(e.item)
    e.order = i
    if not e.faction and not e.recipe and not ns.CRAFTS[e.item] then ns.CRAFTS[e.item] = e.ing end
end
