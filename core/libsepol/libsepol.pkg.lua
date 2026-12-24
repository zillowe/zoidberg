local version = ZOI.VERSION or "3.12.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is checked again as pinned.
-- Release signing key (Petr Lautrbach), as Fedora's package has it.
local signing_key = "68D21823342A13683AEB3E4EFB4C685B5DC1C13E"
local base = "https://github.com/SELinuxProject/selinux/releases/download/v" .. version .. "/"

-- The library behind every SELinux tool that works with policies, as Fedora
-- builds it. The static library, which checkpolicy, secilc and setools
-- need for functions the shared one does not offer, is in dev.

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
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "chkcon", "sepol_check_access", "sepol_compute_av", "sepol_compute_member", "sepol_compute_relabel", "sepol_validate_transition" },
		dev = {},
	},
	sub_provides = {
		main = { "libsepol.so" },
		dev = {},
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
			sha512 = "f27ea1fd751865d91f423252585b9a65aa45cb83fd6a39cb7946bda016457d16739a184ca527e5bd6d58e74feede834bdd37ad97678e4fe063bc7d76a532d518",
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
			dev = {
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
local dev_files = {
	"usr/include",
	"usr/lib/libsepol.a",
	"usr/lib/libsepol.so",
	"usr/lib/pkgconfig",
	"usr/share/man/man3",
}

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
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end
	zlicense(src .. "/LICENSE")
end

function test(a)
	local sub = (a and a.sub) or "main"
	if sub == "main" then
		sh.run([[test -e "$ROOT/usr/lib/libsepol.so.2" && test -x "$ROOT/usr/bin/chkcon"]])
	else
		sh.run(
			[[test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libsepol)" = "$VER"]],
			{ VER = version }
		)
	end
	return true
end
