local version = ZOI.VERSION or "2.98.0"
local sh = REQUIRE("sh")
local sha512 =
	"72ef1e5ce2ddc2f71258bf5b9c43f745c0cfea7f732acd3294e9eea01b5c6a720b4c0ab78901c4f7bffb070d7c27276c5cab62d9cb44d9cad53616c06048c005"
-- Upstream signs releases (key 96E07AF25771955980DAD10020D04E5A713660A7, Junio C Hamano),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The hash was taken from Gentoo's Manifest for the same
-- kernel.org tarball; the pinned hash is the trust anchor.

-- As Arch Linux builds it: Rust parts, PCRE2, the libsecret credential
-- helper, subtree, the contrib tree, git-daemon socket activation, and
-- upstream's test suite. One difference: Arch links zlib-ng (ZLIB_NG=1);
-- here, the system zlib. Rocky Linux splits git into many packages and
-- patches it for 2.47; not taken.

metadata({
	name = "git",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The fast distributed version control system",
	website = "https://git-scm.com/",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Git developers",
		website = "https://git-scm.com/",
	},
	bins = {
		"git",
		"git-cvsserver",
		"git-receive-pack",
		"git-shell",
		"git-upload-archive",
		"git-upload-pack",
		"scalar",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's Git stands in for this one.
	compat = {
		commands = { "git" },
		hints = { dnf = "git", apt = "git", pacman = "git", zypper = "git" },
	},
	tags = { "c", "cli", "git", "vcs" },
	sources = {
		{
			url = {
				"https://www.kernel.org/pub/software/scm/git/git-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/software/scm/git/git-" .. version .. ".tar.xz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/asciidoc",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/glib2:dev",
					"zoi:@core/libsecret",
					"zoi:@core/make",
					-- the test suite's ssh transport tests
					"zoi:@core/openssh",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/python",
					"zoi:@core/rust",
					"zoi:@core/xmlto",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/expat",
			"zoi:@core/glibc",
			"zoi:@core/grep",
			"zoi:@core/openssl",
			"zoi:@core/pcre2",
			"zoi:@core/perl",
			"zoi:@core/perl/error",
			"zoi:@core/perl/mailtools",
			"zoi:@core/shadow",
			"zoi:@core/zlib",
		},
		optional = {
			"zoi:@core/less:the default pager",
			"zoi:@core/libsecret:for the libsecret credential helper",
			"zoi:@core/man-db:for git help and git <command> --help",
			"zoi:@core/openssh:for the ssh transport",
			"zoi:@core/python:for git p4",
		},
	},
})

service({
	units = {
		systemd = { "git-daemon.socket" },
	},
})

local src = "git-" .. version

-- Arch Linux's make invocation, put in front of every step's script.
local git_make = [[
# Perl distributions keep pod2man and friends in the core_perl script dir.
export PATH="$PATH:/usr/bin/core_perl:/usr/bin/vendor_perl"
_make() {
	make \
		prefix=/usr \
		gitexecdir=/usr/lib/git-core \
		perllibdir="$(/usr/bin/perl -MConfig -wle 'print $Config{installvendorlib}')" \
		CFLAGS="${CFLAGS:--O2 -pipe}" \
		LDFLAGS="${LDFLAGS:-}" \
		INSTALL_SYMLINKS=1 \
		MAN_BOLD_LITERAL=1 \
		NO_PERL_CPAN_FALLBACKS=1 \
		USE_LIBPCRE2=1 \
		"$@"
}
cd "$SRC"
]]

function build()
	sh.run(
		git_make .. [[
		_make -j"$(nproc)" all man
		_make -C contrib/credential/libsecret
		_make -j"$(nproc)" -C contrib/subtree all man
		_make -C contrib/diff-highlight
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		git_make .. [[
		_make DESTDIR="$ROOT" install install-man

		install -Dm644 contrib/completion/git-completion.bash "$ROOT/usr/share/bash-completion/completions/git"
		install -Dm644 contrib/completion/git-prompt.sh "$ROOT/usr/share/git/git-prompt.sh"

		# The libsecret credential helper, then its build files out of the
		# contrib tree copied below (as Arch Linux).
		install -Dm755 contrib/credential/libsecret/git-credential-libsecret "$ROOT/usr/lib/git-core/git-credential-libsecret"
		_make -C contrib/credential/libsecret clean

		_make -C contrib/subtree DESTDIR="$ROOT" install install-man

		# The rest of contrib, as Arch Linux.
		find contrib/ -name '.gitignore' -delete
		cp -a contrib/* "$ROOT/usr/share/git/"

		install -Dm644 "$PKGLUADIR/files/git-daemon@.service" "$ROOT/usr/lib/systemd/system/git-daemon@.service"
		install -Dm644 "$PKGLUADIR/files/git-daemon.socket" "$ROOT/usr/lib/systemd/system/git-daemon.socket"
		install -Dm644 "$PKGLUADIR/files/git-sysusers.conf" "$ROOT/usr/lib/sysusers.d/git.conf"
	]],
		{ SRC = src }
	)

	-- Registers git-shell as a login shell.
	zcp("${pkgluadir}/hooks/git-shell-add.hook.yaml", "${pkgstore}/hooks/git-shell-add.hook.yaml")
	zcp("${pkgluadir}/hooks/git-shell-remove.hook.yaml", "${pkgstore}/hooks/git-shell-remove.hook.yaml")

	zlicense(src .. "/COPYING")
	zlicense(src .. "/LGPL-2.1")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it: with prove, on every
	-- CPU, without the Subversion tests (no subversion here), and with
	-- SHELL set because one prompt test runs the user's login shell. The
	-- test of read-only configuration files lacks SANITY, git's mark of
	-- tests that root, who may write to them, has to skip.
	sh.run(
		git_make .. [[
		ro="'refuse to \"overwrite\" a read-only file'"
		grep -qF "test_expect_success POSIXPERM $ro" t/t1300-config.sh
		sed -i "s/POSIXPERM $ro/POSIXPERM,SANITY $ro/" t/t1300-config.sh
		grep -qF "test_expect_success POSIXPERM,SANITY $ro" t/t1300-config.sh
		t="$(mktemp -d "$PWD/../git-tests.XXXXXX")"
		SHELL=/bin/sh _make \
			NO_SVN_TESTS=y \
			DEFAULT_TEST_TARGET=prove \
			GIT_PROVE_OPTS="-j$(nproc) -Q" \
			GIT_TEST_OPTS="--root=$t" \
			test
		rm -rf "$t"
	]],
		{ SRC = src }
	)

	-- Then the staged git: a repository with a commit, a branch merged
	-- back, a PCRE grep, and a clone over the file transport.
	sh.run(
		[[
		export PATH="$ROOT/usr/bin:$PATH" GIT_EXEC_PATH="$ROOT/usr/lib/git-core"
		export GIT_CONFIG_NOSYSTEM=1 HOME="$(mktemp -d "$PWD/git-home.XXXXXX")"
		git --version | grep -qF "git version $VER"
		test -x "$ROOT/usr/lib/git-core/git-credential-libsecret"
		test -x "$ROOT/usr/lib/git-core/git-subtree"
		git config --global user.name Zoi
		git config --global user.email zoi@example.invalid
		git config --global init.defaultBranch main
		cd "$HOME"
		git init -q repo
		cd repo
		echo one > a
		git add a
		git commit -qm one
		git switch -qc topic
		echo two >> a
		git commit -qam two
		git switch -q main
		git merge -q --ff-only topic
		test "$(git rev-list --count HEAD)" = 2
		git grep -P -q 't\wo' -- a
		cd ..
		git clone -q "file://$HOME/repo" copy
		test "$(cat copy/a)" = "$(printf 'one\ntwo')"
		cd /
		rm -rf "$HOME"
	]],
		{ VER = version }
	)
	return true
end
