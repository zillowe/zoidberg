local version = ZOI.VERSION or "0.414"
local sh = REQUIRE("sh")
local sha512 =
	"ddaf92a749dcabcae4c12c2770f27b455bc673733b0c0e0c135f4f9b2ee8426b01dc557fd73efac4c711abd816402a255154bcf6313522317049e2dae00f9941"
-- Upstream publishes no release tarball and signs only its git tags, so the
-- source is GitHub's tag archive.

-- As Arch Linux builds it (0.412 there). Arch runs no tests; test() runs
-- the parts of upstream's `make check` that need neither lspci (pciutils
-- depends on hwdata) nor podman (its USB check runs in a container).

metadata({
	name = "hwdata",
	repo = "core",
	version = version,
	revision = "2",
	description = "Hardware identification databases (pci.ids, usb.ids, etc.)",
	website = "https://github.com/vcrhonek/hwdata",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vitezslav Crhonek",
		website = "https://github.com/vcrhonek/hwdata",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "data", "hardware" },
	sources = {
		{
			url = "https://github.com/vcrhonek/hwdata/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "hwdata-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					-- upstream's pci.ids order check
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "hwdata-" .. version

function build()
	-- Arch Linux's options: no blacklist of modules (kmod's own
	-- configuration decides that).
	sh.run([[cd "$SRC" && ./configure --prefix=/usr --disable-blacklist]], { SRC = src })
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	-- LICENSE states the dual licensing (GPL-2.0-or-later or XFree86-1.0);
	-- COPYING is the GPL-2.0 text.
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/COPYING")
end

function test()
	-- From upstream's `make check`: pci.ids keeps its sort order, and every
	-- ID file is valid UTF-8. Then the staged files: each database, and a
	-- known vendor in pci.ids and usb.ids.
	sh.run(
		[[
		cd "$SRC"
		python3 ./check-pci-ids.py
		for f in pci.ids usb.ids oui.txt iab.txt pnp.ids; do
			iconv -f UTF-8 -t UTF-8 "$f" > /dev/null
		done
		d="$ROOT/usr/share/hwdata"
		for f in pci.ids usb.ids oui.txt iab.txt pnp.ids; do
			test -s "$d/$f"
		done
		grep -q '^8086  Intel Corporation' "$d/pci.ids"
		grep -q '^1d6b  Linux Foundation' "$d/usb.ids"
		test ! -e "$ROOT/usr/lib/modprobe.d/dist-blacklist.conf"
	]],
		{ SRC = src }
	)
	return true
end
