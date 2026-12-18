describe("BookMapRow direction", function()
    setup(function()
        require("commonrequire")
        disable_plugins()
    end)

    local function row(opts)
        local BookMapRow = require("ui/widget/bookmapwidget").BookMapRow
        local r = {
            start_page = 1,
            end_page = 30,
            nb_page_slots = 30,
            page_slot_width = 10, -- unscaled_size_check: ignore (fixed test geometry)
            page_slot_extra = 0,
            pages_frame_inner_width = 300, -- unscaled_size_check: ignore (fixed test geometry)
            pages_frame_offset_x = 0,
        }
        for k, v in pairs(opts) do r[k] = v end
        return setmetatable(r, { __index = BookMapRow })
    end

    it("maps pages left to right when the row is not mirrored", function()
        local r = row{ mirrored = false }
        assert.equals(0, r:getPageX(1))
        assert.equals(290, r:getPageX(30))
        assert.equals(1, r:getPageAtX(0))
        assert.equals(30, r:getPageAtX(299))
    end)

    it("maps pages right to left when the row is mirrored, whatever the UI layout", function()
        local r = row{ mirrored = true }
        assert.equals(290, r:getPageX(1))
        assert.equals(0, r:getPageX(30))
        assert.equals(30, r:getPageAtX(0))
        assert.equals(1, r:getPageAtX(299))
    end)
end)
