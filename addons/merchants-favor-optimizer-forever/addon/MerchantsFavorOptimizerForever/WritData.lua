local _, MFO = ...

-- Craftsman's Writ item IDs are sequential from 264011 through 264160.
-- Each writ asks for one item. The first quest is 94004; the remaining quest
-- IDs are sequential from 94212 through 94360. Reputation is 175/225/300 for
-- Journeyman/Expert/Artisan respectively.
local requestedItems = {
  3391,3383,3385,6048,5634,3390,3388,8951,5996,5540,11128,5541,15869,3491,2865,
  3485,3848,3484,5507,4384,4383,4381,6712,4373,7506,4380,8069,18662,5958,7349,
  2317,7358,7371,4252,4254,7284,5766,6263,7048,4245,4317,4313,10048,6264,4321,
  6050,3823,4623,6052,10592,5633,3827,6049,3824,9061,8949,9144,7922,9060,6041,
  7928,7942,3853,3837,7964,7943,11144,9366,7941,4396,4392,4393,4395,10501,10560,
  4852,10500,10514,10498,11590,16005,8174,5965,7378,8214,8210,8217,7391,8192,
  8201,8200,8189,8218,10050,10023,7063,10004,22246,4329,9998,10009,10052,10008,
  10042,7061,9224,12190,13457,9233,9088,13513,3387,18253,246948,12417,12416,7929,
  7969,12422,20549,12775,15872,7947,16023,10504,15996,18645,18587,18232,18631,
  10548,21277,15087,18258,15053,15094,15084,15075,15080,15092,15071,14130,14046,
  13864,10036,14108,22251,10025,14141,21340,
}

MFO.WRITS = {}
for index, requestedItemID in ipairs(requestedItems) do
  local tier, reputation
  if index <= 45 then
    tier, reputation = "Journeyman", 175
  elseif index <= 105 then
    tier, reputation = "Expert", 225
  else
    tier, reputation = "Artisan", 300
  end
  table.insert(MFO.WRITS, {
    id = 264010 + index,
    requestedItemID = requestedItemID,
    requestedCount = 1,
    questID = index == 1 and 94004 or (94210 + index),
    tier = tier,
    reputation = reputation,
  })
end
