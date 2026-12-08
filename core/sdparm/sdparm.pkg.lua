local version = ZOI.VERSION or "1.12"
local sha512 =
	"37d562271bd9aba34cce3b74f4bcdbe2fcad52e37399fbfb5b457c0e38e04f9376f97547b930643ec870998d82a08ac6a9c93c94b217fcc4c059adda5315fca5"
-- Upstream publishes no signature; the release tarball, as Arch Linux uses
-- it, is pinned by hash. The hash matches Arch Linux's PKGBUILD (sha512).
-- Fetched over plain HTTP, as Arch Linux does: the site's TLS certificate
-- has expired. The pinned hash is the trust anchor.

metadata({
	name = "sdparm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An utility similar to hdparm but for SCSI devices",
	website = "http://sg.danny.cz/sg/sdparm.html",
	git = "https://github.com/doug-gilbert/sdparm",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Douglas Gilbert",
		website = "http://sg.danny.cz/sg/",
	},
	bins = { "sdparm", "sas_disk_blink", "scsi_ch_swp" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sdparm" },
		hints = { dnf = "sdparm", pacman = "sdparm" },
	},
	tags = { "c", "cli", "storage", "scsi" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			-- sas_disk_blink and scsi_ch_swp are bash scripts.
			"zoi:@core/bash",
			"zoi:@core/glibc",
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
			"http://sg.danny.cz/sg/p/sdparm-$VER.tar.xz" \
			-o "sdparm-$VER.tar.xz"
		echo "$SHA512  sdparm-$VER.tar.xz" | sha512sum -c -
		tar -xf "sdparm-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "sdparm-$VER"
		./configure --prefix=/usr
		make
		make check
	]],
		opts
	)
end

function package()
	cmd([[make -C "sdparm-$VER" DESTDIR="$ROOT" install]], opts)

	local src = "sdparm-" .. version
	zdoc(src .. "/README")
	zlicense(src .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/sdparm" --version]], opts)
	return true
end
