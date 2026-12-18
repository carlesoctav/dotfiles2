local M = {}

local did_setup = false

M.setup = function()
    if did_setup then
        return
    end
    did_setup = true

    local jet = require("jet")
    assert(jet.did_setup(), 'jet.nvim has not done setup; run `require("jet").setup({})` before loading jet.woxi')

    jet.hooks.on_kernel_init.set_woxi_ft = function(k)
        local lang = (k.spec and k.spec.language)
            or (k.kernel_info and k.kernel_info.language_info and k.kernel_info.language_info.name)
        if lang == "wolfram" then
            k.filetype = "wolfram"
            local orig_handle_image_msg = k.handle_image_msg
            k.handle_image_msg = function(self, msg)
                local data = msg.content and msg.content.data
                if data and data["text/plain"] and data["text/plain"] ~= "" then
                    return
                end
                return orig_handle_image_msg(self, msg)
            end
        end
    end

    local img_cfg = require("jet.core.config").options.image
    local prev_handler = img_cfg.handler
    img_cfg.handler = function(data, mime, filepath)
        if mime.subtype == "svg" then
            local res = vim.system(
                { "rsvg-convert", "-z", "3", "-f", "png", "-o", filepath },
                { stdin = data }
            ):wait()
            return res.code == 0 and filepath or false
        end
        if prev_handler then
            return prev_handler(data, mime, filepath)
        end
    end
end

return M
