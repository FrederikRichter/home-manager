--!nonstrict
-- Stocks bar widget: shows one price at a time in the bar and all of them
-- in the tooltip.
--
--   Left-click           open the history panel (panel.luau) for this symbol.
--   Right-click / scroll cycle through the symbols below.
--   Test from a shell:   noctalia msg plugin frederik/stocks:stocks all refresh
--
-- Prices come from Yahoo Finance's public chart endpoint (no API key):
--   https://query1.finance.yahoo.com/v8/finance/chart/NVDA?interval=1d&range=5d
-- Anthropic used to be tracked via ANTH.PVT, Yahoo's private-company quote,
-- but that only ever returned a single (stale) point, so the history panel
-- had nothing to plot. Anthropic listed on NASDAQ as ANT on 2026-11-19, and
-- Yahoo serves full intraday/daily history for ANT, so use that instead.
-- Caveat: ANT's history only goes back to that IPO, so ranges longer than
-- the time since the IPO are clamped by Yahoo to what exists.

local format = require("./lib/format.luau")

-- The symbols shown in the bar, in cycle order. `label` is the short text
-- displayed in the bar; `symbol` is the Yahoo Finance ticker.
local SYMBOLS = {
  { label = "NVDA",  symbol = "NVDA" },
  { label = "ANT",   symbol = "ANT" },      -- Anthropic, PBC (NASDAQ, IPO 2026-11-19)
  { label = "BTC",   symbol = "BTC-USD" },
}

-- How often update() re-fetches the prices: every 5 hours. update() also
-- runs once right after the widget loads, i.e. when Noctalia starts.
local refreshSeconds = 18000

-- Latest known values per symbol: prices[i] = { price = 122.94, change = 3.12 }
-- `change` is the percent change today. Entries stay nil until the first
-- successful fetch, so "no data yet" is easy to tell apart from a $0 price.
local prices = {}

-- Which symbol is currently shown in the bar (1-based index into SYMBOLS).
local selected = 1

-- Number of HTTP requests still in flight, so a slow fetch is never doubled.
local inFlight = 0

-- One tooltip row for a symbol, e.g. { "NVDA", "$122.94 (+3.1%)" }.
local function tooltipRow(entry, quote)
  if quote == nil then
    return { entry.label, "loading…" }
  end
  return { entry.label, string.format("$%s (%s)", format.price(quote.price), format.change(quote.change)) }
end

-- Redraw the widget from the current state: selected symbol in the bar,
-- every symbol in the tooltip, green/red depending on the day's change.
local function render()
  barWidget.setGlyph("trending-up")

  local rows = {}
  for i, entry in ipairs(SYMBOLS) do
    rows[i] = tooltipRow(entry, prices[i])
  end
  barWidget.setTooltip(rows)

  local entry = SYMBOLS[selected]
  local quote = prices[selected]

  -- Publish the selected symbol for the history panel (panel.luau), which
  -- watches this shared state instead of fetching the bar price itself.
  noctalia.state.set("current", {
    label = entry.label,
    symbol = entry.symbol,
    price = quote and quote.price,
    change = quote and quote.change,
  })

  if quote == nil then
    barWidget.setText(entry.label .. " …")
    barWidget.setColor("on_surface") -- no colour until a price is loaded
    return
  end

  barWidget.setText(string.format("%s $%s %s", entry.label, format.price(quote.price), format.change(quote.change)))
  -- Colour the text itself so the day's direction is visible at a glance.
  barWidget.setColor(quote.change >= 0 and "#a6da95" or "#ed8796", "script")
end

-- True once every symbol has a price. Until then update() retries every
-- minute instead of every 5 hours: Noctalia starts on boot, often before
-- the network/DNS is up, and a failed first fetch would otherwise leave
-- the widget blank (and uncoloured) for 5 hours.
local function allLoaded()
  for i = 1, #SYMBOLS do
    if prices[i] == nil then
      return false
    end
  end
  return true
end

-- Fetch one symbol from Yahoo Finance and store its price + daily change.
-- On any failure the previous value is kept and the error is only logged.
local function fetchSymbol(index, entry)
  inFlight += 1
  local url = "https://query1.finance.yahoo.com/v8/finance/chart/"
    .. entry.symbol .. "?interval=1d&range=5d"

  noctalia.http({
    url = url,
    headers = { "User-Agent: Mozilla/5.0" },
  }, function(res)
    inFlight -= 1

    if not res.ok then
      noctalia.log(string.format("stocks: %s request failed (status %s)", entry.label, res.status))
      return
    end

    -- Response shape: { chart = { result = { { meta = { ... } } } } }
    local data = noctalia.json.decode(res.body)
    local meta = data and data.chart and data.chart.result and data.chart.result[1] and data.chart.result[1].meta
    local price = meta and meta.regularMarketPrice
    if price == nil then
      noctalia.log("stocks: no price in response for " .. entry.label)
      return
    end

    -- Yahoo usually reports the percent change directly; if it does not,
    -- derive it from the previous close.
    local change = meta.regularMarketChangePercent
    if change == nil and meta.chartPreviousClose and meta.chartPreviousClose ~= 0 then
      change = (price - meta.chartPreviousClose) / meta.chartPreviousClose * 100
    end

    prices[index] = { price = price, change = change or 0 }
    if allLoaded() then
      -- Back to the normal 5-hour cadence right away, no need to wait
      -- for the next (retry) tick.
      noctalia.setUpdateInterval(refreshSeconds * 1000)
    end
    render()
  end)
end

-- Fetch every symbol. Called on the update interval (and by IPC `refresh`).
local function fetchAll()
  if inFlight > 0 then
    return -- previous round still running; wait for it instead of stacking up
  end
  for i, entry in ipairs(SYMBOLS) do
    fetchSymbol(i, entry)
  end
end

-- Move the selection by `step` symbols, wrapping around at both ends.
local function cycle(step)
  selected = ((selected - 1 + step) % #SYMBOLS) + 1
  render()
end

-- Called by Noctalia starting with one tick right after the widget loads
-- (i.e. when Noctalia starts). While any price is still missing, tick (and
-- retry) every minute; once everything loaded, every 5 hours.
function update()
  noctalia.setUpdateInterval(allLoaded() and refreshSeconds * 1000 or 60 * 1000)
  fetchAll()
end

function onClick()
  -- Toggle the history panel declared in plugin.toml.
  noctalia.togglePanel("frederik/stocks:history")
end

function onRightClick()
  cycle(1)
end

-- Scrolling cycles the same way as right-clicking, one step per gesture, so a
-- single flick does not skip past several symbols.
function onScroll(axis, steps, startsGesture)
  if axis == "vertical" and startsGesture then
    cycle(steps > 0 and 1 or -1)
  end
end

-- Manual control from the shell, e.g. for keybindings:
--   noctalia msg plugin frederik/stocks:stocks all refresh
--   noctalia msg plugin frederik/stocks:stocks all next
--   noctalia msg panel-toggle frederik/stocks:history   (same as left-click)
function onIpc(event, _payload)
  if event == "refresh" then
    fetchAll()
  elseif event == "next" then
    cycle(1)
  end
end

-- Draw the initial "loading…" state right away; update() fetches for real.
render()
