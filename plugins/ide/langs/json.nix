{
  pkgs,
  lib,
  ...
}:
{
  plugins = {
    conform-nvim = {
      settings = {
        formatters_by_ft = {
          json = [ "prettier" ];
          jsonc = [ "prettier" ];
        };
        formatters = {
          prettier = {
            command = lib.getExe pkgs.prettier;
          };
        };
      };
    };
    lsp.servers.jsonls = {
      enable = true;
    };
  };
}
