{ pkgs, inputs, ... }:
{
  extraPlugins = [
    pkgs.vimPlugins.neotest-go
    pkgs.vimPlugins.plenary-nvim
    pkgs.vimPlugins.nvim-nio
    (pkgs.vimUtils.buildVimPlugin {
      pname = "neotest-ginkgo";
      version = inputs.neotest-ginkgo.shortRev or "unstable";
      src = inputs.neotest-ginkgo;
      dependencies = with pkgs.vimPlugins; [
        neotest
        plenary-nvim
        nvim-nio
      ];
    })
  ];

  extraPackages = [ pkgs.ginkgo ];

  plugins.neotest = {
    enable = true;
    callSetup = false;
    lazyLoad.settings = {
      keys = [
        {
          __unkeyed-1 = "<leader>tt";
          __unkeyed-2 = ''<cmd>lua require("neotest").run.run()<CR>'';
          desc = "Run nearest test";
        }
        {
          __unkeyed-1 = "<leader>tf";
          __unkeyed-2 = ''<cmd>lua require("neotest").run.run(vim.fn.expand("%"))<CR>'';
          desc = "Run current file's tests";
        }
        {
          __unkeyed-1 = "<leader>td";
          __unkeyed-2 = ''<cmd>lua require("neotest").run.run(vim.fn.getcwd())<CR>'';
          desc = "Run whole test suite";
        }
        {
          __unkeyed-1 = "<leader>tD";
          __unkeyed-2 = ''<cmd>lua require("neotest").run.run({ strategy = "dap" })<CR>'';
          desc = "Debug nearest test";
        }
        {
          __unkeyed-1 = "<leader>ts";
          __unkeyed-2 = ''<cmd>lua require("neotest").summary.toggle()<CR>'';
          desc = "Toggle test summary";
        }
        {
          __unkeyed-1 = "<leader>to";
          __unkeyed-2 = ''<cmd>lua require("neotest").output.open({ enter = true })<CR>'';
          desc = "Show test output";
        }
      ];

      after.__raw = ''
        function()
          local neotest = require("neotest")

          -- Upstream hands Ginkgo's CLI-only --ginkgo.output-dir to the test
          -- binary Delve launches, which rejects it ("flag provided but not
          -- defined") and kills every debug session. Rewrite the pair into one
          -- absolute --ginkgo.json-report. neotest-ginkgo looks `build` up on
          -- the module at call time, so overriding it here takes effect.
          local ginkgo_dap = require("neotest-ginkgo.dap")
          local upstream_build = ginkgo_dap.build
          ginkgo_dap.build = function(context)
            local strategy = upstream_build(context)
            local rewritten, i = {}, 1
            while i <= #strategy.args do
              local arg = strategy.args[i]
              if arg == "--ginkgo.output-dir" then
                i = i + 2
              elseif arg == "--ginkgo.json-report" then
                table.insert(rewritten, arg)
                table.insert(rewritten, context.report_output_path)
                i = i + 2
              else
                table.insert(rewritten, arg)
                i = i + 1
              end
            end
            strategy.args = rewritten
            return strategy
          end

          local go = require("neotest-go")
          -- `dap = {}` drops upstream's --ginkgo.v default via its public API.
          local ginkgo = require("neotest-ginkgo").setup({ dap = {} })

          -- Use disjoint file predicates so Neotest can discover both kinds of
          -- test in any module, including buffers open before lazy loading.
          local imports = vim.treesitter.query.parse("go", [[
            (import_spec path: [(interpreted_string_literal) (raw_string_literal)] @path)
          ]])
          local ginkgo_is_test_file = ginkgo.is_test_file
          ginkgo.is_test_file = function(path)
            if not ginkgo_is_test_file(path) then
              return false
            end

            local fd = vim.uv.fs_open(path, "r", 438)
            if not fd then
              return false
            end
            local stat = vim.uv.fs_fstat(fd)
            local content = stat and vim.uv.fs_read(fd, stat.size, 0)
            vim.uv.fs_close(fd)
            if not content or not content:find("github.com/onsi/ginkgo", 1, true) then
              return false
            end

            local tree = vim.treesitter.get_string_parser(content, "go"):parse()[1]
            for _, node in imports:iter_captures(tree:root(), content) do
              local import = vim.treesitter.get_node_text(node, content):sub(2, -2)
              if import == "github.com/onsi/ginkgo" or import == "github.com/onsi/ginkgo/v2" then
                return true
              end
            end
            return false
          end

          local go_is_test_file = go.is_test_file
          go.is_test_file = function(path)
            return go_is_test_file(path) and not ginkgo.is_test_file(path)
          end

          neotest.setup({
            output = {
              open_on_run = true,
            },
            adapters = { go, ginkgo },
            consumers = {
              open_go_projects = function(client)
                local nio = require("nio")
                client.listeners.started = function()
                  -- Neotest initially scans the working directory. Resolve
                  -- other open tests after the first lookup has returned.
                  nio.scheduler()
                  for _, buf in ipairs(nio.api.nvim_list_bufs()) do
                    if nio.api.nvim_buf_is_loaded(buf) then
                      local path = nio.api.nvim_buf_get_name(buf)
                      if vim.endswith(path, "_test.go") then
                        client:get_position(path)
                      end
                    end
                  end
                end
              end,
            },
          })

          -- These filetypes do not exist until Neotest is loaded, so their
          -- buffer-local mappings can stay inside this lazy-load callback.
          vim.api.nvim_create_autocmd("FileType", {
            pattern = {
              "neotest-output",
              "neotest-output-panel",
              "neotest-summary",
            },
            callback = function(event)
              vim.bo[event.buf].buflisted = false
              vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = event.buf, silent = true, desc = "Close window" })
              if event.match == "neotest-summary" then
                vim.wo.wrap = false
              end
            end,
          })
        end
      '';
    };
  };
}
