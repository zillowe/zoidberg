-- For split packages: prepare() and build() run again for every
-- sub-package, in the same build directory. once.run() does a step only the
-- first time, leaving a marker file (.zoi-<name>) in the build directory.
local sh = REQUIRE("sh")
local M = {}

--- Runs `fn` unless the step `name` ("prepared", "built") already ran in this
--- build directory, then marks it as done.
function M.run(name, fn)
	assert(string.match(name, "^[a-z][a-z0-9-]*$"), "once.run: bad step name " .. tostring(name))
	local marker = BUILD_DIR .. "/.zoi-" .. name
	if UTILS.FS.exists(marker) then
		return
	end
	fn()
	sh.run([[touch "$MARKER"]], { MARKER = marker })
end

return M
