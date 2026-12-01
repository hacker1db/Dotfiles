return {
    "eldritch-theme/eldritch.nvim",
    name = "eldritch",
    lazy = false,
    priority = 1000,

    config = function()
        local c = require("core.colors").colors

        local function t3_colors()
            local ok, lines = pcall(vim.fn.readfile, vim.fn.expand("~/.config/theme/current"), "", 1)
            local name = ok and lines[1] and vim.trim(lines[1]) or ""
            local path = vim.fn.expand("~/.config/theme/" .. name .. ".palette.json")
            if name == "" or vim.fn.filereadable(path) == 0 then
                return nil, nil
            end
            local decoded, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
            if not decoded or type(data) ~= "table" then
                return nil, nil
            end
            return data.colors, data.ansi
        end
        local t3, ansi = t3_colors()

        require("eldritch").setup({
            transparent = true,
            terminal_colors = true,
            styles = {
                comments = { italic = true },
                keywords = { italic = true },
                functions = { bold = true },
                variables = {},
                sidebars = "transparent",
                floats = "dark",
            },
            sidebars = { "qf", "help" },
            hide_inactive_statusline = false,
            dim_inactive = false,
            lualine_bold = true,

            on_colors = function(colors)
                if not t3 then
                    return
                end
                colors.bg = t3.canvas
                colors.bg_dark = t3.chrome
                colors.black = t3.chrome
                colors.bg_highlight = t3.surfaceRaised
                colors.fg_gutter = t3.border
                colors.bg_popup = t3.chrome
                colors.bg_statusline = t3.chrome
                colors.bg_float = t3.chrome
                colors.bg_visual = t3.terminalSelection
                colors.fg = t3.text
                colors.fg_dark = t3.mutedForeground
                colors.comment = t3.mutedForeground
                colors.fg_sidebar = t3.text
                if ansi then
                    colors.red = ansi[2]
                    colors.green = ansi[3]
                    colors.yellow = ansi[4]
                    colors.purple = ansi[6]
                    colors.magenta = ansi[6]
                    colors.cyan = ansi[7]
                    colors.dark_cyan = ansi[7]
                    colors.pink = ansi[14]
                    colors.bright_cyan = ansi[15]
                    colors.bright_green = ansi[11]
                    colors.bright_red = ansi[10]
                    colors.orange = t3.warning
                end
            end,

            on_highlights = function(hl, _)
                -- Heading backgrounds (from shared palette)
                for i, pair in ipairs({
                    { "linkarzu_color04", "linkarzu_color18" },
                    { "linkarzu_color02", "linkarzu_color19" },
                    { "linkarzu_color03", "linkarzu_color20" },
                    { "linkarzu_color01", "linkarzu_color21" },
                    { "linkarzu_color05", "linkarzu_color22" },
                    { "linkarzu_color08", "linkarzu_color23" },
                }) do
                    local fg = c[pair[1]]
                    local bg = c[pair[2]]
                    hl["Headline" .. i .. "Bg"] = { fg = fg, bg = bg }
                    hl["Headline" .. i .. "Fg"] = { fg = fg, bold = true }
                    hl["@markup.heading." .. i .. ".markdown"] = { fg = fg, bg = bg, bold = true }
                end

                -- Render-markdown
                hl.RenderMarkdownCode = { bg = c["linkarzu_color07"] }
                hl.RenderMarkdownCodeInline = { fg = c["linkarzu_color16"], bg = c["linkarzu_color25"] }
                hl.RenderMarkdownQuote = { fg = c["linkarzu_color12"] }

                -- Markup
                hl["@markup.strong"] = { fg = c["linkarzu_color24"], bold = true }
                hl["@markup.raw.markdown_inline"] = { fg = c["linkarzu_color16"] }

                -- Diagnostics
                hl.DiagnosticError = { fg = c["linkarzu_color11"] }
                hl.DiagnosticWarn = { fg = c["linkarzu_color12"] }
                hl.DiagnosticInfo = { fg = c["linkarzu_color03"] }
                hl.DiagnosticHint = { fg = c["linkarzu_color02"] }
                hl.DiagnosticOk = { fg = c["linkarzu_color04"] }
                hl.DiagnosticUnderlineError = { sp = c["linkarzu_color11"], undercurl = true }
                hl.DiagnosticUnderlineWarn = { sp = c["linkarzu_color12"], undercurl = true }
                hl.DiagnosticUnderlineInfo = { sp = c["linkarzu_color03"], undercurl = true }
                hl.DiagnosticUnderlineHint = { sp = c["linkarzu_color02"], undercurl = true }
                hl.DiagnosticUnderlineOk = { sp = c["linkarzu_color04"], undercurl = true }

                -- Spell
                hl.SpellBad = { sp = c["linkarzu_color11"], undercurl = true, bold = true, italic = true }
                hl.SpellCap = { sp = c["linkarzu_color12"], undercurl = true, bold = true, italic = true }
                hl.SpellLocal = { sp = c["linkarzu_color12"], undercurl = true, bold = true, italic = true }
                hl.SpellRare = { sp = c["linkarzu_color04"], undercurl = true, bold = true, italic = true }

                -- Transparent folded lines
                hl.Folded = { bg = "NONE" }

                -- Theme from ~/.config/theme/current with a generated palette (dark-night)
                if t3 then
                    hl.Visual = { bg = t3.terminalSelection }
                    hl.Search = { fg = t3.searchMatchForeground, bg = t3.searchMatchBackground }
                    hl.IncSearch = { fg = t3.searchMatchActiveForeground, bg = t3.searchMatchActiveBackground }
                    hl.CurSearch = hl.IncSearch
                    hl.Cursor = { fg = t3.chrome, bg = t3.terminalCursor }
                    hl.CursorLineNr = { fg = t3.toolbarForeground, bold = true }
                    hl.FloatBorder = { fg = t3.border }
                    hl.WinSeparator = { fg = t3.border }
                    hl.PmenuSel = { fg = t3.accentSurfaceForeground, bg = t3.accentSurface, bold = true }
                    hl.Pmenu = { fg = t3.text, bg = t3.surfaceRaised }
                    hl.CursorLine = { bg = t3.sidebarRowActive }
                end
            end,
        })
        vim.cmd.colorscheme("eldritch")

        -- Apply additional highlights after colorscheme loads
        require("core.highlights")
    end,
}
