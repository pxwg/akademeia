return function(root)
  root = vim.uv.fs_realpath(root) or vim.fs.normalize(root)
  local notes = root .. "/notes"
  local name = "akademeia-ospero"
  local group = vim.api.nvim_create_augroup(name .. ":" .. root, { clear = true })
  local titles_key = name .. ".titles:" .. root
  local titles = package.loaded[titles_key]
  local titles_path = root .. "/.ospero/ospero/lit/nvim/titles.lua"
  if not titles and vim.uv.fs_stat(titles_path) then
    titles = dofile(titles_path)
    package.loaded[titles_key] = titles
  end

  local function notify(message)
    vim.notify(message, vim.log.levels.ERROR, { title = "Akademeia" })
  end

  local function source(buf)
    local path = vim.api.nvim_buf_get_name(buf)
    return vim.startswith(path, notes .. "/") and vim.endswith(path, ".typ")
  end

  local function start(buf, attach)
    if not vim.uv.fs_stat(root .. "/.ospero/ospero/dune-project") then
      notify("Run git submodule update --init before starting Ospero")
      return
    end
    return vim.lsp.start({
      name = name,
      root_dir = root,
      cmd = {
        "opam",
        "exec",
        "--",
        "dune",
        "exec",
        "--root",
        root .. "/.ospero",
        "--no-print-directory",
        "./card_lsp.exe",
        "--",
        root,
      },
      get_language_id = function()
        return "typst"
      end,
      handlers = {
        ["ospero/titles"] = function(_, params)
          local target = vim.uri_to_bufnr(params.uri)
          if titles and vim.api.nvim_buf_is_loaded(target) and vim.lsp.util.buf_versions[target] == params.version then
            titles.update(target, params.spans)
          end
        end,
      },
    }, { bufnr = buf, attach = attach })
  end

  local function ready(buf, attach)
    local id = start(buf, attach)
    local client = id and vim.lsp.get_client_by_id(id)
    if not client then
      return
    end
    if
      not client.initialized
      and not vim.wait(5000, function()
        return client.initialized or client:is_stopped()
      end, 25)
    then
      notify("Ospero is still starting")
    elseif client.initialized then
      return client
    else
      notify("Ospero failed to start. See :LspLog")
    end
  end

  local function owns_tinymist(client)
    return client.config._akademeia_root == root
  end

  local function start_tinymist(buf)
    if vim.fn.executable("tinymist") ~= 1 then
      return
    end
    local settings = {
      rootPath = root,
      projectResolution = "singleFile",
      exportPdf = "never",
      typstExtraArgs = { "--root", root },
    }
    local id = vim.lsp.start({
      name = "tinymist",
      cmd = { "tinymist" },
      root_dir = root,
      _akademeia_root = root,
      settings = settings,
      init_options = settings,
    }, { bufnr = buf, reuse_client = owns_tinymist })
    if id then
      for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf, name = "tinymist" })) do
        if not owns_tinymist(client) then
          vim.lsp.buf_detach_client(buf, client.id)
          vim.diagnostic.reset(vim.lsp.diagnostic.get_namespace(client.id), buf)
          vim.diagnostic.reset(vim.lsp.diagnostic.get_namespace(client.id, true), buf)
        end
      end
    end
  end

  local function create_card(id, title)
    vim.fn.mkdir(notes, "p")
    if vim.uv.fs_realpath(notes) ~= notes then
      return notify("Cannot create cards in " .. notes)
    end
    local manual = id ~= nil
    local stamp = id or os.date("%Y%m%dT%H%M%S")
    local index, file, fd = 0
    repeat
      id = stamp .. (index == 0 and "" or "-" .. index)
      file = notes .. "/" .. id .. ".typ"
      local err, code
      fd, err, code = vim.uv.fs_open(file, "wx", 438)
      if not fd and (manual or code ~= "EEXIST") then
        return notify(code == "EEXIST" and ("Card already exists: " .. id) or err)
      end
      index = index + 1
    until fd
    local text = ([[#import "/.ospero/card.typ": card-source, include-note
#show: card-source

/// tags = []
= %s <%s>


]]):format(title, id)
    local count, write_error = vim.uv.fs_write(fd, text, 0)
    local closed, close_error = vim.uv.fs_close(fd)
    if count ~= #text or not closed then
      vim.uv.fs_unlink(file)
      return notify(write_error or close_error or "Incomplete card write")
    end
    vim.cmd.edit({ args = { file } })
    vim.api.nvim_win_set_cursor(0, { 4, #"/// tags = [" })
  end

  local function new_card()
    vim.ui.input({ prompt = "Card path under notes/ (blank for timestamp): " }, function(path)
      if path == nil then
        return
      end
      path = vim.trim(path)
      local id
      if path ~= "" then
        id = path:gsub("^notes/", ""):gsub("%.typ$", "")
        if not id:match("^[A-Za-z0-9_][A-Za-z0-9_.%-]*$") then
          return notify("Enter a card filename using letters, digits, underscores, hyphens or dots")
        end
      end
      vim.ui.input({ prompt = "Card title: " }, function(title)
        title = vim.trim(title or "")
        if title == "" then
          return
        end
        if title:find("%c") then
          return notify("Enter a single-line title")
        end
        create_card(id, title)
      end)
    end)
  end

  local function find_card()
    local buf = vim.api.nvim_get_current_buf()
    local client = ready(buf, source(buf))
    if not client then
      return
    end
    client:request("workspace/symbol", { query = "" }, function(err, symbols)
      if err then
        return notify(err.message)
      end
      local items = {}
      for _, symbol in ipairs(symbols or {}) do
        local location = symbol.location
        local point = location.range.start
        items[#items + 1] = {
          text = symbol.name .. "  " .. symbol.containerName,
          file = vim.uri_to_fname(location.uri),
          pos = { point.line + 1, point.character },
        }
      end
      if #items == 0 then
        return vim.notify("No cards", vim.log.levels.INFO, { title = "Akademeia" })
      end
      local ok, snacks = pcall(require, "snacks")
      if ok then
        snacks.picker.pick({ title = "Cards", items = items, format = "text", preview = "file" })
        return
      end
      vim.ui.select(items, {
        prompt = "Cards",
        format_item = function(item)
          return item.text
        end,
      }, function(item)
        if item then
          vim.cmd.edit({ args = { item.file } })
          vim.api.nvim_win_set_cursor(0, item.pos)
        end
      end)
    end, buf)
  end

  local function delete_card()
    local buf = vim.api.nvim_get_current_buf()
    local win = vim.api.nvim_get_current_win()
    local file = vim.api.nvim_buf_get_name(buf)
    if vim.bo[buf].modified then
      return notify("Save the card before deleting it")
    end
    local client = ready(buf, true)
    if not client then
      return
    end
    local function stamp()
      local st = vim.uv.fs_lstat(file)
      if st and st.type == "file" and vim.uv.fs_realpath(file) == file then
        return { st.dev, st.ino, st.size, st.mtime, st.ctime }
      end
    end
    local function target()
      local response, err = client:request_sync(
        "ospero/deleteTarget",
        vim.lsp.util.make_position_params(win, client.offset_encoding),
        2000,
        buf
      )
      if not response or response.err or not response.result then
        notify(response and response.err and response.err.message or err or "Card unavailable")
        return
      end
      return response.result
    end
    local before = stamp()
    if not before then
      return notify("Deletion requires a saved card file")
    end
    local card = target()
    if not card then
      return
    end
    if vim.fn.confirm(("Delete %s (%s) and its contents?"):format(card.title, card.id), "&Delete\n&Cancel", 2) ~= 1 then
      return
    end
    if vim.api.nvim_get_current_buf() ~= buf or vim.bo[buf].modified or vim.api.nvim_buf_get_name(buf) ~= file then
      return notify("The card buffer changed")
    end
    local checked = target()
    if not checked then
      return
    end
    if checked.id ~= card.id or not vim.deep_equal(before, stamp()) then
      return notify("The card file changed")
    end
    local removed, err = vim.uv.fs_unlink(file)
    if not removed then
      return notify(err)
    end
    vim.api.nvim_buf_delete(buf, {})
  end

  local function preview_site()
    local script = root .. "/.ospero/preview"
    if not vim.uv.fs_stat(script) then
      return notify("Preview script missing: " .. script)
    end
    local output = root .. "/index.html"
    vim.notify("Building Akademeia preview...", vim.log.levels.INFO, { title = "Akademeia" })
    vim.system({ script, "--open", "--output", output }, { cwd = root, text = true }, function(res)
      vim.schedule(function()
        if res.code ~= 0 then
          notify((res.stderr and vim.trim(res.stderr) ~= "") and res.stderr or "Preview build failed")
        else
          vim.notify("Preview ready: " .. output, vim.log.levels.INFO, { title = "Akademeia" })
        end
      end)
    end)
  end

  local function setup(buf)
    if vim.bo[buf].buftype ~= "" then
      return
    end
    local card = source(buf)
    if not card then
      local cwd = vim.uv.cwd()
      local path = vim.api.nvim_buf_get_name(buf)
      local dashboard = vim.bo[buf].filetype == "hello" and path == root .. "/Dashboard"
      if (path ~= "" and not dashboard) or not (cwd == root or vim.startswith(cwd, root .. "/")) then
        return
      end
    end
    vim.keymap.set("n", "<leader>zn", new_card, { buffer = buf, desc = "New card" })
    vim.keymap.set("n", "<leader>zf", find_card, { buffer = buf, desc = "Find card" })
    vim.keymap.set("n", "<leader>zp", preview_site, { buffer = buf, desc = "Preview HTML site" })
    if card then
      vim.keymap.set("n", "<leader>zd", delete_card, { buffer = buf, desc = "Delete card" })
      vim.keymap.set("n", "<leader>oz", function()
        vim.lsp.buf.code_action({
          context = { only = { "refactor.rewrite.ospero.registerCard" } },
          apply = true,
        })
      end, { buffer = buf, desc = "Register child card" })
      -- vim.keymap.set("n", "grd", vim.lsp.buf.definition, { buffer = buf, desc = "Go to definition" })
      if vim.bo[buf].filetype == "typst" then
        vim.keymap.set("i", "@@", "@zk:", { buffer = buf, desc = "Insert card reference" })
        start(buf, true)
        start_tinymist(buf)
      end
    end
  end

  vim.api.nvim_create_autocmd({ "BufEnter", "FileType" }, {
    group = group,
    callback = function(event)
      setup(event.buf)
    end,
  })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(event)
      local client = vim.lsp.get_client_by_id(event.data.client_id)
      if client and client.name == "tinymist" and not owns_tinymist(client) and source(event.buf) then
        vim.schedule(function()
          if vim.api.nvim_buf_is_loaded(event.buf) then
            start_tinymist(event.buf)
          end
        end)
      end
    end,
  })
  if titles then
    local redraw_pending = false
    local function redraw()
      if redraw_pending then
        return
      end
      redraw_pending = true
      vim.schedule(function()
        redraw_pending = false
        titles.redraw()
      end)
    end
    local function configure_window()
      local win = vim.api.nvim_get_current_win()
      if source(vim.api.nvim_win_get_buf(win)) then
        vim.wo[win].conceallevel = 2
        vim.wo[win].concealcursor = "nvic"
      end
      redraw()
    end
    vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter" }, { group = group, callback = configure_window })
    vim.api.nvim_create_autocmd("WinClosed", { group = group, callback = redraw })
    local function redraw_card(event)
      if source(event.buf) then
        redraw()
      end
    end
    vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, { group = group, callback = redraw_card })
    vim.api.nvim_create_autocmd("OptionSet", {
      group = group,
      pattern = { "conceallevel", "concealcursor" },
      callback = redraw_card,
    })
    vim.api.nvim_create_autocmd({ "BufUnload", "LspDetach" }, {
      group = group,
      callback = function(event)
        local client = event.data and vim.lsp.get_client_by_id(event.data.client_id)
        if source(event.buf) and (event.event == "BufUnload" or (client and client.name == name)) then
          titles.clear(event.buf)
        end
      end,
    })
    configure_window()
  end
  setup(vim.api.nvim_get_current_buf())
end
