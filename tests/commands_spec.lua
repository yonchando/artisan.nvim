local commands = require('artisan.commands')
local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local json = vim.json.encode({
    commands = {
        { name = '_complete', description = 'internal' },
        { name = 'secret', description = 'x', hidden = true },
        {
            name = 'make:model',
            description = 'Create a model',
            usage = { 'make:model [-a|--all] [--path [PATH]] [--] <name> [<other>]' },
            definition = {
                arguments = {
                    name = { name = 'name', is_required = true },
                    other = { name = 'other', is_required = false },
                },
                options = { force = { name = '--force' }, all = { name = '--all' } },
            },
        },
        {
            name = 'route:list',
            description = 'List routes',
            usage = { 'route:list [--json]' },
            definition = { arguments = {}, options = { json = { name = '--json' } } },
        },
    },
})

T['parse'] = function()
    eq(commands.parse('PHP Warning: {oops} in x.php\n' .. json), {
        {
            name = 'make:model',
            desc = 'Create a model',
            args = '<name> [<other>]',
            required = true,
            options = { '--all', '--force' },
        },
        {
            name = 'route:list',
            desc = 'List routes',
            args = '',
            required = false,
            options = { '--json' },
        },
    })
end

T['parse rejects other output'] = function()
    eq(commands.parse('Could not open input file: artisan'), nil)
    eq(commands.parse('{"commands": [tru'), nil)
end

T['split_args'] = function()
    eq(commands.split_args('  migrate   --seed '), { 'migrate', '--seed' })
    eq(
        commands.split_args([[db:seed --class=Database\Seeders\UserSeeder]]),
        { 'db:seed', [[--class=Database\Seeders\UserSeeder]] }
    )
    eq(
        commands.split_args([[tinker --execute="echo 'a b';" '']]),
        { 'tinker', "--execute=echo 'a b';", '' }
    )
    eq(commands.split_args(''), {})
end

return T
