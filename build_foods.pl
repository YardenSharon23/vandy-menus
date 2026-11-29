# Build a compact food list from USDA SR Legacy + FNDDS JSON (one record per line).
# Output: {"v":1,"f":[[name,kcal,p,c,f,"portion",grams,...],...]}  (macros per 100 g)
use strict; use warnings; use JSON::PP;
my $J=JSON::PP->new->utf8;
my @out; my %seen;
sub r1 { my $x=shift; return 0+sprintf('%.1f',$x||0) }
sub pretty {
  my $n=shift;
  $n=~s/,\s*NFS\b//g; $n=~s/\s+/ /g; $n=~s/^\s+|\s+$//g;
  # ALL-CAPS brand words -> Title case (keep short acronyms like KFC, BBQ)
  $n=~s{([A-Za-z][A-Za-z'\.]*)}{ my $w=$1; my $u=()=$w=~/[A-Z]/g;
    if($u>=2 && length($w)>3 && $w!~/^[A-Z]+s$/){ $w=lc $w; $w=ucfirst $w; $w=~s/^Mc(\w)/'Mc'.uc($1)/e; }
    $w }ge;
  $n=~s/Chick-Fil-A|Chick-fil-a/Chick-fil-A/gi; $n=~s/\bMcdonald/McDonald/g;
  return $n;
}
sub nut { my($f)=@_; my %v;
  for my $x (@{$f->{foodNutrients}||[]}){ my $id=$x->{nutrient}{id}; next unless defined $x->{amount};
    $v{$id}=$x->{amount} }
  my $k=$v{1008}; $k=$v{2047} unless defined $k; $k=$v{2048} unless defined $k; $k=$v{1062}/4.184 if !defined $k && defined $v{1062};
  return undef unless defined $k && defined $v{1003};
  return [r1($k),r1($v{1003}),r1($v{1005}//0),r1($v{1004}//0)];
}
for my $file (@ARGV){
  open my $fh,'<',$file or die $!;
  while(my $line=<$fh>){
    $line=~s/^\s+//; next unless $line=~/^\{"foodClass"/; $line=~s/,\s*$//;
    my $f=eval{$J->decode($line)}; if(!$f){ $line=~s/\]\}\s*$//; $f=eval{$J->decode($line)} } next unless $f;
    my $name=$f->{description}//''; next if $name=~/^(Babyfood|Baby food|Infant formula|Formula, )/i;
    my $m=nut($f) or next;
    my @por;
    for my $p (sort {($a->{sequenceNumber}//99)<=>($b->{sequenceNumber}//99)} @{$f->{foodPortions}||[]}){
      my $g=$p->{gramWeight}||0; next if $g<=0;
      my $lab;
      if(defined $p->{portionDescription}){ $lab=$p->{portionDescription}; next if $lab=~/not specified/i }
      else { my $amt=$p->{amount}//$p->{value}//1; $amt=0+sprintf('%.2f',$amt);
        my $u=$p->{measureUnit}{name}//''; my $mod=$p->{modifier}//'';
        $lab = ($u && $u ne 'undetermined') ? "$amt $u".($mod?", $mod":'') : "$amt $mod"; }
      $lab=~s/\s+/ /g; $lab=~s/^\s+|\s+$//g; next unless length $lab; next if $lab=~/guideline|school|as ingredient|yield from/i;
      push @por,$lab,r1($g); last if @por>=8;
    }
    my $pn=pretty($name); next if $seen{lc $pn}++;
    push @out,[$pn,@$m,@por];
  }
}
print STDERR scalar(@out)," foods\n";
print JSON::PP->new->utf8->canonical->encode({v=>1,src=>'USDA FoodData Central (SR Legacy 2018, FNDDS 2021-2023)',f=>\@out});
