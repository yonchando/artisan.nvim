local M = {}

-- vim.fs.root with a plain name would also match a folder called "artisan".
local function is_artisan(name, path)
    if name ~= 'artisan' then
        return false
    end
    local stat = vim.uv.fs_stat(vim.fs.joinpath(path, name))
    return stat ~= nil and stat.type == 'file'
end

--- Find the Laravel project root (folder containing the artisan file).
--- Without `path`: the project of the current buffer, then of the cwd.
---@param path? string file or directory to search upward from
---@return string|nil
function M.root(path)
    if path then
        return vim.fs.root(path, is_artisan)
    end
    if vim.b.artisan_root then
        return vim.b.artisan_root
    end
    local name = vim.api.nvim_buf_get_name(0)
    local root
    if vim.bo.buftype == '' and name ~= '' then
        root = vim.fs.root(name, is_artisan)
    end
    return root or vim.fs.root(vim.uv.cwd(), is_artisan)
end

--- Full command line: configured prefix + `args`.
---@param root string
---@param args string[]
---@return string[]
function M.command(root, args)
    local cmd = require('artisan.config').options.cmd
    if type(cmd) == 'function' then
        cmd = cmd(root)
    end
    return vim.list_extend(vim.deepcopy(cmd), args)
end

return M
