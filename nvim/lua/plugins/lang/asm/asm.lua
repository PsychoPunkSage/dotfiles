-- Assembly inspection for any compiled language.
--   <leader>ae  (normal) compile the whole buffer on godbolt.org; files that
--               need the rest of their Cargo/Go project compile locally instead
--   <leader>av  (visual) compile the selection on godbolt.org
--   <leader>al  (normal) compile locally with the toolchain on PATH (offline)

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = 'Asm' })
end

-- Runs `cmd` asynchronously and calls `cb(result)` on the main loop.
local function sh(cmd, opts, cb)
  local ok, err = pcall(vim.system, cmd, vim.tbl_extend('force', { text = true }, opts or {}), function(res)
    vim.schedule(function()
      cb(res)
    end)
  end)
  if not ok then
    notify(tostring(err), vim.log.levels.ERROR)
  end
end

local function tail(s, n)
  local lines = vim.split(vim.trim(s or ''), '\n')
  return table.concat(vim.list_slice(lines, math.max(1, #lines - n + 1)), '\n')
end

local function find_up(name, file)
  return vim.fs.find(name, { upward = true, path = vim.fs.dirname(file) })[1]
end

-- Rust ----------------------------------------------------------------------

local function realpath(p)
  return vim.uv.fs_realpath(p) or p
end

-- Picks the cargo target (`--lib` or `--bin <name>`) that compiles `file`.
local function rust_target(pkg, file)
  local lib, bins = nil, {}
  for _, t in ipairs(pkg.targets) do
    for _, kind in ipairs(t.kind) do
      if kind == 'bin' then
        if realpath(t.src_path) == file then
          return { '--bin', t.name }, t.name
        end
        table.insert(bins, t)
      elseif kind:match 'lib' or kind == 'proc-macro' then
        lib = t
      end
    end
  end
  if lib then
    return { '--lib' }, lib.name
  end
  if bins[1] then
    return { '--bin', bins[1].name }, bins[1].name
  end
end

-- `src/cpu.rs` -> `cpu`, `src/net/mod.rs` -> `net`, `src/main.rs` -> ``.
local function rust_module(root, file)
  local rel = file:sub(#root + 2):gsub('^src/', ''):gsub('%.rs$', '')
  rel = rel:gsub('/mod$', ''):gsub('^main$', ''):gsub('^lib$', '')
  return (rel:gsub('/', '::'))
end

-- Lists the items `cargo asm` can show, picks the one for the word under the
-- cursor, and falls back to a picker. Small functions are often inlined into
-- their callers in release builds and then have no symbol of their own.
local function rust_cmd(file, done)
  local word = vim.fn.expand '<cword>'
  -- On a keyword of a signature (`pub fn pin`), use the function's name.
  local keywords = { pub = true, fn = true, unsafe = true, async = true, const = true, extern = true, crate = true }
  if keywords[word] then
    word = vim.api.nvim_get_current_line():match 'fn%s+([%a_][%w_]*)' or word
  end
  if not word:match '^[%a_][%w_]*$' or keywords[word] then
    word = nil
  end
  file = realpath(file)
  local manifest = find_up('Cargo.toml', file)
  if not manifest then
    notify('No Cargo.toml above ' .. file, vim.log.levels.ERROR)
    return done(nil)
  end
  manifest = realpath(manifest)
  local root = vim.fs.dirname(manifest)

  sh({ 'cargo', 'metadata', '--no-deps', '--format-version', '1', '--manifest-path', manifest }, nil, function(meta)
    if meta.code ~= 0 then
      notify(tail(meta.stderr, 15), vim.log.levels.ERROR)
      return done(nil)
    end
    local pkg
    for _, p in ipairs(vim.json.decode(meta.stdout).packages) do
      if realpath(p.manifest_path) == manifest then
        pkg = p
      end
    end
    local target, target_name = rust_target(pkg or { targets = {} }, file)
    if not target then
      notify('No lib or bin target in ' .. manifest, vim.log.levels.ERROR)
      return done(nil)
    end
    local base = vim.list_extend({ 'cargo', 'asm', '--manifest-path', manifest }, target)
    local crate = target_name:gsub('-', '_')
    local module = rust_module(root, file)

    notify('cargo asm: building ' .. target_name .. '…')
    sh(base, { cwd = root }, function(list)
      local items = {}
      for line in (list.stdout or ''):gmatch '[^\n]+' do
        local idx, name = line:match '^%s*(%d+) "(.*)" %[%d+%]$'
        if idx then
          table.insert(items, { idx = idx, name = name })
        end
      end
      if #items == 0 then
        notify('cargo asm failed:\n' .. tail(list.stderr, 15), vim.log.levels.ERROR)
        return done(nil)
      end

      local function pick(choice)
        if choice then
          done(vim.list_extend(vim.deepcopy(base), { '--rust', choice.idx }), root)
        else
          done(nil)
        end
      end

      local exact, related = {}, {}
      if word then
        local full = crate .. (module ~= '' and '::' .. module or '') .. '::' .. word
        for _, it in ipairs(items) do
          if it.name == full then
            return pick(it)
          end
          if it.name:match('::' .. word .. '$') then
            table.insert(exact, it)
          elseif it.name:find('%f[%w_]' .. word .. '%f[^%w_]') then
            table.insert(related, it)
          end
        end
      end
      if #exact == 1 then
        return pick(exact[1])
      end

      local pool = vim.list_extend(exact, related)
      if #pool == 0 then
        if word then
          notify(
            (
              '`%s` has no symbol of its own in this build: it was inlined into its caller. '
              .. 'Pick the caller (its asm interleaves this source), or mark it #[inline(never)].'
            ):format(word),
            vim.log.levels.WARN
          )
        end
        for _, it in ipairs(items) do
          if it.name:find(crate .. '::', 1, true) then
            table.insert(pool, it)
          end
        end
        if #pool == 0 then
          pool = items
        end
      end
      -- The crate's own functions first, shortest (least generic) names first.
      local own = '^' .. vim.pesc(crate) .. '::'
      table.sort(pool, function(a, b)
        local ao, bo = a.name:match(own) ~= nil, b.name:match(own) ~= nil
        if ao ~= bo then
          return ao
        end
        return #a.name < #b.name
      end)
      vim.ui.select(pool, {
        prompt = 'cargo asm item',
        format_item = function(it)
          return it.name
        end,
      }, pick)
    end)
  end)
end

-- Go ------------------------------------------------------------------------

-- Inside a module, build the whole package so sibling files and module-local
-- imports resolve; a lone file outside any module is built by itself.
local function go_cmd(file, done)
  local dir = vim.fs.dirname(file)
  local target = find_up('go.mod', file) and '.' or file
  done({ 'go', 'build', '-o', '/dev/null', '-gcflags=-S', target }, dir)
end

-- Local commands --------------------------------------------------------------

-- Offline commands per filetype. Add a filetype by adding an entry:
--   cmd    = list of args, where '%' is replaced by the file's absolute path,
--            or function(file, done) that calls done(args, cwd) (done(nil) cancels)
--   stderr = true when the tool prints its assembly to stderr
local clang = { cmd = { 'clang', '-O2', '-g', '-S', '-fno-asynchronous-unwind-tables', '-masm=intel', '-o', '-', '%' } }

local local_asm = {
  c = clang,
  cpp = clang,
  rust = { cmd = rust_cmd },
  go = { cmd = go_cmd, stderr = true },
  -- -fno-emit-bin keeps zig from writing a .o next to the source.
  zig = { cmd = { 'zig', 'build-obj', '-O', 'ReleaseFast', '-fno-emit-bin', '-femit-asm=/dev/stdout', '%' } },
}

-- Source line mapping --------------------------------------------------------

-- Each parser walks the asm output and returns { [asm_line] = { file, line } }
-- from the location markers the toolchain writes:
--   cargo asm --rust:  `// src/cpu.rs:52` before the instructions of that line
--   clang/zig with -g: `.file N "dir" "name"` tables and `.loc N line col`
--   go -gcflags=-S:    `(/abs/path/main.go:12)` on every instruction
local function parse_comments(lines)
  local map, cur = {}, nil
  for i, l in ipairs(lines) do
    local file, line = l:match '^%s*// (.-):(%d+)$'
    if file then
      cur = { file, tonumber(line) }
    elseif cur and not l:match '^[%w_.$]+:$' then
      map[i] = cur
    end
  end
  return map
end

local function parse_loc(lines)
  -- `.file N "name"` or `.file N "dir" "name" md5 ...`; a relative name is
  -- relative to its dir, or to the compile dir (the cwd) when none is given.
  local files, map, cur = {}, {}, nil
  for i, l in ipairs(lines) do
    local id, rest = l:match '^%s*%.file%s+(%d+)%s+(".*)$'
    if id then
      local strs = {}
      for s in rest:gmatch '"([^"]*)"' do
        table.insert(strs, s)
      end
      local dir, name = strs[2] and strs[1], strs[2] or strs[1]
      files[id] = (dir and not vim.startswith(name, '/')) and (dir .. '/' .. name) or name
    else
      local fid, line = l:match '^%s*%.loc%s+(%d+)%s+(%d+)'
      if fid then
        cur = (line ~= '0' and files[fid]) and { files[fid], tonumber(line) } or nil
      elseif cur and l:match '^%s+[%a]' and not l:match '^%s*%.' then
        map[i] = cur
      end
    end
  end
  return map
end

local function parse_go(lines)
  local map = {}
  for i, l in ipairs(lines) do
    local file, line = l:match '%(([^()]+%.go):(%d+)%)'
    if file then
      map[i] = { file, tonumber(line) }
    end
  end
  return map
end

local line_parsers = { rust = parse_comments, c = parse_loc, cpp = parse_loc, zig = parse_loc, go = parse_go }

local match_ns = vim.api.nvim_create_namespace 'asm-local-line-match'

-- Highlights the asm lines of the source line under the cursor and the source
-- line of the asm line under the cursor, in both directions.
local function link_lines(source_buf, asm_buf, file, cwd, map)
  local function resolve(p)
    p = vim.fn.expand(p)
    if not vim.startswith(p, '/') then
      p = cwd .. '/' .. p
    end
    return vim.fs.normalize(realpath(p))
  end
  file = vim.fs.normalize(realpath(file))
  -- Set per run: a colorscheme change clears highlight groups.
  vim.api.nvim_set_hl(0, 'AsmLineMatch', { link = 'Visual', default = true })

  local src_to_asm, asm_to_src, seen = {}, {}, {}
  for asm_line, loc in pairs(map) do
    local path = seen[loc[1]]
    if path == nil then
      path = resolve(loc[1])
      seen[loc[1]] = path
    end
    if path == file then
      src_to_asm[loc[2]] = src_to_asm[loc[2]] or {}
      table.insert(src_to_asm[loc[2]], asm_line)
      asm_to_src[asm_line] = loc[2]
    end
  end
  for _, l in pairs(src_to_asm) do
    table.sort(l)
  end

  local group = vim.api.nvim_create_augroup('AsmLineMatch' .. asm_buf, { clear = true })
  if vim.tbl_isempty(asm_to_src) then
    return
  end

  local function mark(buf, lines)
    vim.api.nvim_buf_clear_namespace(buf, match_ns, 0, -1)
    for _, l in ipairs(lines or {}) do
      pcall(vim.api.nvim_buf_set_extmark, buf, match_ns, l - 1, 0, { line_hl_group = 'AsmLineMatch' })
    end
  end

  vim.api.nvim_create_autocmd('CursorMoved', {
    group = group,
    buffer = source_buf,
    callback = function()
      if not vim.api.nvim_buf_is_valid(asm_buf) then
        return true
      end
      local lines = src_to_asm[vim.fn.line '.']
      mark(asm_buf, lines)
      local win = vim.fn.bufwinid(asm_buf)
      if lines and win ~= -1 then
        local top, bot = vim.fn.line('w0', win), vim.fn.line('w$', win)
        for _, l in ipairs(lines) do
          if l >= top and l <= bot then
            return
          end
        end
        vim.api.nvim_win_set_cursor(win, { lines[1], 0 })
        vim.api.nvim_win_call(win, function()
          vim.cmd 'normal! zz'
        end)
      end
    end,
  })
  vim.api.nvim_create_autocmd('CursorMoved', {
    group = group,
    buffer = asm_buf,
    callback = function()
      if vim.api.nvim_buf_is_valid(source_buf) then
        local l = asm_to_src[vim.fn.line '.']
        mark(source_buf, l and { l } or nil)
      end
    end,
  })
end

-- One scratch asm buffer per source buffer, reused across runs.
local scratch = {}

local function show_asm(source_buf, title, lines)
  local buf = scratch[source_buf]
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then
    buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = 'hide'
    vim.bo[buf].filetype = 'asm'
    scratch[source_buf] = buf
  end
  pcall(vim.api.nvim_buf_set_name, buf, 'asm://' .. title)
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  local win = vim.fn.bufwinid(buf)
  if win == -1 then
    vim.cmd 'vsplit'
    vim.api.nvim_win_set_buf(0, buf)
  else
    vim.api.nvim_set_current_win(win)
  end
end

local function local_compile()
  local source_buf = vim.api.nvim_get_current_buf()
  local ft = vim.bo.filetype
  local entry = local_asm[ft]
  if not entry then
    notify(("No local asm command for filetype '%s'. Add one to local_asm in lua/plugins/lang/asm/asm.lua."):format(ft), vim.log.levels.WARN)
    return
  end

  local file = vim.api.nvim_buf_get_name(source_buf)
  if file == '' then
    notify('Buffer has no file on disk', vim.log.levels.ERROR)
    return
  end
  if vim.bo[source_buf].modified then
    notify('Buffer has unsaved changes; compiling the saved file', vim.log.levels.WARN)
  end

  local function run(cmd, cwd)
    if not cmd then
      return
    end
    cwd = cwd or vim.fs.dirname(file)
    sh(cmd, { cwd = cwd }, function(res)
      local out = entry.stderr and res.stderr or res.stdout
      if res.code ~= 0 then
        out = (res.stderr ~= '' and res.stderr) or out
        notify(cmd[1] .. ' exited with code ' .. res.code, vim.log.levels.ERROR)
      end
      local lines = vim.split(out or '', '\n', { trimempty = true })
      show_asm(source_buf, vim.fn.fnamemodify(file, ':t'), lines)
      local parse = line_parsers[ft]
      if parse and res.code == 0 then
        link_lines(source_buf, scratch[source_buf], file, cwd, parse(lines))
      end
    end)
  end

  if type(entry.cmd) == 'function' then
    entry.cmd(file, run)
  else
    run(vim.tbl_map(function(arg)
      return arg == '%' and file or arg
    end, entry.cmd))
  end
end

-- Godbolt -------------------------------------------------------------------

-- Godbolt compiler per Neovim filetype. `lang` is the Compiler Explorer
-- language id; compiler ids are listed at https://godbolt.org/api/compilers/<lang>
-- and only need bumping when a newer release is wanted.
local godbolt = {
  c = { lang = 'c', compiler = 'cclang2310', flags = '-O2' }, -- x86-64 clang 23.1.0
  cpp = { lang = 'c++', compiler = 'clang2310', flags = '-O2' }, -- x86-64 clang 23.1.0
  rust = { lang = 'rust', compiler = 'r1990', flags = '-C opt-level=3' }, -- rustc 1.99.0
  go = { lang = 'go', compiler = 'gl1260', flags = '' }, -- x86-64 gc 1.26.0 (optimizes by default)
  zig = { lang = 'zig', compiler = 'z0170', flags = '-O ReleaseFast' }, -- zig 0.17.0
}

-- Godbolt sees one file only. These detect files that need the rest of their
-- project (other modules, sibling files, dependencies) to compile.
local needs_project = {
  rust = function(file, text)
    local manifest = find_up('Cargo.toml', file)
    if not manifest then
      return false
    end
    if text:find '%f[%w_]crate::' or text:find '%f[%w_]super::' or text:find '%f[%w_]mod%s+[%w_]+%s*;' then
      return true
    end
    local in_deps = false
    for _, line in ipairs(vim.fn.readfile(manifest)) do
      local header = line:match '^%s*%[([^%]]+)%]'
      if header then
        local dep = header:match 'dependencies%.([%w_-]+)$'
        if dep and text:find('%f[%w_]' .. dep:gsub('-', '_') .. '::') then
          return true
        end
        in_deps = header:match 'dependencies$' ~= nil
      elseif in_deps then
        local dep = line:match '^%s*([%w_-]+)%s*='
        if dep and text:find('%f[%w_]' .. dep:gsub('-', '_') .. '::') then
          return true
        end
      end
    end
    return false
  end,
  go = function(file, text)
    local gomod = find_up('go.mod', file)
    if not gomod then
      return false
    end
    for name, kind in vim.fs.dir(vim.fs.dirname(file)) do
      if kind == 'file' and name:match '%.go$' and not name:match '_test%.go$' and name ~= vim.fs.basename(file) then
        return true
      end
    end
    -- Standard library import paths never contain a dot in their first
    -- element; anything else, or a path under this module, is project code.
    local module = table.concat(vim.fn.readfile(gomod), '\n'):match 'module%s+([^%s]+)'
    local imports = text:match '^(.-)\nfunc%s' or text
    for path in imports:gmatch '"([^"\n]+)"' do
      if path:match '^[^/]+%.' or (module and (path == module or vim.startswith(path, module .. '/'))) then
        return true
      end
    end
    return false
  end,
}

-- Passing compiler= and flags= skips the plugin's language/compiler/flags
-- prompts, so the compiler follows the buffer's filetype. Filetypes missing
-- from `godbolt` fall back to the plugin's own extension-based prompts.
local function godbolt_compile(line1, line2)
  local entry = godbolt[vim.bo.filetype]
  local fargs = entry and { 'compiler=' .. entry.compiler, 'flags=' .. entry.flags } or {}
  require('compiler-explorer').compile({ line1 = line1, line2 = line2, fargs = fargs, bang = false }, false)
end

local function compile_buffer()
  local check = needs_project[vim.bo.filetype]
  local file = vim.api.nvim_buf_get_name(0)
  if check and file ~= '' and check(file, table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')) then
    notify 'This file needs the rest of its project, which godbolt cannot see; compiling locally.'
    return local_compile()
  end
  godbolt_compile(1, vim.api.nvim_buf_line_count(0))
end

local languages = {}
for _, e in pairs(godbolt) do
  languages[e.lang] = { compiler = e.compiler, compiler_flags = e.flags }
end

return {
  {
    'krady21/compiler-explorer.nvim',
    cmd = { 'CECompile', 'CECompileLive', 'CEFormat', 'CEAddLibrary', 'CELoadExample', 'CEOpenWebsite', 'CEDeleteCache' },
    keys = {
      { '<leader>ae', compile_buffer, mode = 'n', desc = 'Asm: Compile buffer (godbolt)' },
      {
        '<leader>av',
        function()
          local a, b = vim.fn.line 'v', vim.fn.line '.'
          vim.api.nvim_feedkeys(vim.keycode '<Esc>', 'nx', false)
          godbolt_compile(math.min(a, b), math.max(a, b))
        end,
        mode = 'x',
        desc = 'Asm: Compile selection (godbolt)',
      },
    },
    opts = {
      infer_lang = true,
      line_match = { highlight = true, jump = false },
      split = 'vsplit',
      languages = languages,
    },
  },
  {
    dir = vim.fn.stdpath 'config' .. '/lua/plugins/lang/asm',
    name = 'asm-local',
    init = function()
      -- Neovim's default .s/.S detection can pick other assembler syntaxes;
      -- pin them to asm everywhere, including target/ and build/ output.
      vim.filetype.add { extension = { s = 'asm', S = 'asm' } }
    end,
    keys = {
      { '<leader>al', local_compile, mode = 'n', desc = 'Asm: Compile locally (offline)' },
    },
  },
}
