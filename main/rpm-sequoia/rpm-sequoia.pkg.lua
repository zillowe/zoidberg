local version = ZOI.VERSION or "1.10.3"
local sh = REQUIRE("sh")
-- Upstream publishes no signature. The source is the crates.io crate, pinned
-- by hash; its sha256 matches crates.io's checksum.
local sha512 =
	"5e126e8f489a23761120836b8f5311b702dcf3103376040b13f7bd8a39ea09d0e37a029adbbee287f8423370037a497d4cfb7e303ce8fdc9885fc7ade13321fc"

-- The OpenPGP library of RPM (@main/rpm): what upstream supports, as RPM 6
-- has no parser of its own. With OpenSSL for the cryptography, as Fedora
-- builds it: the default, Nettle, has to be version 3, and Zoidberg has 4
-- (Arch Linux keeps a copy of Nettle 3 for it).
--
-- Which algorithms it accepts is read from
-- /etc/crypto-policies/back-ends/rpm-sequoia.config, where there is one.

metadata({
	name = "rpm-sequoia",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OpenPGP library for RPM, using Sequoia",
	website = "https://sequoia-pgp.org/",
	git = "https://github.com/rpm-software-management/rpm-sequoia",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Neal H. Walfield and the Sequoia PGP developers",
		website = "https://sequoia-pgp.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "librpm_sequoia.so.1" },
		hints = { dnf = "rpm-sequoia", pacman = "rpm-sequoia", apt = "librpm-sequoia-1" },
	},
	tags = { "rust", "library", "openpgp", "rpm" },
	sources = {
		{
			url = "https://static.crates.io/crates/rpm-sequoia/rpm-sequoia-" .. version .. ".crate",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					-- openssl-sys reads the headers of OpenSSL 4 with libclang.
					"zoi:@core/llvm:clang",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
	},
})

-- PREFIX and LIBDIR go into rpm-sequoia.pc, LIBDIR into the library's name
-- too. The same everywhere, or Cargo builds again.
local env = {
	VER = version,
	PREFIX = "/usr",
	LIBDIR = "/usr/lib",
	FEATURES = "--no-default-features --features crypto-openssl",
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	sh.run(
		[[
		tar -xf "rpm-sequoia-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "rpm-sequoia-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		env
	)
end

function build()
	sh.run(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "rpm-sequoia-$VER"
		cargo build --release --frozen $FEATURES
	]],
		env
	)
end

function package()
	sh.run(
		[[
		cd "rpm-sequoia-$VER"
		install -Dm755 target/release/librpm_sequoia.so "$ROOT/usr/lib/librpm_sequoia.so.1"
		ln -s librpm_sequoia.so.1 "$ROOT/usr/lib/librpm_sequoia.so"
		install -Dm644 target/release/rpm-sequoia.pc "$ROOT/usr/lib/pkgconfig/rpm-sequoia.pc"
	]],
		env
	)
	zlicense("rpm-sequoia-" .. version .. "/LICENSE.txt")
	zdoc("rpm-sequoia-" .. version .. "/README.md")
end

function test()
	-- Upstream's tests (with the list of symbols RPM uses, checked in the
	-- library built above); then the staged library's name, which RPM's
	-- programs record, and that a C program links it by its .pc file.
	sh.run(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		(cd "rpm-sequoia-$VER" && TEST_DONT_BUILD_LIB=1 cargo test --release --frozen $FEATURES)

		readelf -d "$ROOT/usr/lib/librpm_sequoia.so.1" | grep -q 'SONAME.*\[librpm_sequoia\.so\.1\]'
		grep -qx 'Version: '"$VER" "$ROOT/usr/lib/pkgconfig/rpm-sequoia.pc"
		w="$(mktemp -d "$PWD/sequoia-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <stddef.h>
extern size_t _rpmDigestLength(int algo);
extern int _rpmInitCrypto(void);
/* 8: SHA-256 in OpenPGP. */
int main(void) { return _rpmInitCrypto() == 0 && _rpmDigestLength(8) == 32 ? 0 : 1; }
EOF
		gcc "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lrpm_sequoia
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm -rf "$w"
	]],
		env
	)
	return true
end
