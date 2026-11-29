# MenuStat CSV -> TSV rows: tier \t name \t kcal \t p \t c \t f \t portion \t grams
# Values are per serving when grams is 0, else per 100 g. Keeps the newest year of each menu item.
use strict; use warnings; use Text::ParseWords;
my %best;
sub csvsplit { my $l=shift; my @o; my $pos=0; my $n=length $l;
  while($pos<=$n){ my $v='';
    if(substr($l,$pos,1) eq '"'){ $pos++; while($pos<$n){ my $ch=substr($l,$pos,1);
        if($ch eq '"'){ if(substr($l,$pos+1,1) eq '"'){ $v.='"'; $pos+=2; next } $pos++; last } $v.=$ch; $pos++ }
      my $c=index($l,',',$pos); $pos=$c<0?$n+1:$c+1; }
    else { my $c=index($l,',',$pos); if($c<0){ $v=substr($l,$pos); $pos=$n+1 } else { $v=substr($l,$pos,$c-$pos); $pos=$c+1 } }
    push @o,$v }
  return @o }
my $hdr=<STDIN>;
while(my $l=<STDIN>){
  while((()=$l=~/"/g)%2){ my $nx=<STDIN>; last unless defined $nx; $l.=$nx }
  $l=~s/\r?\n$//; my @c=csvsplit($l); next unless @c>20;
  my($id,$yr,$rname,$rest,$item,$ss,$ssu,$hh,$k,$fat,$carb,$pro)=@c[0,1,2,3,5,8,10,11,12,13,19,20];
  for($k,$fat,$carb,$pro){ $_='' unless defined $_ }
  next unless $k=~/^\d+(\.\d+)?$/ && $pro=~/^\d+(\.\d+)?$/ && $carb=~/^\d+(\.\d+)?$/ && $fat=~/^\d+(\.\d+)?$/;
  next if $k==0 && $pro==0;
  next if $best{$id} && $best{$id}{yr}>$yr;
  $best{$id}={yr=>$yr,rest=>$rest,name=>$rname||"$rest $item",k=>$k,p=>$pro,c=>$carb,f=>$fat,ss=>$ss//'',ssu=>$ssu//'',hh=>$hh//''};
}
my %seen; my $n=0;
for my $r (values %best){
  my $name=$r->{name}; $name=~s/\s+/ /g; $name=~s/^\s+|\s+$//g;
  $name=~s/Chick-Fil-A/Chick-fil-A/gi; $name=~s/\bMcdonald'?s\b/McDonald's/gi;
  next if $seen{lc $name}++;
  my $por=$r->{hh}; $por=~s/\s+/ /g; $por=~s/^\s+|\s+$//g;
  $por='1 item' unless length $por; $por="1 $por" if $por!~/^\d/ && $por!~/^(one|a|an)\b/i;
  my $g=0; if($r->{ss}=~/^\d+(\.\d+)?$/ && $r->{ssu}=~/^g$/i && $r->{ss}>0){ $g=$r->{ss} }
  my @m=map {0+$_} @$r{qw(k p c f)};
  if($g){ @m=map { sprintf('%.1f',$_*100/$g)+0 } @m }
  $name=~s/\t/ /g; $por=~s/\t/ /g;
  my $rb=$r->{rest}; $rb=~s/Chick-Fil-A/Chick-fil-A/i; $rb=~s/\bMcdonald'?s\b/McDonald's/i;
  print join("\t",'r',$name,@m,$por,$g,$rb),"\n"; $n++;
}
print STDERR "$n restaurant items\n";
