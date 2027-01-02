local version = ZOI.VERSION or "4.21.1"
local sha512 = "7185c6e9a2c3b047b0d213522a42e0cb74c14821b36940e730083844b1261280fbade3aad5df7dbf1b612cf326974a3d768dee2a947cc394a97d5a594d387ad5"
-- Release signing key (Alejandro Colomar; signed by subkey
-- 4BB26DF6EF466E6956003022EB89995CC290C2A9), matches Arch's validpgpkeys.
local signing_key = "A9348594CE31283A826FBDD8D57633D441E25BB5"

metadata({
	name = "shadow",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Password and account management tool suite with support for shadow files and PAM",
	website = "https://github.com/shadow-maint/shadow",
	license = "0BSD AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shadow Maintainers",
		website = "https://github.com/shadow-maint/shadow",
	},
	bins = {
		"chage",
		"chgpasswd",
		"chpasswd",
		"faillog",
		"gpasswd",
		"groupadd",
		"groupdel",
		"groupmod",
		"grpck",
		"grpconv",
		"grpunconv",
		"newgidmap",
		"newuidmap",
		"newusers",
		"passwd",
		"pwck",
		"pwconv",
		"pwunconv",
		"useradd",
		"userdel",
		"usermod",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libsubid.so.7" },
		hints = { dnf = "shadow-utils-subid", pacman = "shadow" },
	},
	backup = {
		"${usrroot}/etc/default/useradd",
		"${usrroot}/etc/login.defs",
		"${usrroot}/etc/pam.d/chpasswd",
		"${usrroot}/etc/pam.d/newusers",
		"${usrroot}/etc/pam.d/passwd",
	},
	tags = { "c", "cli", "authentication", "users" },
	sources = {
		{
			url = "https://github.com/shadow-maint/shadow/releases/download/" .. version .. "/shadow-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/audit:dev",
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/diffutils",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/itstool",
					"zoi:@core/libcap",
					"zoi:@core/libselinux",
					"zoi:@core/libsemanage",
					"zoi:@core/libsemanage:dev",
					"zoi:@core/libtool",
					"zoi:@core/libxcrypt",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/attr:libs",
			"zoi:@core/audit:libs",
			"zoi:@core/glibc",
			-- setcap, for the install hooks below
			"zoi:@core/libcap",
			"zoi:@core/libselinux",
			"zoi:@core/libsemanage",
			"zoi:@core/libxcrypt",
			"zoi:@core/pam",
		},
	},
})

-- newuidmap and newgidmap map a user's subordinate IDs (/etc/subuid,
-- /etc/subgid) into user namespaces; rootless podman, toolbox, buildah and
-- flatpak builds need them. Built --with-fcaps they are not set-user-ID and
-- need file capabilities instead, as on Arch Linux, but file capabilities
-- do not survive in a Zoi archive, so they are set here. Where the file
-- system cannot hold them, the tools become set-user-ID root (as Debian
-- ships them).
local subid_caps = [[
	for t in newuidmap:cap_setuid newgidmap:cap_setgid; do
		f="/usr/bin/${t%%:*}"
		[ -e "$f" ] || continue
		if ! setcap "${t#*:}+ep" "$f" 2>/dev/null; then
			echo "shadow: no file capabilities on $f, making it set-user-ID root" >&2
			chmod 4755 "$f"
		fi
	done
]]
hooks({
	post_install = { subid_caps },
	post_upgrade = { subid_caps },
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "shadow-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/shadow.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "shadow-$VER"

		# Keep the shipped generated files (no autoreconf). The Makefile.am
		# hunks of shadow.patch therefore have no effect; package() removes
		# the util-linux tools instead.
		find . -type f \( -name "config.hin" -o -name "configh.in" -o -name "config.h.in" -o -name "Makefile.in" -o -name "aclocal.m4" -o -name "configure" \) -exec touch -c {} +

		export CFLAGS="${CFLAGS} -DEXTRA_CHECK_HOME_DIR"

		./configure \
			--bindir=/usr/bin \
			--sbindir=/usr/bin \
			--libdir=/usr/lib \
			--mandir=/usr/share/man \
			--prefix=/usr \
			--sysconfdir=/etc \
			--enable-man \
			--with-audit \
			--with-fcaps \
			--with-group-name-max-length=32 \
			--with-libpam \
			--with-yescrypt \
			--without-bcrypt \
			--without-libbsd \
			--without-nscd \
			--with-selinux \
			--without-su

		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT"/etc/default "$ROOT"/usr/lib/systemd/system

		# With --enable-man the top-level install also installs man/.
		make -C "shadow-$VER" DESTDIR="$ROOT" install

		# util-linux provides these, as on Arch; shipping both is a file
		# conflict between the two packages. shadow keeps vipw and vigr.
		rm -f "$ROOT"/usr/bin/{chfn,chsh,login,newgrp,nologin}
		rm -f "$ROOT"/etc/pam.d/{chfn,chsh,login}
		rm -f "$ROOT"/usr/share/man/man1/{chfn,chsh,login,newgrp}.1
		rm -f "$ROOT"/usr/share/man/man8/nologin.8

		# /usr/sbin is a symlink to bin on Parlex (merged /usr). Files recorded
		# under sbin would hide conflicts with packages using bin.
		if [ -d "$ROOT/usr/sbin" ] && [ ! -L "$ROOT/usr/sbin" ]; then
			mkdir -p "$ROOT/usr/bin"
			mv "$ROOT"/usr/sbin/* "$ROOT"/usr/bin/
			rmdir "$ROOT/usr/sbin"
		fi

		install -m600 "$PKGLUADIR/files/useradd.defaults" "$ROOT/etc/default/useradd"

		install -m644 "$PKGLUADIR/files/shadow.timer" "$ROOT/usr/lib/systemd/system/shadow.timer"
		install -m644 "$PKGLUADIR/files/shadow.service" "$ROOT/usr/lib/systemd/system/shadow.service"
	]],
		opts
	)

	zlicense("shadow-" .. version .. "/COPYING")
end

function test()
	-- The tools need root and a configured system to run. Their install
	-- makes the ones users run themselves set-user-ID root (as on Arch
	-- Linux, which keeps those modes); the tools util-linux provides are
	-- left out; the configuration is in place.
	cmd(
		[[
		for t in passwd gpasswd chage; do
			test -u "$ROOT/usr/bin/$t" || { echo "$t is not set-user-ID" >&2; exit 1; }
		done
		test -x "$ROOT/usr/bin/useradd"
		# The subordinate ID tools and library (rootless containers); the
		# install hooks give the tools their capabilities.
		test -x "$ROOT/usr/bin/newuidmap"
		test -x "$ROOT/usr/bin/newgidmap"
		test -f "$ROOT/usr/include/shadow/subid.h"
		test -e "$ROOT/usr/lib/libsubid.so.7"
		for t in chfn chsh login newgrp nologin; do
			test ! -e "$ROOT/usr/bin/$t"
		done
		test -f "$ROOT/etc/login.defs"
		test -f "$ROOT/etc/default/useradd"
		test -f "$ROOT/etc/pam.d/passwd"
	]],
		{ check = true }
	)
	return true
end
