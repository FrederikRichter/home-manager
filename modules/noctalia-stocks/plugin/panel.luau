--!nonstrict
-- History panel: opened by left-clicking the stocks bar widget. Shows the
-- selected symbol's price chart over a selectable time range.
--
--   noctalia msg panel-toggle frederik/stocks:history   -- same thing, from a shell
--
-- The panel does not fetch the bar prices itself: the widget publishes the
-- currently selected symbol as the shared state value "current"
-- ({ label, symbol, price, change }), and this panel watches it. The panel
-- only fetches price *history* from Yahoo Finance, using the same chart
-- endpoint as the widget but with a range/interval per range button.

local format = require("./lib/format.luau")

-- The range buttons, in display order. `range`/`interval` are passed
-- straight to the Yahoo chart endpoint.
local RANGES = {
  { label = "1D",  range = "1d",  interval = "5m" },
  { label = "1W",  range = "5d",  interval = "30m" },
  { label = "1M",  range = "1mo", interval = "1d" },
  { label = "3M",  range = "3mo", interval = "1d" },
  { label = "6M",  range = "6mo", interval = "1d" },
  { label = "1Y",  range = "1y",  interval = "1d" },
  { label = "5Y",  range = "5y",  interval = "1wk" },
  { label = "MAX", range = "max", interval = "1mo" },
}

local rangeIndex = 1 -- which range button is active (1D by default)

-- The symbol the panel is showing, mirrored from the widget's shared state.
local current = noctalia.state.get("current")
-- The symbol the loaded history belongs to, so a symbol change refetches.
local historySymbol = nil
-- Close prices for the active range, or nil while loading / on error.
-- `status` explains the nil case in the panel ("Loading…", an error, …).
local closes = nil
local status = "Loading…"
local fetching = false

-- Forward declaration: fetchHistory() below calls render(), which is
-- defined further down (locals are only visible after their declaration).
local render

-- Green/red used for the price line and the chart, matching the bar widget.
local GREEN = "#a6da95"
local RED = "#ed8796"

-- Normalise close prices to 0..1 for ui.graph, which wants values in that
-- range. A flat series (min == max) is drawn as a line in the middle.
local function graphValues()
  local min, max = closes[1], closes[1]
  for _, v in ipairs(closes) do
    min = math.min(min, v)
    max = math.max(max, v)
  end
  local values = {}
  for i, v in ipairs(closes) do
    values[i] = max > min and (v - min) / (max - min) or 0.5
  end
  return values, min, max
end

-- Fetch the close-price history for the current symbol + range.
local function fetchHistory()
  if fetching or current == nil then
    return
  end
  fetching = true
  closes = nil
  status = "Loading…"
  render()

  local range = RANGES[rangeIndex]
  local url = "https://query1.finance.yahoo.com/v8/finance/chart/"
    .. current.symbol .. "?range=" .. range.range .. "&interval=" .. range.interval

  noctalia.http({
    url = url,
    headers = { "User-Agent: Mozilla/5.0" },
  }, function(res)
    fetching = false

    if not res.ok then
      status = string.format("Failed to load history (HTTP %s)", res.status)
      noctalia.log("stocks: history request failed (status " .. tostring(res.status) .. ")")
      render()
      return
    end

    -- Response shape: { chart = { result = { { indicators = { quote = { { close = {...} } } } } } }
    local data = noctalia.json.decode(res.body)
    local result = data and data.chart and data.chart.result and data.chart.result[1]
    local raw = result and result.indicators and result.indicators.quote and result.indicators.quote[1] and result.indicators.quote[1].close

    -- Keep only real numbers, in order (Yahoo sends nulls for empty slots).
    local prices = {}
    for i = 1, #(raw or {}) do
      if type(raw[i]) == "number" then
        table.insert(prices, raw[i])
      end
    end

    if #prices < 2 then
      -- e.g. ANTH.PVT, Yahoo's private-company quote, has a single point.
      closes = nil
      status = "No price history available for " .. current.label
    else
      closes = prices
      historySymbol = current.symbol
    end
    render()
  end)
end

-- Switch the active range and load its history.
local function selectRange(index)
  if index ~= rangeIndex then
    rangeIndex = index
    fetchHistory()
  end
end

-- The small "box" itself: header, range buttons, chart, range stats.
render = function()
  local range = RANGES[rangeIndex]

  -- Header: symbol label left, close button right.
  local header = ui.row({ align = "center", justify = "space_between", gap = 8 }, {
    ui.label({
      text = (current and current.label) or "Stocks",
      fontSize = 18,
      fontWeight = "bold",
      color = "on_surface",
    }),
    ui.button({ glyph = "close", onClick = "onCloseClicked" }),
  })

  -- Price line under the header: "$123.14  ▲+3.3% today".
  local priceLine
  if current and current.price then
    priceLine = ui.label({
      text = string.format("$%s  %s today", format.price(current.price), format.change(current.change or 0)),
      fontSize = 15,
      fontWeight = "medium",
      color = (current.change or 0) >= 0 and GREEN or RED,
    })
  else
    priceLine = ui.label({ text = "Loading…", color = "on_surface_variant" })
  end

  -- One button per range; the active one is highlighted.
  local buttons = {}
  for i, r in ipairs(RANGES) do
    buttons[i] = ui.button({
      text = r.label,
      controlSize = "sm",
      variant = i == rangeIndex and "primary" or "default",
      onClick = function()
        selectRange(i)
      end,
    })
  end

  -- Chart (or the status line while there is nothing to plot).
  local chart
  local stats
  if closes then
    local values, low, high = graphValues()
    local rangeChange = (closes[#closes] - closes[1]) / closes[1] * 100
    chart = ui.graph({
      values = values,
      color = rangeChange >= 0 and GREEN or RED,
      fillOpacity = 0.25,
      lineWidth = 2,
      height = 180,
    })
    stats = ui.label({
      text = string.format(
        "%s %s  ·  High $%s  ·  Low $%s",
        range.label, format.change(rangeChange), format.price(high), format.price(low)
      ),
      color = "on_surface_variant",
    })
  else
    chart = ui.label({ text = status, color = "on_surface_variant" })
    stats = ui.label({ text = "", color = "on_surface_variant" })
  end

  panel.render(ui.column({ gap = 12 }, {
    header,
    priceLine,
    ui.row({ gap = 6 }, buttons),
    chart,
    stats,
  }))
end

-- Follow the widget: whenever the selected symbol or its price changes,
-- redraw; when the symbol changes, also reload its history.
noctalia.state.watch("current", function(value)
  local symbolChanged = value and value.symbol ~= historySymbol
  current = value
  if symbolChanged then
    fetchHistory()
  else
    render()
  end
end)

-- Called by Noctalia when the panel is opened.
function onOpen(_context)
  current = noctalia.state.get("current") or current
  if historySymbol ~= (current and current.symbol) then
    fetchHistory()
  else
    render()
  end
end

-- The header's close button (Escape / outside click close it too).
function onCloseClicked()
  panel.close()
end
