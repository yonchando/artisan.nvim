if vim.g.loaded_artisan_nvim then
    return
end
vim.g.loaded_artisan_nvim = true

vim.api.nvim_create_user_command('Artisan', function(o)
    require('artisan').artisan(o.args, o.bang)
end, {
    nargs = '*',
    bang = true,
    desc = 'Laravel: pick an artisan command, or run :Artisan <args> (! reloads the command list)',
    complete = function(arglead, cmdline, cursorpos)
        return require('artisan').complete(arglead, cmdline, cursorpos)
    end,
})
