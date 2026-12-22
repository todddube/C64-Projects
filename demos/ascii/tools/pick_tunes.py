#!/usr/bin/env python3
"""pick_tunes - copy the chosen PSIDs from a scanned pool into music/sid/ and write music/tunes.json.
Usage: python3 -I tools/pick_tunes.py scan.json POOLDIR   (scan.json from sidscan.py --json)"""
import json, os, shutil, sys
WANT = [  # (name, author-substring)  order = tune number (1 is Nightshift, handled by build_music)
 ("Wellenreiter","Hülsbeck"),("Third TFMX Song","Hülsbeck"),("Alloyrun (v2)","Tel"),("Fun Fun","Tel"),
 ("Warhawk","Hubbard"),("Zoids","Hubbard"),("One Man and his Droid","Hubbard"),("Gremlins","Hubbard"),
 ("Gauntlet","Daglish"),("Future Knight II","Daglish"),("Hunter's Moon","Gray"),("Hyper Sports","Galway"),
 ("Commando","Patfield"),("Last Ninja 2 - Central Park","Patfield"),("Bubble Bobble","Patfield"),
 ("Catalyst","Wolnikowski"),("64 Forever","Zeidler"),("Gloria","Mitch"),("Smold","Tufvesson")]
scan = json.load(open(sys.argv[1])); pool = sys.argv[2]
out = []
for name, au in WANT:
    c = [r for r in scan if not r['reject'] and r['name'] == name and au in r['author']
         and not any(z in (0, 1) or 0x30 <= z <= 0x6f for z in r['zp'])]
    if not c: sys.exit("missing/ineligible: %s / %s" % (name, au))
    c.sort(key=lambda r: r['file'])
    r = c[0]; out.append(r)
    shutil.copy(os.path.join(pool, r['file']), os.path.join('music/sid', r['file'].split('__', 1)[1]))
    print("%-30s %-28s $%04x-$%04x play<=%d" % (r['name'], r['author'][:28], r['load'], r['end'], r['play_worst']))
json.dump(out, open('music/tunes.json', 'w'), indent=1, ensure_ascii=False)
