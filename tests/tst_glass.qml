import QtQuick
import QtTest
import "../Glass.js" as Glass

TestCase {
    name: "Glass"

    function test_setting_data() {
        return [
            { tag: "fresh install follows Omarchy", background: "", blur: -1, want: "omarchy" },
            { tag: "old Transparent", background: "", blur: 0, want: "clear" },
            { tag: "old Light", background: "", blur: 25, want: "glassy" },
            { tag: "old Opaque was blurred glass", background: "", blur: 100, want: "glassy" },
            { tag: "saved choice beats old blur", background: "opaque", blur: 0, want: "opaque" },
            { tag: "saved omarchy", background: "omarchy", blur: 50, want: "omarchy" },
            { tag: "unknown choice", background: "shiny", blur: -1, want: "omarchy" },
        ]
    }
    function test_setting(d) { compare(Glass.setting(d.background, d.blur), d.want) }

    // Same reading of shell.json as Omarchy's own bar.
    function test_barLook_data() {
        return [
            { tag: "none", json: '{"bar":{"background":"none"}}', want: "clear" },
            { tag: "glassy", json: '{"bar":{"background":"glassy"}}', want: "glassy" },
            { tag: "opaque", json: '{"bar":{"background":"opaque"}}', want: "opaque" },
            { tag: "background beats transparent", json: '{"bar":{"background":"glassy","transparent":false}}', want: "glassy" },
            { tag: "older opaque", json: '{"bar":{"transparent":false}}', want: "opaque" },
            { tag: "older clear", json: '{"bar":{"transparent":true}}', want: "clear" },
            { tag: "no bar section", json: '{}', want: "clear" },
            { tag: "half-written file keeps the last look", json: '{"bar":', want: "opaque" },
            { tag: "empty file keeps the last look", json: '', want: "opaque" },
        ]
    }
    function test_barLook(d) { compare(Glass.barLook(d.json, "opaque"), d.want) }

    function test_alpha() {
        compare(Glass.alpha("clear"), 0)
        compare(Glass.alpha("opaque"), 1)
        // Above dashboard-glassy.lua's ignore_alpha, or nothing would blur.
        verify(Glass.alpha("glassy") > 0.3 && Glass.alpha("glassy") < 1)
    }
}
