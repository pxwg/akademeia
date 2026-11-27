local root = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
dofile(root .. "/.ospero/nvim.lua")(root)
