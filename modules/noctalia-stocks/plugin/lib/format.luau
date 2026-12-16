--!nonstrict
-- Tiny formatting helpers shared by the bar widget and the history panel.
-- Each entry runs in its own VM, so shared code lives in a module like this
-- and is pulled in with require("./lib/format.luau").

local M = {}

-- Format 43700.67 as "43,700.67" (prices in this plugin are all in USD).
function M.price(price)
  local text = string.format("%.2f", price)
  local dollars, cents = text:match("^(%d+)%.(%d%d)$")
  if not dollars then
    return text
  end
  local grouped = ""
  while #dollars > 3 do
    grouped = "," .. dollars:sub(-3) .. grouped
    dollars = dollars:sub(1, -4)
  end
  return dollars .. grouped .. "." .. cents
end

-- Format a percent change with a sign and an arrow: "+3.1%" / "-3.7%".
function M.change(change)
  local arrow = change >= 0 and "▲" or "▼"
  return string.format("%s%s %.1f%%", arrow, change >= 0 and "+" or "-", math.abs(change))
end

return M
