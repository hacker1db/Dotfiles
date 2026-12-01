return {
    "epwalsh/obsidian.nvim",
    version = "*", -- recommended, use latest release instead of latest commit
    lazy = true,
    ft = "markdown",
    dependencies = {
        "nvim-lua/plenary.nvim",

    },
    opts = {
        workspaces = {
            {
                name = "personal",
                path = "~/notes/SecondBrain",
            },
        },

        log_level = vim.log.levels.INFO,

        daily_notes = {
            folder = "0.Quick Notes 📨/Daily Stuff",
            template = "Daily Note Template.md",
        },

        completion = {
            nvim_cmp = false,
            min_chars = 2,
        },

        mappings = {
            ["gf"] = {
                action = function()
                    return require("obsidian").util.gf_passthrough()
                end,
                opts = { noremap = false, expr = true, buffer = true },
            },
            ["<leader>ch"] = {
                action = function()
                    return require("obsidian").util.toggle_checkbox()
                end,
                opts = { buffer = true },
            },
            ["<cr>"] = {
                action = function()
                    return require("obsidian").util.smart_action()
                end,
                opts = { buffer = true, expr = true },
            },
        },

        new_notes_location = "notes_subdir",

        ---@param title string|?
        ---@return string
        note_id_func = function(title)
            local suffix = ""
            if title ~= nil then
                suffix = title:gsub(" ", "-"):gsub("[^A-Za-z0-9-]", ""):lower()
            else
                for _ = 1, 4 do
                    suffix = suffix .. string.char(math.random(65, 90))
                end
            end
            return tostring(os.time()) .. "-" .. suffix
        end,

        ---@param spec { id: string, dir: obsidian.Path, title: string|? }
        ---@return string|obsidian.Path The full path to the new note.
        note_path_func = function(spec)
            local path = spec.dir / tostring(spec.id)
            return path:with_suffix(".md")
        end,

        wiki_link_func = function(opts)
            return require("obsidian.util").wiki_link_id_prefix(opts)
        end,

        markdown_link_func = function(opts)
            return require("obsidian.util").markdown_link(opts)
        end,

        preferred_link_style = "wiki",

        ---@return string
        image_name_func = function()
            return string.format("%s-", os.time())
        end,

        disable_frontmatter = false,

        ---@return table
        note_frontmatter_func = function(note)
            if note.title then
                note:add_alias(note.title)
            end

            local out = { id = note.id, aliases = note.aliases, tags = note.tags }

            if note.metadata ~= nil and not vim.tbl_isempty(note.metadata) then
                for k, v in pairs(note.metadata) do
                    out[k] = v
                end
            end

            return out
        end,

        templates = {
            subdir = "4.Resources/Templates",
            date_format = "%Y-%m-%d",
            time_format = "%H:%M",
            substitutions = {},
        },

        ---@param url string
        follow_url_func = function(url)
            if url:match("^https?://[^%s]+$") then
                vim.fn.jobstart({ "open", url })
            end
        end,

        use_advanced_uri = false,

        open_app_foreground = false,

        picker = {
            name = "telescope.nvim",
            mappings = {
                new = "<C-x>",
                insert_link = "<C-l>",
            },
        },

        sort_by = "modified",
        sort_reversed = true,

        open_notes_in = "current",

        callbacks = {
            ---@param client obsidian.Client
            post_setup = function(client) end,

            ---@param client obsidian.Client
            ---@param note obsidian.Note
            enter_note = function(client, note) end,

            ---@param client obsidian.Client
            ---@param note obsidian.Note
            leave_note = function(client, note) end,

            ---@param client obsidian.Client
            ---@param note obsidian.Note
            pre_write_note = function(client, note) end,

            ---@param client obsidian.Client
            ---@param workspace obsidian.Workspace
            post_set_workspace = function(client, workspace) end,
        },

        ui = {
            enable = true,
            update_debounce = 200,
            checkboxes = {
                [" "] = { char = "󰄱", hl_group = "ObsidianTodo" },
                ["x"] = { char = "", hl_group = "ObsidianDone" },
                [">"] = { char = "", hl_group = "ObsidianRightArrow" },
                ["~"] = { char = "󰰱", hl_group = "ObsidianTilde" },

            },
            bullets = { char = "•", hl_group = "ObsidianBullet" },
            external_link_icon = { char = "", hl_group = "ObsidianExtLinkIcon" },
            reference_text = { hl_group = "ObsidianRefText" },
            highlight_text = { hl_group = "ObsidianHighlightText" },
            tags = { hl_group = "ObsidianTag" },
            block_ids = { hl_group = "ObsidianBlockID" },
            hl_groups = {
                ObsidianTodo = { bold = true, fg = "#f78c6c" },
                ObsidianDone = { bold = true, fg = "#89ddff" },
                ObsidianRightArrow = { bold = true, fg = "#f78c6c" },
                ObsidianTilde = { bold = true, fg = "#ff5370" },
                ObsidianBullet = { bold = true, fg = "#89ddff" },
                ObsidianRefText = { underline = true, fg = "#c792ea" },
                ObsidianExtLinkIcon = { fg = "#c792ea" },
                ObsidianTag = { italic = true, fg = "#89ddff" },
                ObsidianBlockID = { italic = true, fg = "#89ddff" },
                ObsidianHighlightText = { bg = "#75662e" },
            },
        },

        attachments = {
            img_folder = "assets/imgs",
            ---@param client obsidian.Client
            ---@param path obsidian.Path the absolute path to the image file
            ---@return string
            img_text_func = function(client, path)
                path = client:vault_relative_path(path) or path
                return string.format("![%s](%s)", path.name, path)
            end,
        },
    },
}
