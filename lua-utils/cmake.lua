-- CMake steps, as Arch Linux runs them: /usr, its build type None (the
-- distribution's compiler flags, not CMake's), and Ninja. Libraries go to
-- /usr/lib: GNUInstallDirs would pick lib64 on a build host that has it.
local sh = REQUIRE("sh")
local M = {}

--- Configures the source tree `src` into the build directory `build` with
--- `flags` (-DNAME=value).
function M.configure(src, build, flags)
	sh.run(
		[[cmake -S "$SRC" -B "$BUILD" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None ]]
			.. sh.words(flags),
		{ SRC = src, BUILD = build }
	)
end

--- Builds `build` on every CPU.
function M.build(build)
	sh.run([[cmake --build "$BUILD" -j"$(nproc)"]], { BUILD = build })
end

--- Installs `build` into the staged root.
function M.install(build)
	sh.run([[DESTDIR="$ROOT" cmake --install "$BUILD"]], { BUILD = build })
end

--- Runs upstream's tests in `build`, with `args`.
function M.test(build, args)
	sh.run([[ctest --test-dir "$BUILD" --output-on-failure -j"$(nproc)" ]] .. sh.words(args), { BUILD = build })
end

return M
