return {
  dir = vim.fn.stdpath("config") .. "/lua/zb",
  name = "zb",
  cmd = { "ZbStart", "ZbSend", "ZbSteer", "ZbStop", "ZbShow", "ZbThreads", "ZbProviders" },
  keys = {
    { "<leader>Tn", "<cmd>ZbStart<cr>", desc = "zb: start thread" },
    { "<leader>Tn", ":ZbStart<cr>", mode = "x", desc = "zb: start thread with selection" },
    { "<leader>TN", "<cmd>ZbStart!<cr>", desc = "zb: start thread in new worktree" },
    { "<leader>Ts", "<cmd>ZbSend<cr>", desc = "zb: send to last thread" },
    { "<leader>Ts", ":ZbSend<cr>", mode = "x", desc = "zb: send selection to last thread" },
    { "<leader>TS", "<cmd>ZbSend!<cr>", desc = "zb: send to picked thread" },
    { "<leader>Te", "<cmd>ZbSteer<cr>", desc = "zb: steer last thread" },
    { "<leader>Te", ":ZbSteer<cr>", mode = "x", desc = "zb: steer last thread with selection" },
    { "<leader>TE", "<cmd>ZbSteer!<cr>", desc = "zb: steer picked thread" },
    { "<leader>Tx", "<cmd>ZbStop<cr>", desc = "zb: stop last thread" },
    { "<leader>TX", "<cmd>ZbStop!<cr>", desc = "zb: stop picked thread" },
    { "<leader>To", "<cmd>ZbShow<cr>", desc = "zb: show last thread" },
    { "<leader>TO", "<cmd>ZbShow!<cr>", desc = "zb: show picked thread" },
    { "<leader>Tt", "<cmd>ZbThreads<cr>", desc = "zb: threads (this project)" },
    { "<leader>TT", "<cmd>ZbThreads!<cr>", desc = "zb: threads (pick project)" },
    { "<leader>Tp", "<cmd>ZbProviders<cr>", desc = "zb: project providers" },
  },
  opts = {},
  config = function(_, opts)
    require("zb").setup(opts)
  end,
}
