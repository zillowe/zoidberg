local version = ZOI.VERSION or "3.9.5"
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"68835ea91e783da492103dfb4370823fc92c994dc171c51781336d038654181a48a6c36222cb7240af8f0827057cd3ded47948a6385b2483b8647941f64aa869"

-- The daemon that manages Stratis pools (thin provisioning, XFS and,
-- optionally, encryption and caches), the small one for the initramfs, and
-- their dracut module. Clevis is not packaged, so pools cannot be bound to a
-- TPM2 or a Tang server by Stratis itself, and its dracut module for that is
-- left out.

metadata({
	name = "stratisd",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Daemon that manages Stratis storage pools",
	website = "https://stratis-storage.github.io",
	git = "https://github.com/stratis-storage/stratisd",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Stratis developers",
		website = "https://github.com/stratis-storage",
	},
	bins = {
		"stratis-min",
		"stratis-dumpmetadata",
		"stratis-predict-usage",
		"stratis-decode-dm",
		"stratisd-tools",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "rust", "storage", "daemon" },
	sources = {
		{
			url = "https://github.com/stratis-storage/stratisd/archive/stratisd-v" .. version .. ".tar.gz",
			name = "stratisd-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- bindgen (libcryptsetup, libblkid, devicemapper and
					-- systemd) needs libclang.
					"zoi:@core/llvm:clang",
					"zoi:@core/asciidoc",
					"zoi:@core/cryptsetup:dev",
					"zoi:@core/curl",
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/libxslt",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/cryptsetup",
			"zoi:@core/cryptsetup:libs",
			"zoi:@core/dbus",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/lvm2:device-mapper",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
			"zoi:@core/thin-provisioning-tools",
			"zoi:@core/util-linux:libs",
			"zoi:@core/xfsprogs",
		},
		optional = {
			"zoi:@core/dracut: starting a pool with the root filesystem at boot",
			"zoi:@extra/stratis-cli: the stratis command",
		},
	},
})

local src = "stratisd-stratisd-v" .. version

local opts = {
	check = true,
	env = {
		SRC = src,
		VER = version,
	},
}

function prepare()
	-- The initramfs starts the root pool as soon as udev runs and gives up
	-- after five seconds: with the pool on a LUKS device, while its
	-- passphrase is still being asked for. It waits for those devices.
	-- Crates are fetched here, so the offline build finds them.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "$SRC"
		sed -i 's/^After=paths.target systemd-ask/After=paths.target cryptsetup.target systemd-ask/' \
			src/bin/utils/generators/stratis_setup_generator.rs
		grep -q '^After=paths.target cryptsetup.target' src/bin/utils/generators/stratis_setup_generator.rs
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- As upstream's build-all; the two udev helpers are linked dynamically
	-- (upstream's rule insists on a static C library).
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home" CARGO_NET_OFFLINE=true
		cd "$SRC"
		make stratisd build-min build-utils stratisd-tools build-all-man
		cargo build --frozen --release --no-default-features --features udev_scripts \
			--bin=stratis-str-cmp --bin=stratis-base32-decode
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$SRC"
		make DESTDIR="$ROOT" LIBEXECDIR=/usr/lib/stratisd install
		rm -r "$ROOT/usr/lib/dracut/modules.d/50stratis-clevis"
		rm "$ROOT/usr/lib/systemd/system-generators/stratis-clevis-setup-generator"
	]],
		opts
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests, without those that need root, loop devices or
	-- spare disks; then the staged programs and the paths in the units.
	cmd(
		[[
		(
			export CARGO_HOME="$PWD/cargo-home"
			cd "$SRC"
			cargo test --frozen --release --lib -- --skip real_ --skip loop_ --skip clevis_
		)
		"$ROOT/usr/lib/stratisd/stratisd" --version | grep -qF "$VER"
		"$ROOT/usr/lib/stratisd/stratisd-min" --version | grep -qF "$VER"
		"$ROOT/usr/bin/stratis-min" --version
		"$ROOT/usr/lib/udev/stratis-str-cmp" a a
		grep -qF 'ExecStart=/usr/lib/stratisd/stratisd ' "$ROOT/usr/lib/systemd/system/stratisd.service"
		grep -qF /usr/lib/stratisd/stratisd-min "$ROOT/usr/lib/dracut/modules.d/50stratis/module-setup.sh"
		test -x "$ROOT/usr/lib/systemd/system-generators/stratis-setup-generator"
		test -s "$ROOT/usr/share/man/man8/stratisd.8"
	]],
		opts
	)
	return true
end
