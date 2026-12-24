local version = ZOI.VERSION or "3.12.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is checked again as pinned.
-- Release signing key (Petr Lautrbach), as Fedora's package has it.
local signing_key = "68D21823342A13683AEB3E4EFB4C685B5DC1C13E"
local base = "https://github.com/SELinuxProject/selinux/releases/download/v" .. version .. "/"

-- Compiles policies written in CIL, the language policy modules are kept in,
-- as Fedora builds it, without the PDF guide (docs/ needs pandoc and TeX).

metadata({
	name = "secilc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Compiler for the SELinux Common Intermediate Language",
	website = "https://github.com/SELinuxProject/selinux/wiki",
	git = "https://github.com/SELinuxProject/selinux",
	license = "BSD-2-Clause",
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
		"secil2conf",
		"secil2tree",
		"secilc",
		"secilcheck",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "cli", "security", "selinux" },
	sources = {
		{
			url = base .. "secilc-" .. version .. ".tar.gz",
			sha512 = "81aba11a0b8c3058195597eddefa09ad1cbf0f16fe31d645323d24d37127292291b210cb76b7125681a9cf3d38548354adb752ac91bebe886b8da3a89691a072",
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
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/libsepol",
					"zoi:@core/libsepol:static",
					"zoi:@core/make",
					"zoi:@core/xmlto",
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
table.insert(args, "LIBSEPOL_STATIC=/usr/lib/libsepol.a")
local src = "secilc-" .. version

function build()
	autotools.make(src, args)
end

function package()
	autotools.install(src, args)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's example policy.
	sh.run(
		[[
		w="$(mktemp -d)"
		"$ROOT/usr/bin/secilc" -o "$w/policy" -f "$w/contexts" "$SRC/test/policy.cil"
		test -s "$w/policy"
		rm -r "$w"
	]],
		{ SRC = src }
	)
	return true
end
