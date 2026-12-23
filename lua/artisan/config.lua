local M = {}

---@class ArtisanConfig
M.defaults = {
    -- Command prefix: a list, or function(root) returning a list.
    ---@type string[]|fun(root: string): string[]
    cmd = { 'php', 'artisan' },
    -- "telescope" (falls back to vim.ui.select when telescope is missing) | "select"
    picker = 'telescope',
    terminal = {
        -- Height of the bottom split.
        size = 15,
        -- Open in terminal mode, ready to type. Default: normal mode (press i to type).
        start_insert = false,
    },
}

M.options = vim.deepcopy(M.defaults)

function M.setup(opts)
    M.options = vim.tbl_deep_extend('force', vim.deepcopy(M.defaults), opts or {})
end

return M
