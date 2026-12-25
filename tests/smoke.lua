local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":h:h")

local function edit(path)
  vim.cmd.edit(vim.fs.joinpath(root, path))
end

local function assert_module_missing(name)
  local ok = pcall(require, name)
  assert(not ok, name .. " should not be installed")
end

local function assert_map(lhs, needle)
  local map = vim.fn.maparg(lhs, "n", false, true)
  assert(map and map.rhs and map.rhs:find(needle, 1, true), "unexpected mapping for " .. lhs)
end

-- language.add never raises for an absent parser, it returns nil -- so the
-- return value is the signal, not pcall's ok flag.
local function assert_parser(lang)
  assert(vim.treesitter.language.add(lang), "missing treesitter parser: " .. lang)
end

-- Removed plugins must not remain in the runtime path or Lua module graph.
for _, path in ipairs(vim.api.nvim_list_runtime_paths()) do
  for _, removed in ipairs({
    "LuaSnip",
    "headlines.nvim",
    "indent-o-matic",
    "noice.nvim",
    "nui.nvim",
    "nvim-colorizer",
    "nvim-navic",
    "nvim-spectre",
    "nvim-web-devicons",
    "telescope-fzf-native",
    "telescope-media-files",
    "telescope.nvim",
    "vim-helm",
    "vim-illuminate",
    "vim-nix",
    "dressing.nvim",
  }) do
    assert(not path:find(removed, 1, true), removed .. " remains in runtime path: " .. path)
  end
end
for _, module in ipairs({
  "colorizer",
  "dressing",
  "headlines",
  "illuminate",
  "luasnip",
  "nvim-navic",
  "spectre",
  "telescope",
}) do
  assert_module_missing(module)
end

-- Blink uses Neovim's native snippet engine while retaining friendly-snippets.
local blink_config = require("blink.cmp.config")
assert(blink_config.snippets.preset == "default")
local friendly_snippets = false
for _, path in ipairs(vim.api.nvim_list_runtime_paths()) do
  friendly_snippets = friendly_snippets or path:find("friendly-snippets", 1, true) ~= nil
end
assert(friendly_snippets, "friendly-snippets is not available to Blink")
local snippet_buf = vim.api.nvim_create_buf(true, false)
vim.api.nvim_set_current_buf(snippet_buf)
vim.snippet.expand("${1:hello} ${2:world}")
assert(vim.snippet.active({ direction = 1 }))
vim.snippet.jump(1)
assert(vim.snippet.active({ direction = -1 }))
vim.api.nvim_buf_delete(snippet_buf, { force = true })

-- Snacks replaces Telescope, Dressing, Illuminate, and media previews.
assert(type(Snacks.picker.files) == "function")
assert(Snacks.config.get("picker").enabled)
assert(Snacks.config.get("picker").ui_select)
assert(Snacks.config.get("picker").sources.files.hidden)
assert(Snacks.config.get("picker").sources.files.follow)
assert(Snacks.config.get("picker").sources.grep.follow)
assert(Snacks.config.get("input").enabled)
assert(Snacks.config.get("words").enabled)
assert(Snacks.config.get("image").enabled)
-- External tools the pickers, grug-far and lazygit shell out to. Asserting the
-- binaries, not just the mappings, is what catches a dropped extraPackages entry.
for _, exe in ipairs({ "magick", "rg", "fd", "lazygit" }) do
  assert(vim.fn.executable(exe) == 1, exe .. " is not on PATH")
end
for lhs, picker in pairs({
  ["<leader>ff"] = "Snacks.picker.files",
  ["<leader>fz"] = "Snacks.picker.lines",
  ["<leader>fr"] = "Snacks.picker.resume",
  ["<leader>f?"] = "Snacks.picker.recent",
  ["<leader>fg"] = "Snacks.picker.grep",
  ["<leader>fw"] = "Snacks.picker.grep_word",
  ["<leader><space>"] = "Snacks.picker.buffers",
  ["<leader>fc"] = "Snacks.picker.command_history",
}) do
  assert_map(lhs, picker)
end

-- mini.icons provides the compatibility API expected by remaining plugins.
assert(_G.MiniIcons and type(MiniIcons.get) == "function")
local devicons = require("nvim-web-devicons")
local icon = devicons.get_icon("init.lua", "lua")
assert(type(icon) == "string" and icon ~= "")

-- Color highlighting creates an extmark for a CSS color literal.
local colors = require("nvim-highlight-colors")
local color_buf = vim.api.nvim_create_buf(true, false)
vim.api.nvim_set_current_buf(color_buf)
vim.api.nvim_buf_set_lines(color_buf, 0, -1, false, { ".smoke { color: #89b4fa; }" })
colors.turnOn()
local color_ns = vim.api.nvim_get_namespaces()["nvim-highlight-colors"]
assert(color_ns and #vim.api.nvim_buf_get_extmarks(color_buf, color_ns, 0, -1, {}) > 0)
vim.api.nvim_buf_delete(color_buf, { force = true })

-- Markdown rendering and Dropbar breadcrumbs are configured and active.
edit("tests/markdown.md")
assert(vim.bo.filetype == "markdown")
assert(pcall(require, "render-markdown"))
assert(vim.fn.exists(":RenderMarkdown") == 2)
-- Loading is not rendering: without the markdown/markdown_inline parsers the
-- plugin loads, registers its command and draws nothing.
assert_parser("markdown")
assert_parser("markdown_inline")
vim.cmd("RenderMarkdown enable")
vim.wait(500)
local markdown_ns = vim.api.nvim_get_namespaces()["render-markdown.nvim"]
assert(markdown_ns and #vim.api.nvim_buf_get_extmarks(0, markdown_ns, 0, -1, {}) > 0,
  "render-markdown produced no extmarks")
assert(pcall(require, "dropbar.api"))
assert(vim.o.winbar:find("dropbar", 1, true))
assert_map("<leader>;", "dropbar.api")

-- Guess Indent is the fallback, while native EditorConfig has precedence.
edit("tests/indent.lua")
assert(vim.bo.expandtab and vim.bo.shiftwidth == 2, "Guess Indent did not detect two spaces")
edit("tests/editorconfig/sample.lua")
assert(vim.bo.expandtab and vim.bo.shiftwidth == 3, "EditorConfig did not override Guess Indent")

-- JSONC formatting must preserve syntax that strict JSON does not accept.
local jsonc_buf = vim.api.nvim_create_buf(true, false)
vim.api.nvim_buf_set_name(jsonc_buf, vim.fn.tempname() .. ".jsonc")
vim.api.nvim_set_current_buf(jsonc_buf)
vim.bo[jsonc_buf].filetype = "jsonc"
vim.api.nvim_buf_set_lines(jsonc_buf, 0, -1, false, { "{", "// keep", '"value":1,', "}" })
local format_error
require("conform").format({ async = false, lsp_format = "never" }, function(err)
  format_error = err
end)
assert(not format_error, format_error)
assert(vim.deep_equal(vim.api.nvim_buf_get_lines(jsonc_buf, 0, -1, false),
  { "{", "  // keep", '  "value": 1,', "}" }), "JSONC formatting lost the comment or trailing comma")
vim.api.nvim_buf_delete(jsonc_buf, { force = true })

-- Treesitter and LSP retain Nix and Helm support without legacy Vim plugins.
edit("flake.nix")
assert(vim.bo.filetype == "nix")
assert_parser("nix")
assert(vim.lsp.config.nixd)
edit("tests/chart/templates/deployment.yaml")
assert(vim.bo.filetype == "helm")
assert_parser("helm")
assert(vim.lsp.config.helm_ls)
edit("tests/chart/control.yaml")
assert(vim.bo.filetype == "helm", "Helm control directive outside templates/ was missed")
-- Grammars with no filetype of their own here: lua backs nixvimInjections and
-- .lua buffers, regex is pulled in by other parsers' injections.
for _, lang in ipairs({ "lua", "regex" }) do
  assert_parser(lang)
end

-- Multiline Go calls fold independently of the enclosing function.
local go_fold_buf = vim.api.nvim_create_buf(false, true)
vim.api.nvim_set_current_buf(go_fold_buf)
vim.api.nvim_buf_set_lines(go_fold_buf, 0, -1, false, {
  "package fixture",
  "",
  "func fixture() {",
  "  DescribeTable(",
  '    "table",',
  "    func(value int) {},",
  "    Entry(",
  '      "entry",',
  "      1,",
  "    ),",
  "  )",
  "}",
})
vim.bo.filetype = "go"
vim.cmd.normal({ "zX", bang = true })
for call, range in pairs({ DescribeTable = { 4, 11 }, Entry = { 7, 10 } }) do
  local first, last = unpack(range)
  vim.api.nvim_win_set_cursor(0, { first, 0 })
  vim.cmd.normal({ "zc", bang = true })
  assert(vim.fn.foldclosed(first) == first and vim.fn.foldclosedend(first) == last,
    "incorrect fold range for " .. call)
  vim.cmd.normal({ "zo", bang = true })
end
vim.api.nvim_buf_delete(go_fold_buf, { force = true })

-- Grug-far preserves the lazy-loaded search/replace entrypoint.
assert(not package.loaded["grug-far"])
assert(vim.fn.exists(":GrugFar") == 2)
local grug_map = vim.fn.maparg("<leader>S", "n", false, true)
assert(grug_map.desc == "Search & Replace")
vim.cmd.GrugFar()
assert(package.loaded["grug-far"])
vim.wait(100)

-- Existing lazy-loading and behavior checks remain covered.
assert(not package.loaded["neotest"])
local dap_buf = vim.api.nvim_create_buf(true, false)
vim.api.nvim_set_current_buf(dap_buf)
vim.bo[dap_buf].filetype = "dap-float"
assert(not vim.bo[dap_buf].buflisted)
local close_map = vim.fn.maparg("q", "n", false, true)
assert(close_map.buffer == 1 and close_map.desc == "Close window")
vim.api.nvim_buf_delete(dap_buf, { force = true })

assert(not package.loaded["diffview"])
assert(not package.loaded["trouble"])
edit("tests/go-ginkgo/spec_test.go")
local ginkgo_buf = vim.api.nvim_get_current_buf()
edit("tests/go-ginkgo/plain_test.go")
local mixed_go_buf = vim.api.nvim_get_current_buf()
edit("tests/go-plain/plain_test.go")
local previous_cwd = vim.uv.cwd()
vim.cmd.cd(vim.fs.joinpath(root, "tests/go-plain"))
require("lz.n").trigger_load("neotest")
local neotest = require("neotest")
local nio = require("nio")
local function assert_test_position(path, name)
  edit(path)
  local buf = vim.api.nvim_get_current_buf()
  local filename = vim.api.nvim_buf_get_name(buf)
  local line = vim.fn.search(name, "cnw")
  assert(line > 0, "missing test in fixture: " .. name)
  vim.api.nvim_win_set_cursor(0, { line, 0 })
  local done, failure
  nio.run(function()
    local file = neotest.run.get_tree_from_args({ filename })
    assert(file and file:data().type == "file", "test file was not discovered: " .. path)
    local nearest = neotest.run.get_tree_from_args()
    assert(nearest and nearest:data().type == "test" and nearest:data().name:find(name, 1, true),
      "nearest test was not discovered: " .. path)
  end, function(ok, err)
    done, failure = true, not ok and err
  end)
  assert(vim.wait(5000, function() return done end), "timed out discovering " .. path)
  assert(not failure, failure)
end
assert_test_position("tests/go-plain/plain_test.go", "TestPlain")
local mixed_root = vim.fs.joinpath(root, "tests/go-ginkgo")
assert(vim.wait(5000, function()
  local ginkgo_id, go_id = "neotest-ginkgo:" .. mixed_root, "neotest-go:" .. mixed_root
  local adapters = neotest.state.adapter_ids()
  if not vim.tbl_contains(adapters, ginkgo_id) or not vim.tbl_contains(adapters, go_id) then
    return false
  end
  local spec = neotest.state.status_counts(ginkgo_id, { buffer = ginkgo_buf })
  local plain = neotest.state.status_counts(go_id, { buffer = mixed_go_buf })
  return spec and spec.total == 1 and plain and plain.total == 1
end), "Go and Ginkgo tests in an already-open module were not discovered at startup")
assert_test_position("tests/go-ginkgo/spec_test.go", "is routed to the Ginkgo adapter")
assert_test_position("tests/go-ginkgo/plain_test.go", "TestPlain")
vim.cmd.cd(previous_cwd)
local ginkgo_dap = require("neotest-ginkgo.dap").build({
  focus_dir_path = "/tmp/neotest-ginkgo",
  report_output_path = "/tmp/neotest-ginkgo/report.json",
  focus_file_path = "/tmp/neotest-ginkgo/example_test.go:42",
  focus_pattern = "example spec",
})
assert(ginkgo_dap.mode == "test" and ginkgo_dap.program == "/tmp/neotest-ginkgo")
assert(vim.deep_equal(ginkgo_dap.args, {
  "--ginkgo.json-report", "/tmp/neotest-ginkgo/report.json",
  "--ginkgo.silence-skips",
  "--ginkgo.focus-file", "/tmp/neotest-ginkgo/example_test.go:42",
  "--ginkgo.focus", "example spec",
}))
vim.cmd("DiffviewClose")
vim.cmd("Trouble diagnostics toggle")
assert(package.loaded["diffview"])
assert(package.loaded["trouble"])
assert(package.loaded["neotest"])
assert(pcall(require, "gitsigns"))

local gopls = vim.lsp.config.gopls
assert(type(gopls.on_attach) == "function")
gopls.on_attach({}, 0)
for _, lhs in ipairs({ " rf", " rs", " rj", " ri", " rq" }) do
  local map = vim.fn.maparg(lhs, "n", false, true)
  assert(map.buffer == 1, "missing gopls keymap: " .. lhs)
end

-- Exercise the real asynchronous nvim-lint pipeline with deterministic Go lint output.
do
  local lint = require("lint")
  local lint_ns = lint.get_namespace("golangcilint")
  local gopls_ns = vim.api.nvim_create_namespace("smoke-gopls")
  local file = vim.fn.tempname() .. ".go"
  vim.cmd.edit(file)
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "package smoke" })

  local linter = require("lint.linters.golangcilint")
  local cmd, args = linter.cmd, linter.args
  linter.cmd = "sh"
  local output = vim.json.encode({ Issues = { {
    Pos = { Filename = file, Line = 1, Column = 1 },
    FromLinter = "smoke-lint",
    Text = "lint result",
  } } })
  linter.args = { "-c", 'printf "%s" "$1"', "smoke-lint", output }

  local function lint_count()
    return #vim.diagnostic.get(buf, { namespace = lint_ns })
  end

  local write = vim.o.write
  vim.o.write = true -- The smoke test starts Neovim with -m.
  vim.cmd("silent write")
  assert(vim.wait(5000, function() return lint_count() == 1 end), "Go lint did not publish on save")
  vim.diagnostic.reset(lint_ns, buf)
  vim.cmd.normal(vim.g.mapleader .. "ll")
  assert(vim.wait(5000, function() return lint_count() == 1 end), "manual Go lint did not publish")

  vim.diagnostic.set(gopls_ns, buf, { { lnum = 0, col = 0, message = "gopls result" } })
  vim.api.nvim_buf_set_lines(buf, 1, -1, false, { "// edited" })
  assert(vim.wait(500, function() return lint_count() == 0 end), "editing left stale Go lint diagnostics")
  assert(#vim.diagnostic.get(buf, { namespace = gopls_ns }) == 1, "editing cleared gopls diagnostics")

  local finished = false
  vim.api.nvim_create_autocmd("DiagnosticChanged", {
    buffer = buf,
    once = true,
    callback = function() finished = true end,
  })
  vim.cmd("silent write")
  vim.api.nvim_buf_set_lines(buf, 1, -1, false, { "// edited during lint" })
  vim.cmd("silent noautocmd write")
  assert(vim.wait(5000, function() return finished end), "timed out waiting for Go lint output")
  assert(lint_count() == 0, "a pending Go lint run published diagnostics after an edit")

  vim.cmd("silent write")
  assert(vim.wait(5000, function() return lint_count() == 1 end), "Go lint did not refresh on save")
  linter.cmd, linter.args, vim.o.write = cmd, args, write
  vim.api.nvim_buf_delete(buf, { force = true })
  vim.fn.delete(file)
end
