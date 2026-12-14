-- Price providers: Auctionator and Oribos Exchange (same OEMarketInfo call used in Profession.lua)
local CH = CraftHub
local P = {}
CH.Price = P

function P:HasAuctionator()
    return Auctionator and Auctionator.API and Auctionator.API.v1
        and type(Auctionator.API.v1.GetAuctionPriceByItemID) == "function" and true or false
end

function P:HasOE()
    return type(OEMarketInfo) == "function"
end

function P:Auctionator(itemID)
    if not self:HasAuctionator() then return nil end
    local ok, v = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, "CraftHub", itemID)
    v = ok and tonumber(v) or nil
    if v and v > 0 then return v end
end

function P:OE(itemID)
    if not self:HasOE() then return nil end
    if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
    local info = {}
    local ok = pcall(OEMarketInfo, itemID, info)
    if not ok then return nil end
    local v = tonumber(info.market)
    if not v or v <= 0 then v = tonumber(info.region) end
    if v and v > 0 then return v end
end

-- Returns price (copper) and the source name ("Auctionator"/"Oribos Exchange"), or nil.
function P:Get(itemID)
    if not itemID then return nil end
    local db = CH.db
    local order = (db.priceOrder == "OE") and { "OE", "AUCTIONATOR" } or { "AUCTIONATOR", "OE" }
    for _, src in ipairs(order) do
        if src == "AUCTIONATOR" and db.useAuctionator then
            local v = self:Auctionator(itemID)
            if v then return v, "Auctionator" end
        elseif src == "OE" and db.useOE then
            local v = self:OE(itemID)
            if v then return v, "Oribos Exchange" end
        end
    end
end

function P:AnyAvailable()
    local db = CH.db
    return (db.useAuctionator and self:HasAuctionator()) or (db.useOE and self:HasOE()) or false
end
