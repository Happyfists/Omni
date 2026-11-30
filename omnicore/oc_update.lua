-------------------------------------------------------------------------------
-- Omni Core: updates from GitHub, in game (Omni Core's own code, MIT - see LICENSE).
--
--   /oc update          check, and if there's a newer version, download what changed and reload Omni Core
--   /oc update check    only say whether there's a newer version
--   /oc update repo <owner/name> [branch]   where to update from (saved)
--
-- How it works: the repo has manifest.json at its top (made by tools\release.ps1): the version, and every file of
-- the omnicore folder with its size and SHA-1. Omni Core keeps the manifest it was last installed from
-- (omnicore\manifest.json). An update downloads only the files whose SHA-1 is different (or new), each to a
-- temporary name first, then swaps them in - so a failed download never leaves a half-written file - then saves the
-- new manifest and reloads. Your settings and saved data are never in the manifest, so they're never touched.
-- Omni Core checks once, quietly, a little after it loads, and says so in the chat if there's an update.
-------------------------------------------------------------------------------

local U = {}

-- Where the public Omni Core lives. Set REPO to the GitHub repo once it exists (or /oc update repo owner/name).
local REPO, BRANCH = 'Happyfists/Omni', 'omnicore'

local function here() return ((addon and addon.path) or '.'):gsub('[\\/]+$', '') end
local function say(msg)
    pcall(vana.chat.write, '\30\81[Omni Core]\30\01 ' .. msg, 207)
end

-- the version number as numbers: '1.12.3' > '1.9.10'
local function parts(v)
    local t = {}
    for n in tostring(v or '0'):gmatch('%d+') do t[#t + 1] = tonumber(n) end
    return t
end
function U.newer(a, b) -- is a newer than b?
    local x, y = parts(a), parts(b)
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p > q end
    end
    return false
end

local function read_json(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local s = f:read('*a')
    f:close()
    local ok, t = pcall(function () return vana.json.decode(s) end)
    if ok and type(t) == 'table' then return t end
    return nil
end
local function write_text(path, text)
    local f = io.open(path, 'wb')
    if not f then return false end
    f:write(text)
    f:close()
    return true
end

-- SHA-1 of a file's bytes (LuaJIT's bit library), so a download is only used if it's exactly the file in the manifest
local bit = require('bit')
local band, bor, bxor, bnot, rol, tobit = bit.band, bit.bor, bit.bxor, bit.bnot, bit.rol, bit.tobit
function U.sha1(msg)
    local h0, h1, h2, h3, h4 = tobit(0x67452301), tobit(0xEFCDAB89), tobit(0x98BADCFE), tobit(0x10325476), tobit(0xC3D2E1F0)
    local ml = #msg
    msg = msg .. '\128' .. string.rep('\0', (55 - ml) % 64)
    local bits = ml * 8
    local hi, lo = math.floor(bits / 4294967296), bits % 4294967296
    msg = msg .. string.char(math.floor(hi / 16777216) % 256, math.floor(hi / 65536) % 256, math.floor(hi / 256) % 256, hi % 256,
        math.floor(lo / 16777216) % 256, math.floor(lo / 65536) % 256, math.floor(lo / 256) % 256, lo % 256)
    local w = {}
    for chunk = 1, #msg, 64 do
        for i = 0, 15 do
            local a, b, c, d = msg:byte(chunk + i * 4, chunk + i * 4 + 3)
            w[i] = tobit(a * 16777216 + b * 65536 + c * 256 + d)
        end
        for i = 16, 79 do w[i] = rol(bxor(w[i - 3], w[i - 8], w[i - 14], w[i - 16]), 1) end
        local a, b, c, d, e = h0, h1, h2, h3, h4
        for i = 0, 79 do
            local f, k
            if i < 20 then f, k = bor(band(b, c), band(bnot(b), d)), 0x5A827999
            elseif i < 40 then f, k = bxor(b, c, d), 0x6ED9EBA1
            elseif i < 60 then f, k = bor(band(b, c), band(b, d), band(c, d)), 0x8F1BBCDC
            else f, k = bxor(b, c, d), 0xCA62C1D6 end
            local t = tobit(rol(a, 5) + f + e + k + w[i])
            e, d, c, b, a = d, c, rol(b, 30), a, t
        end
        h0, h1, h2, h3, h4 = tobit(h0 + a), tobit(h1 + b), tobit(h2 + c), tobit(h3 + d), tobit(h4 + e)
    end
    return bit.tohex(h0) .. bit.tohex(h1) .. bit.tohex(h2) .. bit.tohex(h3) .. bit.tohex(h4)
end
local function file_ok(path, info)
    local f = io.open(path, 'rb')
    if not f then return false, 'not saved' end
    local d = f:read('*a')
    f:close()
    if info and info.size and #d ~= info.size then return false, ('%d bytes, not %d'):format(#d, info.size) end
    if info and info.sha1 and U.sha1(d) ~= info.sha1:lower() then return false, 'not the right file (SHA-1)' end
    return true
end

local st = { busy = false, checked = false, check_at = nil, latest = nil, reload_at = nil }
U.st = st

function U.setup(cfg)
    U.cfg = cfg
    if type(cfg.update_repo) == 'string' and cfg.update_repo:find('/') then REPO = cfg.update_repo end
    if type(cfg.update_branch) == 'string' and cfg.update_branch ~= '' then BRANCH = cfg.update_branch end
    st.check_at = os.clock() + 20 -- (a quiet check 20 s after loading)
    -- just updated: what's new since the version you had, from the change list at the top of omnicore.lua
    local f = io.open(here() .. '\\updated.txt', 'rb')
    if f then
        local old = f:read('*a') or '0'
        f:close()
        os.remove(here() .. '\\updated.txt')
        pcall(function () U.whats_new(old:match('[%d%.]+') or '0') end)
    end
end
function U.whats_new(old)
    local f = io.open(here() .. '\\omnicore.lua', 'rb')
    if not f then return end
    local head = f:read(60000) or ''
    f:close()
    local lines, take = {}, false
    for line in head:gmatch('[^\r\n]+') do
        local v, text = line:match('^(%d+%.%d+[%.%d]*)[^:%s]*%s?[^:]-:%s*(.*)$')
        if v then take = U.newer(v, old) if take then lines[#lines + 1] = text end
        elseif take and line:match('^%s+%S') and #lines > 0 then lines[#lines] = lines[#lines] .. ' ' .. line:gsub('^%s+', '')
        elseif line:match('^%]%]') then break end
    end
    if #lines == 0 then return end
    say(("What's new since %s:"):format(old))
    for i = 1, math.min(#lines, 8) do
        local t = lines[i]
        -- (a long entry: its first sentence)
        if #t > 170 then
            local cut = t:find('%.%s', 60)
            t = (cut and cut < 200) and (t:sub(1, cut) .. ' ...') or (t:sub(1, 160) .. '...')
        end
        say('  - ' .. t)
    end
    if #lines > 8 then say(('  ...and %d more (the top of omnicore.lua has them all).'):format(#lines - 8)) end
end

local function raw(path) return ('https://raw.githubusercontent.com/%s/%s/%s'):format(REPO, BRANCH, (path:gsub(' ', '%%20'))) end
local function ready()
    if REPO:find('^OWNER/') then
        say('Updates: no GitHub repo set yet. /oc update repo <owner/name>')
        return false
    end
    return true
end

-- what differs between the installed manifest and the latest one
local function changes(latest)
    local mine = read_json(here() .. '\\manifest.json') or { files = {} }
    local list = {}
    for path, info in pairs(latest.files or {}) do
        local have = mine.files and mine.files[path]
        local on_disk = vana.fs and vana.fs.exists and vana.fs.exists(here() .. '\\' .. path:gsub('/', '\\'))
        if not have or have.sha1 ~= info.sha1 or on_disk == false then list[#list + 1] = path end
    end
    table.sort(list)
    return list, mine
end

local function fetch_manifest(done)
    local ok, err = pcall(vana.http.json, raw('manifest.json'), { timeout = 15 }, function (m, e)
        if type(m) ~= 'table' or type(m.files) ~= 'table' then done(nil, e and (e.message or tostring(e)) or 'no manifest') return end
        done(m)
    end)
    if not ok then done(nil, tostring(err)) end
end

function U.check(quiet)
    if not quiet and not ready() then return end
    if REPO:find('^OWNER/') then return end
    if st.busy then return end
    st.busy = true
    fetch_manifest(function (m, err)
        st.busy = false
        st.checked = true
        if not m then
            if not quiet then say('Update check failed: ' .. tostring(err)) end
            return
        end
        st.latest = m
        local cur = addon and addon.version or '0'
        local list = changes(m)
        if U.newer(m.version, cur) then
            say(('Omni Core %s is out (you have %s). /oc update to get it.'):format(m.version, cur))
        elseif not quiet then
            if #list > 0 then say(('You have the latest version (%s); %d file(s) differ - /oc update puts them right.'):format(cur, #list))
            else say(('You have the latest version (%s).'):format(cur)) end
        end
    end)
end

local function make_dirs(rel)
    local dir = here()
    local parts_ = {}
    for p in rel:gmatch('[^/]+') do parts_[#parts_ + 1] = p end
    for i = 1, #parts_ - 1 do
        dir = dir .. '\\' .. parts_[i]
        if vana.fs and vana.fs.exists and not vana.fs.exists(dir) then pcall(vana.fs.create_dir, dir) end
    end
end

function U.update()
    if not ready() or st.busy then return end
    st.busy = true
    say('Checking for an update...')
    fetch_manifest(function (m, err)
        if not m then st.busy = false say('Update failed: ' .. tostring(err)) return end
        local list = changes(m)
        if #list == 0 then
            st.busy = false
            say(('Nothing to update: you have %s.'):format(addon and addon.version or '?'))
            return
        end
        say(('Downloading %d file(s) for Omni Core %s...'):format(#list, tostring(m.version)))
        local i, got, failed = 0, {}, {}
        local function cleanup() for _, r in ipairs(got) do os.remove(here() .. '\\' .. r:gsub('/', '\\') .. '.new') end end
        local function finish()
            -- every download checked against the manifest (size and SHA-1) before anything is touched
            for _, rel in ipairs(got) do
                local ok_, why = file_ok(here() .. '\\' .. rel:gsub('/', '\\') .. '.new', m.files[rel])
                if not ok_ then
                    cleanup()
                    st.busy = false
                    say(('Update stopped: %s came down wrong (%s). Nothing was changed - try again in a while.'):format(rel, why))
                    return
                end
            end
            -- swap the new files in (each was saved as <name>.new); the old one kept as <name>.old until all are in,
            -- so if one can't be put in place every file goes back as it was
            local swapped = {}
            for _, rel in ipairs(got) do
                local dst = here() .. '\\' .. rel:gsub('/', '\\')
                os.remove(dst .. '.old')
                local had = os.rename(dst, dst .. '.old')
                if os.rename(dst .. '.new', dst) then swapped[#swapped + 1] = { dst, had }
                else
                    if had then os.rename(dst .. '.old', dst) end
                    failed[#failed + 1] = rel
                    break
                end
            end
            if #failed > 0 then
                for _, sw in ipairs(swapped) do
                    os.remove(sw[1])
                    if sw[2] then os.rename(sw[1] .. '.old', sw[1]) end
                end
                cleanup()
                st.busy = false
                say(('Update stopped: %s could not be put in place (is the game holding it?). Everything was put back - try again.')
                    :format(failed[1]))
                return
            end
            for _, sw in ipairs(swapped) do os.remove(sw[1] .. '.old') end
            write_text(here() .. '\\manifest.json', vana.json.encode(m))
            -- (what's new is shown after the reload)
            write_text(here() .. '\\updated.txt', tostring(addon and addon.version or '0'))
            st.busy = false
            say(('Updated to %s. Reloading...'):format(tostring(m.version)))
            st.reload_at = os.clock() + 1
        end
        local function next_file()
            i = i + 1
            if i > #list then finish() return end
            local rel = list[i]
            make_dirs(rel)
            local dst = here() .. '\\' .. rel:gsub('/', '\\') .. '.new'
            local ok = pcall(vana.http.download, raw('omnicore/' .. rel), dst, { timeout = 30 }, function (res, e)
                if res and (res.ok ~= false) then got[#got + 1] = rel next_file()
                else
                    st.busy = false
                    cleanup()
                    say(('Update stopped at %s: %s. Nothing was changed.'):format(rel, e and (e.message or e.code or tostring(e)) or 'download failed'))
                end
            end)
            if not ok then st.busy = false say('Update stopped: downloads are not available here.') end
        end
        next_file()
    end)
end

-- each frame (from Omni Core's present): the quiet check, and the reload after an update
function U.tick()
    local now = os.clock()
    if st.check_at and now >= st.check_at then
        st.check_at = nil
        if not (U.cfg and U.cfg.update_check == false) then U.check(true) end
    end
    if st.reload_at and now >= st.reload_at then
        st.reload_at = nil
        pcall(vana.chat.run, '/addon reload omnicore')
    end
end

-- /oc update ...
function U.command(args, save)
    local a1, a2, a3 = args[1], args[2], args[3]
    if a1 == 'check' then U.check(false)
    elseif a1 == 'repo' then
        if a2 and a2:find('^[%w%-_.]+/[%w%-_.]+$') then
            REPO = a2
            if U.cfg then U.cfg.update_repo = a2 end
            if a3 then BRANCH = a3 if U.cfg then U.cfg.update_branch = a3 end end
            if save then save() end
            say(('Updates come from github.com/%s (%s).'):format(REPO, BRANCH))
        else
            say(('Updates come from github.com/%s (%s). Change: /oc update repo <owner/name> [branch]'):format(REPO, BRANCH))
        end
    elseif a1 == 'off' or a1 == 'on' then
        if U.cfg then U.cfg.update_check = (a1 == 'on') end
        if save then save() end
        say(a1 == 'on' and 'Omni Core will check for updates when it loads.' or 'Omni Core will not check for updates by itself.')
    else
        U.update()
    end
end

return U
