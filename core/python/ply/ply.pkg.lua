local version = ZOI.VERSION or "3.11"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the 3.11 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (py3-ply, sha512). Not signed (Arch Linux builds the git
-- tag).
local sha512 =
	"c36e4ea0eb5bb7cca8cc34aa62dd711be755e44f1336a0093d7c9c1ea4d5d8cae8316416a2109ba24bb2b71f7a971b0b34a7ea45c43d4c7c63c513156945fc17"

-- As Arch Linux's python-ply: a wheel built from the tagged tree and
-- installed with installer (Mesa's build uses it). The license text is the
-- one in the README (Arch Linux copies it into a separate file). Upstream's
-- test scripts compare warnings worded as Python 3.10 and older wrote them
-- (Arch Linux and Fedora patch them), so test() builds a lexer and a
-- parser with the staged package instead.

metadata({
	name = "ply",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Implementation of lex and yacc parsing tools",
	website = "https://www.dabeaz.com/ply/",
	git = "https://github.com/dabeaz/ply",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Beazley",
		website = "https://www.dabeaz.com/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-ply", pacman = "python-ply", apt = "python3-ply" },
	},
	tags = { "python", "library", "parser", "lexer" },
	sources = {
		{
			url = "https://github.com/dabeaz/ply/archive/" .. version .. ".tar.gz",
			name = "ply-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "ply-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/README.md")
end

local check = [==[
import ply.lex as lex
import ply.yacc as yacc

tokens = ("NUM", "PLUS", "TIMES")
t_PLUS = r"\+"
t_TIMES = r"\*"
t_ignore = " "

def t_NUM(t):
    r"\d+"
    t.value = int(t.value)
    return t

def t_error(t):
    raise SyntaxError(t.value)

precedence = (("left", "PLUS"), ("left", "TIMES"))

def p_add(p):
    "expr : expr PLUS expr"
    p[0] = p[1] + p[3]

def p_mul(p):
    "expr : expr TIMES expr"
    p[0] = p[1] * p[3]

def p_num(p):
    "expr : NUM"
    p[0] = p[1]

def p_error(p):
    raise SyntaxError(p)

lex.lex()
parser = yacc.yacc(write_tables=False, debug=False)
assert parser.parse("2 + 3 * 4") == 14
assert lex.__version__ == yacc.__version__]==]

function test()
	-- A calculator grammar: precedence, lexing and parsing with the staged
	-- package.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/ply-test.XXXXXX")"
		printf '%s\n' "$CHECK" > "$w/calc.py"
		cd "$w"
		PYTHONPATH="$site" python3 calc.py
		PYTHONPATH="$site" python3 -c 'import ply; assert ply.__version__ == "'"$VER"'"'
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ VER = version, CHECK = check }
	)
	return true
end
