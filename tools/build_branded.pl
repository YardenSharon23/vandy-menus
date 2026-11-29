# USDA Branded Foods JSON (one product per line) -> TSV rows: b \t name \t kcal \t p \t c \t f \t portion \t grams
# Uses the label (per-serving) numbers, which is what's printed on the package. Per 100 g when the serving is in grams.
use strict; use warnings;
my %seen; my $n=0;
sub tc { my $s=lc shift; $s=~s/(^|[\s\-\/(&])([a-z])/$1\u$2/g; $s=~s/\b(And|Or|With|Of|In|The|A|An|For|To|On)\b/\l$1/g; $s=~s/^(\w)/\u$1/;
  $s=~s/'S\b/'s/g; $s=~s/\b(Bbq|Pb|Usda|Gmo|Xl|Ii)\b/\U$1/g; return $s }
sub js { my($l,$k)=@_; return $1 if $l=~/"$k":"((?:[^"\\]|\\.)*)"/; return '' }
sub uq { my $s=shift; $s=~s/\\u([0-9a-fA-F]{4})/chr(hex $1)/ge; $s=~s/\\(.)/$1/g; return $s }
while(my $l=<STDIN>){
  next unless $l=~/^\{"foodClass":"Branded"/;
  my $ln= $l=~/"labelNutrients":\{(.*?\})\}/ ? $1 : next;
  my %v; while($ln=~/"(\w+)":\{"value":([-\d.Ee+]+)\}/g){ $v{$1}=$2 }
  next unless defined $v{calories} && defined $v{protein};
  $v{carbohydrates}//=0; $v{fat}//=0;
  my $desc=uq(js($l,'description')); next unless length $desc;
  my $brand=uq(js($l,'brandName')); $brand=uq(js($l,'brandOwner')) unless length $brand;
  # tidy the description: drop repeated comma parts ("CINNAMON, RAISIN, CINNAMON, RAISIN")
  my @seg=grep {length} map {s/^\s+|\s+$//gr} split /,/,$desc; my %s2; @seg=grep {!$s2{lc $_}++} @seg; $desc=join(', ',@seg);
  $brand='' if $brand=~/^not a branded/i;
  $brand=~s/[,\s]*\b(inc|co|corp|corporation|company|llc|l\.l\.c|ltd|limited|srl|s\.r\.l|sales|gmbh|s\.a|us|usa|international|intl)\b\.?//gi; $brand=~s/[\s,.]+$//; $brand=~s/^the //i if $brand=~/^the \w+ \w+/i;
  while(@seg>1 && index(lc join(" ",@seg[0..$#seg-1]),lc $seg[-1])>=0){ pop @seg } $desc=join(', ',@seg);
  $desc=~s/^\Q$brand\E[\s,]*//i if length $brand;
  next unless length $desc;
  my $name=(length $brand ? tc($brand).' ' : '').tc($desc);
  $name=~s/\s+/ /g; $name=substr($name,0,90);
  next if $seen{lc $name}++;
  my $ss= $l=~/"servingSize":([\d.]+)/ ? $1 : 0; my $su=js($l,'servingSizeUnit');
  my $hh=uq(js($l,'householdServingFullText')); $hh=~s/\s+/ /g; $hh=~s/^\s+|\s+$//g;
  my $g= ($ss>0 && $su=~/^(g|grm)$/i) ? $ss : 0;
  my @m=map {0+$_} @v{qw(calories protein carbohydrates fat)};
  next if $m[0]<0 || $m[0]>3000;
  my $por=length($hh)&&$hh!~/^0(\.0+)?$/ ? $hh : ($ss>0 ? (0+$ss).' '.lc($su) : '1 serving');
  $por=lc $por; $por=~s/\s*\|.*//; $por=~s/\bonz\b/oz/g; $por=~s/\bgrm\b/g/g; $por=~s/\bmlt\b/ml/g; $por=~s/\boza\b/fl oz/g; $por="1 $por" if $por!~/^[\d.\/]/;
  $g=sprintf('%.1f',$g)+0; $g=0 if $g<1;
  if($g){ @m=map { sprintf('%.1f',$_*100/$g)+0 } @m }
  $name=~s/\t/ /g; $por=~s/\t/ /g;
  print join("\t",'b',$name,@m,$por,$g,(length $brand ? tc($brand) : '')),"\n"; $n++;
}
print STDERR "$n branded items\n";
