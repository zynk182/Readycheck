addon.name      = 'readycheck'
addon.author    = 'Kegfreak'
addon.version   = '1.1.5'
addon.desc      = 'Simple party-chat ready check for CatEyeXI parties.'

require('common')

local imgui = require('imgui')
local ImGuiCond_FirstUseEver = ImGuiCond_FirstUseEver or 4
local ImGuiWindowFlags_NoCollapse = ImGuiWindowFlags_NoCollapse or 32

local chat = nil
pcall(function()
    chat = require('chat')
end)

local DEFAULT_TIMEOUT = 60
local TAG = 'RCHECKV1'
local VERSION = '1'

-- By default, ReadyCheck only expects real player party members.
-- This prevents Trust NPCs, including stale/dismissed Trusts that remain in memory, from counting as "missing".
local INCLUDE_TRUSTS = false

local TRUST_NAMES = {
    -- San d'Oria
    ['Excenmille'] = true, ['Excenmille (S)'] = true, ['Trion'] = true,
    ['Curilla'] = true, ['Pieuje'] = true, ['Rahal'] = true,

    -- Bastok
    ['Naji'] = true, ['Volker'] = true, ['Cid'] = true, ['Ayame'] = true,
    ['Iron Eater'] = true,

    -- Windurst
    ['Kupipi'] = true, ['Nanaa Mihgo'] = true, ['Ajido-Marujido'] = true,
    ['Apururu'] = true, ['Apururu (UC)'] = true, ['Semih Lafihna'] = true,
    ['Karaha-Baruha'] = true, ['Shantotto'] = true, ['Shantotto II'] = true,
    ['Domina Shantotto'] = true, ['Star Sibyl'] = true,

    -- Zilart / Promathia
    ['Lion'] = true, ['Lion II'] = true, ['Zeid'] = true, ['Zeid II'] = true,
    ['Aldo'] = true, ['Prishe'] = true, ['Prishe II'] = true,
    ['Selh\'teus'] = true, ['Ulmia'] = true, ['Tenzen'] = true, ['Tenzen II'] = true,

    -- Aht Urhgan
    ['Nashmeira'] = true, ['Nashmeira II'] = true, ['Aphmau'] = true,
    ['Aphmau (UC)'] = true, ['Ovjang'] = true, ['Mnejing'] = true,
    ['Luzaf'] = true, ['Rughadjeen'] = true, ['Najelith'] = true,
    ['Gessho'] = true, ['Mihli Aliapoh'] = true, ['Abquhbah'] = true,

    -- Wings of the Goddess
    ['Lilisette'] = true, ['Lilisette II'] = true, ['Portia'] = true,
    ['Robel-Akbel'] = true, ['Lehko Habhoka'] = true, ['Romaa Mihgo'] = true,
    ['Kayeel-Payeel'] = true, ['Makki-Chebukki'] = true, ['Adelheid'] = true,

    -- Seekers / Rhapsodies
    ['Arciela'] = true, ['Arciela II'] = true, ['Iroha'] = true, ['Iroha II'] = true,
    ['Morimar'] = true, ['Darrcuiln'] = true, ['Ingrid'] = true, ['Ingrid II'] = true,
    ['Rosulatia'] = true, ['Teodor'] = true, ['August'] = true,
    ['Balamor'] = true, ['Balamor II'] = true,

    -- Ark Angels / AA
    ['ArkEV'] = true, ['ArkHM'] = true, ['ArkMR'] = true, ['ArkTT'] = true,
    ['ArkGK'] = true, ['AAEV'] = true, ['AAHM'] = true, ['AAMR'] = true,
    ['AATT'] = true, ['AAGK'] = true,

    -- Unity / RoE / Event / Support
    ['Joachim'] = true, ['Uka Totlihn'] = true, ['Flaviria'] = true,
    ['Mumor'] = true, ['Mumor II'] = true, ['Koru-Moru'] = true,
    ['Qultada'] = true, ['Sylvie'] = true, ['Sylvie (UC)'] = true,
    ['Yoran-Oran'] = true, ['Yoran-Oran (UC)'] = true, ['Cherukiki'] = true,
    ['Monberaux'] = true, ['King of Hearts'] = true, ['Amchuchu'] = true,
    ['Valaineral'] = true, ['Brygid'] = true, ['Sakura'] = true,
    ['Moogle'] = true,

    -- Misc / Common private-server spellings
    ['Babban'] = true, ['Gilgamesh'] = true, ['Noillurie'] = true,
    ['Elivira'] = true, ['Lhu Mhakaracca'] = true, ['Ferreous Coffin'] = true,
    ['Rainemard'] = true, ['Maat'] = true, ['Maat (UC)'] = true,
    ['D. Shantotto'] = true,
}

local state = {
    active = false,
    is_leader = false,
    id = nil,
    leader = nil,
    started_at = 0,
    timeout = DEFAULT_TIMEOUT,
    expires_at = 0,
    responded = false,
    expected = {},
    responses = {},
    show_popup = false,
    popup_pos_set = false,
}

local function now()
    return os.time()
end

local function trim(s)
    return (s or ''):gsub('^%s+', ''):gsub('%s+$', '')
end

local function split_pipe(s)
    local t = {}
    for part in string.gmatch(s, '([^|]+)') do
        table.insert(t, part)
    end
    return t
end

local function chat_notice(msg)
    msg = tostring(msg or '')

    -- Some Ashita v4 installs do not expose the chat helper globally.
    -- Use it when available, otherwise fall back to a plain print so the addon does not crash.
    if chat ~= nil and chat.header ~= nil and chat.message ~= nil then
        local ok, formatted = pcall(function()
            return chat.header('ReadyCheck'):append(chat.message(' ' .. msg))
        end)

        if ok and formatted ~= nil then
            print(formatted)
            return
        end
    end

    print('[ReadyCheck] ' .. msg)
end

local function queue(cmd)
    AshitaCore:GetChatManager():QueueCommand(1, cmd)
end

local function sanitize_name(name)
    name = trim(name or '')
    name = name:gsub('[%[%]|]', '')
    return name
end

local function get_my_name()
    local ok, result = pcall(function()
        local party = AshitaCore:GetMemoryManager():GetParty()
        local n = party:GetMemberName(0)
        if n ~= nil and n ~= '' then return n end
        return nil
    end)
    if ok and result ~= nil and result ~= '' then
        return result
    end

    ok, result = pcall(function()
        return AshitaCore:GetMemoryManager():GetPlayer():GetName()
    end)
    if ok and result ~= nil and result ~= '' then
        return result
    end

    return 'Unknown'
end

local function is_known_trust_name(name)
    if INCLUDE_TRUSTS then
        return false
    end

    name = trim(name or '')
    if TRUST_NAMES[name] then
        return true
    end

    -- Trust display names can sometimes include suffixes or altered spacing on private servers.
    local compact = name:gsub('%s+', ''):lower()
    for trust_name, _ in pairs(TRUST_NAMES) do
        if compact == trust_name:gsub('%s+', ''):lower() then
            return true
        end
    end

    return false
end

local function slot_has_active_member(party, index)
    -- Ashita/private-server builds vary. Try several checks and only use the ones that exist.
    -- Dismissed Trusts commonly leave a name in party memory with no active target index.
    local had_check = false

    local ok, active = pcall(function()
        if party.GetMemberActive ~= nil then
            return party:GetMemberActive(index)
        end
        return nil
    end)
    if ok and active ~= nil then
        had_check = true
        if active == false or active == 0 then
            return false
        end
    end

    ok, active = pcall(function()
        if party.GetMemberIsActive ~= nil then
            return party:GetMemberIsActive(index)
        end
        return nil
    end)
    if ok and active ~= nil then
        had_check = true
        if active == false or active == 0 then
            return false
        end
    end

    local ok_ti, ti = pcall(function()
        if party.GetMemberTargetIndex ~= nil then
            return party:GetMemberTargetIndex(index)
        end
        return nil
    end)
    if ok_ti and ti ~= nil then
        had_check = true
        if tonumber(ti) == nil or tonumber(ti) <= 0 then
            return false
        end
    end

    -- If this Ashita build exposed no active/member-target checks, keep the slot so the addon still works.
    return true
end

local function get_party_names()
    local names = {}
    local seen = {}

    local ok = pcall(function()
        local party = AshitaCore:GetMemoryManager():GetParty()

        -- Party + alliance slots
        for i = 0, 17 do
            local name = trim(party:GetMemberName(i) or '')

            if name ~= '' and not seen[name] then
                if slot_has_active_member(party, i)
                    and not is_known_trust_name(name)
                    and not looks_like_trust_name(name) then

                    seen[name] = true
                    table.insert(names, name)
                end
            end
        end
    end)

    if not ok or #names == 0 then
        table.insert(names, get_my_name())
    end

    return names
end

local function debug_party_slots()
    local ok = pcall(function()
        local party = AshitaCore:GetMemoryManager():GetParty()
        for i = 0, 5 do
            local name = trim(party:GetMemberName(i) or '')
            local target_index = 'n/a'
            local active_a = 'n/a'
            local active_b = 'n/a'

            pcall(function()
                if party.GetMemberTargetIndex ~= nil then
                    target_index = tostring(party:GetMemberTargetIndex(i))
                end
            end)
            pcall(function()
                if party.GetMemberActive ~= nil then
                    active_a = tostring(party:GetMemberActive(i))
                end
            end)
            pcall(function()
                if party.GetMemberIsActive ~= nil then
                    active_b = tostring(party:GetMemberIsActive(i))
                end
            end)

            if name ~= '' then
                chat_notice(string.format('Slot %d: %s | target=%s | active=%s | isactive=%s | trust=%s',
                    i, name, target_index, active_a, active_b, tostring(is_known_trust_name(name))))
            end
        end
    end)

    if not ok then
        chat_notice('Unable to read party slots on this Ashita build.')
    end
end

local function make_id()
    math.randomseed(os.time())
    return tostring(os.time()) .. tostring(math.random(100, 999))
end

local function encode_start(id, leader, timeout)
    -- Visible one-line protocol. This avoids the second hidden party message that was causing
    -- "A command error occurred" on CatEyeXI/Ashita in testing.
    return string.format('READYCHECK START %s %s %s', id, leader, tostring(timeout))
end

local function encode_reply(id, name, answer)
    return string.format('READYCHECK REPLY %s %s %s', id, name, answer)
end

local function encode_cancel(id, leader)
    return string.format('READYCHECK CANCEL %s %s', id, leader)
end

local function encode_end(id, leader, result, missing)
    return string.format('READYCHECK END %s %s %s %s', id, leader, result, missing or '')
end

local function parse_protocol(text)
    text = tostring(text or '')

    -- Preferred v0.1.4 format:
    -- READYCHECK START <id> <leader> <timeout>
    -- READYCHECK REPLY <id> <name> <YES/NO>
    -- The older hidden RCHECKV1 format is also accepted for compatibility.
    local payload = string.match(text, '(READYCHECK%s+.+)$')
    if payload == nil then
        payload = string.match(text, '(RCHECKV1%s+.+)$')
    end

    if payload == nil then
        return nil
    end

    local parts = {}
    for part in string.gmatch(payload, '%S+') do
        table.insert(parts, part)
    end

    if #parts < 3 then
        return nil
    end

    local root = parts[1]
    if root ~= 'READYCHECK' and root ~= TAG then
        return nil
    end

    return {
        version = VERSION,
        action = parts[2],
        id = parts[3],
        a = parts[4],
        b = parts[5],
        c = parts[6],
    }
end

local function reset_state()
    state.active = false
    state.is_leader = false
    state.id = nil
    state.leader = nil
    state.started_at = 0
    state.timeout = DEFAULT_TIMEOUT
    state.expires_at = 0
    state.responded = false
    state.expected = {}
    state.responses = {}
    state.show_popup = false
    state.popup_pos_set = false
end

local function normalize_name(name)
    name = trim(tostring(name or ''))
    name = name:gsub('[%(%)]', '')
    name = name:gsub('[%[%]|]', '')
    name = name:gsub('[^%w%-_]', '')
    return name:lower()
end

local function find_expected_name(name)
    local n = normalize_name(name)

    for _, expected in ipairs(state.expected) do
        if normalize_name(expected) == n then
            return expected
        end
    end

    return trim(tostring(name or ''))
end

local function get_response_for_expected(expected)
    local expected_norm = normalize_name(expected)

    for response_name, response_value in pairs(state.responses) do
        if normalize_name(response_name) == expected_norm then
            return response_value
        end
    end

    return nil
end

local function record_response(name, answer)
    local key = find_expected_name(name)
    state.responses[key] = answer
    chat_notice(key .. ' responded: ' .. answer)
end

local function build_missing_list()
    local missing = {}

    for _, name in ipairs(state.expected) do
        if get_response_for_expected(name) == nil then
            table.insert(missing, name)
        end
    end

    return missing
end

local function finish_check()
    if not state.active or not state.is_leader then
        return
    end

    local ready = {}
    local not_ready = {}
    local missing = {}

    for _, name in ipairs(state.expected) do
        local response = get_response_for_expected(name)
        if response == 'YES' then
            table.insert(ready, name)
        elseif response == 'NO' then
            table.insert(not_ready, name)
        else
            table.insert(missing, name)
        end
    end

    local ready_text = (#ready > 0) and table.concat(ready, ', ') or 'None'
    local not_ready_text = (#not_ready > 0) and table.concat(not_ready, ', ') or 'None'
    local missing_text = (#missing > 0) and table.concat(missing, ', ') or 'None'

    if #missing == 0 and #not_ready == 0 then
        queue('/p [ReadyCheck] Everyone is ready.')
        queue('/echo [ReadyCheck] Everyone is ready.')
    elseif #not_ready > 0 then
        queue('/p [ReadyCheck] Not everyone is ready.')
        queue('/echo [ReadyCheck] Ready: ' .. ready_text)
        queue('/echo [ReadyCheck] Not Ready: ' .. not_ready_text)
        queue('/echo [ReadyCheck] No Response: ' .. missing_text)
    else
        queue('/p [ReadyCheck] Ready check expired.')
        queue('/echo [ReadyCheck] Ready: ' .. ready_text)
        queue('/echo [ReadyCheck] Not Ready: ' .. not_ready_text)
        queue('/echo [ReadyCheck] No Response: ' .. missing_text)
    end

    reset_state()
end

local function send_response(answer)
    if not state.active or state.leader == nil then
        chat_notice('No active ready check.')
        return
    end

    if state.responded then
        chat_notice('You have already responded.')
        return
    end

    local my_name = sanitize_name(get_my_name())
    state.responded = true
    state.show_popup = false

    if answer == 'YES' then
        chat_notice('You marked yourself ready.')
    else
        chat_notice('You marked yourself not ready.')
    end

    if state.is_leader then
        record_response(my_name, answer)
        local missing = build_missing_list()
        if #missing == 0 then
            finish_check()
        end
    else
        if answer == 'YES' then
            queue('/p yes')
        else
            queue('/p no')
        end
    end
end

local function start_check()
    reset_state()

    local leader = sanitize_name(get_my_name())
    local id = make_id()
    local timeout = DEFAULT_TIMEOUT

    state.active = true
    state.is_leader = true
    state.id = id
    state.leader = leader
    state.started_at = now()
    state.timeout = timeout
    state.expires_at = now() + timeout
    state.expected = get_party_names()
    state.responses = {}

    -- Leader also gets the popup and must answer, just like FFXIV.
    state.responded = false
    state.show_popup = true

    queue('/p [ReadyCheck] ' .. leader .. ' has initiated a Ready Check. Please respond YES or NO within 60 seconds.')

    chat_notice('Started ready check for: ' .. table.concat(state.expected, ', '))
end

local function cancel_check()
    if not state.active then
        chat_notice('No active ready check to cancel.')
        return
    end

    if state.is_leader then
        queue('/p [ReadyCheck] Ready Check canceled.')
    end

    reset_state()
end

local function print_status()
    if not state.active then
        chat_notice('No active ready check.')
        return
    end

    if not state.is_leader then
        chat_notice('Active ready check from ' .. tostring(state.leader) .. '.')
        return
    end

    local lines = {}
    for _, name in ipairs(state.expected) do
        table.insert(lines, name .. '=' .. tostring(state.responses[name] or 'NO RESPONSE'))
    end

    chat_notice('Status: ' .. table.concat(lines, ', '))
end

ashita.events.register('command', 'readycheck_command_cb', function(e)
    local args = e.command:args()
    if #args == 0 then
        return
    end

    local cmd = args[1]:lower()
    if cmd ~= '/rcheck' and cmd ~= '/readycheck' then
        return
    end

    e.blocked = true

    local sub = (args[2] or ''):lower()
    if sub == 'start' then
        start_check()
    elseif sub == 'test' then
        reset_state()
        state.active = true
        state.is_leader = false
        state.id = make_id()
        state.leader = 'Test'
        state.started_at = now()
        state.timeout = DEFAULT_TIMEOUT
        state.expires_at = now() + DEFAULT_TIMEOUT
        state.responded = false
        state.show_popup = true
        chat_notice('Opened a local test popup.')
    elseif sub == 'cancel' then
        cancel_check()
    elseif sub == 'yes' or sub == 'ready' then
        send_response('YES')
    elseif sub == 'no' or sub == 'notready' then
        send_response('NO')
    elseif sub == 'status' then
        print_status()
    elseif sub == 'party' then
        debug_party_slots()
    else
        chat_notice('Commands: /rcheck start | cancel')
    end
end)

ashita.events.register('text_in', 'readycheck_textin_cb', function(e)
    local rawline = tostring(e.message or '')
    local cleanline = rawline:gsub(string.char(30), ''):gsub(string.char(31), '')

    -- Human-readable start message. This lets addon users get a popup without visible protocol IDs.
    local start_leader = string.match(cleanline, '%[ReadyCheck%]%s+([^%s]+)%s+has initiated a Ready Check')
    if start_leader ~= nil then
        if not (state.is_leader and state.leader == start_leader) then
            reset_state()
            state.active = true
            state.is_leader = false
            state.id = 'partychat'
            state.leader = start_leader
            state.started_at = now()
            state.timeout = DEFAULT_TIMEOUT
            state.expires_at = now() + DEFAULT_TIMEOUT
            state.responded = false
            state.show_popup = true
            state.popup_pos_set = false

            chat_notice('Ready check received from ' .. start_leader .. '.')
        end
        return
    end

    -- Leader-side party-chat response parser.
    -- Accepts strict responses only: yes, ready, no, not ready.
    if state.active and state.is_leader then
        local speaker, answer = string.match(cleanline, '^%s*%(([^%)]+)%)%s+(.+)$')

        if speaker ~= nil and answer ~= nil then
            answer = trim(answer):lower()

            if answer == 'yes' or answer == 'ready' then
                record_response(speaker, 'YES')
                if #build_missing_list() == 0 then
                    finish_check()
                end
                return
            elseif answer == 'no' or answer == 'not ready' then
                record_response(speaker, 'NO')
                if #build_missing_list() == 0 then
                    finish_check()
                end
                return
            end
        end
    end

    -- Legacy protocol support from older test builds. Hide it if seen.
    local parsed = parse_protocol(e.message)
    if parsed == nil then
        return
    end

    e.blocked = true

    if parsed.version ~= VERSION then
        return
    end

    if parsed.action == 'REPLY' then
        if not state.active or not state.is_leader or parsed.id ~= state.id then
            return
        end

        local name = parsed.a
        local answer = parsed.b

        if name ~= nil and answer ~= nil then
            record_response(name, answer)

            if #build_missing_list() == 0 then
                finish_check()
            end
        end
        return
    end

    if parsed.action == 'CANCEL' then
        if state.active and parsed.id == state.id then
            chat_notice('Ready check canceled by ' .. tostring(parsed.a) .. '.')
            reset_state()
        end
        return
    end
end)

ashita.events.register('d3d_present', 'readycheck_present_cb', function()
    if state.active and state.expires_at > 0 and now() >= state.expires_at then
        if state.is_leader then
            finish_check()
        else
            state.show_popup = false
            reset_state()
        end
        return
    end

    if not state.show_popup then
        return
    end

    local remaining = math.max(0, state.expires_at - now())

    if not state.popup_pos_set then
        imgui.SetNextWindowSize({ 300, 150 }, ImGuiCond_FirstUseEver)
        imgui.SetNextWindowPos({ 400, 300 }, ImGuiCond_FirstUseEver)
        state.popup_pos_set = true
    end

    local visible = true
    if imgui.Begin('Ready Check', visible, ImGuiWindowFlags_NoCollapse) then
        imgui.Text('Are you ready?')
        imgui.Separator()

        if imgui.Button('Yes', { 80, 30 }) then
            send_response('YES')
        end

        imgui.SameLine()

        if imgui.Button('No', { 80, 30 }) then
            send_response('NO')
        end
    end
    imgui.End()
end)

ashita.events.register('load', 'readycheck_load_cb', function()
    chat_notice('Loaded. Use /rcheck start to begin a ready check.')
end)

ashita.events.register('unload', 'readycheck_unload_cb', function()
    reset_state()
end)
