--[[--
Vertical text: text-combine-upright digit limits.

CSS `digits N` combines only ASCII digit runs of N characters or fewer.  It
must not turn a longer number or non-digit text into tate-chu-yoko.  Geometry
from getWordFromPosition is the observable layout contract: a TCY run occupies
one em slot, while a longer rotated run occupies several ems.
--]]

describe("Vertical text: tate-chu-yoko digit limits #tcy_digits", function()
    local DocumentRegistry, ReaderUI, Screen, UIManager
    local readerui
    local html_path = "/tmp/koreader_vertical_tcy_digits.xhtml"
    local auto_html_path = "/tmp/koreader_vertical_auto_tcy.xhtml"

    setup(function()
        require("commonrequire")
        disable_plugins()
        require("document/canvascontext"):init(require("device"))
        DocumentRegistry = require("document/documentregistry")
        ReaderUI = require("apps/reader/readerui")
        Screen = require("device").screen
        UIManager = require("ui/uimanager")
    end)

    local function fixture()
        local f = assert(io.open(html_path, "wb"))
        f:write([[<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml"><head><style>
body { writing-mode: vertical-rl; font-size: 32px; margin: 0; }
p { margin: 0 1em 0 0; }
.d2 { text-combine-upright: digits 2; }
.d3 { text-combine-upright: digits 3; }
</style></head><body>
<p>甲<span class="d2">12</span>乙</p>
<p>丙<span class="d2">123</span>丁</p>
<p>戊<span class="d3">123</span>己</p>
<p>庚<span class="d2">AB</span>辛</p>
</body></html>]])
        f:close()
        return html_path
    end

    local function find_word(doc, target)
        local seen = {}
        for x = Screen:getWidth() - 4, 4, -4 do
            for y = 4, Screen:getHeight() - 4, 4 do
                local word = doc:getWordFromPosition({ x = x, y = y })
                if word and word.word == target and word.sbox then
                    local sb = word.sbox
                    local key = string.format("%d:%d:%d:%d", sb.x, sb.y, sb.w, sb.h)
                    if not seen[key] then
                        seen[key] = { x = sb.x, y = sb.y, w = sb.w, h = sb.h }
                    end
                end
            end
        end
        local found = {}
        for _, sb in pairs(seen) do table.insert(found, sb) end
        table.sort(found, function(a, b) return a.x > b.x end)
        return found
    end

    local function auto_fixture()
        local f = assert(io.open(auto_html_path, "wb"))
        f:write([[<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml"><head><style>
body { writing-mode: vertical-rl; font-size: 32px; margin: 0; -cr-hint: auto-tcy; }
p { margin: 0; }
.no-tcy { text-combine-upright: none; }
.force-tcy { text-combine-upright: all; }
</style></head><body>
<p>甲<span>AI</span>乙<span>3D</span>丙<span>A1</span>丁</p>
<p>戊<span>5G</span>己<span>12</span>庚Q7辛</p>
<p>壬<span>ABC</span>癸<span>123</span>子</p>
<p>丑<span class="no-tcy">ZW</span>寅<span class="force-tcy">ZW</span>卯</p>
<p>辰<span>1.2</span>巳<span class="no-tcy">1.2</span>午</p>
</body></html>]])
        f:close()
        return auto_html_path
    end

    it("honours digits 2 and digits 3 without combining non-digits", function()
        readerui = ReaderUI:new{
            dimen = Screen:getSize(),
            document = DocumentRegistry:openDocument(fixture()),
        }
        UIManager:show(readerui)
        fastforward_ui_events()
        local doc = readerui.document
        local two = assert(find_word(doc, "12")[1], "digits 2 run missing")
        local threes = find_word(doc, "123")
        local long = assert(threes[1], "digits 2 three-digit run missing")
        local letter = assert(find_word(doc, "AB")[1], "non-digit run missing")
        local combined_three = assert(threes[2], "digits 3 run missing")
        local d2_next = assert(find_word(doc, "丁")[1], "digits 2 following character missing")
        local d3_next = assert(find_word(doc, "己")[1], "digits 3 following character missing")
        print(string.format("[tcy_digits] 12=%dx%d 123(d2)=%dx%d 123(d3)=%dx%d AB=%dx%d",
            two.w, two.h, long.w, long.h,
            combined_three.w, combined_three.h, letter.w, letter.h))
        print(string.format("[tcy_digits] d2=(%d,%d)->丁(%d,%d) d3=(%d,%d)->己(%d,%d)",
            long.x, long.y, d2_next.x, d2_next.y,
            combined_three.x, combined_three.y, d3_next.x, d3_next.y))
        assert.is_true(two.h < long.h, "digits 2 must not combine a three-digit run")
        assert.is_true(d3_next.y - combined_three.y < d2_next.y - long.y,
            "digits 3 must advance less than an uncombined three-digit run")
        assert.is_true(letter.h > two.h, "digits must not combine non-digit text")
    end)

    it("auto-combines short ASCII alphanumeric runs and respects exclusions", function()
        readerui = ReaderUI:new{
            dimen = Screen:getSize(),
            document = DocumentRegistry:openDocument(auto_fixture()),
        }
        UIManager:show(readerui)
        fastforward_ui_events()
        assert.is_false(readerui.typeset.vertical_auto_tcy)
        local doc = readerui.document
        local function advance(before, after)
            local first = assert(find_word(doc, before)[1], before .. " was not rendered")
            local last = assert(find_word(doc, after)[1], after .. " was not rendered")
            assert.are.equal(first.x, last.x, "the samples should fit on one column")
            return last.y - first.y
        end

        local combined = advance("甲", "乙")
        for _, markers in ipairs({ {"乙", "丙"}, {"丙", "丁"}, {"戊", "己"}, {"己", "庚"}, {"庚", "辛"} }) do
            assert.are.equal(combined, advance(markers[1], markers[2]), "short runs should occupy the same slot")
        end
        assert.is_true(advance("壬", "癸") > combined, "three letters must not auto-combine")
        assert.is_true(advance("癸", "子") > combined, "three digits must not auto-combine")
        local explicit_none = advance("丑", "寅")
        assert.is_true(explicit_none > combined, "explicit none must continue to rotate")
        assert.is_true(advance("寅", "卯") < explicit_none, "explicit all must continue to combine")
        assert.are.equal(advance("辰", "巳"), advance("巳", "午"), "decimal sequences must not auto-combine")
    end)

    it("keeps English phrases together while combining isolated tokens in CJK text", function()
        local path = "/tmp/koreader_vertical_tcy_english.xhtml"
        local f = assert(io.open(path, "wb"))
        f:write([[<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml"><head><style>
body { writing-mode: vertical-rl; font-size: 28px; -cr-hint: auto-tcy; }
p { margin: 0; }
.plain { text-combine-upright: none; }
</style></head><body>
<p>甲I am a student.乙</p>
<p class="plain">丙I am a student.丁</p>
<p>戊I have <span>3D</span> books.己</p>
<p class="plain">庚I have <span>3D</span> books.辛</p>
<p>壬It’s “AI” in 12.癸</p>
<p class="plain">子It’s “AI” in 12.丑</p>
<p>寅 5G 卯</p>
<p class="plain">辰 5G 巳</p>
</body></html>]])
        f:close()
        readerui = ReaderUI:new{
            dimen = Screen:getSize(),
            document = DocumentRegistry:openDocument(path),
        }
        UIManager:show(readerui)
        fastforward_ui_events()
        local doc = readerui.document
        local function marker_y(text)
            local hit = assert(doc:findAllText(text, false, 0, 1, false)[1])
            return assert(doc:getScreenBoxesFromPositions(hit.start, hit["end"], true)[1]).y
        end
        assert.are.equal(marker_y("丁"), marker_y("乙"))
        assert.are.equal(marker_y("辛"), marker_y("己"))
        assert.are.equal(marker_y("丑"), marker_y("癸"))
        assert.is_true(marker_y("卯") < marker_y("巳"), "spaces around a CJK insertion should allow TCY")
    end)

    after_each(function()
        if readerui then readerui:onClose() end
        readerui = nil
    end)
end)
