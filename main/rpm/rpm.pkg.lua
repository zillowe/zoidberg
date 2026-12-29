local version = ZOI.VERSION or "6.1.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no signature. The hash is the one in the release's
-- CHECKSUM file on GitHub.
local sha512 =
	"59149328c48a0520f16270b98f0c09195656f0228902c4f7b8089c92b11b5f23b832c7755bca98e9cb3705fe8ab82f42a0d31431e970693ec1794169f70d115a"

-- Only for making and reading .rpm files (rpmbuild, rpmspec, rpm -qp,
-- rpm2cpio, rpmkeys --checksig, rpmsign). Zoi is the package manager, so:
--   - no database backend is built, and patches/0001 keeps rpm from creating
--     /var/lib/rpm and from installing or erasing packages (it explains the
--     details). rpmdb and the scripts for the database are not installed;
--   - no plugins, which only act on installations (SELinux, audit, D-Bus,
--     systemd inhibitor, fapolicyd...).
-- As no package is recorded as installed, rpmbuild finds every
-- BuildRequires missing: use --nodeps.
--
-- OpenPGP through rpm-sequoia (@main/rpm-sequoia), upstream's default and
-- the only implementation RPM 6 has. Upstream's test suite needs a
-- container image of the running distribution (Podman) and is not run, as
-- in Arch Linux and Fedora; test() builds, reads, unpacks, signs and
-- verifies a package instead.

metadata({
	name = "rpm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools that make and inspect RPM packages (.rpm), not for installing them",
	website = "https://rpm.org/",
	git = "https://github.com/rpm-software-management/rpm",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The RPM developers",
		website = "https://rpm.org/",
	},
	bins = {
		"gendiff",
		"rpm",
		"rpm-setup-autosign",
		"rpm2archive",
		"rpm2cpio",
		"rpmbuild",
		"rpmkeys",
		"rpmlua",
		"rpmquery",
		"rpmsign",
		"rpmsort",
		"rpmspec",
		"rpmuncompress",
		"rpmverify",
	},
	sub_bins = {
		python = {},
		dev = { "rpmgraph" },
	},
	-- main: the programs, their libraries and configuration; python: the
	-- Python module `rpm`; dev: headers and what linking the libraries needs.
	sub_packages = { "main", "python", "dev" },
	main_subs = { "main" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own packages stand in for these.
	sub_compat = {
		main = {
			commands = { "rpm", "rpmbuild" },
			hints = { dnf = "rpm-build", pacman = "rpm-tools", apt = "rpm", zypper = "rpm-build" },
		},
		dev = {
			libs = { "librpm.so.10" },
			files = { "/usr/include/rpm/rpmlib.h" },
			hints = { dnf = "rpm-devel", pacman = "rpm-tools", apt = "librpm-dev", zypper = "rpm-devel" },
		},
	},
	tags = { "rpm", "packaging", "cli", "library" },
	sources = {
		{
			url = {
				"https://github.com/rpm-software-management/rpm/releases/download/rpm-" .. version .. "-release/rpm-" .. version .. ".tar.bz2",
				"https://ftp.osuosl.org/pub/rpm/releases/rpm-" .. version:match("^%d+%.%d+") .. ".x/rpm-" .. version .. ".tar.bz2",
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
					"zoi:@core/acl:dev",
					"zoi:@core/bzip2",
					"zoi:@core/cmake",
					-- find-debuginfo, whose path is recorded
					"zoi:@core/debugedit",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/file",
					"zoi:@core/gawk",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libarchive",
					"zoi:@core/libcap",
					"zoi:@core/lua",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/scdoc",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/rpm-sequoia",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl:libs",
					"zoi:@core/bash",
					"zoi:@core/bzip2",
					"zoi:@core/coreutils",
					-- find-debuginfo, for debuginfo packages
					"zoi:@core/debugedit",
					"zoi:@core/diffutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/file",
					"zoi:@core/findutils",
					"zoi:@core/gawk",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/grep",
					"zoi:@core/gzip",
					"zoi:@core/libarchive",
					"zoi:@core/libcap",
					"zoi:@core/lua",
					"zoi:@core/patch",
					"zoi:@core/popt",
					"zoi:@core/readline",
					"zoi:@core/sed",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/rpm-sequoia",
				},
				optional = {
					"zoi:@core/binutils: strips the programs of packages that are built",
					"zoi:@core/gnupg: signs packages (rpmsign)",
					"zoi:@core/unzip: unpacks .zip sources",
					"zoi:@main/sq: signs packages, with Sequoia",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/rpm:main",
				},
			},
			dev = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/popt",
					"zoi:@main/rpm:main",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/cpio",
			"zoi:@core/gnupg",
		},
	},
})

local src = "rpm-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-keep-no-package-database.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- The vendor is the one of GCC's triplet, which %configure passes on
		-- as --build and --host.
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_SBINDIR=bin",
			"-DCMAKE_INSTALL_SHAREDSTATEDIR=/var/lib",
			"-DRPM_VENDOR=pc",
			"-DENABLE_SQLITE=OFF",
			"-DENABLE_NDB=OFF",
			"-DENABLE_PLUGINS=OFF",
			"-DENABLE_TESTSUITE=OFF",
			"-DWITH_AUDIT=OFF",
			"-DWITH_DBUS=OFF",
			"-DWITH_FAPOLICYD=OFF",
			"-DWITH_SELINUX=OFF",
			"-DWITH_SEQUOIA=ON",
		})
		cmake.build("build")
		-- Everything in one root, which package() takes the sub-packages'
		-- files from and test() runs.
		sh.run([[
			DESTDIR="$PWD/stage" cmake --install build
			cd stage
			grep -qx '%_db_backend.*dummy' usr/lib/rpm/macros
			# The tools and scripts for a database (see the top), and the
			# empty /etc/rpm.
			rm usr/bin/rpmdb usr/share/man/man8/rpmdb.8
			rm usr/lib/rpm/rpm.daily usr/lib/rpm/rpm.log usr/lib/rpm/rpmdb_dump usr/lib/rpm/rpmdb_load usr/lib/rpm/rpm.supp
			rm usr/share/doc/rpm/INSTALL usr/share/doc/rpm/COPYING
			rmdir etc/rpm etc
		]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local dev = {
		"usr/bin/rpmgraph",
		"usr/include",
		"usr/lib/cmake",
		"usr/lib/librpm.so",
		"usr/lib/librpmbuild.so",
		"usr/lib/librpmio.so",
		"usr/lib/librpmsign.so",
		"usr/lib/pkgconfig",
		"usr/share/man/man1/rpmgraph.1",
	}
	local python = { "usr/lib/python3*", "usr/share/doc/rpm/examples" }
	sh.run([[cp -a stage/. "$ROOT/"]])
	if sub == "dev" then
		files.keep(dev)
	elseif sub == "python" then
		files.keep(python)
		sh.run([[python3 -m compileall -q -s "$ROOT" -p / "$ROOT"/usr/lib/python3*]])
	else
		files.remove(dev)
		files.remove(python)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "dev" then
		sh.run([[grep -qx "Version: *$VER" "$ROOT/usr/lib/pkgconfig/rpm.pc"]], { VER = version })
		return true
	end
	-- The programs run with the configuration and libraries of stage/ (a
	-- sub-package's root has only its own files), and a home of their own.
	local setup = [[
		w="$(mktemp -d "$PWD/rpm-test.XXXXXX")"
		export HOME="$w/home" RPM_CONFIGDIR="$PWD/stage/usr/lib/rpm"
		export LD_LIBRARY_PATH="$PWD/stage/usr/lib" LC_ALL=C
		mkdir -p "$HOME/rpmbuild/SPECS"
		cat > "$HOME/rpmbuild/SPECS/zoi-test.spec" <<'EOF'
%global debug_package %{nil}
Name: zoi-test
Version: 1.0
Release: 1
Summary: A test
License: MIT
%description
A test.
%build
echo 'int main(void) { return 42; }' > zoi-test.c
gcc zoi-test.c -o zoi-test
%install
install -D zoi-test %{buildroot}/usr/bin/zoi-test
%files
/usr/bin/zoi-test
EOF
	]]
	if sub == "python" then
		sh.run(setup .. [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 - "$VER" "$HOME/rpmbuild/SPECS/zoi-test.spec" <<'PY'
import sys
from importlib.metadata import version
import rpm
assert rpm.__version__ == version("rpm") == sys.argv[1]
assert rpm.labelCompare(("0", "1.0~rc1", "1"), ("0", "1.0", "1")) == -1
assert rpm.spec(sys.argv[2]).sourceHeader["name"] == "zoi-test"
PY
			rm -rf "$w"
		]], { VER = version })
		return true
	end
	sh.run(
		setup
			.. [=[
		b="$ROOT/usr/bin"
		"$b/rpm" --version | grep -qF "$VER"
		test "$("$b/rpmspec" -q --qf '%{name}-%{version}' "$HOME/rpmbuild/SPECS/zoi-test.spec")" = zoi-test-1.0

		# Built, queried (with the C library it needs, found by RPM's own
		# generator), and unpacked again.
		"$b/rpmbuild" -ba "$HOME/rpmbuild/SPECS/zoi-test.spec"
		p="$(echo "$HOME"/rpmbuild/RPMS/*/zoi-test-1.0-1.*.rpm)"
		test "$("$b/rpm" -qp --qf '%{name} %{version} %{license}' "$p")" = "zoi-test 1.0 MIT"
		test "$("$b/rpm" -qpl "$p" | grep -v build-id)" = /usr/bin/zoi-test
		"$b/rpm" -qp --requires "$p" | grep -q '^libc\.so\.6'
		mkdir "$w/out"
		"$b/rpm2cpio" "$p" | (cd "$w/out" && cpio -idm --quiet)
		status=0
		"$w/out/usr/bin/zoi-test" || status=$?
		test "$status" = 42
		"$b/rpm2archive" -n "$p" | tar -t | grep -q 'usr/bin/zoi-test$'

		# Signed, and the signature checked with a key imported for this user.
		export GNUPGHOME="$w/gnupg"
		mkdir -m 700 "$GNUPGHOME"
		gpg --batch --quiet --passphrase '' --quick-generate-key 'Zoi <zoi@example.org>' rsa3072 sign never
		gpg --batch --armor --export zoi@example.org > "$w/key.asc"
		"$b/rpmsign" --define '_openpgp_sign_id zoi@example.org' --addsign "$p"
		if "$b/rpmkeys" --checksig "$p"; then
			echo "a signature by an unknown key was accepted" >&2
			exit 1
		fi
		"$b/rpmkeys" --import "$w/key.asc"
		"$b/rpmkeys" --checksig "$p" | grep -q 'signatures OK'
		gpgconf --kill all

		# It installs nothing and makes no database.
		if "$b/rpm" --nodeps --justdb -i "$p" 2> "$w/log"; then
			echo "rpm recorded a package" >&2
			exit 1
		fi
		cat "$w/log"
		grep -q 'has no package database' "$w/log"
		test ! -e /var/lib/rpm
		test -s "$ROOT/usr/share/man/man8/rpm.8"
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
