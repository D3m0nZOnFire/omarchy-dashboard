.pragma library

// What the cards are drawn on: "clear", "glassy" or "opaque", the same three
// looks as Omarchy's bar. The user's setting is one of those, or "omarchy" to
// follow the bar.

var SETTINGS = ["omarchy", "clear", "glassy", "opaque"]

// The saved setting. Before `background` there was a blur percentage
// (0/25/50/75/100, -1 when never saved), where only 0 had no blur.
function setting(background, legacyBlur) {
    if (SETTINGS.indexOf(background) !== -1) return background
    if (legacyBlur < 0) return "omarchy"
    return legacyBlur === 0 ? "clear" : "glassy"
}

// The bar's look in Omarchy's shell.json, read the way the bar reads it: a
// config from before `background` says `transparent` instead. Keeps
// `previous` when the file is caught half-written.
function barLook(json, previous) {
    var bar
    try { bar = JSON.parse(json).bar || {} } catch (e) { return previous }
    var look = bar.background || (bar.transparent === false ? "opaque" : "none")
    return look === "glassy" || look === "opaque" ? look : "clear"
}

// Alpha of the card tint. Glassy is the bar's own value, and has to stay
// above ignore_alpha in hooks/dashboard-glassy.lua to be blurred.
function alpha(look) {
    return look === "opaque" ? 1 : look === "glassy" ? 0.35 : 0
}
