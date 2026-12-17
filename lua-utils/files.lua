-- Choosing the files of a staged root ($ROOT), for sub-packages built from
-- one installation. Paths are relative to $ROOT and may use shell patterns
-- (`usr/lib/libfoo.so.*`); one that matches nothing is an error, so a change
-- in upstream's layout fails the build instead of shipping the wrong files.
local sh = REQUIRE("sh")
local M = {}

--- Checks that `path` is a relative path of plain characters (and shell
--- patterns), so it can stand unquoted after "$ROOT"/.
local function checked(path)
	assert(
		string.match(path, "^[%w%._%+%-@/%*%?%[%]]+$") and not string.find(path, "%.%.") and path:sub(1, 1) ~= "/",
		"files: not a plain relative path: " .. tostring(path)
	)
	return path
end

--- Deletes `paths` from the staged root.
function M.remove(paths)
	local lines = {}
	for _, path in ipairs(paths) do
		table.insert(lines, 'rm -r -- "$ROOT"/' .. checked(path))
	end
	sh.run(table.concat(lines, "\n"))
end

--- Keeps only `paths` in the staged root, deleting everything else.
function M.keep(paths)
	local lines = { [[keep="$(mktemp -d)"]] }
	for _, path in ipairs(paths) do
		table.insert(lines, 'for f in "$ROOT"/' .. checked(path) .. "; do")
		table.insert(lines, '\t[ -e "$f" ] || [ -L "$f" ] || { echo "files.keep: nothing matches ' .. path .. '" >&2; exit 1; }')
		table.insert(lines, '\trel="${f#"$ROOT"/}"; mkdir -p "$keep/$(dirname "$rel")"; mv "$f" "$keep/$rel"')
		table.insert(lines, "done")
	end
	table.insert(lines, [[find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +]])
	table.insert(lines, [[cp -a "$keep"/. "$ROOT"/ && rm -r "$keep"]])
	sh.run(table.concat(lines, "\n"))
end

return M
