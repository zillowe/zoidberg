-- Shell helpers the other modules build their commands with.
local M = {}

--- Quotes `s` as one shell word.
function M.quote(s)
	return "'" .. string.gsub(tostring(s), "'", "'\\''") .. "'"
end

--- Quotes each of `list` and joins them with spaces, for a command line.
function M.words(list)
	local out = {}
	for _, word in ipairs(list or {}) do
		table.insert(out, M.quote(word))
	end
	return table.concat(out, " ")
end

--- Runs `script` checked (`set -e`: the first failing line stops it, with a
--- Lua error, and named), with the variables in `env`. `$ROOT` is set in
--- package() and test().
function M.run(script, env)
	-- A `test` or `grep -q` that fails says nothing by itself.
	local name = [[[ -z "${BASH_VERSION:-}" ] || trap 'echo "failed ($?): $BASH_COMMAND" >&2' ERR
# Perl's scripts (pod2man, xsubpp): only login shells have them on PATH.
export PATH="$PATH:/usr/bin/core_perl:/usr/bin/vendor_perl"
]]
	return cmd(name .. script, { check = true, env = env or {} })
end

return M
