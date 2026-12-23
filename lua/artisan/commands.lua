local project = require('artisan.project')

local M = {}

---@class ArtisanCommand
---@field name string
---@field desc string
---@field args string argument part of the usage line, e.g. "<name> [<path>]"
---@field required boolean has at least one required argument
---@field options string[] long options, e.g. "--force"

---@type table<string, ArtisanCommand[]> command list per project root
local cache = {}

--- Parse the output of `artisan list --format=json`.
---@param stdout string
---@return ArtisanCommand[]|nil
function M.parse(stdout)
    -- PHP may print warnings before the JSON.
    local start = stdout:find('{"', 1, true)
    if not start then
        return nil
    end
    local ok, json = pcall(vim.json.decode, stdout:sub(start), {
        luanil = { object = true, array = true },
    })
    if not ok or type(json) ~= 'table' or type(json.commands) ~= 'table' then
        return nil
    end

    local items = {}
    for _, c in ipairs(json.commands) do
        if not c.hidden and not vim.startswith(c.name, '_') then
            local def = c.definition or {}
            local required = false
            for _, arg in pairs(def.arguments or {}) do
                required = required or arg.is_required == true
            end
            local options = {}
            for _, opt in pairs(def.options or {}) do
                options[#options + 1] = opt.name
            end
            table.sort(options)
            -- Decoded objects lose their key order, the usage line keeps it.
            local args = {}
            for word in ((c.usage or {})[1] or ''):gmatch('%S+') do
                if word:find('<', 1, true) then
                    args[#args + 1] = word
                end
            end
            items[#items + 1] = {
                name = c.name,
                desc = c.description or '',
                args = table.concat(args, ' '),
                required = required,
                options = options,
            }
        end
    end
    return items
end

local function start(root, on_exit)
    return pcall(vim.system, project.command(root, { 'list', '--format=json' }), {
        cwd = root,
        text = true,
        env = { NO_COLOR = '1' },
    }, on_exit)
end

--- Command list of `root`, loaded in the background when not cached.
---@param root string
---@param on_done fun(items: ArtisanCommand[]|nil, err?: string)
function M.load(root, on_done)
    if cache[root] then
        return on_done(cache[root])
    end
    local ok, err = start(
        root,
        vim.schedule_wrap(function(res)
            local items = res.code == 0 and M.parse(res.stdout or '') or nil
            if items then
                cache[root] = items
                return on_done(items)
            end
            local out = vim.trim((res.stderr or '') .. '\n' .. (res.stdout or ''))
            on_done(nil, out ~= '' and out or ('exit code ' .. res.code))
        end)
    )
    if not ok then
        on_done(nil, tostring(err))
    end
end

--- Blocking variant for command-line completion. Empty list on failure.
---@param root string
---@return ArtisanCommand[]
function M.load_sync(root)
    if not cache[root] then
        local ok, proc = start(root)
        if ok then
            local res = proc:wait(5000)
            cache[root] = res.code == 0 and M.parse(res.stdout or '') or nil
        end
    end
    return cache[root] or {}
end

---@param root string
function M.clear(root)
    cache[root] = nil
end

--- Split a command line into arguments. Quotes group words; backslashes are
--- literal, so class names (App\Models\User) need no escaping.
---@param str string
---@return string[]
function M.split_args(str)
    local args, current, quote = {}, nil, nil
    for ch in str:gmatch('.') do
        if quote then
            if ch == quote then
                quote = nil
            else
                current = current .. ch
            end
        elseif ch == '"' or ch == "'" then
            quote = ch
            current = current or ''
        elseif ch:match('%s') then
            if current then
                args[#args + 1] = current
                current = nil
            end
        else
            current = (current or '') .. ch
        end
    end
    if current then
        args[#args + 1] = current
    end
    return args
end

return M
