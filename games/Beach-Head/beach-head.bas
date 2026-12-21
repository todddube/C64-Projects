    5 sys15616
   10 gosub2300:gosub900:fori=1to10:c0(i)=1:next
   20 n$(0)="one player game":n$(1)="two player game
   30 m$(1)="skill one":m$(2)="skill two":m$(3)="skill three":m$(4)="skill four
   32 poke53280,9
   34 sys25992
   35 gosub400:poke53281,1:print"{clr}
   40 fori=1to200:next:print" {red}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}{CBM-P}
   50 print" {rvon}      please select skill level       "
   60 print" {blk}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}
   70 forj=0to1:printtab(12)"{blu}"n$(j):printtab(12)"{blk}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}
   80 fork=1to4:printtab(11)j*4+k"= "m$(k):print:next:next
   85 ifpeek(56585)>=48thenpoke38487,1:l$="1":gosub400:goto110
   90 getl$:ifl$=""thenprint"{home}{down}{down} {red}{rvon}                               {home}":goto40
   94 gosub400:ifl$="f"thengosub2000:goto35
   96 ifl$="b"thengosub2600:print"{home}":goto40
   98 ifl$="t"thens(0)=0:s(1)=0:poke53281,0:print"{clr}":gosub575:goto35
  100 ifl$<"1"orl$>"8"then90
  105 poke38487,0
  110 l=val(l$):ifl>4then200
  120 poke38400,l:poke38401,1:goto205
  200 poke38400,l-4:poke38401,2
  205 print"{clr}"
  210 sys13255
  212 print"{clr}"
  215 s=54272:fori=0to20:pokes+i,0:next
  216 rt=peek(38408):ifpeek(38487)=0then218
  217 s(0)=0:s(1)=0:poke53281,0:print"{clr}":gosub1300:fori=1to10000:next:goto219
  218 ifrt<>2thengosub500
  219 gosub400:goto34
  400 fori=11to8step-1:poke56576+i,0:next:return
  450 return
  500 poke53281,0:print"{clr}":gosub800
  520 gosub1100
  530 forii=0to1:x=p(ii)
  540 gosub1300
  550 ifxthengosub700:gosub1500
  560 c0(x)=12
  570 next
  575 fori=1to10:c0(i)=1:next
  580 print"{clr}":gosub1300
  590 fori=1to1000:next
  650 return
  700 print:printtab(6)"{wht}enter your initials player";ii+1
  720 print:printtab(8)"move stick left or right
  730 printtab(10)"push button to enter
  740 return
  800 fori=0to1
  820 sl%=peek(38731+i):sh%=peek(38746+i)
  830 s1%=sl%/16:s1%=sl%-6*s1%
  840 s2%=sh%/16:s2%=sh%-6*s2%
  850 s(i)=s2%*10000+s1%*100
  860 next
  870 return
  900 fori=1to10:i$(i)="...":tt(i)=0:next:return
 1100 fori=1to10:c0(i)=7:next
 1120 fori=0to1:p(i)=0
 1130 ifs(i)<=tt(10)then1200
 1140 p=10
 1150 ifs(i)<=tt(p-1)then1170
 1160 p=p-1:ifp>1then1150
 1170 ifp=10then1190
 1180 forj=10top+1step-1:tt(j)=tt(j-1):c0(j)=c0(j-1):i$(j)=i$(j-1):next
 1190 tt(p)=s(i):c0(p)=1:p(i)=p:i$(p)="..."
 1200 next
 1202 ifp(0)=0thenreturn
 1204 ifs(0)>=s(1)thenreturn
 1206 p(0)=p(0)+1:ifp(0)>10thenp(0)=0
 1210 return
 1300 rem   sub to display scores
 1310 print"{home}
 1320 printtab(17)"{wht}scores
 1330 printtab(4)"{cyn}player 1"tab(17)"{yel}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}"tab(28)"{cyn}player 2
 1340 printtab(4)"{orng}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}"tab(28)"{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{CBM-T}{wht}
 1350 fori=0to1:printtab(24*i+11-len(str$(s(i))));s(i);:next:print
 1360 printtab(13)"{yel}{CBM-@}{CBM-P}{CBM-O}{CBM-O}{CBM-O}{CBM-O}{CBM-O}{CBM-O}{CBM-O}{CBM-O}{CBM-O}{CBM-O}{CBM-P}{CBM-@}
 1370 printtab(11)"{red}CCCC{yel}{rvon} {cyn}top  ten{yel} {red}{rvof}CCCC
 1380 printtab(13)"{yel}{CBM-T}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-Y}{CBM-T}{wht}
 1390 fori=1to10:poke646,c0(i)
 1400 printtab(11-int(i/10));i;tab(16);i$(i);tab(29-len(str$(tt(i))));tt(i)
 1410 next
 1420 return
 1500 as=1320+x*40:ac=as-1024+55296:i$=""
 1520 fori=0to2
 1530 forj=0to2:pokeac+j,15:next
 1540 pokeac+i,1:k=46
 1550 forl=1to200
 1560 pokeas+i,k+128:forh=1to50:next
 1570 n%=(256+notpeek(56320))and31
 1580 ifn%and16then1640
 1590 ifn%and4thenk=k-1:l=1:ifk=45thenk=26
 1600 ifn%and8thenk=k+1:l=1:ifk=27thenk=46
 1610 ifk<1thenk=46
 1620 ifk>46thenk=1
 1630 nextl
 1635 return
 1640 ifk=46theni$=i$+chr$(k):goto1660
 1650 i$=i$+chr$(64+k)
 1660 forh=1to500:next:nexti
 1670 i$(x)=i$:return
 2000 s=54272:fori=0to20:pokes+i,0:next
 2020 pokes+21,0:pokes+23,247:pokes+24,31
 2030 print"{clr}{down}{down}{down}changing filter cutoff settings{down}{down}{down}"
 2040 print"press <f1> to increase
 2050 print"      <f3> to decrease
 2060 print"   <space> to test sound
 2070 print"       </> to exit
 2080 c=peek(8256+3):sys8289:print"{down}{down}{down}cutoff freq (hi)";c
 2090 fori=1to10000:geta$:ifa$=""thennext:return
 2100 ifa$="{f1}"thenc=c+1:ifc>255thenc=255:goto2150
 2110 ifa$="{f3}"thenc=c-1:ifc<0thenc=0:goto2150
 2120 ifa$=" "then2150
 2125 ifa$="{f1}"ora$="{f3}"then2150
 2130 ifa$="/"then2180
 2140 goto2090
 2150 pokes+22,c
 2160 sys8790:printtab(16);"{up}     {left}{left}{left}{left}{left}";c
 2170 goto2090
 2180 s=c+16:ifs>255thens=255
 2190 poke8256+2,s
 2200 poke8256+3,c:poke8256+5,c:poke8256+6,c
 2210 s=c-16:ifs<0thens=0
 2220 poke8256+4,s
 2230 s=c-22:ifs<0thens=0
 2240 poke8256+7,s
 2280 return
 2300 fori=0to7:c0(i)=peek(8256+i):next
 2340 return
 2600 c=peek(53280)and15
 2620 c=c+1:ifc>15thenc=1
 2630 poke53280,c:return
