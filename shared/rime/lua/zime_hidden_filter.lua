-- ZIME hidden candidates filter
-- Reads `<Rime user dir>/zime-hidden-candidates.txt` (one word per line) and
-- drops matching candidates from the stream. Reloaded on every Rime deploy.

local M = {}

local function load_hidden(env)
    local hidden = {}
    local dir = nil
    if rime_api and rime_api.get_user_data_dir then
        local ok, value = pcall(rime_api.get_user_data_dir, rime_api)
        if ok then dir = value end
    end
    if dir then
        local file = io.open(dir .. "/zime-hidden-candidates.txt", "r")
        if file then
            for line in file:lines() do
                local word = line:match("^%s*(.-)%s*$")
                if word ~= "" and word:sub(1, 1) ~= "#" then
                    hidden[word] = true
                end
            end
            file:close()
        end
    end
    env.zime_hidden = hidden
end

function M.init(env)
    load_hidden(env)
end

function M.func(input, env)
    local hidden = env.zime_hidden
    if not hidden or next(hidden) == nil then
        for cand in input:iter() do
            yield(cand)
        end
        return
    end
    for cand in input:iter() do
        if not hidden[cand.text] then
            yield(cand)
        end
    end
end

return M
