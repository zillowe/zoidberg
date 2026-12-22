local version = ZOI.VERSION or "2026.12.12"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's source tarball (release asset yt-dlp.tar.gz), pinned by the
-- sha512 Alpine Linux's APKBUILD publishes; it matches upstream's
-- SHA2-512SUMS for the release (Arch Linux's sha256 matches too).
local sha512 = "a26fabbb5e8bb17e72cf28936a27d70d898f29c4379a221ba4ae3c3b4934ca297faf7ba5ec3307d60e2ff12ed735a5894feeb4526f504ef586906ce204ba1a9d"

-- yt-dlp, built as Arch Linux builds it: a wheel (hatchling) with the man
-- page and the bash, zsh and fish completions the tarball ships, on the
-- system certifi, Requests and urllib3. Every optional dependency Arch
-- lists that Zoidberg packages is an optional dependency here, among them
-- yt-dlp-ejs, YouTube's JavaScript challenge solver (in extra: upstream's
-- prebuilt scripts, whose hashes yt-dlp checks), which runs in Node.js
-- (`--js-runtimes node`) or Bun when Deno (yt-dlp's default, not
-- packaged) is missing. Left out: AtomicParsley, curl_cffi, brotlicffi
-- and xattr are not packaged (Mutagen, the brotli module and pyxattr cover
-- the same features). Upstream's offline tests run in test(), as Arch's
-- check().

metadata({
	name = "yt-dlp",
	repo = "main",
	version = version,
	revision = "2",
	description = "Feature-rich command-line audio and video downloader",
	website = "https://github.com/yt-dlp/yt-dlp",
	git = "https://github.com/yt-dlp/yt-dlp",
	license = "Unlicense",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The yt-dlp contributors",
		website = "https://github.com/yt-dlp/yt-dlp",
	},
	bins = { "yt-dlp" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "yt-dlp" },
		hints = { dnf = "yt-dlp", pacman = "yt-dlp", apt = "yt-dlp" },
	},
	tags = { "python", "cli", "video", "audio", "downloader" },
	sources = {
		{
			url = "https://github.com/yt-dlp/yt-dlp/releases/download/" .. version .. "/yt-dlp.tar.gz",
			name = "yt-dlp-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/certifi",
			"zoi:@core/python/requests",
			"zoi:@core/python/urllib3",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/certifi",
			"zoi:@core/python/requests",
			"zoi:@core/python/urllib3",
		},
		optional = {
			"zoi:@core/ffmpeg: merging formats and post-processing (conversion, embedding)",
			"zoi:@core/brotli:python: brotli content encoding",
			"zoi:@core/nodejs: running YouTube's JavaScript challenge solver (with --js-runtimes node)",
			"zoi:@extra/yt-dlp-ejs: YouTube's JavaScript challenge solver (without it, --remote-components ejs:github downloads it)",
			"zoi:@main/aria2: aria2c as external downloader",
			"zoi:@main/python/mutagen: embedding thumbnails and metadata in more formats",
			"zoi:@main/python/pycryptodomex: decrypting AES-128 HLS streams and other data",
			"zoi:@main/python/pyxattr: writing metadata to extended attributes (--xattrs)",
			"zoi:@main/python/secretstorage: reading Chromium cookies kept in the GNOME keyring",
			"zoi:@main/python/websockets: downloading over WebSocket",
			"zoi:@main/rtmpdump: RTMP streams",
		},
	},
})

local src = "yt-dlp"

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests that need no network (Arch Linux's check()), against
	-- the staged package; then the staged command, its man page and
	-- completions, and a file served locally that the generic extractor
	-- recognizes as a direct link.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export HOME="$(mktemp -d "$PWD/yt-dlp-home.XXXXXX")"
		(cd "$SRC" && PYTHONPATH="$site" python3 -m pytest -q -p no:cacheprovider -m "not download")

		Y="$ROOT/usr/bin/yt-dlp"
		test "$(PYTHONPATH="$site" "$Y" --version)" = "$VER"
		test -s "$ROOT/usr/share/man/man1/yt-dlp.1"
		test -s "$ROOT/usr/share/bash-completion/completions/yt-dlp"
		test -s "$ROOT/usr/share/zsh/site-functions/_yt-dlp"
		test -s "$ROOT/usr/share/fish/vendor_completions.d/yt-dlp.fish"
		mkdir "$HOME/www"
		printf 'not really a video\n' > "$HOME/www/zoidberg.mp4"
		python3 -u -m http.server -b 127.0.0.1 -d "$HOME/www" 0 > "$HOME/http.log" 2>&1 &
		pid=$!
		port=""
		for _ in $(seq 50); do
			port="$(sed -n 's/.*port \([0-9]*\).*/\1/p' "$HOME/http.log" | head -n1)"
			test -n "$port" && break
			sleep 0.1
		done
		test -n "$port"
		status=0
		PYTHONPATH="$site" "$Y" --ignore-config -J "http://127.0.0.1:$port/zoidberg.mp4" > "$HOME/info.json" || status=$?
		kill "$pid"
		test "$status" -eq 0
		python3 -c 'import json, sys; d = json.load(open(sys.argv[1])); assert d["title"] == "zoidberg", d.get("title"); assert d["extractor"] == "generic"' "$HOME/info.json"
		rm -rf "$HOME"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
