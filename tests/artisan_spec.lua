local artisan = require('artisan')
local project = require('artisan.project')
local eq = MiniTest.expect.equality

local root, cwd, notify, input, select

-- A fake `artisan` run with sh, so the tests need no PHP.
local script = [[
if [ "$1" = list ]; then
  echo '{"commands":[{"name":"make:model","description":"m","usage":["make:model [--force] [--] <name>"],"definition":{"arguments":{"name":{"is_required":true}},"options":{"force":{"name":"--force"}}}},{"name":"about","description":"a","usage":["about"],"definition":{"arguments":[],"options":[]}}]}'
else
  echo "ran:$*:"
fi
]]

local T = MiniTest.new_set({
    hooks = {
        pre_case = function()
            cwd, notify, input, select = vim.uv.cwd(), vim.notify, vim.ui.input, vim.ui.select
            root = vim.uv.fs_realpath(vim.fn.tempname():match('.*/')) .. '/' .. vim.uv.hrtime()
            vim.fn.mkdir(root .. '/app/artisan', 'p')
            vim.fn.writefile(vim.split(script, '\n'), root .. '/artisan')
            vim.fn.chdir(root)
            artisan.setup({ cmd = { 'sh', 'artisan' }, picker = 'select' })
        end,
        post_case = function()
            vim.cmd('silent! only!')
            vim.cmd('enew!')
            vim.fn.chdir(cwd)
            vim.notify, vim.ui.input, vim.ui.select = notify, input, select
            vim.fn.delete(root, 'rf')
        end,
    },
})

local function wait_for(text)
    return vim.wait(3000, function()
        local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
        return table.concat(lines, '\n'):find(text, 1, true) ~= nil
    end)
end

T['root ignores folders named artisan'] = function()
    eq(project.root(root .. '/app'), root)
    eq(project.root(), root)
    eq(project.root(vim.fs.dirname(root)), nil)
end

T['command prefix as list or function'] = function()
    eq(project.command(root, { 'about' }), { 'sh', 'artisan', 'about' })
    eq(project.command(root, { 'about' }), { 'sh', 'artisan', 'about' }) -- config not mutated
    artisan.setup({
        cmd = function(r)
            return { 'x', r }
        end,
    })
    eq(project.command(root, { 'about' }), { 'x', root, 'about' })
end

T['complete'] = function()
    local function complete(lead, line)
        return artisan.complete(lead, line, #line)
    end
    eq(complete('mak', 'Artisan mak'), { 'make:model' })
    eq(complete('', 'Artisan '), { 'make:model', 'about' })
    eq(complete('--', 'Artisan make:model User --'), { '--force' })
    eq(complete('ab', 'Artisan help ab'), { 'about' })
end

T['run opens a bottom split, toggle hides and shows it'] = function()
    artisan.artisan('about --x "a b"')
    eq(#vim.api.nvim_tabpage_list_wins(0), 2)
    eq(vim.bo.buftype, 'terminal')
    eq(wait_for('ran:about --x a b:'), true)
    local buf = vim.api.nvim_get_current_buf()

    artisan.toggle()
    eq(#vim.api.nvim_tabpage_list_wins(0), 1)
    artisan.toggle()
    eq(vim.api.nvim_get_current_buf(), buf)

    -- The next command reuses the split.
    artisan.artisan('about second')
    eq(#vim.api.nvim_tabpage_list_wins(0), 2)
    eq(wait_for('ran:about second:'), true)
end

T['opens in normal mode and follows the output'] = function()
    vim.fn.writefile({ 'sleep 0.1; seq 1 60; echo end:' }, root .. '/artisan')
    artisan.artisan('about')
    eq(vim.api.nvim_get_mode().mode, 'nt')
    eq(wait_for('end:'), true)
    eq(vim.fn.line('.'), vim.fn.line('$'))
end

T['start_insert'] = function()
    local calls = 0
    local original = rawget(vim.cmd, 'startinsert')
    rawset(vim.cmd, 'startinsert', function()
        calls = calls + 1
    end)
    artisan.artisan('about one')
    local default_calls = calls
    artisan.setup({ cmd = { 'sh', 'artisan' }, terminal = { start_insert = true } })
    artisan.artisan('about two')
    rawset(vim.cmd, 'startinsert', original)
    eq({ default_calls, calls }, { 0, 1 })
end

local function pick(name)
    local picked = false
    vim.ui.select = function(items, _, cb)
        for _, item in ipairs(items) do
            if item.name == name then
                cb(item)
                picked = true
            end
        end
    end
    artisan.artisan('')
    vim.wait(3000, function()
        return picked
    end)
    eq(picked, true)
end

T['picker prompts only for required arguments'] = function()
    local prompt
    vim.ui.input = function(opts, cb)
        prompt = opts.prompt
        cb('User --force')
    end
    pick('about')
    eq(prompt, nil)
    eq(wait_for('ran:about:'), true)
    pick('make:model')
    eq(prompt, 'artisan make:model <name> ')
    eq(wait_for('ran:make:model User --force:'), true)
end

T['cancelled prompt runs nothing'] = function()
    vim.ui.input = function(_, cb)
        cb(nil)
    end
    pick('make:model')
    eq(#vim.api.nvim_tabpage_list_wins(0), 1)
end

T['warns outside a project'] = function()
    vim.fn.chdir('/')
    local msg
    vim.notify = function(m)
        msg = m
    end
    artisan.artisan('about')
    eq(msg:find('not inside a Laravel project', 1, true) ~= nil, true)
    eq(#vim.api.nvim_tabpage_list_wins(0), 1)
end

return T
