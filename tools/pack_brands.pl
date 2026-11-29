# Pack restaurant + branded rows by brand into files of ~150 KB, plus a brand list.
# Out dir: foods/brands.json  {"v":1,"b":[[brand, file, count],...]}
#          foods/bNNN.json    {"<brand>":[[name, kcal, p, c, f, "portion", grams],...], ...}  (grams 0 = values per serving)
use strict; use warnings; use JSON::PP;
my ($out)=@ARGV; mkdir $out;
my (%rows,%disp,%cnt);
sub key { my $s=lc shift; $s=~s/[^a-z0-9]+//g; return $s }
while(my $l=<STDIN>){ chomp $l; my @c=split /\t/,$l,-1; next unless @c>=9 && length $c[8];
  my $k=key($c[8]); next unless length $k>=2;
  my $b=$c[8]; my $nm=$c[1];
  # restaurant build-your-own parts ("Red Sauce, Reg, for Smothered Burrito", "Cheddar, for Large Pizza") aren't things people order
  next if $c[0] eq 'r' && $nm=~/,\s*for\s+(?:the\s+|a\s+)?[A-Z0-9]/;
  push @{$rows{$k}},[$c[0],$nm,0+$c[2],0+$c[3],0+$c[4],0+$c[5],$c[6],0+$c[7]];
  $disp{$k}{$b}++; }
my @brands=grep { @{$rows{$_}}>=3 } keys %rows;
my %name; for my $k (@brands){ my $d=$disp{$k}; ($name{$k})=sort { $d->{$b}<=>$d->{$a} || $a cmp $b } keys %$d }
# rows: restaurant items first, drop the brand prefix from each name (the app shows it), shortest names first
my %enc;
for my $k (@brands){ my $bn=$name{$k}; my %s;
  my @r=sort { ($a->[0] eq 'r' ? 0:1) <=> ($b->[0] eq 'r' ? 0:1) || length($a->[1])<=>length($b->[1]) } @{$rows{$k}};
  my @o; for my $r (@r){ my $n=$r->[1]; $n=~s/^\Q$bn\E[\s,:\-]*//i; $n=~s/^\s+|\s+$//g; next unless length $n; next if $s{lc $n}++;
    push @o,[$n,@$r[2..7]] }
  $enc{$k}=\@o if @o; }
@brands=grep { $enc{$_} } @brands;
my $J=JSON::PP->new->utf8->canonical;
my @order=sort { @{$enc{$b}}<=>@{$enc{$a}} } @brands;   # big brands first, each alone if large
my (@files,$cur,$sz); my $LIMIT=150_000;
my %fileOf;
for my $k (@order){ my $bytes=length $J->encode($enc{$k});
  if(!defined $cur || $sz+$bytes>$LIMIT){ push @files,{}; $cur=$#files; $sz=0 }
  $files[$cur]{$name{$k}}=$enc{$k}; $sz+=$bytes; $fileOf{$k}=$cur }
for my $i (0..$#files){ open my $fh,'>',sprintf("%s/b%03d.json",$out,$i) or die; print $fh $J->encode($files[$i]); close $fh }
my @list=map { [$name{$_},$fileOf{$_},scalar @{$enc{$_}}] } sort { @{$enc{$b}}<=>@{$enc{$a}} } @brands;
open my $fh,'>',"$out/brands.json" or die; print $fh $J->encode({v=>1,b=>\@list}); close $fh;
my $tot=0; $tot+=scalar @{$enc{$_}} for @brands;
print STDERR scalar(@brands)," brands, $tot foods, ",scalar(@files)," files\n";
