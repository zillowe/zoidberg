local version = ZOI.VERSION or "1.28.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream publishes no hash or signature of GitHub's archive of the tag,
-- which the sdist on PyPI lacks the completions and manual pages of. Its
-- osc/ is the same, file for file, as in that sdist (whose sha256 matches
-- PyPI's).
local sha512 =
	"035f53cb26e08ab0862f23346a6ccc473ef8708fa113de5ad3b76afbba7e7ddec6f8aa0f996e6734fa2574bda6605315e423b7e89d252b89276ecffc3ff660df"

-- The client of the Open Build Service (build.opensuse.org), with git-obs,
-- for its git-based projects. As Fedora packages it, with the manual pages
-- made from the option parsers and by Sphinx. `osc build`, which builds on
-- this machine, needs openSUSE's obs-build, which is not packaged here;
-- everything on the server works without.

metadata({
	name = "osc",
	repo = "main",
	version = version,
	revision = "3",
	description = "Command-line client for the Open Build Service",
	website = "https://openbuildservice.org/",
	git = "https://github.com/openSUSE/osc",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The osc contributors",
		website = "https://github.com/openSUSE/osc",
	},
	bins = { "git-obs", "git-osc-precommit-hook", "osc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "osc" },
		hints = { dnf = "osc", apt = "osc", zypper = "osc" },
	},
	tags = { "python", "cli", "opensuse", "obs", "packaging" },
	sources = {
		{
			url = "https://github.com/openSUSE/osc/archive/refs/tags/" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cryptography",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-rtd-theme",
					"zoi:@core/python/urllib3",
					"zoi:@core/python/wheel",
					"zoi:@main/python/argparse-manpage",
					"zoi:@main/python/ruamel.yaml",
					"zoi:@main/rpm:python",
				},
			},
		},
	},
	runtime = {
		required = {
			-- `osc getbinaries` and source packages are unpacked and made
			-- with it
			"zoi:@core/cpio",
			"zoi:@core/diffutils",
			"zoi:@core/python",
			"zoi:@core/python/cryptography",
			"zoi:@core/python/urllib3",
			"zoi:@main/python/ruamel.yaml",
			-- rpm2cpio, and rpm -K for signatures
			"zoi:@main/rpm:main",
			"zoi:@main/rpm:python",
		},
		optional = {
			"zoi:@core/git: git-obs, and projects kept in git",
			"zoi:@core/less: shows long output",
			"zoi:@core/openssh: logs in with an SSH key, as build.opensuse.org wants",
			"zoi:@main/diffstat: osc prdiff's --diffstat",
			"zoi:@main/python/argcomplete: completes git-obs's options in the shell",
			"zoi:@main/python/distro: picks the repository of the running system",
			"zoi:@main/python/keyring: keeps the password in the desktop's keyring",
		},
	},
	-- Upstream's tests, and the staged programs.
	test = {
		required = {
			"zoi:@core/cpio",
			"zoi:@core/diffutils",
			"zoi:@core/git",
			"zoi:@core/openssh",
			"zoi:@core/python/cryptography",
			"zoi:@core/python/urllib3",
			"zoi:@main/diffstat",
			"zoi:@main/python/ruamel.yaml",
			"zoi:@main/rpm:main",
			"zoi:@main/rpm:python",
		},
	},
})

local src = "osc-" .. version

function build()
	python.build(src)
	sh.run(
		[[
		cd "$SRC"
		export PYTHONPATH="$PWD" HOME="$PWD/build-home"
		mkdir -p "$HOME"
		page() {
			argparse-manpage \
				--output="$1.1" \
				--format=single-commands-section \
				--module="$2" \
				--function=argparse_manpage_get_parser \
				--project-name=osc \
				--prog="$1" \
				--description="$3" \
				--author="The osc contributors" \
				--url="https://github.com/openSUSE/osc/"
		}
		page osc osc.commandline "Command-line client for the Open Build Service"
		page git-obs osc.commandline_git "Git-based command-line client for the Open Build Service"
		make -C doc man
	]],
		{ SRC = src }
	)
end

function package()
	python.install(src)
	sh.run(
		[[
		cd "$SRC"
		install -Dm644 -t "$ROOT/usr/share/man/man1" osc.1 git-obs.1 \
			doc/_build/man/git-obs-quickstart.1 doc/_build/man/git-obs-metadata.1
		install -Dm644 -t "$ROOT/usr/share/man/man5" doc/_build/man/oscrc.5

		# git-obs completes itself through argcomplete, which looks for this
		# marker.
		sed -i '2i # PYTHON_ARGCOMPLETE_OK' "$ROOT/usr/bin/git-obs"
		install -Dm644 contrib/git-obs-complete.bash "$ROOT/usr/share/bash-completion/completions/git-obs"
		install -Dm644 contrib/git-obs-complete.fish "$ROOT/usr/share/fish/vendor_completions.d/git-obs.fish"

		install -Dm755 contrib/osc.complete "$ROOT/usr/share/osc/complete"
		install -Dm644 contrib/complete.sh "$ROOT/usr/share/bash-completion/completions/osc"
		install -Dm644 contrib/osc.fish "$ROOT/usr/share/fish/vendor_completions.d/osc.fish"
		install -Dm644 contrib/osc.zsh "$ROOT/usr/share/zsh/site-functions/_osc"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's tests, on the staged module; then the staged programs, and
	-- a package's checkout read without a server.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/osc-test.XXXXXX")"
		export PYTHONPATH="$site" HOME="$w/home" LC_ALL=C.UTF-8
		mkdir -p "$HOME"
		cp -r "$SRC/tests" "$w/tests"
		# The examples of the documentation are tested too.
		mkdir "$w/doc"
		cp -r "$SRC/doc/plugins" "$w/doc/"
		(cd "$w" && python3 -m unittest discover -s tests -t .)

		head -n 1 "$ROOT/usr/bin/git-obs" | grep -q '^#!'
		# Without an account it asks for one, even for its version.
		mkdir -p "$HOME/.config/osc"
		printf '[general]\napiurl = https://localhost\n\n[https://localhost]\nuser = test\npass = test\n' \
			> "$HOME/.config/osc/oscrc"
		chmod 600 "$HOME/.config/osc/oscrc"
		python3 "$ROOT/usr/bin/osc" version < /dev/null | tee "$w/version"
		grep -qF "$VER" "$w/version"
		python3 "$ROOT/usr/bin/git-obs" --help > "$w/help"
		grep -q 'git-obs' "$w/help"
		for page in man1/osc.1 man1/git-obs.1 man1/git-obs-quickstart.1 man5/oscrc.5; do
			test -s "$ROOT/usr/share/man/$page"
		done
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
