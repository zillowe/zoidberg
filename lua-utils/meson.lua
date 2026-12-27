-- Meson steps, with Arch Linux's arch-meson defaults: /usr, programs of
-- sbin in bin, no downloads of subprojects, every auto feature on and PIE.
-- Libraries go to /usr/lib: Meson would pick lib64 on a build host that
-- has it.
local sh = REQUIRE("sh")
local M = {}

--- Configures the source tree `src` into the build directory `build` with
--- the defaults and `flags`.
function M.setup(src, build, flags)
	sh.run(
		[[
		meson setup "$SRC" "$BUILD" \
			--prefix=/usr \
			--libdir=lib \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--auto-features=enabled \
			--wrap-mode=nodownload \
			-Db_pie=true \
			]] .. sh.words(flags),
		{ SRC = src, BUILD = build }
	)
end

--- Builds `build` on every CPU.
function M.compile(build)
	sh.run([[meson compile -C "$BUILD" -j"$(nproc)"]], { BUILD = build })
end

--- Installs `build` into the staged root, without a line for every file: a
--- package() that runs once per sub-package fills the CI log's 4 MB with them,
--- and what comes after that is lost. Errors are still printed.
function M.install(build)
	sh.run([[meson install -C "$BUILD" --quiet --destdir "$ROOT"]], { BUILD = build })
end

--- Runs upstream's tests in `build`, with `args` (such as --no-suite).
function M.test(build, args)
	sh.run([[meson test -C "$BUILD" --print-errorlogs ]] .. sh.words(args), { BUILD = build })
end

return M
