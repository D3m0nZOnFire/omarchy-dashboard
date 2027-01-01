-- Glassy dashboard cards: Hyprland blurs what is behind them, as for Omarchy's
-- own glassy bar and dock. Written and removed by the dashboard
-- (hooks/glass.sh); change it in Dashboard Settings -> Appearance.
-- Omarchy versions without a glassy bar have no glass module: no blur there.
local ok, glass = pcall(require, "default.hypr.glass")
if ok then
  glass()

  -- ignore_alpha leaves the gaps between the cards clear.
  hl.layer_rule({
    match = { namespace = "^quickshell:dashboard$" },
    blur = true,
    ignore_alpha = 0.3,
  })
end
