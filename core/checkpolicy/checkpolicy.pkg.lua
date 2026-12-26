local version = ZOI.VERSION or "3.12.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is checked again as pinned.
-- Release signing key (Petr Lautrbach), as Fedora's package has it.
local signing_key = "68D21823342A13683AEB3E4EFB4C685B5DC1C13E"
local base = "https://github.com/SELinuxProject/selinux/releases/download/v" .. version .. "/"

-- Compiles SELinux policies (checkpolicy) and policy modules (checkmodule),
-- with sedismod and sedispol, which show what is in a compiled one, as
-- Fedora builds it.

metadata({
	name = "checkpolicy",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "SELinux policy compiler",
	website = "https://github.com/SELinuxProject/selinux/wiki",
	git = "https://github.com/SELinuxProject/selinux",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SELinux project",
		website = "https://github.com/SELinuxProject/selinux",
	},
	bins = {
		"checkmodule",
		"checkpolicy",
		"sedismod",
		"sedispol",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "cli", "security", "selinux" },
	sources = {
		{
			url = base .. "checkpolicy-" .. version .. ".tar.gz",
			sha512 = "ef4af9b3f4d1a01df2393f24a2ef6ca476d3dc51fac8e88e021520a0cfcd5e3afa2b468659eeac560b8c14a2924a2f780e41e1427e6636133799914130612370",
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
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libsepol",
					"zoi:@core/libsepol:static",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libsepol",
		},
	},
})

-- Upstream's Makefiles: one prefix, and no sbin.
local args = { "PREFIX=/usr", "LIBDIR=/usr/lib", "SHLIBDIR=/usr/lib", "SBINDIR=/usr/bin" }
table.insert(args, "LIBSEPOLA=/usr/lib/libsepol.a")
local src = "checkpolicy-" .. version

function build()
	for _, dir in ipairs({ src, src .. "/test" }) do
		autotools.make(dir, args)
	end
end

function package()
	autotools.install(src, args)
	sh.run(
		[[
		install -Dm755 "$SRC/test/dismod" "$ROOT/usr/bin/sedismod"
		install -Dm755 "$SRC/test/dispol" "$ROOT/usr/bin/sedispol"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- A small module compiles, and one with an unknown type does not.
	sh.run([[
		w="$(mktemp -d)"
		printf 'module zoi 1.0;\nrequire { type etc_t; class file read; }\ntype zoi_t;\nallow zoi_t etc_t:file read;\n' > "$w/zoi.te"
		"$ROOT/usr/bin/checkmodule" -M -m -o "$w/zoi.mod" "$w/zoi.te"
		test -s "$w/zoi.mod"
		echo 'allow crab_t etc_t:file read;' >> "$w/zoi.te"
		! "$ROOT/usr/bin/checkmodule" -M -m -o "$w/bad.mod" "$w/zoi.te"
		rm -r "$w"
	]])
	return true
end
