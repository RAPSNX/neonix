{
  lib,
  self ? { },
  ...
}:
let
  # A ref names a branch or tag. Pure flake evaluation usually exposes only
  # the revision, which is the abbreviated commit hash.
  ref = self.ref or self.sourceInfo.ref or (builtins.getEnv "NEONIX_BUILD_REF");
  rev = self.shortRev or self.dirtyShortRev or "";
  version = lib.concatStringsSep ":" (
    lib.filter (part: part != "") [
      ref
      rev
    ]
  );
  versionLabel = lib.optionalString (version != "") " (${version})";
in
{
  plugins.mini = {
    enable = true;
    modules = {
      starter = {
        header = lib.concatLines [
          "███╗   ██╗███████╗ ██████╗ ███╗   ██╗██╗██╗  ██╗"
          "████╗  ██║██╔════╝██╔═══██╗████╗  ██║██║╚██╗██╔╝"
          "██╔██╗ ██║█████╗  ██║   ██║██╔██╗ ██║██║ ╚███╔╝ "
          "██║╚██╗██║██╔══╝  ██║   ██║██║╚██╗██║██║ ██╔██╗ "
          "██║ ╚████║███████╗╚██████╔╝██║ ╚████║██║██╔╝ ██╗"
          "╚═╝  ╚═══╝╚══════╝ ╚═════╝ ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝"
        ];
        items = [
          {
            name = "Find File";
            action = "lua if _G.Snacks then Snacks.picker.files() else require('mini.files').open() end";
            section = "";
          }
          {
            name = "Recent File";
            action = "lua if _G.Snacks then Snacks.picker.recent() else vim.cmd('browse oldfiles') end";
            section = "";
          }
          {
            name = "Quit";
            action = "qa";
            section = "";
          }
        ];
        footer = "I use nix btw.${versionLabel} -- RAPSN";
      };

      files = { }; # mini file explorer
      icons = { }; # icon provider
      comment = { }; # toggle comments
    };
    mockDevIcons = true;
  };

  keymaps = [
    # explorer
    {
      action = "<cmd>lua MiniFiles.open()<cr>";
      key = "<leader>e";
      options = {
        desc = "Open File Tree";
      };
      mode = [ "n" ];
    }
  ];
}
