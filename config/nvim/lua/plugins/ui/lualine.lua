return {
    {
        "nvim-lualine/lualine.nvim",
        enabled = true,
        dependencies = {
            "nvim-tree/nvim-web-devicons",
        },
        config = function()
            local lualine = require("lualine")
            local lazy_status = require("lazy.status")
            lualine.setup({
                options = {
                    theme = "eldritch",
                    icons_enabled = true,
                    section_separators = { left = "", right = "" },
                    component_separators = { left = "", right = "" },
                    disabled_filetypes = {},
                },
                sections = {
                    lualine_a = { "mode" },
                    lualine_b = { "branch" },
                    lualine_c = {
                        {
                            "filename",
                            file_status = true, -- displays file status (readonly status, modified status)
                            path = 0,           -- 0 = just filename, 1 = relative path, 2 = absolute path
                        },
                    },
                    lualine_x = {
                        {
                            lazy_status.updates,
                            cond = lazy_status.has_updates,
                            color = { fg = "#ff9e64" },
                        },
                        {
                            "diagnostics",
                            sources = { "nvim_diagnostic" },
                            symbols = { error = " ", warn = " ", info = " ", hint = " " },
                        },
                        "filetype",
                    },
                    lualine_y = { "progress" },
                    lualine_z = { "location" },
                },
                inactive_sections = {
                    lualine_a = {},
                    lualine_b = {},
                    lualine_c = {
                        {
                            "filename",
                            file_status = true, -- displays file status (readonly status, modified status)
                            path = 1,           -- 0 = just filename, 1 = relative path, 2 = absolute path
                        },
                    },
                    lualine_x = { "location" },
                    lualine_y = {},
                    lualine_z = {},
                },
                tabline = {},
                extensions = { "fugitive" },
                buffers_color = {
                    active = "lualine_{section}_normal",
                    inactive = "lualine_{section}_inactive",
                },
            })
        end,
    },
}
