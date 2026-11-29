# Debloat the everyday food list: fold cooking-fat variants into one clean name, drop school/infant/lab-style entries.
# in: foods.json {n, f:[[name,k,p,c,f,portion,g,...]]}   out: same shape
use strict; use warnings; use JSON::PP;
local $/; my $d=decode_json(<STDIN>);
my @f=@{$d->{f}}; my $nF=$d->{n};
my $BRAND=qr/McDonald|Burger King|Wendy|Taco Bell|Subway|Pizza Hut|Domino|Papa John|KFC|Popeye|Little Caesar|Arby|Applebee|Olive Garden|Denny|Chipotle|Cracker Barrel|Chili's|Chick-fil-A|Fast foods?|Restaurant|Starbucks|Dunkin/i;
sub clean {
  my $n=shift;
  $n=~s/,?\s*\b(?:no added fat|fat added|fat not added in cooking|fat added in cooking|no fat added)\b//gi;
  $n=~s/,?\s*\bmade with (?:margarine|butter|oil|vegetable oil|olive oil|animal fat or meat drippings|cooking spray|lard|shortening)\b//gi;
  $n=~s/\s+with (?:margarine|butter|oil|animal fat or meat drippings|cooking spray|lard|shortening)\b//gi;   # "fried with oil"
  $n=~s/,?\s*\bregular or quick\b//gi;
  $n=~s/,?\s*\bfrom (?:fast food \/ restaurant|restaurant or fast food|fast food or restaurant|restaurant)\b//gi;
  $n=~s/,?\s*\bNS as to [^,]*//g;
  $n=~s/\s*\(Includes foods for [^)]*\)//gi;
  $n=~s/\s+,/,/g; $n=~s/,\s*,/,/g; $n=~s/[,\s]+$//; $n=~s/\s{2,}/ /g;
  return $n;
}
my $DROP_ALL=qr/\bschool\b|\binfant|\btoddler|\bbaby food|\bAlaska Native\b|\b(?:Navajo|Hopi|Shoshone|Apache|Ojibwa|Northern Plains Indians|Southwest)\b|\bindustrial\b|\bas ingredient\b|frozen mixture|\bunprepared\b|\bdry mix\b(?!.*prepared)|\bas purchased\b|\bunheated\b/i;
my $SR_TECH=qr/separable|trimmed to|variety meats|by-products|mature seeds|drained|with salt|without salt|no salt added|unenriched|\benriched\b|prepared-from-recipe|dry heat|moist heat|solids and liquids|\b(?:choice|select|all grades|prime)\b|condensed|commercial|dehydrated|\bfrozen\b|\bpowder\b|\bconcentrate\b|\bcanned\b|\bheated\b|\bunheated\b|\bfluid\b|imitation|\bglacé\b|\bprepared with\b|nutrition|\bfortified\b|\blowfat\b, |\bUSDA\b|\bcommodity\b|\bleavening\b|\bflour\b|\bmeal\b(?!s)|\bstarch\b|\bshoots\b|\bbranches\b|\bleaves\b|\bseeds?\b|\bkernels\b|\bsprouted\b|\bboiled\b|\bbraised\b|\bbroiled\b|\bsimmered\b|\bstewed\b|\bpan-fried\b|\bmicrowaved\b|\bsteamed\b|lecithin|convolvulus|\bkernel\b|^(?:Emu|Ostrich|Bear|Beaver|Opossum|Muskrat|Raccoon|Squirrel|Caribou|Moose|Elk|Seal|Whale|Walrus)\b/i;
my (%seen,@out,$nOut,$dropped,$folded);
for my $i (0..$#f){
  my $r=$f[$i]; my $n=$r->[0]; my $isF=$i<$nF;
  if($n=~$DROP_ALL){ $dropped++; next }
  my $brand= $n=~$BRAND;
  if(!$isF && !$brand){
    my $c=()=$n=~/,/g;
    if($c>=3 || $n=~$SR_TECH || $n=~/\braw\b/ && $n=~/^(?:Beef|Pork|Lamb|Veal|Chicken|Turkey|Duck|Goose|Game|Fish|Mollusks|Crustaceans)/i){ $dropped++; next }
  }
  my $cn=clean($n);
  my $k=lc $cn; $k=~s/[^a-z0-9]+/ /g; $k=~s/^\s+|\s+$//g;
  if($seen{$k}++){ $folded++; next }
  my @row=@$r; $row[0]=$cn; push @out,\@row; $nOut++ if $isF;
}
print STDERR "kept ".scalar(@out)." (".($nOut//0)." FNDDS), dropped $dropped, folded ".($folded//0)."\n";
print JSON::PP->new->utf8->canonical->encode({n=>$nOut,v=>1,src=>$d->{src},f=>\@out});
