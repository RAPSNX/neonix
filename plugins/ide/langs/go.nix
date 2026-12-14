{
  pkgs,
  config,
  lib,
  ...
}:
let
  goDeepVersion = "0.0.17";
  goDeepSrc = pkgs.fetchFromGitHub {
    owner = "RAPSNX";
    repo = "go-deep.nvim";
    rev = "fd23001cfa42fa1b90532ccb8a7de90e35ea8f3e";
    hash = "sha256-Mr0KNsMxnKbzt5mS7sgp1RKGAsbXKXR0ETvbG6aFRbI=";
  };
  goDeepBackend = pkgs.buildGoModule {
    pname = "go-deep";
    version = goDeepVersion;
    src = goDeepSrc;
    modRoot = "go";
    subPackages = [ "." ];
    vendorHash = null;
  };
in
{
  extraPackages = with pkgs; [
    go
    gopls
    delve
    golangci-lint
  ];

  extraPlugins = [
    (pkgs.vimUtils.buildVimPlugin {
      pname = "go-deep.nvim";
      version = goDeepVersion;
      src = goDeepSrc;

      postPatch = ''
        # A project can select a newer Go toolchain. The Nix store backend is immutable.
        substituteInPlace lua/go_deep/backend.lua \
          --replace-fail 'return not read_build_version(M.built_version_file) or backend_parser_is_stale()' \
                         'return not read_build_version(M.built_version_file)'
      '';

      postInstall = ''
        install -Dm755 ${goDeepBackend}/bin/go "$out/bin/go-deep"
        printf 'v%s\n' ${goDeepVersion} > "$out/bin/go-deep.version"
      '';
    })
  ];

  plugins = {
    blink-cmp.settings.sources = {
      per_filetype.go.__raw = ''{ "go_deep", inherit_defaults = true }'';
      providers.go_deep = {
        name = "Go deep";
        module = "go_deep.blink";
        async = true;
      };
    };

    lint = {
      enable = true;
      lintersByFt.go = [ "golangcilint" ];
    };

    lsp.servers.gopls = {
      enable = true;

      onAttach.function = ''
        local function code_action(pattern)
          return function()
            vim.lsp.buf.code_action({
              context = { only = { "refactor.rewrite" } },
              filter = function(action)
                local title = (action.title or ""):lower()
                if type(pattern) == "table" then
                  for _, p in ipairs(pattern) do
                    if title:find(p, 1, true) then
                      return true
                    end
                  end
                  return false
                end
                return title:find(pattern, 1, true) ~= nil
              end,
              apply = true,
            })
          end
        end

        local function map(key, pattern, desc)
          vim.keymap.set("n", key, code_action(pattern), { buffer = bufnr, desc = desc })
        end

        map("<leader>rf", "fill", "Fill struct or switch")
        map("<leader>rs", "split", "Split lines")
        map("<leader>rj", "join", "Join lines")
        map("<leader>ri", "invert", "Invert if condition")
        map("<leader>rq", { "quote", "raw string", "string literal" }, "Toggle quote style")
      '';

      extraOptions.settings.gopls = {
        diagnosticsDelay = "500ms";
      };
    };

    dap-go = {
      enable = true;

      settings = {
        delve = {
          port = "38697";
          path = "dlv";
        };

        dapConfigurations = [
          {
            type = "go";
            name = "Attach remote";
            mode = "remote";
            request = "attach";
          }
        ];
      };
    };

    conform-nvim = {
      settings = {
        formatters_by_ft = {
          go = [ "goimports" ];
        };

        formatters = {
          goimports = {
            command = lib.getExe' pkgs.gotools "goimports";
          };
        };
      };
    };
  };
  plugins.treesitter = {
    grammarPackages = with config.plugins.treesitter.package.builtGrammars; [ go ];
  };

  keymaps = [
    {
      action = ''<cmd>lua require("lint").try_lint()<CR>'';
      key = "<leader>ll";
      options = {
        desc = "Lint buffer";
      };
      mode = [ "n" ];
    }
  ];
}
