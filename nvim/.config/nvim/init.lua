require 'core.options'
require 'core.keymaps'
require 'core.compat'
require 'core.paste-fix'

-- [[ Install `lazy.nvim` plugin manager ]]
local lazypath = vim.fn.stdpath 'data' .. '/lazy/lazy.nvim'
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = 'https://github.com/folke/lazy.nvim.git'
  local out = vim.fn.system { 'git', 'clone', '--filter=blob:none', '--branch=stable', lazyrepo, lazypath }
  if vim.v.shell_error ~= 0 then
    error('Error cloning lazy.nvim:\n' .. out)
  end
end

local rtp = vim.opt.rtp
rtp:prepend(lazypath)

-- [[ Configure and install plugins ]]
--  To check the current status of your plugins, run
--    :Lazy
--  You can press `?` in this menu for help. Use `:q` to close the window
--  To update plugins you can run
--    :Lazy update
-- NOTE: Here is where you install your plugins.
require('lazy').setup {
  require 'plugins.neotree',
  require 'plugins.colortheme',
  require 'plugins.bufferline',
  require 'plugins.lualine',
  require 'plugins.treesitter',
  require 'plugins.telescope',
  require 'plugins.lsp',
  require 'plugins.autocompletition',
  require 'plugins.autoformatting',
  require 'plugins.gitsigns',
  require 'plugins.alpha',
  require 'plugins.indent-blankline',
  require 'plugins.misc',
  require 'plugins.tmux-navigator',
  require 'plugins.fold',
  require 'plugins.avante',
  require 'plugins.dap.dap',
  require 'plugins.dap.dap_ui',
  require 'plugins.lang.rust.rust',
  require 'plugins.lang.rust.crates',
  require 'plugins.lang.rust.rustfmt',
  require 'plugins.lang.golang.go',
  require 'plugins.lang.latex.latex',
  require 'plugins.lang.cpp.cpp',
  require 'plugins.lang.asm.asm',
}
