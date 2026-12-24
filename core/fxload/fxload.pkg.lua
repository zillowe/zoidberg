local version = ZOI.VERSION or "2008_10_13"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. Upstream publishes no signature.
local sha512 =
	"f8a654c51a392ac95672a24962ac3b83ea4e0cb62d51a0696f6bdfdefbc7b5cfb033aa9cd80ee676a6bb00061bd635d7eb3920769f982188d8733c862838bc32"

-- As Rocky Linux builds it (Arch Linux leaves it to the AUR): without
-- a3load.hex, the Cypress second-stage loader, which may not be redistributed
-- (Rocky removes it from its tarball; this recipe deletes it before building),
-- and with Rocky's patches (patches/) dropping its mention and passing the
-- linker flags. Installed in /usr/bin. Loads firmware into EZ-USB devices,
-- such as the USB audio interfaces alsa-tools' loaders set up.

metadata({
	name = "fxload",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Downloads firmware into Cypress EZ-USB, FX and FX2 devices",
	website = "https://linux-hotplug.sourceforge.net/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Brownell and the linux-hotplug project",
		website = "https://linux-hotplug.sourceforge.net/",
	},
	bins = { "fxload" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "fxload" },
		hints = { dnf = "fxload", apt = "fxload" },
	},
	tags = {
		"c",
		"cli",
		"hardware",
		"usb",
		"firmware",
	},
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/linux-hotplug/fxload-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/1f/fxload-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "fxload-" .. version

function prepare()
	once.run("prepared", function()
		-- As Rocky Linux: the Cypress loader goes, and its mention with it.
		sh.run(
			[[
			rm "$SRC/a3load.hex"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- The Makefile adds RPM_OPT_FLAGS to its own flags (as Rocky Linux
		-- builds it, as a position-independent executable).
		sh.run(
			[[make -C "$SRC" RPM_OPT_FLAGS="${CFLAGS:-} -fPIE" LDFLAGS="${LDFLAGS:-} -pie"]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		install -Dm755 "$SRC/fxload" "$ROOT/usr/bin/fxload"
		install -Dm644 "$SRC/fxload.8" "$ROOT/usr/share/man/man8/fxload.8"
		install -Dm644 "$SRC/README.txt" "$ROOT/usr/share/doc/fxload/README.txt"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Without a device it prints its usage (and fails): it runs.
	sh.run([["$ROOT/usr/bin/fxload" -h 2>&1 | grep -F "usage"]])
	return true
end
