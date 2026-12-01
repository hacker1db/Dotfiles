return {
    "echasnovski/mini.ai",
    version = "*",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
        local ai = require("mini.ai")
        ai.setup({
            custom_textobjects = nil,

            mappings = {
                around = "a",
                inside = "i",

                around_next = "an",
                inside_next = "in",
                around_last = "al",
                inside_last = "il",

                goto_left = "g[",
                goto_right = "g]",
            },

            n_lines = 50,

            search_method = "cover_or_next",

            silent = false,
        })
    end,
}