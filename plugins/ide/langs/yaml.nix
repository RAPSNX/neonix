{
  pkgs,
  config,
  lib,
  ...
}:
{
  extraPackages = with pkgs; [
    helm-ls
    yaml-language-server
  ];

  plugins = {
    lsp.servers = {
      yamlls = {
        enable = true;
        extraOptions.settings = {
          yaml = {
            schemas = {
              kubernetes = "*.k8s.yaml";
              "http://json.schemastore.org/kustomization" = "kustomization.yaml";
              "http://json.schemastore.org/chart" = "Chart.yaml";
            };
            validate = true;
          };
        };
      };

      helm_ls = {
        enable = true;
        extraOptions.settings = {
          "helm-ls" = {
            yamlls = {
              enabled = false;
            };
          };
        };
      };
    };

    conform-nvim = {
      settings = {
        formatters_by_ft = {
          yaml = [ "yamlfmt" ];
        };
        formatters = {
          yamlfmt = {
            command = lib.getExe pkgs.yamlfmt;
          };
        };
      };
    };
  };

  plugins.treesitter = {
    grammarPackages = lib.attrValues {
      inherit (config.plugins.treesitter.package.builtGrammars) yaml helm gotmpl;
    };
  };

  extraConfigLua = ''
    local helm_roots = {
      Values = true, Release = true, Chart = true, Files = true, Capabilities = true,
    }
    local helm_commands = { template = true, include = true, define = true }
    local helm_control = { ["if"] = true, range = true, with = true }

    vim.filetype.add({
      extension = {
        gotmpl = "gotmpl",
        helm = "helm",
      },
      pattern = {
        [".*/templates/.*%.ya?ml"] = "helm",
        [".*/templates/.*%.tpl"] = "helm",
        [".*%.ya?ml%.gotmpl"] = "helm",
        ["helmfile.*%.ya?ml"] = "helm",
        [".*%.ya?ml"] = function(path, bufnr)
          -- Fast in-memory check (only runs once upon opening a file)
          if bufnr and bufnr > 0 then
            local lines = vim.api.nvim_buf_get_lines(bufnr, 0, 100, false)
            for action in table.concat(lines, "\n"):gmatch("{{%-?%s*(.-)}}") do
              local command = action:match("^(%a+)%s")
              if helm_roots[action:match("^%.([%w_]+)")] or helm_commands[command] then
                return "helm"
              end
              if helm_control[command] then
                -- Control expressions can contain function calls or variable
                -- assignments before the first Helm value.
                for root in action:gmatch("[%s(]%.([%w_]+)") do
                  if helm_roots[root] then
                    return "helm"
                  end
                end
              end
            end
          end
          return "yaml"
        end,
      },
    })
  '';
}
