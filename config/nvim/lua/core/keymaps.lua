vim.g.mapleader = ";"
local keymap = vim.keymap -- for conciseness local opts = { noremap = true, silent = true }
---------------------
-- General Keymaps
---------------------
vim.cmd("command! Wq wq!")
keymap.set("n", "<leader>qa", ":wa<CR>:qa<CR>", { desc = "Save all buffers and quit" })
-- indentation carry
keymap.set("v", "<leader>[", "<gv", { desc = "indent selection left" })
keymap.set("v", "<leader>]", ">gv", { desc = "indent selection right" })

-- use jk to exit insert mode
keymap.set("i", "jk", "<ESC>", { desc = "exit insert mode with jk" })
keymap.set("n", "<leader>q", ":q!<CR>", { desc = "quit" })

-- clear search highlights
keymap.set("n", "<space>", ":nohl<CR>", { desc = "Clear search highlights" })

-- window management

keymap.set("n", "<leader>\\", "<C-w>v", { desc = "split virtically" })
keymap.set("n", "<leader>-", "<C-w>s", { desc = "split horizontally" })
keymap.set("n", "<leader>=", "<C-w>=", { desc = "make split windows equal width & height" })
keymap.set("n", "<leader>w", ":close<CR>", { desc = "close current buffer or tab" })
keymap.set("n", "<C-h>", "<cmd>TmuxNavigateLeft<CR>", { desc = "Tmux navigate left" })
keymap.set("n", "<C-j>", "<cmd>TmuxNavigateDown<CR>", { desc = "Tmux navigate down" })
keymap.set("n", "<C-k>", "<cmd>TmuxNavigateUp<CR>", { desc = "Tmux navigate up" })
keymap.set("n", "<C-l>", "<cmd>TmuxNavigateRight<CR>", { desc = "Tmux navigate right" })
keymap.set("n", "<C-\\>", "<cmd>TmuxNavigatePrevious<CR>", { desc = "Tmux navigate previous" })

keymap.set("n", ",,", ":w<CR>", { desc = "Save file" })
keymap.set("n", "<leader>cf", ":lua vim.lsp.buf.format()<CR>", { desc = "Format file" })
keymap.set("n", "<leader>s", ":so<CR>", { desc = "Source file" })
keymap.set("n", "<leader>yf", ':let @+=expand("<cfile>:p")<CR>', { desc = "Yank file path under cursor" })

keymap.set("n", "bn", "<cmd>bn<CR>", { desc = "Go to next buffer" })
keymap.set("n", "bp", "<cmd>bp<CR>", { desc = "Go to previous buffer" })
----------------------
-- Plugin Keybinds
----------------------

-- gopher
-- json tags
keymap.set("n", "<leader>gtj", ":GoTagAdd json<CR>", { desc = "gopher generate json tags" })
-- yaml tags
keymap.set("n", "<leader>gty", ":GoTagAdd yaml<CR>", { desc = "gopher generate json tags" })
-- gopher tests and iferr
keymap.set("n", "<leader>gt", ":GoTestsAll<CR>") -- generate tests for current file
keymap.set("n", "<leader>gi", ":GoIfErr<CR>") -- generate if err check for current file
keymap.set("n", "<leader>ee", "<cmd>GoIfErr<cr>", { silent = true, noremap = true })

keymap.set("n", "<leader>gc", "<cmd>Telescope git_commits<cr>", { desc = "Telescope git commit search" })
keymap.set("n", "<leader>gfc", "<cmd>Telescope git_bcommits<cr>", { desc = "Telescope show current commits from file" })
keymap.set("n", "<leader>gb", "<cmd>Telescope git_branches<cr>", { desc = "Telescope show branches" })
keymap.set("n", "<leader>gs", "<cmd>Telescope git_status<cr>", { desc = "Telescope show git status" })

-- restart lsp server
keymap.set("n", "<leader>rs", ":LspRestart<CR>") -- mapping to restart lsp if necessary

-- Markdown key mapping
keymap.set("n", "<leader>mp", ":MarkdownPreview<CR>")
keymap.set("n", "<leader>mps", ":MarkdownPreviewStop<CR>")

keymap.set("n", "<leader>u", ":UndotreeToggle<CR>", { desc = "Toggle Undotree" })

keymap.set("n", "<leader>gd", function()
    require("gitsigns").diffthis()
end, { desc = "Git diff this" })
keymap.set("n", "<leader>gD", function()
    require("gitsigns").diffthis("~")
end, { desc = "Git diff this ~" })

keymap.set("n", "<leader>go", function()
    require("mini.diff").toggle_overlay()
end, { desc = "Toggle git overlay (mini.diff)" })
keymap.set("n", "<leader>gp", ":Gitsigns preview_hunk<CR>", {})
keymap.set("n", "<leader>gB", ":Gitsigns toggle_current_line_blame<CR>", { desc = "Toggle git blame" })

keymap.set("n", "<leader>bp", "<Cmd>BufferLineTogglePin<CR>", { desc = "Toggle Pin" })
keymap.set("n", "<leader>bP", "<Cmd>BufferLineGroupClose ungrouped<CR>", { desc = "Delete Non-Pinned Buffers" })
keymap.set("n", "<leader>br", "<Cmd>BufferLineCloseRight<CR>", { desc = "Delete Buffers to the Right" })
keymap.set("n", "<leader>bl", "<Cmd>BufferLineCloseLeft<CR>", { desc = "Delete Buffers to the Left" })
keymap.set("n", "<S-h>", "<cmd>BufferLineCyclePrev<cr>", { desc = "Prev Buffer" })
keymap.set("n", "<S-l>", "<cmd>BufferLineCycleNext<cr>", { desc = "Next Buffer" })
keymap.set("n", "[b", "<cmd>BufferLineCyclePrev<cr>", { desc = "Prev Buffer" })
keymap.set("n", "]b", "<cmd>BufferLineCycleNext<cr>", { desc = "Next Buffer" })
keymap.set("n", "[B", "<cmd>BufferLineMovePrev<cr>", { desc = "Move buffer prev" })
keymap.set("n", "]B", "<cmd>BufferLineMoveNext<cr>", { desc = "Move buffer next" })

vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("UserLspConfig", {}),
    callback = function(ev)
        local opts = { buffer = ev.buf, silent = true }

        opts.desc = "Go to declaration"
        keymap.set("n", "gD", vim.lsp.buf.declaration, opts)

        opts.desc = "Show buffer diagnostics"
        keymap.set("n", "<leader>D", "<cmd>Telescope diagnostics bufnr=0<CR>", opts)

        opts.desc = "Show line diagnostics"
        keymap.set("n", "<leader>d", vim.diagnostic.open_float, opts) -- show diagnostics for line

        opts.desc = "Restart LSP"
        keymap.set("n", "<leader>rs", ":LspRestart<CR>", opts)
    end,
})
