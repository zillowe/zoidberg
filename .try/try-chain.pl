# try-chain.pl DIR PORT: for a chain trial (try-chain.sh), inside its job only.
# Serves the package files the job itself built, from DIR/files, and sends every
# other request on to GitLab. While DIR/unsigned exists it also gives each new
# --pure sysroot a Zoi configuration that names this server as the registry's
# address: Zoi demands the official keys' signatures only from the official
# address. Hashes are still checked. Too late a write fails safe: Zoi then
# refuses the unsigned archive.
use strict;
use warnings;
use IO::Socket::INET;
use IO::Select;

my ($dir, $port) = @ARGV;
my $api = '/api/v4/projects/71125308/packages/generic/';
$SIG{CHLD} = 'IGNORE';
$SIG{PIPE} = 'IGNORE';
my $listen = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => $port, Listen => 128, ReuseAddr => 1)
	or die "cannot listen: $!";
my $select = IO::Select->new($listen);
my %seen;
while (1) {
	if (-e "$dir/unsigned") {
		for my $root (glob '/var/tmp/zoi-pure-*') {
			next if $seen{$root} || !-e "$root/etc/os-release";
			mkdir "$root/etc/zoi";
			open my $f, '>', "$root/etc/zoi/.config.new" or next;
			print $f "default_registry:\n  handle: zoidberg\n  url: http://127.0.0.1:$port/zoidberg\n  advisory_prefix: ZSA\n";
			close $f;
			rename "$root/etc/zoi/.config.new", "$root/etc/zoi/config.yaml" or next;
			$seen{$root} = 1;
		}
	}
	next unless $select->can_read(0.02);
	my $c = $listen->accept or next;
	my $pid = fork;
	if (!defined $pid || $pid) { close $c; next }
	alarm 900;
	my $request = <$c> // '';
	while (my $l = <$c>) { last if $l =~ /^\r?\n$/ }
	my ($method, $path) = $request =~ m{^(GET|HEAD) (/\S*) HTTP} or exit;
	my $name = $path =~ m{^\Q$api\E([^?]+)} ? $1 : '';
	$name =~ s/%([0-9A-Fa-f]{2})/chr hex $1/ge;
	my $file = "$dir/files/$name";
	if ($name && $name !~ m{(^|/)\.\.(/|$)} && -f $file && open my $f, '<:raw', $file) {
		printf $c "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: %d\r\nConnection: close\r\n\r\n", -s $file;
		if ($method eq 'GET' && $name =~ m{([^/]+\.zpa)$} && open my $log, '>>', "$dir/used") { syswrite $log, "$1\n"; close $log }
		if ($method eq 'GET') { while (read $f, my $block, 1 << 20) { print $c $block or last } }
	} else {
		print $c "HTTP/1.1 302 Found\r\nLocation: https://gitlab.com$path\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
	}
	close $c;
	exit;
}
