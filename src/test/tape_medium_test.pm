package PVE::Storage::TestTapeMedium;

use strict;
use warnings;

use lib qw(..);

use File::Temp;
use PVE::Storage;
use PVE::Tools qw(file_get_contents file_set_contents);
use Test::More;

my $storage_dir = File::Temp->newdir();
my $other_dir = File::Temp->newdir();
my $cfg = {
    ids => {
        tapes => { type => 'dir', path => "$storage_dir", content => { iso => 1 } },
        images => { type => 'dir', path => "$other_dir", content => { images => 1 } },
    },
};
my $iso_dir = "$storage_dir/template/iso";

# a blank tape is an empty file
my $volid = PVE::Storage::create_tape_medium($cfg, 'tapes', 'SCRATCH1.aws');
is($volid, 'tapes:iso/SCRATCH1.aws', 'blank tape - volume ID');
ok(-f "$iso_dir/SCRATCH1.aws", 'blank tape - file created');
is(-s "$iso_dir/SCRATCH1.aws", 0, 'blank tape - empty');

# a copy of a template tape
file_set_contents("$iso_dir/TEMPLATE.AWS", "template data");
$volid = PVE::Storage::create_tape_medium($cfg, 'tapes', 'COPY1.aws', 'tapes:iso/TEMPLATE.AWS');
is($volid, 'tapes:iso/COPY1.aws', 'copy - volume ID');
is(file_get_contents("$iso_dir/COPY1.aws"), "template data", 'copy - same content');
opendir(my $dh, $iso_dir) or die "$!\n";
my @left = grep { m/\.tmp\./ } readdir($dh);
is(scalar(@left), 0, 'copy - no temporary file left');

# existing media are never replaced
eval { PVE::Storage::create_tape_medium($cfg, 'tapes', 'SCRATCH1.aws') };
like($@, qr/unable to create tape medium 'tapes:iso\/SCRATCH1.aws' - File exists/, 'blank tape - exists');
eval { PVE::Storage::create_tape_medium($cfg, 'tapes', 'COPY1.aws', 'tapes:iso/TEMPLATE.AWS') };
like($@, qr/already exists/, 'copy - exists');
is(file_get_contents("$iso_dir/COPY1.aws"), "template data", 'copy - existing medium kept');

# refused names, sources and storages
for my $name ('install.iso', '.hidden.aws', 'a/b.aws', 'a b.aws', '../x.aws') {
    eval { PVE::Storage::create_tape_medium($cfg, 'tapes', $name) };
    like($@, qr/invalid tape medium name/, "name '$name' refused");
}
file_set_contents("$iso_dir/install.iso", "");
eval { PVE::Storage::create_tape_medium($cfg, 'tapes', 'X.aws', 'tapes:iso/install.iso') };
like($@, qr/is not a tape medium/, 'source not a tape medium');
eval { PVE::Storage::create_tape_medium($cfg, 'tapes', 'X.aws', 'tapes:iso/MISSING.aws') };
like($@, qr/does not exist/, 'source missing');
ok(!-e "$iso_dir/X.aws", 'nothing created for refused sources');
eval { PVE::Storage::create_tape_medium($cfg, 'images', 'X.aws') };
like($@, qr/does not have the 'iso' content type/, 'storage without iso content');

done_testing();
