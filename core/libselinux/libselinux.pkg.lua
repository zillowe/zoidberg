local version = ZOI.VERSION or "3.12.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is checked again as pinned.
-- Release signing key (Petr Lautrbach), as Fedora's package has it.
local signing_key = "68D21823342A13683AEB3E4EFB4C685B5DC1C13E"
local base = "https://github.com/SELinuxProject/selinux/releases/download/v" .. version .. "/"

-- What programs use to talk to SELinux, and getenforce, setenforce,
-- getsebool, matchpathcon and the like, as Fedora builds it (PCRE2, no
-- Ruby bindings). Upstream's test programs are left out as Fedora does, and
-- two get names that say what they are for (selinuxdefcon, selinuxconlist).
-- It does nothing on a system where SELinux is off.

metadata({
	name = "libselinux",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "SELinux library and basic utilities",
	website = "https://github.com/SELinuxProject/selinux/wiki",
	git = "https://github.com/SELinuxProject/selinux",
	license = "LicenseRef-Public-Domain",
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
	sub_bins = {
		main = { "avcstat", "getenforce", "getpidprevcon", "getpolicyload", "getsebool", "matchpathcon", "sefcontext_compile", "selabel_compare", "selabel_digest", "selabel_get_digests_all_partial_matches", "selabel_lookup", "selabel_lookup_best_match", "selabel_partial_match", "selinux_check_access", "selinuxconlist", "selinuxdefcon", "selinuxenabled", "selinuxexeccon", "setenforce", "validatetrans" },
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libselinux.so" },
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
			url = base .. "libselinux-" .. version .. ".tar.gz",
			sha512 = "ba36c8e353251d892c4e141089ed333806ed09550acedd5c8f2ac6f21361a46d13a1cff75cc010a1c14ce3a49e05c5a35c50e84c397bce30258554769336845a",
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
					"zoi:@core/gcc",
					"zoi:@core/libsepol:dev",
					"zoi:@core/make",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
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
					"zoi:@core/glibc",
					"zoi:@core/libsepol",
					"zoi:@core/pcre2",
				},
			},
			dev = {
				required = {
					"zoi:@core/libselinux",
					"zoi:@core/libsepol:dev",
					"zoi:@core/pcre2",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libselinux",
					"zoi:@core/python",
				},
			},
		},
	},
})

-- Upstream's Makefiles: one prefix, and no sbin.
local args = { "PREFIX=/usr", "LIBDIR=/usr/lib", "SHLIBDIR=/usr/lib", "SBINDIR=/usr/bin" }
table.insert(args, "USE_PCRE2=y")
table.insert(args, "PYTHON=python3")
local src = "libselinux-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libselinux.a",
	"usr/lib/libselinux.so",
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
		python.install(src .. "/src")
		-- As upstream's install-pywrap.
		sh.run(
			[[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			install -m644 "$SRC/src/selinux.py" "$site/selinux/__init__.py"
			so="$(basename "$site"/selinux/_selinux*.so)"
			ln -s "selinux/$so" "$site/$so"
		]],
			{ SRC = src }
		)
	else
		autotools.install(src, args)
		if sub == "dev" then
			files.keep(dev_files)
		else
			files.remove(dev_files)
			sh.run([[
				cd "$ROOT/usr/bin"
				rm compute_* getfilecon getpidcon getseuser policyvers setfilecon \
					selinux_check_securetty_context togglesebool
				rm "$ROOT"/usr/share/man/man8/togglesebool.8
				mv getdefaultcon selinuxdefcon
				mv getconlist selinuxconlist
				install -Dm644 "$PKGLUADIR/files/libselinux.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/libselinux.conf"
			]])
		end
	end
	zlicense(src .. "/LICENSE")
end

function test(a)
	local sub = (a and a.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d)"
			# The file contexts matchpathcon and labelling use.
			printf '/etc(/.*)?\tsystem_u:object_r:etc_t:s0\n/etc/shadow\t--\tsystem_u:object_r:shadow_t:s0\n' > "$w/fc"
			"$ROOT/usr/bin/sefcontext_compile" -o "$w/fc.bin" "$w/fc"
			"$ROOT/usr/bin/selabel_lookup" -b file -f "$w/fc" -k /etc/shadow -t file | grep -F shadow_t
			"$ROOT/usr/bin/selabel_lookup" -b file -f "$w/fc" -k /etc/passwd -t file | grep -F :etc_t
			rm -r "$w"
		]],
		dev = [[test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libselinux)" = "$VER"]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/src" PYTHONPATH="$site" \
				python3 -c 'import selinux, selinux.audit2why; print(selinux.is_selinux_enabled())'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
