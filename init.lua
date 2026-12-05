-- ============================================================
-- SECTION 1: FOUNDATION
-- Core Neovim settings, leaders, options, basic keymaps, basic autocmds
-- ============================================================
do
  vim.loader.enable()

  vim.g.mapleader = ' '
  vim.g.maplocalleader = ' '

  vim.g.have_nerd_font = true

  vim.o.number = true
  vim.o.relativenumber = true
  vim.o.mouse = 'a'
  vim.o.showmode = false

  vim.schedule(function() vim.o.clipboard = 'unnamedplus' end)

  vim.o.breakindent = true
  vim.o.tabstop = 4
  vim.o.softtabstop = 4
  vim.o.shiftwidth = 4
  vim.o.expandtab = true

  vim.o.undofile = true
  vim.o.ignorecase = true
  vim.o.smartcase = true
  vim.o.signcolumn = 'yes'
  vim.o.updatetime = 250
  vim.o.timeoutlen = 300
  vim.o.splitright = true
  vim.o.splitbelow = true
  vim.o.list = true
  vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }
  vim.o.inccommand = 'split'
  vim.o.cursorline = true
  vim.o.scrolloff = 10
  vim.o.confirm = true
  vim.o.winborder = 'rounded' -- rounded borders on hover docs, diagnostics and other floats

  vim.o.foldmethod = 'expr'
  vim.o.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
  vim.o.foldlevel = 99

  vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')
  vim.keymap.set('i', 'jk', '<Esc>', { desc = 'Exit insert mode' })
  vim.keymap.set('n', '<leader>bx', '<cmd>bdelete<CR>', { desc = 'Close buffer' })
  vim.keymap.set('n', '<leader>e', vim.diagnostic.open_float, { desc = 'Show diagnostic error' })

  vim.diagnostic.config {
    update_in_insert = false,
    severity_sort = true,
    float = { border = 'rounded', source = 'if_many' },
    underline = { severity = { min = vim.diagnostic.severity.WARN } },
    virtual_text = true,
    virtual_lines = false,
    jump = {
      on_jump = function(_, bufnr)
        vim.diagnostic.open_float {
          bufnr = bufnr,
          scope = 'cursor',
          focus = false,
        }
      end,
    },
  }

  vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic [Q]uickfix list' })
  vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

  vim.keymap.set('n', '<C-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
  vim.keymap.set('n', '<C-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
  vim.keymap.set('n', '<C-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
  vim.keymap.set('n', '<C-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })

  vim.api.nvim_create_autocmd('TextYankPost', {
    desc = 'Highlight when yanking (copying) text',
    group = vim.api.nvim_create_augroup('kickstart-highlight-yank', { clear = true }),
    callback = function() vim.hl.on_yank() end,
  })

  -- Go is indented with real tabs (gofmt enforces it), so use tabs there
  -- and draw them as blank space instead of the global '» ' marker.
  vim.api.nvim_create_autocmd('FileType', {
    desc = 'Go: indent with tabs and hide tab markers',
    group = vim.api.nvim_create_augroup('go-indent', { clear = true }),
    pattern = { 'go', 'gomod', 'gowork' },
    callback = function()
      vim.opt_local.expandtab = false
      vim.opt_local.tabstop = 4
      vim.opt_local.softtabstop = 4
      vim.opt_local.shiftwidth = 4
      vim.opt_local.listchars = { tab = '  ', trail = '·', nbsp = '␣' }
    end,
  })
  -- VSCode Neovim theme changer (only runs inside VSCode)
  if vim.g.vscode then
    vim.api.nvim_exec2(
      [[
      function! SetCursorLineNrColorInsert(mode)
        if a:mode == "i"
          call VSCodeNotify('nvim-theme.insert')
        elseif a:mode == "r"
          call VSCodeNotify('nvim-theme.replace')
        endif
      endfunction

      augroup CursorLineNrColorSwap
        autocmd!
        autocmd ModeChanged *:[vV\x16]* call VSCodeNotify('nvim-theme.visual')
        autocmd ModeChanged *:[R]* call VSCodeNotify('nvim-theme.replace')
        autocmd InsertEnter * call SetCursorLineNrColorInsert(v:insertmode)
        autocmd InsertLeave * call VSCodeNotify('nvim-theme.normal')
        autocmd CursorHold * call VSCodeNotify('nvim-theme.normal')
        autocmd ModeChanged [vV\x16]*:* call VSCodeNotify('nvim-theme.normal')
      augroup END
    ]],
      {}
    )
  end
end

-- ============================================================
-- SECTION 2: PLUGIN MANAGER INTRO
-- ============================================================
do
  local function run_build(name, cmd, cwd)
    local result = vim.system(cmd, { cwd = cwd }):wait()
    if result.code ~= 0 then
      local stderr = result.stderr or ''
      local stdout = result.stdout or ''
      local output = stderr ~= '' and stderr or stdout
      if output == '' then output = 'No output from build command.' end
      vim.notify(('Build failed for %s:\n%s'):format(name, output), vim.log.levels.ERROR)
    end
  end

  vim.api.nvim_create_autocmd('PackChanged', {
    callback = function(ev)
      local name = ev.data.spec.name
      local kind = ev.data.kind
      if kind ~= 'install' and kind ~= 'update' then return end

      if name == 'telescope-fzf-native.nvim' and vim.fn.executable 'make' == 1 then
        run_build(name, { 'make' }, ev.data.path)
        return
      end

      if name == 'LuaSnip' then
        if vim.fn.has 'win32' ~= 1 and vim.fn.executable 'make' == 1 then run_build(name, { 'make', 'install_jsregexp' }, ev.data.path) end
        return
      end

      if name == 'nvim-treesitter' then
        if not ev.data.active then vim.cmd.packadd 'nvim-treesitter' end
        vim.cmd 'TSUpdate'
        return
      end
    end,
  })
end

---@param repo string
---@return string
local function gh(repo) return 'https://github.com/' .. repo end

-- ============================================================
-- SECTION 3: UI / CORE UX PLUGINS
-- ============================================================
if not vim.g.vscode then
  do
    vim.pack.add { gh 'NMAC427/guess-indent.nvim' }
    require('guess-indent').setup {}

    if vim.g.have_nerd_font then vim.pack.add { gh 'nvim-tree/nvim-web-devicons' } end

    -- Gitsigns
    require 'kickstart.plugins.gitsigns' -- signs plus hunk keymaps (]c, [c, <leader>h...)
    vim.keymap.set('n', '<leader>gb', '<cmd>Gitsigns blame_line<cr>', { desc = '[G]it [B]lame' })
    vim.keymap.set('n', '<leader>gB', '<cmd>Gitsigns blame<cr>', { desc = '[G]it [B]lame file' })

    -- Flash
    vim.pack.add { gh 'folke/flash.nvim' }
    require('flash').setup {}
    vim.keymap.set({ 'n', 'x', 'o' }, 's', function() require('flash').jump() end, { desc = 'Flash jump' })
    vim.keymap.set({ 'n', 'x', 'o' }, 'S', function() require('flash').treesitter() end, { desc = 'Flash treesitter' })

    -- Dashboard
    vim.pack.add { gh 'nvimdev/dashboard-nvim', gh 'MunifTanjim/nui.nvim', gh 'MaximilianLloyd/ascii.nvim' }

    -- Header: a random One Piece piece from ascii.nvim on each launch.
    -- Falls back to the trout if the plugin isn't available.
    local header = {
      '',
      [[                        ___,---.__]],
      [[                   _,--'    /|    `--._]],
      [[             _,---'  . ' . /_| . ' .   `---.__          /|]],
      [[         ,-''   o   ' . ' .   ' . ' . ' .  '  `--._  _,' |]],
      [[        <      __   . ' . ' . ' . ' . ' . ' .    __><    |]],
      [[         `-.__  ))    ' . ' . ' . ' . ' .   _,--'  `-.   |]],
      [[              `---.___    \|     \|   ___,-'          \  |]],
      [[                      `----'------'--'                 \_|]],
      '',
    }
    local ok, onepiece = pcall(require, 'ascii.anime.onepiece')
    if ok and type(onepiece) == 'table' then
      local names = vim.tbl_keys(onepiece)
      table.sort(names)
      if #names > 0 then
        local pick = onepiece[names[(os.time() + vim.fn.getpid()) % #names + 1]]
        header = { '' }
        vim.list_extend(header, pick)
        table.insert(header, '')
      end
    end

    require('dashboard').setup {
      theme = 'hyper',
      config = {
        week_header = { enable = false },
        header = header,
        shortcut = {
          { desc = '󰊳 Update', group = '@property', action = 'lua vim.pack.update()', key = 'u' },
          {
            icon = ' ',
            icon_hl = '@variable',
            desc = 'Files',
            group = 'Label',
            action = 'Telescope find_files',
            key = 'f',
          },
          {
            desc = ' Session',
            group = 'String',
            action = 'lua require("persistence").load()',
            key = 's',
          },
          {
            desc = ' Config',
            group = 'Number',
            action = 'e ~/.config/nvim/init.lua',
            key = 'c',
          },
          {
            desc = ' Quit',
            group = 'DiagnosticError',
            action = 'qa',
            key = 'q',
          },
        },
      },
    }

    -- Noice
    vim.pack.add {
      gh 'folke/noice.nvim',
      gh 'MunifTanjim/nui.nvim',
      gh 'rcarriga/nvim-notify',
    }
    require('noice').setup {
      lsp = {
        override = {
          ['vim.lsp.util.convert_input_to_markdown_lines'] = true,
          ['vim.lsp.util.stylize_markdown'] = true,
          ['cmp.entry.get_documentation'] = true,
        },
      },
      presets = {
        bottom_search = true,
        command_palette = true,
        long_message_to_split = true,
      },
    }

    -- Illuminate
    vim.pack.add { gh 'RRethy/vim-illuminate' }
    require('illuminate').configure()

    -- Trouble
    vim.pack.add { gh 'folke/trouble.nvim' }
    require('trouble').setup()
    vim.keymap.set('n', '<leader>xx', '<cmd>Trouble diagnostics toggle<cr>', { desc = 'Trouble diagnostics' })
    vim.keymap.set('n', '<leader>xf', '<cmd>Trouble diagnostics toggle filter.buf=0<cr>', { desc = 'Trouble buffer diagnostics' })

    -- Harpoon
    vim.pack.add { gh 'nvim-lua/plenary.nvim', { src = gh 'ThePrimeagen/harpoon', version = 'harpoon2' } }
    local harpoon = require 'harpoon'
    harpoon:setup()

    vim.keymap.set('n', '<leader>a', function() harpoon:list():add() end, { desc = 'Harpoon add file' })
    vim.keymap.set('n', '<C-e>', function() harpoon.ui:toggle_quick_menu(harpoon:list()) end, { desc = 'Harpoon menu' })
    vim.keymap.set('n', '<C-1>', function() harpoon:list():select(1) end)
    vim.keymap.set('n', '<C-2>', function() harpoon:list():select(2) end)
    vim.keymap.set('n', '<C-3>', function() harpoon:list():select(3) end)
    vim.keymap.set('n', '<C-4>', function() harpoon:list():select(4) end)

    -- Lazygit
    vim.pack.add { gh 'kdheepak/lazygit.nvim' }
    vim.keymap.set('n', '<leader>lg', '<cmd>LazyGit<cr>', { desc = '[L]azy[G]it' })

    -- Render Markdown
    vim.pack.add { gh 'MeanderingProgrammer/render-markdown.nvim' }
    require('render-markdown').setup {}

    -- Which-key
    vim.pack.add { gh 'folke/which-key.nvim' }
    require('which-key').setup {
      delay = 0,
      icons = { mappings = vim.g.have_nerd_font },
      spec = {
        { '<leader>s', group = '[S]earch', mode = { 'n', 'v' } },
        { '<leader>t', group = '[T]oggle' },
        { '<leader>d', group = '[D]ebug' },
        { '<leader>g', group = '[G]it' },
        { '<leader>c', group = 'Go [C]ode' },
        { '<leader>n', group = '[N]eotest' },
        { '<leader>p', group = 'Session' },
        { '<leader>h', group = 'Git [H]unk', mode = { 'n', 'v' } },
        { 'gr', group = 'LSP Actions', mode = { 'n' } },
      },
    }

    -- Colorscheme - Catppuccin
    vim.pack.add { gh 'catppuccin/nvim' }
    require('catppuccin').setup {
      flavour = 'auto', -- latte when the terminal is light, macchiato when dark
      background = {
        light = 'latte',
        dark = 'macchiato',
      },
      transparent_background = false,
      styles = {
        comments = { 'italic' },
        conditionals = { 'italic' },
      },
      default_integrations = true,
      integrations = {
        gitsigns = true,
        telescope = { enabled = true },
        notify = true,
        mini = { enabled = true },
        which_key = true,
        dashboard = true,
        noice = true,
        trouble = true,
        illuminate = { enabled = true },
      },
    }
    vim.cmd 'colorscheme catppuccin'

    -- Theme switching
    vim.keymap.set('n', '<leader>td', function()
      vim.o.background = 'dark'
      vim.cmd 'colorscheme catppuccin-macchiato'
    end, { desc = '[T]heme [D]ark' })

    vim.keymap.set('n', '<leader>tl', function()
      vim.o.background = 'light'
      vim.cmd 'colorscheme catppuccin-latte'
    end, { desc = '[T]heme [L]ight' })

    -- Todo comments
    vim.pack.add { gh 'folke/todo-comments.nvim' }
    require('todo-comments').setup { signs = false }

    -- Mini.nvim
    vim.pack.add { gh 'nvim-mini/mini.nvim' }

    require('mini.ai').setup {
      mappings = {
        around_next = 'aa',
        inside_next = 'ii',
      },
      n_lines = 500,
    }

    require('mini.surround').setup()
    require('mini.comment').setup()

    -- Smooth scrolling and window resizing
    local animate = require 'mini.animate'
    animate.setup {
      cursor = { enable = false }, -- Ghostty's cursor shader already animates the cursor
      scroll = { timing = animate.gen_timing.linear { duration = 120, unit = 'total' } },
      open = { enable = false },
      close = { enable = false },
    }

    -- Lualine statusline
    vim.pack.add { gh 'nvim-lualine/lualine.nvim' }
    require('lualine').setup {
      options = {
        theme = 'auto', -- follows the active colorscheme, including light/dark switches
        component_separators = '',
        section_separators = { left = '', right = '' },
      },
      sections = {
        lualine_a = { { 'mode', separator = { left = '' }, right_padding = 2 } },
        lualine_b = { 'branch', 'diff' },
        lualine_c = { { 'filename', path = 1 } },
        lualine_x = { 'diagnostics', 'lsp_status' },
        lualine_y = { 'filetype', 'progress' },
        lualine_z = { { 'location', separator = { right = '' }, left_padding = 2 } },
      },
    }

    -- Oil: edit the file tree like a buffer (neo-tree stays the default explorer)
    vim.pack.add { gh 'stevearc/oil.nvim' }
    require('oil').setup {
      default_file_explorer = false,
      view_options = { show_hidden = true },
    }
    vim.keymap.set('n', '-', '<cmd>Oil<CR>', { desc = 'Open parent directory (Oil)' })

    -- Persistence: saves a session per folder on exit
    vim.pack.add { gh 'folke/persistence.nvim' }
    require('persistence').setup()
    vim.keymap.set('n', '<leader>ps', function() require('persistence').load() end, { desc = 'Restore [S]ession for this folder' })
    vim.keymap.set('n', '<leader>pl', function() require('persistence').load { last = true } end, { desc = 'Restore [L]ast session' })

    -- Terminal toggle: one shell at the bottom that keeps its state while hidden
    local term = { buf = nil, win = nil }
    local function toggle_terminal()
      if term.win and vim.api.nvim_win_is_valid(term.win) then
        pcall(vim.api.nvim_win_hide, term.win)
        term.win = nil
        return
      end
      vim.cmd 'botright 12split'
      term.win = vim.api.nvim_get_current_win()
      if term.buf and vim.api.nvim_buf_is_valid(term.buf) then
        vim.api.nvim_win_set_buf(term.win, term.buf)
      else
        vim.cmd.terminal()
        term.buf = vim.api.nvim_get_current_buf()
        vim.bo[term.buf].buflisted = false
      end
      vim.cmd.startinsert()
    end
    vim.keymap.set({ 'n', 't' }, '<C-\\>', toggle_terminal, { desc = 'Toggle terminal' })

    -- Rainbow brackets (works out of the box)
    vim.pack.add { gh 'HiPhish/rainbow-delimiters.nvim' }

    -- Show hex colors like #89b4fa in their own color
    local hipatterns = require 'mini.hipatterns'
    hipatterns.setup { highlighters = { hex_color = hipatterns.gen_highlighter.hex_color() } }

    -- Filename label on each split
    vim.pack.add { gh 'b0o/incline.nvim' }
    require('incline').setup()

    -- Zen mode: center the code and hide everything else
    vim.pack.add { gh 'folke/zen-mode.nvim' }
    require('zen-mode').setup {}
    vim.keymap.set('n', '<leader>z', '<cmd>ZenMode<CR>', { desc = '[Z]en mode' })

    -- Diffview: side-by-side diffs and file history
    vim.pack.add { gh 'sindrets/diffview.nvim' }
    vim.keymap.set('n', '<leader>gd', '<cmd>DiffviewOpen<CR>', { desc = '[G]it [D]iff view' })
    vim.keymap.set('n', '<leader>gh', '<cmd>DiffviewFileHistory %<CR>', { desc = '[G]it file [H]istory' })
    vim.keymap.set('n', '<leader>gq', '<cmd>DiffviewClose<CR>', { desc = '[G]it diff [Q]uit' })

    -- Undo tree: browse and restore earlier states of a file
    vim.pack.add { gh 'mbbill/undotree' }
    vim.keymap.set('n', '<leader>u', '<cmd>UndotreeToggle<CR>', { desc = '[U]ndo tree' })
  end

  -- ============================================================
  -- SECTION 4: SEARCH & NAVIGATION
  -- ============================================================
  do
    ---@type (string|vim.pack.Spec)[]
    local telescope_plugins = {
      gh 'nvim-lua/plenary.nvim',
      gh 'nvim-telescope/telescope.nvim',
      gh 'nvim-telescope/telescope-ui-select.nvim',
    }
    if vim.fn.executable 'make' == 1 then table.insert(telescope_plugins, gh 'nvim-telescope/telescope-fzf-native.nvim') end

    vim.pack.add(telescope_plugins)

    require('telescope').setup {
      extensions = {
        ['ui-select'] = { require('telescope.themes').get_dropdown() },
      },
    }

    vim.api.nvim_create_autocmd('User', {
      pattern = 'TelescopeFindPre',
      callback = function()
        vim.o.winborder = 'none'
        vim.api.nvim_create_autocmd('WinLeave', {
          once = true,
          callback = function() vim.o.winborder = 'rounded' end,
        })
      end,
    })

    pcall(require('telescope').load_extension, 'fzf')
    pcall(require('telescope').load_extension, 'ui-select')

    local builtin = require 'telescope.builtin'
    vim.keymap.set('n', '<leader>sh', builtin.help_tags, { desc = '[S]earch [H]elp' })
    vim.keymap.set('n', '<leader>sk', builtin.keymaps, { desc = '[S]earch [K]eymaps' })
    vim.keymap.set('n', '<leader>sf', builtin.find_files, { desc = '[S]earch [F]iles' })
    vim.keymap.set('n', '<leader>ss', builtin.builtin, { desc = '[S]earch [S]elect Telescope' })
    vim.keymap.set({ 'n', 'v' }, '<leader>sw', builtin.grep_string, { desc = '[S]earch current [W]ord' })
    vim.keymap.set('n', '<leader>sg', builtin.live_grep, { desc = '[S]earch by [G]rep' })
    vim.keymap.set('n', '<leader>sd', builtin.diagnostics, { desc = '[S]earch [D]iagnostics' })
    vim.keymap.set('n', '<leader>sr', builtin.resume, { desc = '[S]earch [R]esume' })
    vim.keymap.set('n', '<leader>s.', builtin.oldfiles, { desc = '[S]earch Recent Files ("." for repeat)' })
    vim.keymap.set('n', '<leader>sc', builtin.commands, { desc = '[S]earch [C]ommands' })
    vim.keymap.set('n', '<leader><leader>', builtin.buffers, { desc = '[ ] Find existing buffers' })

    vim.api.nvim_create_autocmd('LspAttach', {
      group = vim.api.nvim_create_augroup('telescope-lsp-attach', { clear = true }),
      callback = function(event)
        local buf = event.buf
        vim.keymap.set('n', 'grr', builtin.lsp_references, { buffer = buf, desc = '[G]oto [R]eferences' })
        vim.keymap.set('n', 'gri', builtin.lsp_implementations, { buffer = buf, desc = '[G]oto [I]mplementation' })
        vim.keymap.set('n', 'grd', builtin.lsp_definitions, { buffer = buf, desc = '[G]oto [D]efinition' })
        vim.keymap.set('n', 'gO', builtin.lsp_document_symbols, { buffer = buf, desc = 'Open Document Symbols' })
        vim.keymap.set('n', 'gW', builtin.lsp_dynamic_workspace_symbols, { buffer = buf, desc = 'Open Workspace Symbols' })
        vim.keymap.set('n', 'grt', builtin.lsp_type_definitions, { buffer = buf, desc = '[G]oto [T]ype Definition' })
      end,
    })

    vim.keymap.set(
      'n',
      '<leader>/',
      function()
        builtin.current_buffer_fuzzy_find(require('telescope.themes').get_dropdown {
          winblend = 10,
          previewer = false,
        })
      end,
      { desc = '[/] Fuzzily search in current buffer' }
    )

    vim.keymap.set(
      'n',
      '<leader>s/',
      function()
        builtin.live_grep {
          grep_open_files = true,
          prompt_title = 'Live Grep in Open Files',
        }
      end,
      { desc = '[S]earch [/] in Open Files' }
    )

    vim.keymap.set('n', '<leader>sn', function() builtin.find_files { cwd = vim.fn.stdpath 'config' } end, { desc = '[S]earch [N]eovim files' })
  end

  -- ============================================================
  -- SECTION 5: LSP
  -- ============================================================
  do
    vim.pack.add { gh 'j-hui/fidget.nvim' }
    require('fidget').setup {}

    vim.api.nvim_create_autocmd('LspAttach', {
      group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
      callback = function(event)
        local map = function(keys, func, desc, mode)
          mode = mode or 'n'
          vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
        end

        map('grn', vim.lsp.buf.rename, '[R]e[n]ame')
        map('gra', vim.lsp.buf.code_action, '[G]oto Code [A]ction', { 'n', 'x' })
        map('grD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and client:supports_method('textDocument/documentHighlight', event.buf) then
          local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
          vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
            buffer = event.buf,
            group = highlight_augroup,
            callback = vim.lsp.buf.document_highlight,
          })

          vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
            buffer = event.buf,
            group = highlight_augroup,
            callback = vim.lsp.buf.clear_references,
          })

          vim.api.nvim_create_autocmd('LspDetach', {
            group = vim.api.nvim_create_augroup('kickstart-lsp-detach', { clear = true }),
            callback = function(event2)
              vim.lsp.buf.clear_references()
              vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-highlight', buffer = event2.buf }
            end,
          })
        end

        if client and client:supports_method('textDocument/inlayHint', event.buf) then
          map('<leader>th', function() vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf }) end, '[T]oggle Inlay [H]ints')
        end
      end,
    })

    ---@type table<string, vim.lsp.Config>
    local servers = {
      pyright = {},
      ts_ls = {},
      stylua = {},
      gopls = {
        settings = {
          gopls = {
            gofumpt = true,
            staticcheck = true,
            analyses = { unusedparams = true },
            hints = {
              parameterNames = true,
              assignVariableTypes = true,
              compositeLiteralFields = true,
              constantValues = true,
              rangeVariableTypes = true,
            },
          },
        },
      },
      lua_ls = {
        on_init = function(client)
          client.server_capabilities.documentFormattingProvider = false

          if client.workspace_folders then
            local path = client.workspace_folders[1].name
            if path ~= vim.fn.stdpath 'config' and (vim.uv.fs_stat(path .. '/.luarc.json') or vim.uv.fs_stat(path .. '/.luarc.jsonc')) then return end
          end

          ---@diagnostic disable-next-line: assign-type-mismatch
          client.config.settings.Lua = vim.tbl_deep_extend('force', client.config.settings.Lua, {
            runtime = {
              version = 'LuaJIT',
              path = { 'lua/?.lua', 'lua/?/init.lua' },
            },
            workspace = {
              checkThirdParty = false,
              library = vim.tbl_extend('force', vim.api.nvim_get_runtime_file('', true), {
                '${3rd}/luv/library',
                '${3rd}/busted/library',
              }),
            },
          })
        end,
        ---@type lspconfig.settings.lua_ls
        settings = {
          Lua = {
            format = { enable = false },
          },
        },
      },
    }

    vim.pack.add {
      gh 'neovim/nvim-lspconfig',
      gh 'mason-org/mason.nvim',
      gh 'mason-org/mason-lspconfig.nvim',
      gh 'WhoIsSethDaniel/mason-tool-installer.nvim',
    }

    require('mason').setup {}

    local ensure_installed = vim.tbl_keys(servers or {})
    vim.list_extend(ensure_installed, { 'black', 'goimports', 'gofumpt' })

    require('mason-tool-installer').setup { ensure_installed = ensure_installed }

    for name, server in pairs(servers) do
      vim.lsp.config(name, server)
      vim.lsp.enable(name)
    end
  end

  -- ============================================================
  -- SECTION 6: FORMATTING
  -- ============================================================
  do
    vim.pack.add { gh 'stevearc/conform.nvim' }
    require('conform').setup {
      notify_on_error = false,
      format_on_save = function(bufnr)
        local enabled_filetypes = {
          lua = true,
          python = true,
          go = true,
          typescript = true,
          javascript = true,
          typescriptreact = true,
          javascriptreact = true,
        }
        if enabled_filetypes[vim.bo[bufnr].filetype] then
          return { timeout_ms = 3000 }
        else
          return nil
        end
      end,
      default_format_opts = {
        lsp_format = 'fallback',
      },
      formatters_by_ft = { python = { 'black' }, go = { 'goimports', 'gofumpt' } },
    }
    vim.keymap.set({ 'n', 'v' }, '<leader>f', function() require('conform').format { async = true } end, { desc = '[F]ormat buffer' })
  end

  -- ============================================================
  -- SECTION 7: AUTOCOMPLETE & SNIPPETS
  -- ============================================================
  do
    vim.pack.add { { src = gh 'L3MON4D3/LuaSnip', version = vim.version.range '2.*' } }
    require('luasnip').setup {}

    vim.pack.add { { src = gh 'saghen/blink.cmp', version = vim.version.range '1.*' } }
    require('blink.cmp').setup {
      keymap = {
        preset = 'enter',
      },
      appearance = {
        nerd_font_variant = 'mono',
      },
      completion = {
        documentation = { auto_show = true, auto_show_delay_ms = 500 },
      },
      sources = {
        default = { 'lsp', 'path', 'snippets' },
      },
      snippets = { preset = 'luasnip' },
      fuzzy = { implementation = 'lua' },
      signature = { enabled = true },
    }
  end

  -- ============================================================
  -- SECTION 8: TREESITTER
  -- ============================================================
  do
    vim.pack.add { { src = gh 'nvim-treesitter/nvim-treesitter', version = 'main' } }

    local parsers = { 'bash', 'c', 'diff', 'go', 'gomod', 'gosum', 'gowork', 'html', 'lua', 'luadoc', 'markdown', 'markdown_inline', 'query', 'vim', 'vimdoc' }
    require('nvim-treesitter').install(parsers)

    -- Pins the current function/block header to the top of the window
    vim.pack.add { gh 'nvim-treesitter/nvim-treesitter-context' }
    require('treesitter-context').setup { max_lines = 3 }

    ---@param buf integer
    ---@param language string
    local function treesitter_try_attach(buf, language)
      if not vim.treesitter.language.add(language) then return end
      vim.treesitter.start(buf, language)

      local has_indent_query = vim.treesitter.query.get(language, 'indents') ~= nil
      if has_indent_query then vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()" end
    end

    local available_parsers = require('nvim-treesitter').get_available()
    vim.api.nvim_create_autocmd('FileType', {
      callback = function(args)
        local buf, filetype = args.buf, args.match

        local language = vim.treesitter.language.get_lang(filetype)
        if not language then return end

        local installed_parsers = require('nvim-treesitter').get_installed 'parsers'

        if vim.tbl_contains(installed_parsers, language) then
          treesitter_try_attach(buf, language)
        elseif vim.tbl_contains(available_parsers, language) then
          require('nvim-treesitter').install(language):await(function() treesitter_try_attach(buf, language) end)
        else
          treesitter_try_attach(buf, language)
        end
      end,
    })
  end

  -- ============================================================
  -- SECTION 9: OPTIONAL EXAMPLES / NEXT STEPS
  -- ============================================================
  do
    require 'kickstart.plugins.debug'

    -- Neotest: run Go tests from inside Neovim
    vim.pack.add {
      gh 'nvim-neotest/nvim-nio',
      gh 'nvim-lua/plenary.nvim',
      gh 'nvim-neotest/neotest',
      gh 'fredrikaverpil/neotest-golang',
    }
    local neotest = require 'neotest'
    ---@diagnostic disable-next-line: missing-fields
    neotest.setup { adapters = { require('neotest-golang') {} } }
    vim.keymap.set('n', '<leader>nr', function() neotest.run.run() end, { desc = '[R]un nearest test' })
    vim.keymap.set('n', '<leader>nf', function() neotest.run.run(vim.fn.expand '%') end, { desc = 'Run tests in [F]ile' })
    vim.keymap.set('n', '<leader>nd', function() neotest.run.run { strategy = 'dap' } end, { desc = '[D]ebug nearest test' })
    vim.keymap.set('n', '<leader>ns', function() neotest.summary.toggle() end, { desc = 'Toggle test [S]ummary' })
    vim.keymap.set('n', '<leader>no', function() neotest.output.open { enter = true } end, { desc = 'Show test [O]utput' })

    -- Show variable values next to the code while debugging
    vim.pack.add { gh 'theHamsta/nvim-dap-virtual-text' }
    require('nvim-dap-virtual-text').setup {}

    -- Go helpers: struct tags, if err blocks, test stubs (run :GoInstallDeps once)
    vim.pack.add { gh 'olexsmir/gopher.nvim' }
    require('gopher').setup {}
    vim.keymap.set('n', '<leader>ce', '<cmd>GoIfErr<CR>', { desc = 'Insert if [E]rr block' })
    vim.keymap.set('n', '<leader>cj', '<cmd>GoTagAdd json<CR>', { desc = 'Add [J]SON struct tags' })
    vim.keymap.set('n', '<leader>ct', '<cmd>GoTestAdd<CR>', { desc = 'Generate [T]est for function' })

    require 'kickstart.plugins.indent_line'
    require 'kickstart.plugins.lint'
    require 'kickstart.plugins.autopairs'
    require 'kickstart.plugins.neo-tree'
    -- require 'custom.plugins'
  end
end
-- vim: ts=2 sts=2 sw=2 et
