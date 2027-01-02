local version = ZOI.VERSION or "10.7p2"
local sha512 = "3eed63031736c1dd9d6569d2fabf1731239bce469d533eb5c8e0836a0e07242afb3cae52b4975762ce7a7321163a10d2be1b9de75d3beef6e84b811e83ff5b47"
-- Release signing key (Damien Miller), matches Arch's validpgpkeys.
local signing_key = "7168B983815A5EEF59A4ADFD2A3F414E736060BA"

metadata({
	name = "openssh",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "SSH protocol implementation for remote login, command execution and file transfer",
	website = "https://www.openssh.com/portable.html",
	-- The SPDX identifier for OpenSSH's LICENCE file.
	license = "SSH-OpenSSH",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenSSH Project",
		website = "https://www.openssh.com",
	},
	bins = {
		"findssl.sh",
		"scp",
		"sftp",
		"slogin",
		"ssh",
		"ssh-add",
		"ssh-agent",
		"ssh-copy-id",
		"ssh-keygen",
		"ssh-keyscan",
		"sshd",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ssh" },
		hints = { dnf = "openssh-clients", pacman = "openssh" },
	},
	backup = {
		"${usrroot}/etc/pam.d/sshd",
		"${usrroot}/etc/ssh/ssh_config.d/50-crypto-policies.conf",
		"${usrroot}/etc/ssh/ssh_config",
		"${usrroot}/etc/ssh/sshd_config",
	},
	tags = { "c", "cli", "daemon", "ssh", "networking" },
	sources = {
		{
			url = {
				"https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-" .. version .. ".tar.gz",
				"https://ftp.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-" .. version .. ".tar.gz",
			},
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
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/libedit",
					"zoi:@core/libfido2",
					"zoi:@core/libselinux",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/tar",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			-- findssl.sh and ssh-copy-id are shell scripts
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/krb5",
			"zoi:@core/libedit",
			-- FIDO/U2F security keys (built-in support, as Arch Linux)
			"zoi:@core/libfido2",
			"zoi:@core/libselinux",
			"zoi:@core/libxcrypt",
			"zoi:@core/openssl",
			"zoi:@core/pam",
			"zoi:@core/zlib",
		},
		-- As Arch Linux.
		optional = {
			"zoi:@main/xorg/x11-ssh-askpass: passphrase dialog for ssh-add under X11",
			"zoi:@core/xorg/xauth: X11 forwarding (ssh -X, X11Forwarding in sshd)",
		},
	},
})

-- The server. Users' ssh-agent.socket is a service of its own.
service({
	units = {
		systemd = { "sshd.service" },
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		# Upstream published 10.7p2 as the tarball of 10.7p1, whose directory
		# has the other name.
		[ -d "openssh-$VER" ] || mv openssh-*/ "openssh-$VER"
		cd "openssh-$VER"
		sed -i '/^#.*\$.*\$$/d' ssh_config sshd_config

		printf "# Include drop-in configurations\nInclude /etc/ssh/sshd_config.d/*.conf\n" | cat - sshd_config > sshd_config.tmp && mv sshd_config.tmp sshd_config
		printf "# Include drop-in configurations\nInclude /etc/ssh/ssh_config.d/*.conf\n" | cat - ssh_config > ssh_config.tmp && mv ssh_config.tmp ssh_config

		# The system-wide policy (core/crypto-policies). The first value of
		# an option counts in sshd, so it comes after the drop-ins and the
		# options above, where Fedora has it before them.
		sed -i '/^# Example of overriding settings on a per-user basis$/{
			i # The system-wide cryptographic policy: update-crypto-policies(8).
			i # Ciphers, MACs, KexAlgorithms and the like count only above this line
			i # or in /etc/ssh/sshd_config.d/. Nothing happens if there is no policy.
			i Include /etc/crypto-policies/back-ends/opensshserver.config\n
		}' sshd_config
		grep -q '^Include /etc/crypto-policies/' sshd_config
	]],
		opts
	)
end

function build()
	-- Options as Arch Linux: PAM, Kerberos 5/GSSAPI, libedit for sftp and
	-- built-in FIDO/U2F security-key support (libfido2). Rocky Linux's
	-- patch set (GSSAPI key exchange, FIPS mode, backports to 9.9) is not
	-- taken. LDNS (DNSSEC for SSHFP records) stays off: upstream calls it
	-- experimental and unsafe to rely on.
	cmd(
		[[
		cd "openssh-$VER"

		touch -c aclocal.m4 configure Makefile.in

		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--libexecdir=/usr/lib/ssh \
			--sysconfdir=/etc/ssh \
			--disable-strip \
			--disable-lastlog \
			--with-pam \
			--with-selinux \
			--with-kerberos5=/usr \
			--with-libedit \
			--with-security-key-builtin \
			--with-xauth=/usr/bin/xauth \
			--without-zlib-version-check \
			--with-privsep-user=nobody \
			--with-privsep-path=/usr/share/empty.sshd \
			--with-pid-dir=/run \
			--with-default-path='/usr/local/sbin:/usr/local/bin:/usr/bin'

		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "openssh-$VER"

		make DESTDIR="$ROOT" install

		mkdir -p "$ROOT"/etc/ssh/sshd_config.d "$ROOT"/etc/ssh/ssh_config.d "$ROOT"/etc/pam.d
		mkdir -p "$ROOT"/usr/lib/systemd/system "$ROOT"/usr/lib/systemd/user "$ROOT"/usr/lib/tmpfiles.d "$ROOT"/usr/share/man/man1

		install -m644 "$PKGLUADIR/files/99-parlex.conf" "$ROOT"/etc/ssh/sshd_config.d/99-parlex.conf
		install -m644 "$PKGLUADIR/files/50-crypto-policies.conf" "$ROOT"/etc/ssh/ssh_config.d/50-crypto-policies.conf
		install -m644 "$PKGLUADIR/files/sshd.pam" "$ROOT"/etc/pam.d/sshd
		install -m644 "$PKGLUADIR/files/sshdgenkeys.service" "$ROOT"/usr/lib/systemd/system/
		install -m644 "$PKGLUADIR/files/sshd.service" "$ROOT"/usr/lib/systemd/system/
		install -m644 "$PKGLUADIR/files/sshd@.service" "$ROOT"/usr/lib/systemd/system/
		install -m644 "$PKGLUADIR/files/ssh-agent.service" "$ROOT"/usr/lib/systemd/user/
		install -m644 "$PKGLUADIR/files/ssh-agent.socket" "$ROOT"/usr/lib/systemd/user/
		install -m644 "$PKGLUADIR/files/openssh.tmpfiles" "$ROOT"/usr/lib/tmpfiles.d/openssh.conf

		install -m755 contrib/findssl.sh "$ROOT"/usr/bin/
		install -m755 contrib/ssh-copy-id "$ROOT"/usr/bin/
		install -m644 contrib/ssh-copy-id.1 "$ROOT"/usr/share/man/man1/

		# As Arch Linux: the factory copies the tmpfiles rules (C lines)
		# restore into /etc when they are missing there.
		f="$ROOT/usr/share/factory/etc"
		install -Dm644 "$PKGLUADIR/files/sshd.pam" "$f/pam.d/sshd"
		install -Dm644 -t "$f/ssh" "$ROOT/etc/ssh/moduli" "$ROOT/etc/ssh/ssh_config" "$ROOT/etc/ssh/sshd_config"
		install -Dm644 -t "$f/ssh/sshd_config.d" "$PKGLUADIR/files/99-parlex.conf"
	]],
		opts
	)

	zcp("${pkgluadir}/hooks/openssh-restart-sshd.hook.yaml", "${pkgstore}/hooks/openssh-restart-sshd.hook.yaml")

	zlicense("openssh-" .. version .. "/LICENCE")
end

function test()
	-- Upstream's tests Arch Linux runs (file-tests, interop-tests, unit;
	-- the t-exec ones need a full login environment). Then the staged
	-- programs: ssh-keygen makes a key and signs and verifies a file with
	-- it; sshd checks the shipped sshd_config (its drop-ins from the
	-- staged directory) with a host key of its own and reports the
	-- settings from 99-parlex.conf; every file a tmpfiles C rule restores
	-- has its factory copy.
	cmd(
		[[
		# As root, sshd wants its privilege-separation directory.
		[ "$(id -u)" != 0 ] || install -dm755 /usr/share/empty.sshd
		make -C "openssh-$VER" file-tests interop-tests unit
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		"$B/ssh" -V 2>&1 | grep -qF "OpenSSH_${VER%p*}"
		w="$(mktemp -d "$PWD/ssh-test.XXXXXX")"
		"$B/ssh-keygen" -q -t ed25519 -N '' -C zoi@test -f "$w/user"
		echo zoi > "$w/msg"
		"$B/ssh-keygen" -Y sign -f "$w/user" -n file "$w/msg"
		printf 'zoi@test %s\n' "$(cat "$w/user.pub")" > "$w/allowed"
		"$B/ssh-keygen" -Y verify -f "$w/allowed" -I zoi@test -n file -s "$w/msg.sig" < "$w/msg"
		"$B/ssh-keygen" -q -t ed25519 -N '' -f "$w/hostkey"
		"$B/ssh" -G -F "$ROOT/etc/ssh/ssh_config.d/50-crypto-policies.conf" localhost | grep -q '^ciphers '
		sed "s|^Include /etc/ssh/sshd_config.d/|Include $ROOT/etc/ssh/sshd_config.d/|" \
			"$ROOT/etc/ssh/sshd_config" > "$w/sshd_config"
		printf 'HostKey %s\n' "$w/hostkey" >> "$w/sshd_config"
		set -- -f "$w/sshd_config" \
			-o SshdSessionPath="$ROOT/usr/lib/ssh/sshd-session" \
			-o SshdAuthPath="$ROOT/usr/lib/ssh/sshd-auth"
		# As root, sshd also requires its privilege-separation directory
		# (/usr/share/empty.sshd), which the build host may not have.
		if [ "$(id -u)" != 0 ] || [ -d /usr/share/empty.sshd ]; then
			"$B/sshd" -t "$@"
			"$B/sshd" -T "$@" > "$w/effective"
			# (OpenSSH writes the options' names as the manual does.)
			grep -qix 'usepam yes' "$w/effective"
			grep -qix 'kbdinteractiveauthentication no' "$w/effective"
			grep -qix 'printmotd no' "$w/effective"
			# The system-wide policy: followed, and below what is set here.
			printf 'Ciphers aes128-ctr\nRequiredRSASize 3072\n' > "$w/policy"
			sed -i "s|^Include /etc/crypto-policies/.*|Include $w/policy|" "$w/sshd_config"
			"$B/sshd" -T "$@" | grep -qix 'ciphers aes128-ctr'
			sed -i '1i Ciphers aes256-ctr' "$w/sshd_config"
			"$B/sshd" -T "$@" > "$w/effective"
			grep -qix 'ciphers aes256-ctr' "$w/effective"
			grep -qix 'requiredrsasize 3072' "$w/effective"
		else
			echo "openssh: no /usr/share/empty.sshd here, sshd -t skipped" >&2
		fi
		sed -n 's/^C //p' "$PKGLUADIR/files/openssh.tmpfiles" | while read -r path; do
			test -f "$ROOT/usr/share/factory$path"
		done
		rm -rf "$w"
	]],
		opts
	)
	return true
end
