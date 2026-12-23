local commands = require('artisan.commands')
local project = require('artisan.project')

local M = {}

---@param opts? ArtisanConfig
function M.setup(opts)
    require('artisan.config').setup(opts)
end

---@return string|nil
local function find_root()
    local root = project.root()
    if not root then
        vim.notify(
            'artisan.nvim: not inside a Laravel project (no artisan file)',
            vim.log.levels.WARN
        )
    end
    return root
end

---@param root string
---@param args string[]
local function exec(root, args)
    require('artisan.terminal').run(project.command(root, args), {
        cwd = root,
        title = 'artisan ' .. table.concat(args, ' '),
    })
end

--- Run artisan with `args` (a command line, or a list of arguments).
---@param args string|string[]
function M.run(args)
    local root = find_root()
    if root then
        exec(root, type(args) == 'string' and commands.split_args(args) or args)
    end
end

--- Pick a command; asks for arguments when it has required ones.
function M.pick()
    local root = find_root()
    if not root then
        return
    end
    commands.load(root, function(items, err)
        if not items then
            vim.notify(
                'artisan.nvim: could not list commands\n' .. (err or ''),
                vim.log.levels.ERROR
            )
            return
        end
        require('artisan.picker').select(items, { prompt = 'Artisan' }, function(item)
            if not item.required then
                return exec(root, { item.name })
            end
            local prompt = ('artisan %s %s '):format(item.name, item.args)
            vim.ui.input({ prompt = prompt }, function(input)
                if input then
                    exec(root, vim.list_extend({ item.name }, commands.split_args(input)))
                end
            end)
        end)
    end)
end

--- :Artisan[!] [args]: no args opens the picker, ! reloads the command list first.
---@param args string
---@param reload? boolean
function M.artisan(args, reload)
    if reload then
        local root = project.root()
        if root then
            commands.clear(root)
        end
    end
    if vim.trim(args) == '' then
        return M.pick()
    end
    M.run(args)
end

--- Hide or show the last output.
function M.toggle()
    if not require('artisan.terminal').toggle() then
        vim.notify('artisan.nvim: no output to show', vim.log.levels.WARN)
    end
end

--- Completion for :Artisan: command names, then the options of the command.
---@param arglead string
---@param cmdline string
---@param cursorpos integer
---@return string[]
function M.complete(arglead, cmdline, cursorpos)
    local root = project.root()
    if not root then
        return {}
    end
    local typed = cmdline:sub(1, cursorpos):match('Artisan!?%s+(.*)$') or ''
    local words = commands.split_args(typed:sub(1, #typed - #arglead))
    local items = commands.load_sync(root)

    local candidates = {}
    if #words == 0 or (#words == 1 and words[1] == 'help') then
        for _, item in ipairs(items) do
            candidates[#candidates + 1] = item.name
        end
    else
        for _, item in ipairs(items) do
            if item.name == words[1] then
                candidates = item.options
            end
        end
    end
    return vim.tbl_filter(function(s)
        return vim.startswith(s, arglead)
    end, candidates)
end

return M
