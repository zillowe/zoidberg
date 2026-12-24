local version = ZOI.VERSION or "3.12.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is checked again as pinned.
-- Release signing key (Petr Lautrbach), as Fedora's package has it.
local signing_key = "68D21823342A13683AEB3E4EFB4C685B5DC1C13E"
local base = "https://github.com/SELinuxProject/selinux/releases/download/v" .. version .. "/"

-- The library semodule and semanage change the system's policy with, as
-- Fedora builds it, with Fedora's semanage.conf (files/): the installed
-- policy is optimized, and only home directories of real users are labelled
-- as such.

metadata({
	name = "libsemanage",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to manage the SELinux policy of a system",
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
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_provides = {
		main = { "libsemanage.so" },
		dev = {},
		python = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/selinux/semanage.conf" },
		dev = {},
		python = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "security", "selinux" },
	sources = {
		{
			url = base .. "libsemanage-" .. version .. ".tar.gz",
			sha512 = "c6fe6c5f7a66e8682f1e20ddefa7d399f95a3b5f5b745849b942baf3e5fc998fc0a7ed54dfeae233181526ceb682886f089c55f47101229cc5cf6e738c078b06",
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
					"zoi:@core/audit:dev",
					"zoi:@core/bison",
					"zoi:@core/bzip2",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libselinux:dev",
					"zoi:@core/libsepol:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/swig",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/audit:libs",
					"zoi:@core/bzip2",
					"zoi:@core/glibc",
					"zoi:@core/libselinux",
					"zoi:@core/libsepol",
				},
			},
			dev = {
				required = {
					"zoi:@core/libselinux:dev",
					"zoi:@core/libsemanage",
					"zoi:@core/libsepol:dev",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libselinux:python",
					"zoi:@core/libsemanage",
					"zoi:@core/python",
				},
			},
		},
	},
})

-- Upstream's Makefiles: one prefix, and no sbin.
local args = { "PREFIX=/usr", "LIBDIR=/usr/lib", "SHLIBDIR=/usr/lib", "SBINDIR=/usr/bin" }
table.insert(args, "PYTHON=python3")
local src = "libsemanage-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libsemanage.a",
	"usr/lib/libsemanage.so",
	"usr/lib/pkgconfig",
	"usr/share/man/man3",
}

function build()
	once.run("built", function()
		sh.run([[
		export CFLAGS="$CFLAGS -fno-semantic-interposition"
		make -C "$SRC" -j"$(nproc)" ]] .. sh.words(args) .. [[

		make -C "$SRC/src" pywrap ]] .. sh.words(args), { SRC = src })
	end)
end

function package(a)
	local sub = (a and a.sub) or "main"
	if sub == "python" then
		sh.run([[make -C "$SRC/src" DESTDIR="$ROOT" install-pywrap ]] .. sh.words(args), { SRC = src })
	else
		autotools.install(src, args)
		if sub == "dev" then
			files.keep(dev_files)
		else
			files.remove(dev_files)
			sh.run([[
				install -Dm644 "$PKGLUADIR/files/semanage.conf" "$ROOT/etc/selinux/semanage.conf"
				install -d "$ROOT/var/lib/selinux"
			]])
		end
	end
	zlicense(src .. "/LICENSE")
end

function test(a)
	local sub = (a and a.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libsemanage.so.2"
			grep -qx 'path = /usr/bin/sefcontext_compile' "$ROOT/etc/selinux/semanage.conf"
		]],
		dev = [[test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libsemanage)" = "$VER"]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/src" PYTHONPATH="$site" python3 -c 'import semanage'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
