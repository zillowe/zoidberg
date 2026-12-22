local version = ZOI.VERSION or "1.12.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- The release tarball (GitLab's release asset, the file Fedora's sources
-- file lists); the hash matches Fedora's SHA512. It is also checked against
-- its signature, made with Victor Toso's key, one Arch Linux lists for the
-- signed tag.
local sha512 =
	"3c5664036d161d428eaeef3d259cf96050313d4465d4a1121000e2d1f92266830bc02a124c8dcba28f2ab5e78cf6007d68c9fb89138f49e1bce9d8ea0f63d90a"
local signing_keys = {
	"206D3B352F566F3B0E6572E997D9123DE37A484F",
}

-- The tools that manage the osinfo database (import, export, validate,
-- path), as Arch Linux builds them (with -Werror dropped). main/osinfo-db
-- is installed with them. Upstream's tests download the live database, so
-- test() round-trips a small database offline instead.

metadata({
	name = "osinfo-db-tools",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools for managing the osinfo database",
	website = "https://libosinfo.org/",
	git = "https://gitlab.com/libosinfo/osinfo-db-tools",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libosinfo project",
		website = "https://libosinfo.org/",
	},
	bins = { "osinfo-db-export", "osinfo-db-import", "osinfo-db-path", "osinfo-db-validate" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "osinfo-db-import", "osinfo-db-validate" },
		hints = { dnf = "osinfo-db-tools", pacman = "osinfo-db-tools", apt = "osinfo-db-tools" },
	},
	tags = { "c", "virtualization", "osinfo" },
	sources = {
		{
			url = "https://gitlab.com/libosinfo/osinfo-db-tools/-/releases/v"
				.. version
				.. "/downloads/osinfo-db-tools-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					-- pod2man
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/json-glib",
			"zoi:@core/libarchive",
			"zoi:@core/libxml2",
			"zoi:@main/libsoup3",
		},
	},
})

local src = "osinfo-db-tools-" .. version

function prepare()
	sh.run([[sed -i "s/'-Werror'//; s/-Werror//" "$SRC/meson.build"]], { SRC = src })
end

function build()
	-- pod2man is in Perl's script directory, which only login shells have
	-- on PATH.
	sh.run([[printf "[binaries]\npod2man = '/usr/bin/core_perl/pod2man'\n" > pod2man.ini]])
	meson.setup(src, "build", { "--native-file=pod2man.ini" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged tools run; a one-OS database is exported to an archive and
	-- imported into a scratch root (validation needs osinfo-db's schema: its
	-- recipe validates the real database).
	sh.run([[
		bin="$ROOT/usr/bin"
		for b in export import path validate; do
			"$bin/osinfo-db-$b" --help >/dev/null
		done
		rm -rf t-db t-root t.tar.xz
		mkdir -p t-db/os/example.org
		cat > t-db/os/example.org/zoi-1.xml <<'EOF2'
<?xml version="1.0" encoding="UTF-8"?>
<libosinfo version="0.0.1">
  <os id="http://example.org/zoi/1">
    <short-id>zoi1</short-id>
    <name>Zoi Test 1</name>
    <version>1</version>
    <vendor>Zillowe</vendor>
    <family>linux</family>
    <distro>zoi</distro>
  </os>
</libosinfo>
EOF2
		"$bin/osinfo-db-export" --dir t-db --version 1 t.tar.xz
		mkdir t-root
		"$bin/osinfo-db-import" --root "$PWD/t-root" --system t.tar.xz
		test -f t-root/usr/share/osinfo/os/example.org/zoi-1.xml
		rm -rf t-db t-root t.tar.xz
	]])
	return true
end
