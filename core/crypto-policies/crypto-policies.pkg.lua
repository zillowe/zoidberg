-- Fedora's crypto-policies has no releases: it is packaged by the date of
-- the commit. This is Fedora 45's (its spec: git_date and git_commit).
local version = ZOI.VERSION or "20260731"
local commit = "6488aefe8b46d402c87da1ebea16ad250a76f050"
local sh = REQUIRE("sh")
local short = commit:sub(1, 7)
-- Equal to the sha512 in Fedora's sources file. GitLab makes the archive;
-- upstream signs nothing.
local sha512 =
	"af4ed8cbf6e5b9cb3722afea7d995639b55799d7e91f6b133b747d054c8f7b8e211a570b2c0afc4583277e4a855c573db794bb137adb28e90d43a880fe732b33"

-- crypto-policies: one choice of algorithms, key sizes and TLS versions for
-- the whole system, as Fedora has it. `update-crypto-policies --set FUTURE`
-- writes /etc/crypto-policies/back-ends/*.config, which these read:
--
--   openssl, openssl-3   /etc/ssl/openssl.cnf includes it
--   gnutls               built with its path (--with-system-priority-file)
--   nss                  built with its path (POLICY_PATH)
--   krb5                 /etc/krb5.conf.d/crypto-policies, a link
--   openssh              ssh_config.d/50-crypto-policies.conf, sshd_config
--   libssh               through ssh_config
--   bind, jdk-openjdk    named.conf and java.security include it
--   sq                   reads sequoia.config by itself
--
-- All but bind and jdk-openjdk use their own defaults when the files are
-- not there, and do not depend on this package. Those two refuse to start
-- without the file, so they depend on crypto-policies:main, which needs
-- only a shell and coreutils, for its hook. Not wired: libreswan (its own
-- configuration names what each VPN needs), GnuPG (Fedora does not either),
-- and Python's ssl, which has a cipher list of its own but follows the rest
-- of OpenSSL's policy.
--
--   main:    the policies, ready-made for each program
--   scripts: update-crypto-policies, which needs Python
--
-- Unlike Fedora:
-- - patches/upstream-programs.patch: options only Fedora's patched OpenSSL
--   and OpenSSH know are left out; upstream's do not start with them;
-- - DEFAULT, FUTURE and LEGACY accept OpenSSH's post-quantum keys,
--   ssh-mldsa44-ed25519, and the key exchange sntrup761x25519-sha512, as
--   OpenSSH itself does (upstream: only TEST-PQ). OpenSSH 9.0 to 9.8 have no
--   other post-quantum one;
-- - patches/openssl-legacy-local.patch: OpenSSL gets security level 0 with
--   LEGACY, without which it has no TLS 1.0 and 1.1 (Fedora patches OpenSSL),
--   and additions in local.d need no section line for it;
-- - nothing in /etc is part of the package, so that an upgrade cannot put
--   DEFAULT back: the hooks below write the chosen policy again;
-- - no fips-crypto-policy-overlay, which turns the FIPS policy on when the
--   kernel is started with fips=1: no FIPS-validated modules are packaged.

metadata({
	name = "crypto-policies",
	repo = "core",
	version = version,
	revision = "2",
	description = "System-wide policy for the cryptography programs use",
	website = "https://gitlab.com/redhat-crypto/fedora-crypto-policies",
	git = "https://gitlab.com/redhat-crypto/fedora-crypto-policies",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat and the crypto-policies contributors",
		website = "https://gitlab.com/redhat-crypto/fedora-crypto-policies",
	},
	sub_packages = { "main", "scripts" },
	main_subs = { "main", "scripts" },
	sub_bins = {
		main = {},
		scripts = { "update-crypto-policies" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			files = { "/usr/share/crypto-policies/DEFAULT" },
			hints = { dnf = "crypto-policies", apt = "crypto-policies" },
		},
		scripts = {
			commands = { "update-crypto-policies" },
			hints = { dnf = "crypto-policies-scripts", apt = "crypto-policies" },
		},
	},
	tags = { "python", "security", "crypto", "tls", "configuration" },
	sources = {
		{
			url = "https://gitlab.com/redhat-crypto/fedora-crypto-policies/-/archive/"
				.. short
				.. "/crypto-policies-git"
				.. short
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/docbook/xsl",
					"zoi:@core/findutils",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/sed",
				},
			},
		},
	},
	-- The programs that have to accept the policies.
	test = {
		required = {
			"zoi:@core/diffutils",
			"zoi:@core/gnutls",
			"zoi:@core/openssh",
			"zoi:@core/openssl",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- What the hook below runs: without them installed first,
					-- it is skipped in a new root and no policy is linked.
					"zoi:@core/bash",
					"zoi:@core/coreutils",
				},
			},
			scripts = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/crypto-policies:main",
					"zoi:@core/python",
				},
			},
		},
	},
})

-- Writes the chosen policy (/etc/crypto-policies/config, DEFAULT at first)
-- from this version's definitions. Running services take it up when they
-- next start. Without update-crypto-policies, or when it fails, a program
-- that has no policy, or a link to one that is gone, gets DEFAULT. A hook
-- of the recipe, as build environments run no transaction hooks.
local apply = [[
	d=/etc/crypto-policies
	mkdir -p "$d/back-ends" /etc/krb5.conf.d
	[ -e "$d/config" ] || echo DEFAULT > "$d/config"
	if [ -x /usr/bin/update-crypto-policies ] && [ -x /usr/bin/python3 ]; then
		/usr/bin/update-crypto-policies --no-check --no-reload >/dev/null ||
			echo "The cryptographic policy in $d/config could not be applied" >&2
	fi
	for policy in /usr/share/crypto-policies/DEFAULT/*.txt; do
		name="${policy##*/}"
		link="$d/back-ends/${name%.txt}.config"
		[ -e "$link" ] || ln -sf "$policy" "$link"
	done
	# Kerberos fails on a link to nothing, so this comes after the policy. A
	# file of that name (an empty one, for no policy) is kept.
	k=/etc/krb5.conf.d/crypto-policies
	[ -e "$k" ] || ln -sf ../crypto-policies/back-ends/krb5.config "$k"
]]

hooks({
	post_install = { apply },
	post_upgrade = { apply },
	-- The programs then use their own defaults. The choice, and local.d and
	-- policies if they hold anything, stay.
	post_remove = {
		[[
		if [ ! -e /usr/share/crypto-policies/default-config ]; then
			[ ! -L /etc/krb5.conf.d/crypto-policies ] || rm -f /etc/krb5.conf.d/crypto-policies
			rm -rf /etc/crypto-policies/back-ends /etc/crypto-policies/state
		fi
		]],
	},
})

local src = "fedora-crypto-policies-" .. short .. "-" .. commit

function prepare()
	-- The lines are added at the end, so that they fit every version of the
	-- policies. ML-DSA-44, Ed25519 and X25519 are each in all three
	-- already. SNTRUP goes in front, and then ML-KEM in front of it.
	sh.run(
		[[
		for p in upstream-programs openssl-legacy-local; do
			patch -d "$SRC" -Np1 -F0 -i "$PKGLUADIR/patches/$p.patch"
		done
		for p in DEFAULT FUTURE LEGACY; do
			cat >> "$SRC/policies/$p.pol" <<'EOF'

# Parlex Linux: OpenSSH's post-quantum keys and key exchange
# %suppress_experimental_value_warnings=true
sign@OpenSSH = MLDSA44-ED25519+
key_exchange@OpenSSH = +SNTRUP -KEM-ECDH +KEM-ECDH
# %suppress_experimental_value_warnings=false
EOF
		done
	]],
		{ SRC = src }
	)
end

function build()
	sh.run([[make -C "$SRC"]], { SRC = src })
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run(
		[[
		S="$ROOT/usr/share/crypto-policies"
		if [ "$SUB" = scripts ]; then
			make -C "$SRC" DESTDIR="$ROOT" install
			find "$ROOT" -mindepth 1 -maxdepth 2 ! -path "$ROOT/usr" \
				! -path "$ROOT/usr/bin" ! -path "$ROOT/usr/share" -exec rm -rf {} +
			find "$S" -mindepth 1 -maxdepth 1 ! -name python -exec rm -rf {} +
			rm -rf "$ROOT/usr/share/man/man7"
			python3 -m compileall -q -s "$ROOT" -p / "$S/python"
			# The user's changes and policies (update-crypto-policies(8)).
			install -d "$ROOT/etc/crypto-policies/local.d" \
				"$ROOT/etc/crypto-policies/policies/modules"
		else
			make -C "$SRC" DESTDIR="$ROOT" install
			rm -rf "$ROOT/usr/bin" "$ROOT/usr/lib" "$ROOT/usr/libexec" \
				"$ROOT/usr/share/man/man8" "$S/python" "$S/default-fips-config"
			# As Fedora: these can be chosen, but are not made in advance.
			rm -rf "$S/BSI" "$S/FEDORA42" "$S/FEDORA43" "$S/GOST-ONLY" "$S/NEXT"
		fi
	]],
		{ SRC = src, SUB = sub }
	)
	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "scripts" then
		-- Upstream's unit tests, and its test of update-crypto-policies.
		sh.run(
			[[
			cd "$SRC"
			python3 -m pytest -q --doctest-modules python/
			python3 -m pytest -q tests/unit/
			top_srcdir=. sh tests/update-crypto-policies.sh

			# The staged program: a policy that is set stays set, over a
			# second run, and the user's additions come last.
			w="$(mktemp -d "$PWD/cp-test.XXXXXX")"
			mkdir -p "$w/etc/local.d" "$w/share"
			cp -r "$ROOT/usr/share/crypto-policies/python" "$w/share/"
			cp -r output/. policies default-config "$w/share/"
			ucp() { profile_dir="$w/share" base_dir="$w/etc" python3 "$w/share/python/update-crypto-policies.py" --no-reload "$@"; }
			ucp
			test "$(readlink "$w/etc/back-ends/openssh.config")" = "$w/share/DEFAULT/openssh.txt"
			echo '# mine' > "$w/etc/local.d/openssh-mine.config"
			ucp --set FUTURE
			ucp --no-check
			test "$(ucp --show)" = FUTURE
			grep -q '^RequiredRSASize 3072' "$w/etc/back-ends/openssh.config"
			test "$(tail -n1 "$w/etc/back-ends/openssh.config")" = '# mine'
			grep -q '^PubkeyAcceptedAlgorithms.*,ssh-mldsa44-ed25519,' "$w/etc/back-ends/openssh.config"
			ucp --set DEFAULT:NO-PQ
			if grep 'mldsa\|sntrup' "$w/etc/back-ends/openssh.config"; then exit 1; fi
			rm -rf "$w"
		]],
			{ SRC = src }
		)
		return true
	end
	-- Only what prepare() changes differs from upstream's expected files, and
	-- the packaged OpenSSH, OpenSSL and GnuTLS accept every policy: a word
	-- one of them does not know would keep it from starting.
	sh.run(
		[[
		cd "$SRC"
		w="$(mktemp -d "$PWD/cp-test.XXXXXX")"
		cp -r tests/outputs "$w/expected"
		sed -i -e '/^GSSAPIK/d' -e 's/,mlkem1024nistp384-sha384//; s/mlkem1024nistp384-sha384,//' \
			"$w"/expected/*-openssh*.txt
		for p in LEGACY DEFAULT FUTURE; do
			sed -i -e '/^\(HostKey\|PubkeyAccepted\|HostbasedAccepted\)Alg/s/$/,ssh-mldsa44-ed25519,ssh-mldsa44-ed25519-cert/' \
				-e '/^CASignatureAlg/s/$/,ssh-mldsa44-ed25519/' \
				-e 's/^\(KexAlgorithms.*mlkem[^,]*\)/\1,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com/' "$w/expected/$p"-openssh*.txt
		done
		sed -i -e '/^\[openssl_init\]$/,$d' "$w"/expected/*-opensslcnf.txt
		for f in "$w"/expected/*-opensslcnf.txt; do echo '[crypto_policy]' >> "$f"; done
		sed -i 's/@SECLEVEL=1/@SECLEVEL=0/' "$w/expected/LEGACY-opensslcnf.txt"
		S="$ROOT/usr/share/crypto-policies"
		ssh-keygen -q -t ed25519 -N '' -f "$w/key"
		for p in LEGACY DEFAULT FUTURE FIPS; do
			for f in "$S/$p"/*.txt; do
				n="$(basename "$f")"
				# The expected file, up to blank lines at its end.
				test "$(cat "$f")" = "$(cat "$w/expected/$p-$n")" ||
					{ diff "$w/expected/$p-$n" "$f"; exit 1; }
			done
			ssh -G -F "$S/$p/openssh.txt" localhost > "$w/ssh"
			[ "$p" = FIPS ] || grep -qi '^pubkeyacceptedalgorithms.*ssh-mldsa44-ed25519' "$w/ssh"
			[ "$p" = FIPS ] || grep -qi '^kexalgorithms.*mlkem.*,sntrup761x25519-sha512,' "$w/ssh"
			# sshd wants its privilege separation directory as root.
			if [ "$(id -u)" != 0 ] || [ -d /usr/share/empty.sshd ]; then
				"$(command -v sshd)" -T -h "$w/key" -f "$S/$p/opensshserver.txt" > "$w/sshd"
				[ "$p" = FIPS ] || grep -qi '^hostkeyalgorithms.*ssh-mldsa44-ed25519' "$w/sshd"
			fi
			{
				printf 'config_diagnostics = 1\nopenssl_conf = i\n[i]\nssl_conf = s\n'
				printf '[s]\nsystem_default = p\n[p]\n.include = %s\n' "$S/$p/opensslcnf.txt"
			} > "$w/openssl.cnf"
			OPENSSL_CONF="$w/openssl.cnf" openssl ciphers -s -tls1_3 | grep -q TLS_AES_256_GCM_SHA384
			# TLS 1.0 with LEGACY, and only with it.
			old="$(OPENSSL_CONF="$w/openssl.cnf" openssl ciphers -s -tls1 2>/dev/null || true)"
			case "$p:$old" in LEGACY:*AES*) ;; LEGACY:* | *:*AES*) exit 1 ;; esac
			GNUTLS_SYSTEM_PRIORITY_FAIL_ON_INVALID=1 GNUTLS_SYSTEM_PRIORITY_FILE="$S/$p/gnutls.txt" \
				gnutls-cli --priority @SYSTEM -l | grep -q TLS_AES_256_GCM_SHA384
		done
		for f in "$S"/DEFAULT/*.txt; do
			case "$f" in *rpm-sequoia.txt | *openssl_fips.txt) continue ;; esac
			test -s "$f"
		done
		rm -rf "$w"
	]],
		{ SRC = src }
	)
	return true
end
