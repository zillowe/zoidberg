local version = ZOI.VERSION or "2.6.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"fffad60003ba2e098d0a3e7df6bf194eaf38fd597b0711c02c9c52e5263f680a1effbc34e11d9b200691b60784e911fc08c21f0b478f964cc185e8a1c86f9bd8"
-- Release signing key (Tom Hromatka), listed in Arch Linux's validpgpkeys.
-- Paul Moore (7100AADFAE6E6E940D2E0AD655E45A5AE8CA7C8A) also signs releases,
-- but his key is only bound with SHA-1 self-signatures, which Zoi's verifier
-- rejects.
local signing_key = "47A68FCE37C7D7024FD65E11356CE62C2B524099"

-- As Arch Linux builds it (libseccomp and python-libseccomp), with
-- upstream's regression tests as Arch runs them.

metadata({
	name = "libseccomp",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Enhanced seccomp library",
	website = "https://github.com/seccomp/libseccomp",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paul Moore",
		website = "https://github.com/seccomp/libseccomp",
	},
	bins = { "scmp_sys_resolver" },
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		python = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libseccomp.so.2" },
			hints = { dnf = "libseccomp", pacman = "libseccomp" },
		},
	},
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	tags = { "c", "library", "seccomp", "security" },
	sources = {
		{
			url = "https://github.com/seccomp/libseccomp/releases/download/v" .. version .. "/libseccomp-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/python/cython",
					"zoi:@core/gcc",
					"zoi:@core/gperf",
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			-- Python bindings, split like Arch Linux's python-libseccomp. The
			-- extension links libseccomp statically.
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "libseccomp-" .. version

function build()
	-- Built once for both sub-packages. The static library is built because
	-- the Python extension links ../.libs/libseccomp.a; it is not shipped.
	once.run("built", function()
		autotools.configure(src)
		autotools.make(src)
		sh.run(
			[[
			cd "$SRC/src/python"
			VERSION_RELEASE="$VER" CPPFLAGS="${CPPFLAGS:-} -I$PWD/../../include" \
				python -m build --wheel --no-isolation
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "python" then
		sh.run(
			[[
			cd "$SRC/src/python"
			VERSION_RELEASE="$VER" python -m installer --destdir="$ROOT" dist/*.whl
		]],
			{ SRC = src, VER = version }
		)
	else
		autotools.install(src)
		sh.run([[rm -f "$ROOT"/usr/lib/libseccomp.a "$ROOT"/usr/lib/libseccomp.la]])
		zdoc(src .. "/CHANGELOG")
		zdoc(src .. "/README.md")
		zdoc(src .. "/SECURITY.md")
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "python" then
		-- The extension links libseccomp statically; it builds a filter and
		-- exports it as BPF without loading it.
		sh.run([[
			sp=$(echo "$ROOT"/usr/lib/python3*/site-packages)
			PYTHONPATH="$sp" python -c '
import os, seccomp, tempfile
f = seccomp.SyscallFilter(defaction=seccomp.ALLOW)
f.add_rule(seccomp.KILL, "ptrace")
with tempfile.TemporaryFile() as t:
    f.export_bpf(t)
    assert os.fstat(t.fileno()).st_size > 0
'
		]])
		return true
	end
	-- Upstream's regression tests (filters generated and simulated in
	-- user space), as Arch Linux runs them; then the staged resolver.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test -e "$ROOT/usr/lib/libseccomp.so.2"
		test -f "$ROOT/usr/lib/pkgconfig/libseccomp.pc"
		test "$("$ROOT/usr/bin/scmp_sys_resolver" -a x86_64 read)" = 0
		test "$("$ROOT/usr/bin/scmp_sys_resolver" -a x86_64 0)" = read
	]])
	return true
end
