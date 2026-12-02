-- Static dictionaries only: no PC learning/storage modules are loaded here.
local M = {translator = {}, aux_keys = {}, hint = {}, email = {}}
local email_input = '@email@'

function M.email.func(input, seg)
  if input ~= email_input then return end
  for _, domain in ipairs({'qq.com', '163.com', '126.com', 'gmail.com', 'outlook.com'}) do
    local candidate = Candidate('email_suffix', seg.start, seg._end, domain, '')
    candidate.preedit = ' '
    candidate.quality = 100
    yield(candidate)
  end
end

local function load_word_list(path, linked)
  -- Avoid the separate tiny-dictionary compilation that fails on this Android build.
  local file = io.open(path, "r")
  if not file then return {} end
  local ok, index = pcall(function()
    local result, seen, body = {}, {}, false
    for line in file:lines() do
      line = line:gsub("\r$", "")
      if body and line ~= "" and not (linked and line:match("^# source: ")) then
        local word, code, raw_weight = line:match("^([^\t]+)\t([a-y][a-z]*)\t([^\t]+)$")
        assert(word and #code <= 4 and not word:find("%c"))
        local length = utf8.len(word)
        local weight = tonumber(raw_weight)
        if linked then
          assert(length and length <= 64 and weight and weight >= 0 and weight < math.huge)
        else
          assert(#code == 4 and not code:find("z") and not word:find("%s"))
          assert(length and length >= 2 and length <= 10 and raw_weight == "1")
        end
        local key = code .. "\t" .. word
        if not seen[key] then
          seen[key] = true
          if not result[code] then result[code] = {} end
          local words = result[code]
          words[#words + 1] = { text = word, weight = weight, order = #words + 1 }
        end
      elseif line == "..." then
        body = true
      end
    end
    assert(body)
    for _, words in pairs(result) do
      table.sort(words, function(a, b)
        if not linked then return a.text < b.text end
        if a.weight ~= b.weight then return a.weight > b.weight end
        return a.order < b.order
      end)
      for i, entry in ipairs(words) do words[i] = entry.text end
    end
    return result
  end)
  file:close()
  if not ok then log.error("Mobile word list invalid"); return {} end
  return index
end

function M.translator.init(env)
  env.base = Component.Translator(env.engine, "translator", "table_translator")
  env.permanent = load_word_list(rime_api.get_user_data_dir() .. "/mobile_shared.dict.yaml")
  local linked_path = rime_api.get_shared_data_dir() .. "/mobile_linked.dict.yaml"
  env.linked = load_word_list(linked_path, true)
  env.linked_update = env.engine.context.option_update_notifier:connect(function(_, option)
    if option == "_mobile_linked_dictionary_changed" then env.linked = load_word_list(linked_path, true) end
  end)
end

function M.translator.fini(env)
  if env.linked_update then env.linked_update:disconnect() end
end

function M.translator.func(input, seg, env)
  if not seg:has_tag("abc") or seg:has_tag("flypy_aux") then return end
  local base = env.base:query(input, seg)
  local seen, pending = {}, nil
  if base then
    for cand in base:iter() do
      if cand.type == "completion" then pending = cand; break end
      seen[cand.text] = true
      yield(cand)
    end
  end
  for _, dictionary in ipairs({env.permanent, env.linked}) do
    for _, word in ipairs(dictionary[input] or {}) do
      if not seen[word] then
        seen[word] = true
        yield(Candidate("mobile_permanent", seg.start, seg._end, word, ""))
      end
    end
  end
  if pending then
    if not seen[pending.text] then seen[pending.text] = true; yield(pending) end
    for cand in base:iter() do
      if not seen[cand.text] then seen[cand.text] = true; yield(cand) end
    end
  end
end

function M.hint.init(env)
  env.reverse = ReverseLookup("wubi86_jidian")
end

function M.hint.func(translation, env)
  local seg = env.engine.context.composition:back()
  for cand in translation:iter() do
    if seg and seg:has_tag("flypy_aux") then
      cand = ShadowCandidate(cand, cand.type, cand.text, env.reverse:lookup(cand.text), false)
    end
    if env.engine.context.input ~= email_input or cand.type == 'email_suffix' then yield(cand) end
  end
end

function M.aux_keys.init(env)
  env.engine.context:set_option('mobile_english', env.engine.context:get_option('ascii_mode'))
  local function restore(ctx)
    if env.email_ascii ~= nil then
      local ascii = env.email_ascii
      env.email_ascii = nil
      ctx:set_option('ascii_mode', ascii)
    end
  end
  env.email_commit = env.engine.context.commit_notifier:connect(restore)
  env.email_update = env.engine.context.update_notifier:connect(function(ctx)
    if ctx.input == '' then restore(ctx) end
  end)
  env.email_option = env.engine.context.option_update_notifier:connect(function(ctx, option)
    if env.email_ascii ~= nil and option:sub(1, 10) == '_keyboard_' then ctx:clear() end
    -- Trime reapplies each keyboard's ASCII default after returning to it.
    if option == 'ascii_mode' and env.email_ascii == nil
        and ctx:get_option('ascii_mode') ~= ctx:get_option('mobile_english') then
      ctx:set_option('ascii_mode', ctx:get_option('mobile_english'))
      return
    end
    if option == 'ascii_mode' and ctx:get_option('ascii_mode') then
      ctx:set_option('full_shape', false)
    end
  end)
end

function M.aux_keys.fini(env)
  if env.email_update then env.email_update:disconnect() end
  if env.email_commit then env.email_commit:disconnect() end
  if env.email_option then env.email_option:disconnect() end
end

function M.aux_keys.func(key, env)
  local ctx = env.engine.context
  if not key:release() and env.email_ascii ~= nil then ctx:clear() end
  if not key:release() and key.keycode == 0xffc7 then
    ctx:clear()
    local ascii = not ctx:get_option('mobile_english')
    ctx:set_option('mobile_english', ascii)
    ctx:set_option('ascii_mode', ascii)
    return 1
  end
  if not key:release() and key.keycode == 0xffc9 then
    ctx:clear()
    local ascii = ctx:get_option('mobile_english')
    ctx:set_option('ascii_mode', ascii)
    local keyboard = ascii and '_keyboard_letter' or '_keyboard_.default'
    ctx:set_option(keyboard, not ctx:get_option(keyboard))
    return 1
  end
  if not key:release() and not key:ctrl() and not key:alt() and not key:super()
      and key.keycode == 0xffc8 then
    ctx:clear()
    env.engine:commit_text('@')
    env.email_ascii = ctx:get_option('ascii_mode')
    ctx:set_option('ascii_mode', false)
    ctx:push_input(email_input)
    return 1
  end
  if not key:release() and not key:ctrl() and not key:alt() and not key:super()
      and not ctx:get_option('ascii_mode') and key.keycode == 0xff1b then
    ctx:clear()
    return 1
  end
  if not key:release() and not key:ctrl() and not key:alt() and not key:super()
      and not ctx:get_option("ascii_mode") and ctx.input:sub(1, 1) == "z" then
    if key.keycode == 39 then ctx:push_input("'"); return 1 end
    if key.keycode == 0xff1b then ctx:clear(); return 1 end
  end
  return 2
end

return M
