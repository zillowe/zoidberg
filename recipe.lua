-- recipe.lua RECIPE BUILDDIR: runs prepare() for real, then build() and package() only to hear what they ask for.
local recipe, bd, repo = arg[1], arg[2], arg[3]
local phase, out, sub = "load", {}, nil
local function noop() end
local anything; anything = setmetatable({}, { __index = function() return anything end, __call = function() return anything end, __concat = function() return "" end })
local real = _G
local env = setmetatable({}, { __index = function(_, k) local v = real[k]; if v ~= nil then return v end; return nil end })
local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end
local pkgdir = recipe:match("^(.*)/[^/]*$")
local meta
env.SYSTEM = { OS = "linux", ARCH = "amd64", DISTRO = "zoios" }
env.LOCATION = { BUILDDIR = bd, PKGLUADIR = pkgdir, STAGINGDIR = "/nonexistent" }
env.ZOI = { PRIVATE_RPATH = "$ORIGIN/../lib/zoi-private", LOCATION = env.LOCATION, PKG = {}, PATH = {} }
env.BUILD_DIR, env.STAGING_DIR = bd, "/nonexistent"
env.UTILS = setmetatable({ FS = setmetatable({ exists = function(p) local f = io.open(p:sub(1,1) == "/" and p or bd .. "/" .. p); if f then f:close() end; return f ~= nil end }, { __index = function() return anything end }) }, { __index = function() return anything end })
env.metadata = function(t) meta = t end
for _, f in ipairs({ "dependencies", "updates", "hooks", "service", "zcp", "zln", "zchmod", "zchown", "zmkdir", "zrm", "zdoc", "zman", "zshell", "zsed", "zpatch", "set_quiet", "verifyHash", "verifySignature", "addPgpKey", "exports", "sandbox" }) do env[f] = noop end
env.zlicense = function(p, name) if phase == "package" then print("LICENSE\t" .. p) end end
local n = 0
env.cmd = function(script, opts)
	opts = opts or {}; local e = {}
	for k, v in pairs(opts.env or {}) do e[#e + 1] = "export " .. k .. "=" .. q(v) end
	if phase == "prepare" then
		n = n + 1; local f = os.tmpname(); local h = io.open(f, "w")
		h:write("command_not_found_handle() { echo \"STUB $1\" >&2; return 0; }\nexport -f command_not_found_handle\nset -e\n" .. table.concat(e, "\n") .. "\nexport PKGLUADIR=" .. q(pkgdir) .. " ROOT=/nonexistent HOME=/tmp GIT_CONFIG_GLOBAL=/dev/null\ncd " .. q(bd) .. "\n" .. script .. "\n"); h:close()
		local ok = os.execute("timeout 300 bash " .. f .. " > " .. f .. ".o 2>&1 </dev/null")
		local o = io.open(f .. ".o"); local t = o:read("a"); o:close(); os.remove(f); os.remove(f .. ".o")
		if not ok and opts.check ~= false then print("PREPARE-FAILED\t" .. t:sub(-900):gsub("\n", " / ")); error("prepare failed", 0) end
		return true, t
	elseif phase == "build" then
		local f = io.open(bd .. "/.scan-build", "a")
		f:write("\0" .. table.concat(e, "\n") .. "\n\1" .. script); f:close()
	end
	return "", ""
end
local cache = {}
env.REQUIRE = function(m)
	if not cache[m] then
		local p = repo .. "/lua-utils/" .. m .. ".lua"
		local f = io.open(p); if not f then return anything end; f:close()
		cache[m] = assert(loadfile(p, "t", env))()
	end
	return cache[m]
end
local ok, err = pcall(function()
	assert(loadfile(recipe, "t", env))()
	phase = "prepare"
	if env.prepare then env.prepare({ sub = meta.sub_packages and meta.sub_packages[1] }) end
	phase = "build"
	if env.build then env.build({ sub = meta.sub_packages and meta.sub_packages[1] }) end
	phase = "package"
	for _, s in ipairs(meta.sub_packages or { false }) do if env.package then env.package({ sub = s or nil }) end end
end)
if not ok then print("ERROR\t" .. phase .. "\t" .. tostring(err)) end
