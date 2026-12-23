-- One bottom split shared by all commands. Each command gets its own terminal
-- buffer: finished ones are dropped by the next run, running ones (serve,
-- queue:work …) stay alive in the background.
local M = {}

---@class ArtisanTerm
---@field buf integer
---@field title string
---@field running boolean

---@type table<string, ArtisanTerm>
local terms = {}
---@type { win?: integer, term?: ArtisanTerm }
local state = {}

local function win_valid()
    return state.win ~= nil
        and vim.api.nvim_win_is_valid(state.win)
        and state.term ~= nil
        and vim.api.nvim_win_get_buf(state.win) == state.term.buf
end

--- Hide the split; the terminal is kept.
function M.close()
    if win_valid() then
        if #vim.api.nvim_tabpage_list_wins(0) == 1 then
            -- The last window can't be closed: show the alternate buffer instead.
            vim.cmd('silent! buffer #')
        else
            pcall(vim.api.nvim_win_hide, state.win)
        end
    end
    state.win = nil
end

--- Show `term` in the bottom split of the current tab and focus it.
---@param term ArtisanTerm
local function show(term)
    if
        win_valid()
        and vim.api.nvim_win_get_tabpage(state.win) == vim.api.nvim_get_current_tabpage()
    then
        vim.api.nvim_set_current_win(state.win)
    else
        if win_valid() then
            pcall(vim.api.nvim_win_hide, state.win)
        end
        local size = require('artisan.config').options.terminal.size
        vim.cmd(('botright %dsplit'):format(size))
        state.win = vim.api.nvim_get_current_win()
    end
    vim.api.nvim_win_set_buf(state.win, term.buf)
    state.term = term
    for opt, val in pairs({
        number = false,
        relativenumber = false,
        signcolumn = 'no',
        list = false,
        winfixheight = true,
        winbar = ' ' .. term.title:gsub('%%', '%%%%'),
    }) do
        vim.api.nvim_set_option_value(opt, val, { scope = 'local', win = state.win })
    end
end

local function enter_mode()
    if require('artisan.config').options.terminal.start_insert then
        vim.cmd.startinsert()
        return
    end
    -- The argument prompt or picker may have left insert mode on.
    vim.cmd.stopinsert()
    -- A terminal follows its output only while the cursor is on the last line.
    vim.cmd('normal! G')
end

--- Hide the split when visible, show the last output otherwise.
---@return boolean ok false when there is no output to show
function M.toggle()
    if win_valid() then
        M.close()
        return true
    end
    if not (state.term and vim.api.nvim_buf_is_valid(state.term.buf)) then
        return false
    end
    show(state.term)
    return true
end

--- Run `cmd` in the bottom split. If the same command is still running, its
--- terminal is shown instead of starting it twice.
---@param cmd string[]
---@param opts { cwd: string, title: string }
function M.run(cmd, opts)
    local key = opts.cwd .. '\n' .. table.concat(cmd, '\n')
    local existing = terms[key]
    if existing and existing.running and vim.api.nvim_buf_is_valid(existing.buf) then
        show(existing)
        enter_mode()
        return
    end

    local term = { buf = vim.api.nvim_create_buf(false, false), title = opts.title, running = true }
    show(term)
    for k, t in pairs(terms) do
        if not t.running or not vim.api.nvim_buf_is_valid(t.buf) then
            pcall(vim.api.nvim_buf_delete, t.buf, { force = true })
            terms[k] = nil
        end
    end
    terms[key] = term

    local ok, job = pcall(vim.fn.jobstart, cmd, {
        term = true,
        cwd = opts.cwd,
        on_exit = function()
            term.running = false
            -- In terminal mode the next key would close the finished terminal
            -- and lose its output.
            if vim.api.nvim_get_current_buf() == term.buf then
                vim.cmd.stopinsert()
            end
        end,
    })
    if not ok or job <= 0 then
        term.running = false
        M.close()
        vim.notify('artisan.nvim: failed to start ' .. table.concat(cmd, ' '), vim.log.levels.ERROR)
        return
    end

    vim.b[term.buf].artisan_root = opts.cwd
    vim.keymap.set('n', 'q', M.close, {
        buffer = term.buf,
        nowait = true,
        silent = true,
        desc = 'Hide artisan output',
    })
    enter_mode()
end

return M
