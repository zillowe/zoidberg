-- Python packages built as a wheel (PEP 517) and installed with installer,
-- from the source tree `dir`, as Arch Linux's python packages are.
local sh = REQUIRE("sh")
local M = {}

--- Builds the wheel, without network access or build isolation (the build
--- dependencies are the recipe's). `opts.skip_dependency_check` skips
--- checking their versions against the project's (for pins stricter than
--- needed).
function M.build(dir, opts)
	opts = opts or {}
	local skip = opts.skip_dependency_check and " --skip-dependency-check" or ""
	sh.run([[cd "$DIR" && python -m build --wheel --no-isolation]] .. skip, { DIR = dir })
end

--- Installs the wheel built in `dir` into the staged root.
function M.install(dir)
	sh.run([[cd "$DIR" && python -m installer --destdir="$ROOT" dist/*.whl]], { DIR = dir })
end

--- Imports each of `modules` from the staged root's site-packages.
function M.test_import(modules)
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		for module in $MODULES; do
			PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "import $module"
		done
	]],
		{ MODULES = table.concat(modules, " ") }
	)
end

return M
