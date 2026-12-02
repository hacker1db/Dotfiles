return {
    "echasnovski/mini.comment",
    version = "*",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
        {
            "folke/ts-comments.nvim",
            opts = {},
            event = "VeryLazy",
            enabled = vim.fn.has("nvim-0.10.0") == 1,
        },
    },
    config = function()
        local comment = require("mini.comment")
        comment.setup({
            options = {
                custom_commentstring = nil,

                ignore_blank_line = false,

                start_of_line = false,

                pad_comment_parts = true,
            },

            mappings = {
                comment = "gc",

                comment_line = "gcc",

                comment_visual = "gc",

                textobject = "gc",
            },

            hooks = {
                pre = function() end,
                post = function() end,
            },
        })
    end,
}