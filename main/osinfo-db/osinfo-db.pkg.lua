local version = ZOI.VERSION or "20260812"
local sh = REQUIRE("sh")
-- The release tarball (GitLab's release asset); the hash matches Alpine
-- Linux's APKBUILD (SHA512). Its signature is made with a key Arch Linux
-- does not list for the signed tag it builds, so the hash is pinned without
-- a signature check.
local sha512 =
	"991a42f9915e257fec82cd553ae5ca6007923ce2c24d935954213bf8b02f3c72f68c1c7a3a6e73e9e61bc869fdc391389f8bf3acdc7780bfbb13085cb253460f"

-- The osinfo database: operating systems, hypervisors and virtual hardware,
-- for libosinfo (GNOME Boxes, virt-manager, localsearch's disc image
-- extractor). Arch Linux builds the XML from the git tag and installs it to
-- /usr/share/osinfo; the release tarball holds the same built XML, which
-- osinfo-db-import installs there, as Alpine Linux and Fedora do. test()
-- validates the installed database (Arch Linux's check() runs pytest).

metadata({
	name = "osinfo-db",
	repo = "main",
	version = version,
	revision = "1",
	description = "Osinfo database of information about operating systems for virtualization provisioning tools",
	website = "https://libosinfo.org/",
	git = "https://gitlab.com/libosinfo/osinfo-db",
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/share/osinfo/VERSION" },
		hints = { dnf = "osinfo-db", pacman = "osinfo-db", apt = "osinfo-db" },
	},
	tags = { "data", "virtualization", "osinfo" },
	sources = {
		{
			url = "https://gitlab.com/libosinfo/osinfo-db/-/releases/v"
				.. version
				.. "/downloads/osinfo-db-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@main/osinfo-db-tools",
				},
			},
		},
	},
})

local archive = "osinfo-db-" .. version .. ".tar.xz"

function package()
	sh.run([[osinfo-db-import --root "$ROOT" --dir /usr/share/osinfo "$ARCHIVE"]], { ARCHIVE = archive })
	sh.run([[
		rm -rf lic && mkdir lic
		tar -xJf "$ARCHIVE" -C lic --wildcards '*/LICENSE'
	]], { ARCHIVE = archive })
	zlicense("lic/osinfo-db-" .. version .. "/LICENSE")
end

function test()
	sh.run([[
		db="$ROOT/usr/share/osinfo"
		test "$(cat "$db/VERSION")" = "$VER"
		test -d "$db/os/fedoraproject.org"
		osinfo-db-validate --dir "$db"
	]], { VER = version })
	return true
end
