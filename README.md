# artisan.nvim

Run Laravel's `php artisan` from Neovim. Output opens in a terminal split at the bottom.

Requires Neovim >= 0.11. [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim) is optional; without it the menu uses `vim.ui.select`.

## Usage

| Command | Action |
|---|---|
| `:Artisan` | Pick one of the project's commands from a menu |
| `:Artisan migrate --seed` | Run a command directly |
| `:Artisan!` | Reload the command list first (after adding a command or package) |

- `<Tab>` completes command names and then their `--options`.
- When you pick a command with required arguments (e.g. `make:model`), you are asked for them. You can type flags there too. `<Esc>` cancels.
- Quotes group words. Backslashes are literal: `:Artisan db:seed --class=Database\Seeders\UserSeeder`.
- The project is found by looking for the `artisan` file above the current file, then above the cwd.

### Output split

The split is a real terminal, so confirmations, `tinker` and `serve` work. It opens in normal mode and follows the output until you move the cursor up.

- Press `i` to type into the command (`tinker`, confirmations) and `<C-\><C-n>` to go back to normal mode. Set `terminal.start_insert = true` to open ready to type.
- `q` (normal mode) hides the split, even while the command is running.
- `require('artisan').toggle()` hides the split or shows the last output again.
- Running commands such as `serve` stay alive in the background when you run something else. Run the same command again to return to it.

## Setup

`setup()` is optional. Defaults:

```lua
require('artisan').setup({
    -- Command prefix: a list, or function(root) returning a list
    cmd = { 'php', 'artisan' },
    -- 'telescope' | 'select'
    picker = 'telescope',
    terminal = {
        size = 15,
        -- true: open in terminal mode, ready to type
        start_insert = false,
    },
})

vim.keymap.set('n', '<leader>aa', '<cmd>Artisan<cr>', { desc = 'Artisan' })
vim.keymap.set('n', '<leader>ao', function()
    require('artisan').toggle()
end, { desc = 'Artisan: toggle output' })
```

Docker Compose or Sail:

```lua
cmd = { 'docker', 'compose', 'exec', 'app', 'php', 'artisan' }
cmd = { './vendor/bin/sail', 'artisan' }
```

## Development

`./scripts/test.sh` runs the tests and `stylua .` formats the code.
