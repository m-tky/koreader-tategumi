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

    it("checks word and number boundaries before applying the auto-TCY length limit", function()
        local path = "/tmp/koreader_vertical_tcy_boundaries.xhtml"
        local f = assert(io.open(path, "wb"))
        f:write([[<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml"><head><style>
body { writing-mode: vertical-rl; font-size: 28px; -cr-hint: auto-tcy; }
p { margin: 0; }
.plain { text-combine-upright: none; }
</style></head><body>
<p>甲12歳乙</p>
<p class="plain">丙12歳丁</p>
<p>戊3D映画己</p>
<p class="plain">庚3D映画辛</p>
<p>壬éA癸</p>
<p class="plain">子éA丑</p>
<p>寅Aé卯</p>
<p class="plain">辰Aé巳</p>
<p>午AI 5G未</p>
<p class="plain">申AI 5G酉</p>
<p>戌re&#x00AD;ad亥</p>
<p class="plain">一re&#x00AD;ad二</p>
<p>三e&#x2011;mail四</p>
<p class="plain">五e&#x2011;mail六</p>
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
            local hit = assert(doc:findAllText(text, false, 0, 1, false)[1], text .. " missing")
            local page = doc:getPageFromXPointer(hit.start)
            readerui.rolling:onGotoPage(page)
            fastforward_ui_events()
            local boxes = assert(doc:getScreenBoxesFromPositions(hit.start, hit["end"], true), text .. " boxes missing")
            return assert(boxes[1], text .. " box missing").y
        end
        assert.is_true(marker_y("乙") < marker_y("丁"), "12歳 should auto-combine 12")
        assert.is_true(marker_y("己") < marker_y("辛"), "3D映画 should auto-combine 3D")
        assert.are.equal(marker_y("丑"), marker_y("癸"), "éA must not split and combine A")
        assert.are.equal(marker_y("巳"), marker_y("卯"), "Aé must not split and combine A")
        assert.are.equal(marker_y("酉"), marker_y("未"), "AI 5G must remain uncombined")
        assert.are.equal(marker_y("二"), marker_y("亥"), "soft hyphen must not split and combine")
        assert.are.equal(marker_y("六"), marker_y("四"), "Unicode hyphen must not split and combine")
    end)

    it("moves an auto-TCY pair to the next column as a unit when it does not fit", function()
        local probe_path = "/tmp/koreader_vertical_tcy_wrap_probe.xhtml"
        local path = "/tmp/koreader_vertical_tcy_wrap.xhtml"
        local function write_wrap_fixture(target_path, body_text)
            local f = assert(io.open(target_path, "wb"))
            f:write([[<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml"><head><style>
html, body { margin: 0; padding: 0; }
body { writing-mode: vertical-rl; font-size: 32px; line-height: 1; -cr-hint: auto-tcy; }
p { margin: 0; text-indent: 0; }
</style></head><body>
<p>]] .. body_text .. [[</p>
</body></html>]])
            f:close()
        end

        -- Probe how many 1em characters fit in column 1 so the wrap test does
        -- not depend on a specific screen height or page margin calculation.
        write_wrap_fixture(probe_path, string.rep("あ", 40))
        readerui = ReaderUI:new{
            dimen = Screen:getSize(),
            document = DocumentRegistry:openDocument(probe_path),
        }
        UIManager:show(readerui)
        fastforward_ui_events()
        local probe_doc = readerui.document
        local probe_hits = assert(probe_doc:findAllText("あ", false, 0, 40, false), "probe findAllText returned nil")
        local col1_x
        local col1_count = 0
        for _, hit in ipairs(probe_hits) do
            local page = probe_doc:getPageFromXPointer(hit.start)
            if page ~= 1 then break end
            local boxes = probe_doc:getScreenBoxesFromPositions(hit.start, hit["end"], true)
            if boxes and boxes[1] then
                if not col1_x then
                    col1_x = boxes[1].x
                end
                if boxes[1].x == col1_x then
                    col1_count = col1_count + 1
                else
                    break
                end
            end
        end
        readerui:onClose()
        readerui = nil
        assert.is_true(col1_count >= 3 and col1_count < 40,
            string.format("expected probe to fill column 1 within 40 chars (got %d)", col1_count))

        -- Fill column 1 completely so 3D cannot fit at the column bottom and
        -- must wrap as a single unit to the top of column 2.
        write_wrap_fixture(path, "甲" .. string.rep("あ", col1_count - 2) .. "丙3D映画")
        readerui = ReaderUI:new{
            dimen = Screen:getSize(),
            document = DocumentRegistry:openDocument(path),
        }
        UIManager:show(readerui)
        fastforward_ui_events()
        local doc = readerui.document

        local function boxes_for(text)
            local hits = assert(doc:findAllText(text, false, 0, 1, false), text .. " findAllText returned nil")
            local hit = assert(hits[1], text .. " missing")
            local page = doc:getPageFromXPointer(hit.start)
            readerui.rolling:onGotoPage(page)
            fastforward_ui_events()
            local boxes = assert(doc:getScreenBoxesFromPositions(hit.start, hit["end"], true), text .. " boxes missing")
            return boxes, page
        end

        local first_boxes, first_page = boxes_for("甲")
        local third_boxes, third_page = boxes_for("丙")
        local tcy_boxes, tcy_page = boxes_for("3D")
        local next_boxes, next_page = boxes_for("映")
        local first_box = assert(first_boxes[1], "甲 box missing")
        local third_box = assert(third_boxes[1], "丙 box missing")
        local next_box = assert(next_boxes[1], "映 box missing")
        print(string.format(
            "[tcy_wrap] col1_count=%d pages=(甲:%d,丙:%d,3D:%d,映:%d) 甲=(%d,%d,%dx%d) 丙=(%d,%d,%dx%d) 3D=(%d,%d,%dx%d) 映=(%d,%d,%dx%d)",
            col1_count, first_page, third_page, tcy_page, next_page,
            first_box.x, first_box.y, first_box.w, first_box.h,
            third_box.x, third_box.y, third_box.w, third_box.h,
            tcy_boxes[1].x, tcy_boxes[1].y, tcy_boxes[1].w, tcy_boxes[1].h,
            next_box.x, next_box.y, next_box.w, next_box.h))

        assert.are.equal(first_page, third_page, "甲 and 丙 should stay on the same page")
        assert.are.equal(first_page, tcy_page, "wrapped 3D should stay on column 2 of the same page")
        assert.are.equal(first_box.x, third_box.x, "甲 and 丙 should stay on column 1")
        assert.is_true(third_box.y > first_box.y, "丙 should sit below 甲 on column 1")
        assert.are.equal(1, #tcy_boxes, "3D must not split across columns")
        local sb = tcy_boxes[1]
        assert.is_true(sb.x < first_box.x, "3D should wrap onto column 2")
        assert.is_true(math.abs(sb.y - first_box.y) <= 4,
            string.format("3D should start at the top of column 2 (got y=%d, expected ~%d)", sb.y, first_box.y))
        readerui.rolling:onGotoPage(tcy_page)
        fastforward_ui_events()
        -- Confirm neither half of 3D stayed behind below 丙 on column 1.
        local col1_cx = third_box.x + math.floor(third_box.w / 2)
        for y = third_box.y + third_box.h + 2, Screen:getHeight() - 4, 4 do
            local tail = doc:getWordFromPosition({ x = col1_cx, y = y })
            if tail and tail.word then
                assert.is_false(tail.word == "3" or tail.word == "D" or tail.word == "3D",
                    string.format("found %s stranded at column 1 bottom (y=%d)", tail.word, y))
            end
        end
        local hit_word = assert(doc:getWordFromPosition({
            x = sb.x + math.floor(sb.w / 2),
            y = sb.y + math.floor(sb.h / 2),
        }), "3D should be hit-testable at its wrapped position")
        assert.are.equal("3D", hit_word.word, "wrapped TCY run should remain a single selectable word")
        assert.are.equal(tcy_page, next_page, "映 should stay on the same page as 3D")
        assert.are.equal(sb.x, next_box.x, "映 should follow 3D on column 2")
        assert.is_true(next_box.y >= sb.y + sb.h - 1, "映 must not overlap the wrapped 3D slot")
    end)

    it("aligns the search highlight of an auto-TCY run with where it is drawn", function()
        local path = "/tmp/koreader_vertical_tcy_highlight.xhtml"
        local f = assert(io.open(path, "wb"))
        f:write([[<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml"><head><style>
html, body { margin: 0; padding: 0; }
body { writing-mode: vertical-rl; font-size: 32px; line-height: 1; -cr-hint: auto-tcy; background: #ffffff; color: #000000; }
p { margin: 0 1em 0 0; }
.target { color: #808080; }
</style></head><body>
<p>甲<span class="target">3D</span>映画</p>
<p>乙3D映画</p>
<p>丙WW映画</p>
</body></html>]])
        f:close()
        readerui = ReaderUI:new{
            dimen = Screen:getSize(),
            document = DocumentRegistry:openDocument(path),
        }
        UIManager:show(readerui)
        fastforward_ui_events()
        local doc = readerui.document
        local sw, sh = Screen:getWidth(), Screen:getHeight()

        local hits = doc:findAllText("3D", false, 0, 10, false)
        assert.are.equal(2, #hits, "expected two 3D search hits")
        local prev_hit = assert(doc:findAllText("甲", false, 0, 1, false)[1])
        local prev_sb = assert(doc:getScreenBoxesFromPositions(prev_hit.start, prev_hit["end"], true)[1])
        local next_hits = doc:findAllText("映", false, 0, 10, false)
        local next_sb = assert(doc:getScreenBoxesFromPositions(next_hits[1].start, next_hits[1]["end"], true)[1])

        -- Scan the column corridor between 甲 and 映 for the styled gray 3D ink
        -- (independent of 3D's own search box, so a shifted box still fails).
        local scan_x0 = math.max(0, prev_sb.x - 16)
        local scan_x1 = math.min(sw - 1, prev_sb.x + prev_sb.w + 16)
        local scan_y0 = math.max(0, prev_sb.y + prev_sb.h)
        local scan_y1 = math.min(sh - 1, next_sb.y - 1)
        local ink_min_x, ink_max_x, ink_min_y, ink_max_y
        for y = scan_y0, scan_y1 do
            for x = scan_x0, scan_x1 do
                local px = Screen.bb:getPixel(x, y)
                if px then
                    local r = px:getR()
                    if r >= 80 and r <= 190 then
                        ink_min_x = math.min(ink_min_x or x, x)
                        ink_max_x = math.max(ink_max_x or x, x)
                        ink_min_y = math.min(ink_min_y or y, y)
                        ink_max_y = math.max(ink_max_y or y, y)
                    end
                end
            end
        end
        assert.truthy(ink_min_x, "no rendered gray pixels found for styled 3D")

        local wx0, wx1 = math.max(0, ink_min_x - 32), math.min(sw - 1, ink_max_x + 32)
        local wy0, wy1 = math.max(0, ink_min_y - 48), math.min(sh - 1, ink_max_y + 48)
        local before = {}
        for y = wy0, wy1 do
            local row = {}
            for x = wx0, wx1 do
                local px = Screen.bb:getPixel(x, y)
                row[x] = px and px:getR() or -1
            end
            before[y] = row
        end

        local boxes = assert(doc:getScreenBoxesFromPositions(hits[1].start, hits[1]["end"], true))
        assert.are.equal(1, #boxes, "styled 3D search hit should produce one box")
        local sb = boxes[1]

        local ink_cx2 = ink_min_x + ink_max_x
        local ink_cy2 = ink_min_y + ink_max_y
        local box_cx2 = 2 * sb.x + sb.w - 1
        local box_cy2 = 2 * sb.y + sb.h - 1
        print(string.format(
            "[tcy_highlight] sbox=(%d,%d,%dx%d) ink=(%d..%d,%d..%d) drift2=(%d,%d) 甲_h=%d 映_y=%d",
            sb.x, sb.y, sb.w, sb.h,
            ink_min_x, ink_max_x, ink_min_y, ink_max_y,
            ink_cx2 - box_cx2, ink_cy2 - box_cy2,
            prev_sb.h, next_sb.y))

        assert.is_true(ink_min_x >= sb.x - 1 and ink_max_x <= sb.x + sb.w,
            "drawn 3D ink extends horizontally outside its search box")
        assert.is_true(ink_min_y >= sb.y - 1 and ink_max_y <= sb.y + sb.h,
            "drawn 3D ink extends vertically outside its search box")
        assert.is_true(math.abs(ink_cx2 - box_cx2) <= 6, "search box X center drifts from drawn 3D ink")
        assert.is_true(math.abs(ink_cy2 - box_cy2) <= 8, "search box Y center drifts from drawn 3D ink")
        assert.is_true(sb.y >= prev_sb.y + prev_sb.h - 1, "3D search box overlaps preceding 甲")
        assert.is_true(sb.y + sb.h <= next_sb.y + 1, "3D search box overlaps following 映")
        assert.is_true(math.abs(sb.h - prev_sb.h) <= 2, "3D search box height should match one em slot")

        local boxes2 = assert(doc:getScreenBoxesFromPositions(hits[2].start, hits[2]["end"], true))
        assert.are.equal(1, #boxes2, "unspanned 3D search hit should produce one box")
        local sb2 = boxes2[1]
        local prev2_hit = assert(doc:findAllText("乙", false, 0, 1, false)[1])
        local prev2_sb = assert(doc:getScreenBoxesFromPositions(prev2_hit.start, prev2_hit["end"], true)[1])
        local next2_sb = assert(doc:getScreenBoxesFromPositions(next_hits[2].start, next_hits[2]["end"], true)[1])
        assert.is_true(math.abs(sb2.h - sb.h) <= 2, "unspanned 3D box height should match styled 3D")
        assert.is_true(sb2.y >= prev2_sb.y + prev2_sb.h - 1, "unspanned 3D box overlaps preceding 乙")
        assert.is_true(sb2.y + sb2.h <= next2_sb.y + 1, "unspanned 3D box overlaps following 映")

        local ww_hits = doc:findAllText("WW", false, 0, 10, false)
        assert.are.equal(1, #ww_hits, "expected one WW search hit")
        local ww_boxes = assert(doc:getScreenBoxesFromPositions(ww_hits[1].start, ww_hits[1]["end"], true))
        assert.are.equal(1, #ww_boxes, "wide auto-TCY WW hit should produce one box")
        local sb_ww = ww_boxes[1]
        local prev3_hit = assert(doc:findAllText("丙", false, 0, 1, false)[1])
        local prev3_sb = assert(doc:getScreenBoxesFromPositions(prev3_hit.start, prev3_hit["end"], true)[1])
        local next3_sb = assert(doc:getScreenBoxesFromPositions(next_hits[3].start, next_hits[3]["end"], true)[1])
        assert.is_true(math.abs(sb_ww.h - sb.h) <= 2, "wide WW box height should match one em slot")
        assert.is_true(sb_ww.y >= prev3_sb.y + prev3_sb.h - 1, "WW box overlaps preceding 丙")
        assert.is_true(sb_ww.y + sb_ww.h <= next3_sb.y + 1, "WW box overlaps following 映")

        -- Trigger native search highlight (same path as ReaderSearch:gotoResultsItem).
        doc:getTextFromXPointers(hits[1].start, hits[1]["end"], true)
        UIManager:setDirty(readerui, "ui")
        fastforward_ui_events()

        local hl_min_x, hl_max_x, hl_min_y, hl_max_y
        for y = wy0, wy1 do
            local row = before[y]
            for x = wx0, wx1 do
                local px = Screen.bb:getPixel(x, y)
                local r = px and px:getR() or -1
                if r ~= row[x] then
                    hl_min_x = math.min(hl_min_x or x, x)
                    hl_max_x = math.max(hl_max_x or x, x)
                    hl_min_y = math.min(hl_min_y or y, y)
                    hl_max_y = math.max(hl_max_y or y, y)
                end
            end
        end
        assert.truthy(hl_min_x, "native search highlight did not change any pixels")
        print(string.format(
            "[tcy_highlight] painted=(%d..%d,%d..%d) expected=(%d..%d,%d..%d)",
            hl_min_x, hl_max_x, hl_min_y, hl_max_y,
            sb.x, sb.x + sb.w - 1, sb.y, sb.y + sb.h - 1))

        assert.is_true(math.abs(hl_min_x - sb.x) <= 2, "painted highlight left edge drifts from search box")
        assert.is_true(math.abs(hl_max_x - (sb.x + sb.w - 1)) <= 2, "painted highlight right edge drifts from search box")
        assert.is_true(math.abs(hl_min_y - sb.y) <= 2, "painted highlight top edge drifts from search box")
        assert.is_true(math.abs(hl_max_y - (sb.y + sb.h - 1)) <= 2, "painted highlight bottom edge drifts from search box")
        assert.is_true(hl_min_x <= ink_min_x and hl_max_x >= ink_max_x,
            "painted highlight does not enclose drawn 3D ink horizontally")
        assert.is_true(hl_min_y <= ink_min_y and hl_max_y >= ink_max_y,
            "painted highlight does not enclose drawn 3D ink vertically")
    end)

    after_each(function()
        if readerui then readerui:onClose() end
        readerui = nil
        UIManager:quit()
    end)
end)
