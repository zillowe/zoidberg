local version = ZOI.VERSION or "3.12.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is checked again as pinned.
-- Release signing key (Petr Lautrbach), as Fedora's package has it.
local signing_key = "68D21823342A13683AEB3E4EFB4C685B5DC1C13E"
local base = "https://github.com/SELinuxProject/selinux/releases/download/v" .. version .. "/"

-- The library behind every SELinux tool that works with policies, as Fedora
-- builds it. The headers are in main, because libselinux.pc, which GLib's
-- needs, asks for libsepol.pc. The static library, for the tools that use
-- functions the shared one does not offer, is in static.

metadata({
	name = "libsepol",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to read, change and write SELinux policies",
	website = "https://github.com/SELinuxProject/selinux/wiki",
	git = "https://github.com/SELinuxProject/selinux",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SELinux project",
		website = "https://github.com/SELinuxProject/selinux",
	},
	sub_packages = { "main", "static" },
	main_subs = { "main" },
	sub_bins = {
		main = { "chkcon", "sepol_check_access", "sepol_compute_av", "sepol_compute_member", "sepol_compute_relabel", "sepol_validate_transition" },
		static = {},
	},
	sub_provides = {
		main = { "libsepol.so" },
		static = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "security", "selinux" },
	sources = {
		{
			url = base .. "libsepol-" .. version .. ".tar.gz",
			sha512 = "a45bdae9843b9af50e2c09558c485162b44c48841d1edfdaeea94492c14b48a6d364a349493e1f0faaf64121b0f6f543a610eb2064e1d2191a00d981964cc602",
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			static = {
				required = {
					"zoi:@core/libsepol",
				},
			},
		},
	},
})

-- Upstream's Makefiles: one prefix, and no sbin.
local args = { "PREFIX=/usr", "LIBDIR=/usr/lib", "SHLIBDIR=/usr/lib", "SBINDIR=/usr/bin" }
local src = "libsepol-" .. version
local static_files = { "usr/lib/libsepol.a" }

function build()
	once.run("built", function()
		sh.run([[
		export CFLAGS="$CFLAGS -fno-semantic-interposition"
		make -C "$SRC" -j"$(nproc)" ]] .. sh.words(args), { SRC = src })
	end)
end

function package(a)
	local sub = (a and a.sub) or "main"
	autotools.install(src, args)
	-- Manual pages of programs that are gone.
	files.remove({ "usr/share/man/man8/gen*" })
	if sub == "main" then
		files.remove(static_files)
	else
		files.keep(static_files)
	end
	zlicense(src .. "/LICENSE")
end

function test(a)
	local sub = (a and a.sub) or "main"
	if sub == "main" then
		sh.run(
			[[
			test -e "$ROOT/usr/lib/libsepol.so.2"
			test -x "$ROOT/usr/bin/chkcon"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libsepol)" = "$VER"
		]],
			{ VER = version }
		)
	else
		sh.run([[test -s "$ROOT/usr/lib/libsepol.a"]])
	end
	return true
end
