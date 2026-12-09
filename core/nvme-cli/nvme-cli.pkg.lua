local version = ZOI.VERSION or "3.3"
-- Upstream publishes no release tarball of its own, so this is GitHub's
-- archive of the v3.3 tag, as Arch Linux uses. Arch only records its
-- sha256 (41cb53cc...), which matched the download this sha512 was
-- computed from; Gentoo and Alpine were still on older releases.
local sha512 = "90d1ab14f5005c7e6921539001b786f01f215dad63aaf9d3ce1e604b7058331f7ffcb054938584a0c9094531362f7691b9576c72a31325b29d02ae03c5001b54"

metadata({
	name = "nvme-cli",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NVM-Express user space tooling for Linux",
	website = "https://github.com/linux-nvme/nvme-cli",
	git = "https://github.com/linux-nvme/nvme-cli",
	-- nvme-cli is GPL-2.0-or-later (one file GPL-2.0-only); the libnvme
	-- library it builds (merged into nvme-cli in 3.0) is LGPL-2.1-or-later;
	-- the Solidigm plugin's telemetry code is MIT and the CRC32 table is
	-- Gary S. Brown's (public-domain-like) notice. See LICENSES/.
	license = "GPL-2.0-or-later AND GPL-2.0-only AND LGPL-2.1-or-later AND MIT AND LicenseRef-Gary-S-Brown-CRC32",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The linux-nvme contributors",
		website = "https://github.com/linux-nvme",
	},
	bins = { "nvme" },
	-- libnvme now ships with nvme-cli (Arch Linux keeps the 1.x library as
	-- a separate libnvme package; this is the 3.x API, libnvme3).
	provides = { "libnvme3.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "nvme" },
		hints = { dnf = "nvme-cli", pacman = "nvme-cli" },
	},
	backup = {
		"${usrroot}/etc/nvme/nvme-fabrics.conf.sample",
	},
	tags = { "c", "cli", "nvme", "storage" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/json-c",
					"zoi:@core/keyutils",
					"zoi:@core/kmod",
					"zoi:@core/libarchive",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					-- libsystemd for nvme-discoverd, and the unit and udev
					-- rules directories.
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/json-c",
			"zoi:@core/keyutils",
			"zoi:@core/kmod",
			"zoi:@core/openssl",
			"zoi:@core/systemd:libs",
		},
		optional = {
			-- nvme loads libarchive at run time (dlopen), only for the log
			-- archives of a few vendor plugins.
			"zoi:@core/libarchive:for vendor plugin log archives",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/linux-nvme/nvme-cli/archive/refs/tags/v$VER.tar.gz" \
			-o "nvme-cli-$VER.tar.gz"
		echo "$SHA512  nvme-cli-$VER.tar.gz" | sha512sum -c -
		tar -xf "nvme-cli-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (prebuilt man pages, no KMIP),
	-- with the optional libraries named explicitly instead of detected,
	-- no Python bindings (Arch builds none either) and no examples. The
	-- unit and CLI tests need no NVMe device and run with meson test; the
	-- e2e tests, which do, stay disabled.
	cmd(
		[[
		meson setup "nvme-cli-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--sysconfdir=/etc \
			--buildtype=plain \
			--wrap-mode=nofallback \
			-Db_pie=true \
			-Ddocs=man \
			-Dkmip=disabled \
			-Djson-c=enabled \
			-Dopenssl=enabled \
			-Dkeyutils=enabled \
			-Dlibkmod=enabled \
			-Dlibarchive=enabled \
			-Dpython=disabled \
			-Dexamples=false \
			-Dsystemddir=lib/systemd/system \
			-Dudevrulesdir=lib/udev/rules.d
		meson compile -C build -j"$(nproc)"
		meson test -C build --print-errorlogs
	]],
		opts
	)
end

function package()
	cmd(
		[[
		meson install -C build --destdir "$ROOT"
		test -f "$ROOT/usr/share/man/man1/nvme.1"
	]],
		opts
	)

	local src = "nvme-cli-" .. version
	zlicense(src .. "/LICENSE")
	for _, l in ipairs({
		"GPL-2.0-only",
		"GPL-2.0-or-later",
		"LGPL-2.1-or-later",
		"LicenseRef-Gary-S-Brown-CRC32",
		"MIT",
	}) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/nvme" version | grep -F "$VER"
		test -e "$ROOT/usr/lib/libnvme3.so.1"
		test -d "$ROOT/usr/include/libnvme3"
	]],
		opts
	)
	return true
end
