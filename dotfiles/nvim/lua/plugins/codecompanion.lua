return {
  {
    "olimorris/codecompanion.nvim",
    version = "*",

    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-treesitter/nvim-treesitter",
    },

    opts = {
      adapters = {
        http = {
          copilot = function()
            return require("codecompanion.adapters").extend("copilot", {
              schema = {
                temperature = {
                  enabled = function()
                    return false
                  end,
                },
              },
            })
          end,
        },
      },

      interactions = {
        chat = {
          adapter = {
            name = "copilot",
            model = "claude-fable-5.2",
          },

          opts = {
            system_prompt = function(ctx)
              return ctx.default_system_prompt
                .. [[
Follow repository conventions.
Prioritize correctness, simplicity, and maintainability.
Apply KISS, YAGNI, and DRY pragmatically.
Prefer explicit contracts and predictable behaviour.
Understand existing decisions before changing them.
Address root causes, not symptoms.
Avoid speculative abstractions and unrelated changes.
Verify assumptions against source code.
Verify changes with relevant tests.
Use ASD-STE100-inspired technical English.
Apply BLUF to explanations.
Distinguish facts, assumptions, and recommendations.
]]
            end,
          },

          sessions = {
            enabled = true,
            autosave = true,
            continuous_save = true,
          },

          tools = {
            opts = {
              default_tools = { "agent", "web_search", "fetch_webpage" },
            },

            groups = {
              agent = {
                opts = {
                  ignore_system_prompt = false,
                },
              },
            },

            read_file = {
              opts = {
                require_approval_before = false,
              },
            },

            grep_search = {
              opts = {
                require_approval_before = false,
              },
            },
          },
        },
      },

      rules = {
        default = {
          description = "Repository instructions",
          files = {
            { path = "AGENTS.md", parser = "claude" },
          },
        },

        opts = {
          chat = {
            enabled = true,
            autoload = "default",
          },

          inline = {
            autoload = "default",
          },
        },
      },
    },

    keys = {
      { "<leader>aa", "<cmd>CodeCompanionActions<CR>", mode = { "n", "v" }, desc = "CodeCompanion Actions" },
      { "<leader>ac", "<cmd>CodeCompanionChat Toggle<CR>", mode = { "n", "v" }, desc = "CodeCompanion Chat Toggle" },
      { "<leader>ai", "<cmd>CodeCompanion<CR>", mode = { "n", "v" }, desc = "CodeCompanion Inline" },
      { "<leader>am", "<cmd>CodeCompanionCmd<CR>", mode = "n", desc = "CodeCompanion Cmd" },
      { "<leader>av", "<cmd>CodeCompanionChat Add<CR>", mode = "v", desc = "CodeCompanion Add to Chat" },
      { "<leader>ae", ":'<,'>CodeCompanion /explain<CR>", mode = "v", desc = "Explain selection" },
      { "<leader>af", ":'<,'>CodeCompanion /fix<CR>", mode = "v", desc = "Fix selection" },
      { "<leader>at", ":'<,'>CodeCompanion Write unit tests for this code<CR>", mode = "v", desc = "Generate tests" },
      {
        "<leader>as",
        function()
          require("codecompanion").sessions()
        end,
        desc = "CodeCompanion Saved Sessions",
      },
    },
  },
}
