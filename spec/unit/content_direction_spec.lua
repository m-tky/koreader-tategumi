describe("ReaderView content direction", function()
    local ReaderView

    setup(function()
        require("commonrequire")
        ReaderView = require("apps/reader/modules/readerview")
    end)

    local function mirrored(o)
        local self = {
            ui_mirrored_base = o.base,
            inverse_reading_order = o.inverse,
            invert_ui_layout = o.invert_ui,
            document = o.vertical ~= nil and {
                hasVerticalContent = function() return o.vertical end,
            } or nil,
            ui = {
                doc_settings = {
                    isTrue = function(_, key) return key == "page_direction_user_override" and o.override end,
                },
            },
        }
        return ReaderView.contentMirrored(self)
    end

    it("follows the UI layout for an LTR horizontal book", function()
        assert.is_false(mirrored{ base = false })
        assert.is_true(mirrored{ base = true })
    end)

    it("follows the reading direction for a horizontal book", function()
        assert.is_true(mirrored{ base = false, inverse = true })
        assert.is_false(mirrored{ base = true, inverse = true })
    end)

    it("mirrors vertical books against an LTR UI", function()
        assert.is_true(mirrored{ base = false, vertical = true })
    end)

    it("honours an explicit LTR override on a vertical book", function()
        assert.is_false(mirrored{ base = false, vertical = true, override = true })
        assert.is_true(mirrored{ base = false, vertical = true, inverse = true, override = true })
    end)

    it("keeps vertical books mirrored in an RTL UI", function()
        assert.is_true(mirrored{ base = true, vertical = true })
    end)

    it("lets the UI mirroring setting reverse the result", function()
        assert.is_false(mirrored{ base = false, vertical = true, invert_ui = true })
        assert.is_false(mirrored{ base = true, vertical = true, invert_ui = true })
    end)
end)
