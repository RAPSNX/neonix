{
  autoGroups = {
    highlight_yank.clear = true;
    tool_windows.clear = true;
  };
  autoCmd = [
    {
      event = [ "TextYankPost" ];
      group = "highlight_yank";
      desc = "Highlight yanked content";
      callback = {
        __raw = "function() vim.hl.on_yank() end";
      };
    }
    {
      event = [ "FileType" ];
      group = "tool_windows";
      pattern = [
        "help"
        "qf"
        "dap-float"
      ];
      desc = "Configure generic tool windows";
      callback = {
        __raw = ''
          function(event)
            vim.bo[event.buf].buflisted = false
            vim.keymap.set("n", "q", "<cmd>close<cr>", {
              buffer = event.buf,
              silent = true,
              desc = "Close window",
            })
          end
        '';
      };
    }
  ];
}
