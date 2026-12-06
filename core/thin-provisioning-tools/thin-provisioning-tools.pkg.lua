local version = ZOI.VERSION or "1.3.4"
local sha512 =
	"a63b3ae880c7de502e2cae28e2be2c04296e013cd2c3eaaa7654bf2c0c788fe369b93804d570a0669031794efa758e08f353deb0a7ca0f78c6e5195a82835d55"
-- Upstream publishes no signature (Arch Linux builds the unsigned git tag);
-- this is GitHub's archive of the v1.3.4 tag, pinned by hash. The hash
-- matches Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).

metadata({
	name = "thin-provisioning-tools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Suite of tools for manipulating the metadata of the dm-thin device-mapper target",
	website = "https://github.com/jthornber/thin-provisioning-tools",
	git = "https://github.com/jthornber/thin-provisioning-tools",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joe Thornber",
		website = "https://github.com/jthornber",
	},
	bins = {
		"pdata_tools",
		"cache_check",
		"cache_dump",
		"cache_metadata_size",
		"cache_repair",
		"cache_restore",
		"cache_writeback",
		"era_check",
		"era_dump",
		"era_invalidate",
		"era_restore",
		"thin_check",
		"thin_delta",
		"thin_dump",
		"thin_ls",
		"thin_metadata_pack",
		"thin_metadata_size",
		"thin_metadata_unpack",
		"thin_migrate",
		"thin_repair",
		"thin_restore",
		"thin_rmap",
		"thin_trim",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "thin_ls" },
		hints = { dnf = "device-mapper-persistent-data", pacman = "thin-provisioning-tools" },
	},
	tags = { "rust" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- bindgen (the devicemapper crate) needs libclang.
					"zoi:@core/llvm:clang",
					"zoi:@core/curl",
					"zoi:@core/device-mapper",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: LTO.
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
		CARGO_PROFILE_RELEASE_LTO = "true",
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/jthornber/thin-provisioning-tools/archive/v$VER.tar.gz" \
			-o "thin-provisioning-tools-$VER.tar.gz"
		echo "$SHA512  thin-provisioning-tools-$VER.tar.gz" | sha512sum -c -
		tar -xf "thin-provisioning-tools-$VER.tar.gz"
		export CARGO_HOME="$PWD/cargo-home"
		cd "thin-provisioning-tools-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "thin-provisioning-tools-$VER"
		cargo build --frozen --release
	]],
		opts
	)
end

function package()
	-- As Arch Linux, but STRIP=true: upstream's install strips pdata_tools,
	-- which would leave the debug sub-package empty.
	cmd(
		[[
		cd "thin-provisioning-tools-$VER"
		make \
			DESTDIR="$ROOT/usr" \
			BINDIR="$ROOT/usr/bin" \
			DATADIR="$ROOT/usr/share" \
			STRIP=true \
			install
	]],
		opts
	)

	local src = "thin-provisioning-tools-" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/thin_check" -V]], opts)
	return true
end
