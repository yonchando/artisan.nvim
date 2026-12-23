local M = {}

--- Pick one item ({ name, desc }) with a Telescope dropdown or vim.ui.select.
---@param items ArtisanCommand[]
---@param opts { prompt: string }
---@param on_choice fun(item: ArtisanCommand)
function M.select(items, opts, on_choice)
    local width = 16
    for _, item in ipairs(items) do
        width = math.max(width, vim.fn.strdisplaywidth(item.name))
    end
    local function format(item)
        return vim.trim(item.name .. (' '):rep(width - #item.name + 1) .. item.desc)
    end

    local want_tel = require('artisan.config').options.picker == 'telescope'
    if not (want_tel and pcall(require, 'telescope')) then
        vim.ui.select(items, { prompt = opts.prompt, format_item = format }, function(item)
            if item then
                on_choice(item)
            end
        end)
        return
    end

    local pickers = require('telescope.pickers')
    local finders = require('telescope.finders')
    local conf = require('telescope.config').values
    local actions = require('telescope.actions')
    local action_state = require('telescope.actions.state')
    local themes = require('telescope.themes')

    pickers
        .new(themes.get_dropdown({}), {
            prompt_title = opts.prompt,
            finder = finders.new_table({
                results = items,
                entry_maker = function(item)
                    return {
                        value = item,
                        display = format(item),
                        ordinal = item.name .. ' ' .. item.desc,
                    }
                end,
            }),
            sorter = conf.generic_sorter({}),
            attach_mappings = function(prompt_bufnr)
                actions.select_default:replace(function()
                    local entry = action_state.get_selected_entry()
                    actions.close(prompt_bufnr)
                    if entry then
                        -- Defer so follow-up vim.ui.input isn't swallowed by the closing picker.
                        vim.schedule(function()
                            on_choice(entry.value)
                        end)
                    end
                end)
                return true
            end,
        })
        :find()
end

return M
