-- CodeSystem: promo codes from a GitHub Raw JSON (cached 300 s) with a local fallback.
-- The reward is fixed in GameConfig.PROMO_REWARD, so a bad or hijacked JSON can never hand out premium boosts.

-- >>> Paste the GitHub Raw URL of docs/promo_codes.json here, then turn on Game Settings > Security > Allow HTTP Requests.
local PROMO_CODES_URL = ""
local CACHE_SECONDS = 300
local FALLBACK = { { code = "PIGEON1" } } -- used while the URL is empty or GitHub does not answer

local HttpService = game:GetService("HttpService")
local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local Core = require(script.Parent.Core)

local M = {}
local cache, fetchedAt, fetching = nil, -math.huge, false

local function parse(list)
	local out = {}
	for _, c in list do
		if type(c) == "table" and type(c.code) == "string" and #c.code <= 24 then
			local expires
			if type(c.expiresAt) == "string" then
				local dt = DateTime.fromIsoDate(c.expiresAt)
				expires = dt and dt.UnixTimestamp or 0 -- an unreadable date counts as expired
			elseif type(c.expiresAt) == "number" then
				expires = c.expiresAt
			end
			out[string.upper(c.code)] = { expires = expires }
		end
	end
	return out
end

local function getCodes()
	local asked = os.clock()
	while fetching and os.clock() - asked < 10 do task.wait(0.1) end -- another player's request is already on its way
	if PROMO_CODES_URL ~= "" and os.clock() - fetchedAt > CACHE_SECONDS and not fetching then
		fetching = true
		fetchedAt = os.clock() -- also throttles retries after a failure
		local ok, res = pcall(function()
			local json = HttpService:JSONDecode(HttpService:GetAsync(PROMO_CODES_URL, true))
			return parse(json.codes)
		end)
		if ok then cache = res else warn("[CodeSystem] using fallback codes: " .. tostring(res)) end
		fetching = false
	end
	return cache or parse(FALLBACK)
end

function M.init()
	Core.actions.Redeem = function(s, code)
		if type(code) ~= "string" or #code > 24 then return false, "Invalid code" end
		code = string.upper((code:gsub("%s", "")))
		if code == "" then return false, "Type a code first" end
		if os.clock() < (s.codeAt or 0) then return false, "Wait a moment" end
		s.codeAt = os.clock() + 1.5
		local entry = getCodes()[code]
		if not entry then return false, "Invalid code" end
		if entry.expires and os.time() >= entry.expires then return false, "This code has expired" end
		if s.data.codes[code] then return false, "Already redeemed" end -- checked after the yield above
		s.data.codes[code] = os.time()
		s.data.boxes.Street += Config.PROMO_REWARD.streetBoxes
		Core.addCrumbs(s, Config.PROMO_REWARD.crumbs)
		return true, "+1 Street Box and +250 crumbs!"
	end
end

return M
