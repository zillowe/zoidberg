local version = ZOI.VERSION or "20261111"
local sha512 = "953f12a4fe9d295e383519cfc7cdb5e6d2ca2477e510492f4f3f6a2f02ac7be9149fe53e33dab2959560acc43197583dbd2c93312a003a73e6af23020fd46c3c"
-- Upstream publishes no signed tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "mobile-broadband-provider-info",
	repo = "core",
	version = version,
	revision = "1",
	description = "APN configuration presets for mobile broadband connections",
	website = "https://gitlab.gnome.org/GNOME/mobile-broadband-provider-info",
	git = "https://gitlab.gnome.org/GNOME/mobile-broadband-provider-info",
	license = "LicenseRef-CC-PDDC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mobile-broadband-provider-info contributors",
		website = "https://gitlab.gnome.org/GNOME/mobile-broadband-provider-info",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "data", "modem", "mobile-broadband", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					-- meson's project() declares C, so it wants a compiler
					-- even though nothing is compiled.
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		base="https://gitlab.gnome.org/GNOME/mobile-broadband-provider-info/-/archive/$VER"
		curl -sSfL --retry 3 --retry-all-errors \
			"$base/mobile-broadband-provider-info-$VER.tar.bz2" \
			-o "mobile-broadband-provider-info-$VER.tar.bz2"
		echo "$SHA512  mobile-broadband-provider-info-$VER.tar.bz2" | sha512sum -c -
		tar -xf "mobile-broadband-provider-info-$VER.tar.bz2"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (arch-meson defaults). The build
	-- generates apns-conf.xml (the Android format) from serviceproviders.xml
	-- with xsltproc.
	cmd(
		[[
		meson setup "mobile-broadband-provider-info-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload
		meson compile -C build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		meson install -C build --destdir "$ROOT"
	]],
		opts
	)

	zlicense("mobile-broadband-provider-info-" .. version .. "/COPYING")
	zdoc("mobile-broadband-provider-info-" .. version .. "/README")
end

function test()
	-- Upstream's checks (as Arch Linux's check()): no stray blanks, and
	-- serviceproviders.xml validates against its DTD (xmllint).
	cmd(
		[[
		meson test -C build --print-errorlogs
		db="$ROOT/usr/share/mobile-broadband-provider-info"
		test -s "$db/serviceproviders.xml"
		test -s "$db/serviceproviders.2.dtd"
		test -s "$db/apns-conf.xml"
		grep -qF "database=" "$ROOT/usr/share/pkgconfig/mobile-broadband-provider-info.pc"
	]],
		opts
	)
	return true
end
