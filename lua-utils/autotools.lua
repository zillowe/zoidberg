-- GNU build system (configure and make) steps, in the source tree `dir`
-- (relative to the build directory). Options are passed as lists, each item
-- one word.
local sh = REQUIRE("sh")
local M = {}

--- Runs `./configure --prefix=/usr` with `flags`.
function M.configure(dir, flags)
	sh.run([[cd "$DIR" && ./configure --prefix=/usr ]] .. sh.words(flags), { DIR = dir })
end

--- Links shared libraries with --as-needed, as Arch Linux does for libtool
--- builds: libtool otherwise passes every dependency's library to the linker.
function M.as_needed(dir)
	sh.run([[cd "$DIR" && sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool]], { DIR = dir })
end

--- Runs `make` on every CPU, with `args`.
function M.make(dir, args)
	sh.run([[make -C "$DIR" -j"$(nproc)" ]] .. sh.words(args), { DIR = dir })
end

--- Runs `make install` into the staged root, with `args`.
function M.install(dir, args)
	sh.run([[make -C "$DIR" DESTDIR="$ROOT" install ]] .. sh.words(args), { DIR = dir })
end

--- Runs upstream's test suite, `make check`, with `args`. When it fails, the
--- end of each of Automake's test-suite.log files is printed, which says why.
function M.check(dir, args)
	sh.run([[make -C "$DIR" -j"$(nproc)" check ]] .. sh.words(args) .. [[ || {
		find "$DIR" -name test-suite.log -size +0 -exec tail -n 150 {} + >&2
		exit 1
	}]], { DIR = dir })
end

return M
