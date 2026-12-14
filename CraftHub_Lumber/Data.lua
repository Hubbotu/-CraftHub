local _, ns = ...

-- Expansion order (one lumber type per expansion). Edit freely.
ns.EXPANSIONS = { "CLASSIC", "TBC", "WOTLK", "CATA", "MOP", "WOD", "LEGION", "BFA", "SL", "DF", "TWW", "MIDNIGHT" }

-- itemID / iconID as provided; exp = expansion key
ns.LUMBER = {
    { id = 245586, icon = 7467227, exp = "CLASSIC",  name = "Ironwood Lumber" },
    { id = 242691, icon = 7467218, exp = "TBC",      name = "Olemba Lumber" },
    { id = 251762, icon = 7467230, exp = "WOTLK",    name = "Coldwind Lumber" },
    { id = 251764, icon = 7467219, exp = "CATA",     name = "Ashwood Lumber" },
    { id = 251763, icon = 7467223, exp = "MOP",      name = "Bamboo Lumber" },
    { id = 251766, icon = 7467228, exp = "WOD",      name = "Shadowmoon Lumber" },
    { id = 251767, icon = 7467221, exp = "LEGION",   name = "Fel-Touched Lumber" },
    { id = 251768, icon = 7467217, exp = "BFA",      name = "Darkpine Lumber" },
    { id = 251772, icon = 7467226, exp = "SL",       name = "Arden Lumber" },
    { id = 251773, icon = 7467220, exp = "DF",       name = "Dragonpine Lumber" },
    { id = 248012, icon = 7467229, exp = "TWW",      name = "Dornic Fir Lumber" },
    { id = 256963, icon = 7467222, exp = "MIDNIGHT", name = "Thalassian Lumber" },
}

-- Profession icons (from Profession.lua)
ns.PROFESSIONS = {
    alchemy        = { icon = 4620669, name = "Alchemy" },
    blacksmithing  = { icon = 4620670, name = "Blacksmithing" },
    enchanting     = { icon = 4620672, name = "Enchanting" },
    engineering    = { icon = 4620673, name = "Engineering" },
    inscription    = { icon = 4620676, name = "Inscription" },
    jewelcrafting  = { icon = 4620677, name = "Jewelcrafting" },
    leatherworking = { icon = 4620678, name = "Leatherworking" },
    tailoring      = { icon = 4620681, name = "Tailoring" },
}
ns.PROFESSION_ORDER = { "alchemy", "blacksmithing", "enchanting", "engineering",
                        "inscription", "jewelcrafting", "leatherworking", "tailoring" }

-- Recipes parsed from Boss_rus.lua: spell -> crafted item, profession.
-- 'reagents' is optional: {{itemID, qty}, ...}. When omitted, reagents are read from
-- the game client (C_TradeSkillUI.GetRecipeSchematic) and cached.
ns.RECIPES = {
    { spell = 1296505, item = 280752, prof = "inscription", reagents = { {256963, 6}, {245764, 1}, {245766, 2} } },
    { spell = 1315433, item = 282190, prof = "inscription" },
    { spell = 1296506, item = 280757, prof = "inscription" },
    { spell = 1248621, item = 262464, prof = "inscription" },
    { spell = 1248625, item = 262597, prof = "inscription" },
    { spell = 1248630, item = 253508, prof = "inscription" },
    { spell = 1248622, item = 262594, prof = "inscription" },
    { spell = 1248627, item = 262595, prof = "inscription" },
    { spell = 1248623, item = 262616, prof = "inscription" },
    { spell = 1248631, item = 263034, prof = "inscription" },
    { spell = 1248624, item = 262598, prof = "inscription" },
    { spell = 1296503, item = 279341, prof = "engineering" },
    { spell = 1248612, item = 246460, prof = "engineering" },
    { spell = 1296501, item = 279337, prof = "engineering" },
    { spell = 1296502, item = 279339, prof = "engineering" },
    { spell = 1296496, item = 275305, prof = "blacksmithing" },
    { spell = 1296497, item = 279329, prof = "blacksmithing" },
    { spell = 1296495, item = 263709, prof = "blacksmithing" },
    { spell = 1276108, item = 262451, prof = "blacksmithing" },
    { spell = 1276110, item = 262457, prof = "blacksmithing" },
    { spell = 1276112, item = 262452, prof = "blacksmithing" },
    { spell = 1276109, item = 262456, prof = "blacksmithing" },
    { spell = 1246906, item = 262459, prof = "enchanting" },
    { spell = 1246902, item = 262458, prof = "enchanting" },
    { spell = 1296500, item = 279335, prof = "enchanting" },
    { spell = 1281342, item = 268038, prof = "enchanting" },
    { spell = 1281348, item = 268039, prof = "enchanting" },
    { spell = 1281349, item = 268041, prof = "enchanting" },
    { spell = 1246904, item = 262450, prof = "enchanting" },
    { spell = 1246905, item = 262455, prof = "enchanting" },
    { spell = 1296499, item = 279362, prof = "enchanting" },
    { spell = 1296498, item = 279332, prof = "enchanting" },
    { spell = 1246891, item = 262471, prof = "jewelcrafting" },
    { spell = 1246895, item = 262469, prof = "jewelcrafting" },
    { spell = 1297679, item = 279356, prof = "jewelcrafting" },
    { spell = 1297680, item = 279343, prof = "jewelcrafting" },
    { spell = 1246919, item = 262593, prof = "tailoring" },
    { spell = 1229001, item = 262352, prof = "tailoring" },
    { spell = 1229002, item = 262591, prof = "tailoring" },
    { spell = 1229003, item = 262592, prof = "tailoring" },
    { spell = 1246937, item = 262449, prof = "leatherworking" },
    { spell = 1296509, item = 266170, prof = "leatherworking" },
    { spell = 1246939, item = 265791, prof = "leatherworking" },
    { spell = 1246938, item = 253457, prof = "leatherworking" },
    { spell = 1296511, item = 279348, prof = "leatherworking" },
    { spell = 1246943, item = 264244, prof = "leatherworking" },
    { spell = 1233132, item = 262355, prof = "alchemy" },
    { spell = 1296429, item = 279359, prof = "alchemy" },
    { spell = 1233137, item = 262356, prof = "alchemy" },
}
