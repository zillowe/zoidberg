
-- Appended by notes/fast/try.sh in a trial build only: test() goes on after a
-- line that fails, and the other sub-packages are still tested. Each failure
-- is printed as "TRY-FAILED ...", which fails the trial at its end.
if type(test) == "function" then
	local real_test, real_cmd = test, cmd
	local list = BUILD_DIR and (BUILD_DIR .. "/.try-failed") or "/tmp/.try-failed"
	-- lua-utils/sh.lua's own trap, which would replace the one below.
	local own = [[trap 'echo "failed ($?): $BASH_COMMAND" >&2' ERR]]
	-- The ERR trap runs exactly where `set -e` would stop.
	local before = "(\n__try_list='" .. list .. [['
__try_level=$BASH_SUBSHELL
__try() {
	local where=
	[ "$BASH_SUBSHELL" -le "$__try_level" ] || where=" in a subshell (harmless if that is a \$(...))"
	printf 'TRY-FAILED (%s)%s: %s\n' "$1" "$where" "${2//$'\n'/ }" >>"$__try_list"
}
set -E
trap '__try $? "$BASH_COMMAND"' ERR
]]
	local function drop(s, what)
		local a, b = string.find(s, what, 1, true)
		if a then
			return string.sub(s, 1, a - 1) .. ":" .. string.sub(s, b + 1)
		end
		return s
	end
	function test(args)
		local name = (args and args.sub) or "main"
		local function failed(text)
			-- Through the shell: Lua's own print only comes out at the end of the log.
			local line = "TRY-FAILED [" .. tostring(name) .. "] " .. text
			real_cmd("printf '%s\\n' '" .. string.gsub(line, "'", "'\\''") .. "'", false)
		end
		cmd = function(script, opts)
			if type(opts) ~= "table" or not opts.check then
				return real_cmd(script, opts)
			end
			local text = drop(script, own)
			-- Scripts that switch `set -e` or trap ERR themselves run as they are.
			if string.find(text, "set %+%a*e") or string.find(text, "trap [^\n]*ERR") then
				local r = table.pack(pcall(real_cmd, script, opts))
				if r[1] then
					return table.unpack(r, 2, r.n)
				end
				failed("(the rest of this script did not run) " .. tostring(r[2]))
				return "", "", 1
			end
			local loose = {}
			for k, v in pairs(opts) do
				loose[k] = v
			end
			loose.check = false
			local out, err, code = real_cmd(before .. text .. "\n)", loose)
			local lines = real_cmd("cat '" .. list .. "' 2>/dev/null; rm -f '" .. list .. "'", true)
			for line in string.gmatch(lines or "", "[^\n]+") do
				failed((string.gsub(line, "^TRY%-FAILED ", "")))
			end
			if code ~= 0 and (lines or "") == "" then
				failed("the script ended with " .. tostring(code) .. " (an exit, or a syntax error)")
			end
			return out, err, code
		end
		local ok, result = pcall(real_test, args)
		cmd = real_cmd
		if not ok then
			failed(tostring(result))
		elseif result ~= true then
			failed("test() returned " .. tostring(result))
		end
		return true
	end
end
