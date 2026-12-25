local version = ZOI.VERSION or "2.8.9"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest.
local sha512 =
	"34f61a0e45cd0e138b6ef6d253d4c637bd181f68aea33d661e073cc6f6b17814e13757db58ae978a9ea942231b2df8350c6f6a16149810bb9450536a4cf7237e"
-- Release signing key (Milan Broz), from upstream's published keys.
local signing_key = "2A2918243FDE46648D0686F9D9B0577BD93E98FC"

-- As Arch Linux builds it: OpenSSL as the crypto backend, external token
-- plugins (libcryptsetup loads them from /usr/lib/cryptsetup: systemd's
-- FIDO2, TPM2 and PKCS#11 tokens and the SSH token below), and upstream's
-- test suite (the tests that need root skip themselves). Beyond Arch:
-- the SSH token (libssh; Arch builds without it, Debian ships it as
-- cryptsetup-ssh), and, as Rocky Linux, the cryptsetup tool checks new
-- passphrases with libpwquality. Split as Rocky Linux's cryptsetup,
-- cryptsetup-libs and cryptsetup-devel, with the SSH token on its own as
-- Debian splits it:
--   main: cryptsetup, veritysetup and integritysetup (Rocky ships the
--         last two on their own), their manuals and tmpfiles entry
--   libs: libcryptsetup.so.12
--   dev:  libcryptsetup.h, libcryptsetup.so and the pkg-config file
--   ssh:  the SSH token plugin and cryptsetup-ssh, which adds one
-- Rocky Linux's patches are FIPS changes and 2.8.7 backports (upstream by
-- 2.8.9).

metadata({
	name = "cryptsetup",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Userspace setup tool for transparent encryption of block devices using dm-crypt",
	website = "https://gitlab.com/cryptsetup/cryptsetup",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Milan Broz",
		website = "https://gitlab.com/cryptsetup/cryptsetup",
	},
	sub_packages = { "main", "libs", "dev", "ssh" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cryptsetup", "veritysetup", "integritysetup" },
		libs = {},
		dev = {},
		ssh = { "cryptsetup-ssh" },
	},
	sub_provides = {
		main = {},
		libs = { "libcryptsetup.so" },
		dev = {},
		ssh = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "cryptsetup" },
			hints = { dnf = "cryptsetup", pacman = "cryptsetup", apt = "cryptsetup-bin" },
		},
		libs = {
			libs = { "libcryptsetup.so.12" },
			hints = { dnf = "cryptsetup-libs", pacman = "cryptsetup", apt = "libcryptsetup12" },
		},
	},
	tags = { "c", "cli", "crypto", "encryption" },
	sources = {
		{
			url = {
				"https://cdn.kernel.org/pub/linux/utils/cryptsetup/v2.8/cryptsetup-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/utils/cryptsetup/v2.8/cryptsetup-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/linux/utils/cryptsetup/v2.8/cryptsetup-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/linux/utils/cryptsetup/v2.8/cryptsetup-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/gcc",
					"zoi:@core/json-c",
					"zoi:@core/libpwquality",
					"zoi:@core/libssh",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cryptsetup:libs",
					"zoi:@core/glibc",
					"zoi:@core/libpwquality",
					"zoi:@core/popt",
					"zoi:@core/util-linux:libs",
				},
				optional = {
					"zoi:@core/cryptsetup:ssh: unlocking LUKS2 volumes with a key kept on an SSH server",
				},
			},
			libs = {
				required = {
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/openssl",
					"zoi:@core/util-linux:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/cryptsetup:libs",
				},
			},
			ssh = {
				required = {
					"zoi:@core/cryptsetup:libs",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/libpwquality",
					"zoi:@core/libssh",
					"zoi:@core/popt",
				},
			},
		},
	},
})

local src = "cryptsetup-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--disable-static",
			"--enable-external-tokens",
			"--enable-ssh-token",
			"--enable-pwquality",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files, as Rocky
	-- Linux's %files lists them.
	autotools.install(src)
	files.remove({ "usr/lib/libcryptsetup.la" })
	local ssh = {
		"usr/bin/cryptsetup-ssh",
		"usr/lib/cryptsetup/libcryptsetup-token-ssh.so",
		"usr/share/man/man8/cryptsetup-ssh.8",
	}
	files.remove({ "usr/lib/cryptsetup/libcryptsetup-token-ssh.la" })
	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/libcryptsetup.so*", "usr/lib/pkgconfig" })
		files.remove(ssh)
		files.remove({ "usr/lib/cryptsetup" })
		zdoc(src .. "/README.licensing")
		zdoc(src .. "/FAQ.md")
		zdoc(src .. "/docs/Keyring.txt")
		zdoc(src .. "/docs/LUKS2-locking.txt")
	elseif sub == "libs" then
		files.keep({ "usr/lib/libcryptsetup.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include/libcryptsetup.h", "usr/lib/libcryptsetup.so", "usr/lib/pkgconfig/libcryptsetup.pc" })
	elseif sub == "ssh" then
		files.keep(ssh)
	end

	zlicense(src .. "/COPYING")
	for _, f in ipairs({
		"COPYING.GPL-2.0-or-later-WITH-cryptsetup-OpenSSL-exception",
		"COPYING.LGPL-2.1-or-later-WITH-cryptsetup-OpenSSL-exception",
		"COPYING.Apache-2.0",
		"COPYING.CC-BY-SA-4.0",
	}) do
		zlicense(src .. "/docs/licenses/" .. f)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local lib = [[export LD_LIBRARY_PATH="$PWD/$SRC/.libs"]]
	if sub == "main" then
		-- Upstream's test suite, as Arch Linux runs it (the tests that need
		-- root skip themselves for a user). Root in a container without
		-- device-mapper fails the tests that map devices, so there only the
		-- ones that need none run. Then the staged
		-- cryptsetup formats a LUKS2 volume in a file and reads it back
		-- without mapping it (that needs root): its header and cipher, and
		-- a key that does and one that does not open it. The tool links
		-- libpwquality.
		sh.run(
			[[
			if [ "$(id -u)" = 0 ] && ! dmsetup version > /dev/null 2>&1; then
				make -C "$SRC/tests" check \
					TESTS="00modules-test compat-args-test vectors-test run-all-symbols unit-utils-crypt-test"
			else
				make -C "$SRC" check
			fi
		]],
			{ SRC = src }
		)
		sh.run(
			lib
				.. [[

			c="$ROOT/usr/bin/cryptsetup"
			"$c" --version | grep -F "cryptsetup $VER"
			readelf -d "$c" | grep -F 'libpwquality.so'
			"$ROOT/usr/bin/veritysetup" --version | grep -F "$VER"
			"$ROOT/usr/bin/integritysetup" --version | grep -F "$VER"
			w="$(mktemp -d "$PWD/cryptsetup-test.XXXXXX")"
			truncate -s 32M "$w/disk.img"
			printf 'zoi-secret' > "$w/key"
			"$c" luksFormat -q --type luks2 --pbkdf pbkdf2 --pbkdf-force-iterations 1000 \
				--key-file "$w/key" "$w/disk.img"
			"$c" isLuks --type luks2 "$w/disk.img"
			"$c" luksDump "$w/disk.img" | grep -q 'aes-xts-plain64'
			"$c" luksOpen --test-passphrase --key-file "$w/key" "$w/disk.img"
			printf 'wrong' > "$w/bad"
			if "$c" luksOpen --test-passphrase --key-file "$w/bad" "$w/disk.img"; then
				echo "a wrong key opened the volume" >&2
				exit 1
			fi
			rm -rf "$w"
		]],
			{ SRC = src, VER = version }
		)
	elseif sub == "libs" then
		sh.run([[test -e "$ROOT/usr/lib/libcryptsetup.so.12"]])
	elseif sub == "ssh" then
		-- The plugin exports the token API libcryptsetup loads, and
		-- cryptsetup-ssh runs.
		sh.run(
			lib
				.. [[

			p="$ROOT/usr/lib/cryptsetup/libcryptsetup-token-ssh.so"
			nm -D --defined-only "$p" | grep -qw cryptsetup_token_open
			readelf -d "$p" | grep -F 'libssh.so'
			"$ROOT/usr/bin/cryptsetup-ssh" --help | grep -q add
			test -f "$ROOT/usr/share/man/man8/cryptsetup-ssh.8"
		]],
			{ SRC = src }
		)
	elseif sub == "dev" then
		-- A program builds against the staged header and reports the
		-- library's default format.
		sh.run(
			lib
				.. [[

			cat > cs.c <<'C'
#include <stdio.h>
#include <libcryptsetup.h>
int main(void) { puts(crypt_get_default_type()); return 0; }
C
			gcc -I"$ROOT/usr/include" cs.c -o cs -L"$ROOT/usr/lib" -L"$SRC/.libs" -lcryptsetup
			test "$(./cs)" = LUKS2
		]],
			{ SRC = src }
		)
	end
	return true
end
