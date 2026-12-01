return {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
        "williamboman/mason.nvim",
        "williamboman/mason-lspconfig.nvim",

        { "antosha417/nvim-lsp-file-operations", config = true },
        { "folke/neodev.nvim",                   opts = {} },
    },
    config = function()
        local mason_lspconfig = require("mason-lspconfig")

        local capabilities = require('blink.cmp').get_lsp_capabilities()

        local signs = {
            [vim.diagnostic.severity.ERROR] = { text = " ", numhl = "DiagnosticSignError", linehl = "" },
            [vim.diagnostic.severity.WARN]  = { text = " ", numhl = "DiagnosticSignWarn", linehl = "" },
            [vim.diagnostic.severity.HINT]  = { text = "󰠠 ", numhl = "DiagnosticSignHint", linehl = "" },
            [vim.diagnostic.severity.INFO]  = { text = " ", numhl = "DiagnosticSignInfo", linehl = "" },
        }

        vim.diagnostic.config({
            signs         = signs,
            virtual_text  = true,
            underline     = true,
            severity_sort = true,
        })

        vim.lsp.config("*", { capabilities = capabilities })

        local servers = {
            svelte = {
                on_attach = function(client, _)
                    vim.api.nvim_create_autocmd("BufWritePost", {
                        pattern = { "*.js", "*.ts" },
                        callback = function(ctx)
                            client.notify("$/onDidChangeTsOrJsFile", { uri = ctx.match })
                        end,
                    })
                end,
            },

            graphql = {
                filetypes = { "graphql", "gql", "svelte", "typescriptreact", "javascriptreact" },
            },

            emmet_ls = {
                filetypes = {
                    "html", "typescriptreact", "javascriptreact",
                    "css", "sass", "scss", "less", "svelte",
                },
            },

            lua_ls = {
                settings = {
                    Lua = {
                        runtime = {
                            version = "LuaJIT",
                        },
                        diagnostics = {
                            globals = { "vim" },
                        },
                        workspace = {
                            library = vim.api.nvim_get_runtime_file("", true),
                            checkThirdParty = false,
                        },
                        completion = {
                            callSnippet = "Replace",
                        },
                    },
                },
            },

            tailwindcss = {
                settings = {
                    tailwindCSS = {
                        lint = {
                            cssConflict = "warning",
                            invalidApply = "error",
                            invalidConfigPath = "error",
                            invalidScreen = "error",
                            invalidTailwindDirective = "error",
                            invalidVariant = "error",
                            recommendedVariantOrder = "warning",
                        },
                    },
                },
            },

            eslint = {
                root_markers = { "eslint.config.js", ".eslintrc.js", ".eslintrc.json", ".eslintrc" },
                on_attach = function(_, bufnr)
                    vim.api.nvim_create_autocmd("BufWritePre", {
                        buffer = bufnr,
                        command = "EslintFixAll",
                    })
                end,
            },

            gopls = {
                cmd = { "gopls" },
                filetypes = { "go", "gomod", "go.mod", "gowork", "gotmpl" },
                root_markers = { "go.mod", ".git", "go.work" },
                settings = {
                    gopls = {
                        completeUnimported = true,
                        usePlaceholders = true,
                        analyses = { unusedparams = true },
                        staticcheck = true,
                    },
                },
            },

            yamlls = {
                settings = {
                    yaml = {
                        schemaStore = { enable = true },
                        schemas = {
                            kubernetes = {
                                "/*.yaml", "/*.yml",
                                "kustomization.yaml", "kustomization.yml", "kustomization",
                                "manifests/*.yaml",
                            },
                        },
                        keyOrdering = false,
                    },
                },
            },

            terraformls = {
                filetypes = { "terraform", "tf" },
                root_markers = { ".git", ".terraform", "terraform.tf", "main.tf", "data.tf" },
            },

            astro = {
                root_markers = { "astro.config.*", "package.json", ".git" },
            },

            markdown_oxide = {
                capabilities = {
                    workspace = {
                        didChangeWatchedFiles = { dynamicRegistration = true },
                    },
                },
                root_markers = { ".obsidian", ".moxide.toml", ".git" },
            },

            harper_ls = {
                filetypes = { "markdown" },
                root_markers = { ".obsidian", ".moxide.toml", ".git" },
                settings = {
                    ["harper-ls"] = {
                        linters = {
                            linking_verbs = false,
                        },
                        ignore_link_title = true,
                    },
                },
            },

            azure_pipelines_ls = {
                cmd = { "azure-pipelines-language-server", "--stdio" },
                filetypes = { "azure-pipelines", "azure-pipelines.yml", "pipelines", "yaml", "yml" },
                root_markers = { ".git", ".azure-pipelines", "azure-pipelines.yml" },
                settings = {
                    yaml = {
                        schemas = {
                            ["https://raw.githubusercontent.com/microsoft/azure-pipelines-vscode/master/service-schema.json"] = {
                                "/azure-pipeline*.y*l",
                                "/*.azure*",
                                "Azure-Pipelines/**/*.y*l",
                                "Pipelines/*.y*l",
                                "YAML/*.y*l",
                            },
                        },
                    },
                },
            },
        }

        for name, config in pairs(servers) do
            vim.lsp.config(name, config)
        end

        vim.api.nvim_create_autocmd({ "BufWritePre" }, {
            pattern = { "*.tf", "*.tfvars" },
            callback = function() vim.lsp.buf.format() end,
        })

        mason_lspconfig.setup({
            ensure_installed = {
                "svelte",
                "graphql",
                "emmet_ls",
                "lua_ls",
                "tailwindcss",
                "eslint",
                "gopls",
                "yamlls",
                "csharp_ls",
                "golangci_lint_ls",
                "jedi_language_server",
                "terraformls",
                "powershell_es",
                "pylsp",
                "pyright",
                "dockerls",
                "html",
                "astro",
                "markdown_oxide",
                "harper_ls",
            },
            automatic_enable = true,
        })
    end,
}
