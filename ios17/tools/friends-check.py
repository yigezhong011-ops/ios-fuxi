# friends-check.py SINCE : list repos pushed since SINCE for all listed accounts (12-16 list), then commits per branch via bare fetches.
import json,subprocess,sys,urllib.request,os,re
since=sys.argv[1]; W='/root/fuxi/friends'; os.makedirs(W,exist_ok=True)
A='yinli155 Kerfand ljhhkx529 SadNutWall Mrioosts FoXLinne matejkoo217 UniXNU iola1999 Evsio0n GIT-LINCC coreycusick dekefake cyjin-yl zus12873'.split()
hot=[]
for u in A:
    try: d=json.load(urllib.request.urlopen(urllib.request.Request(f'https://api.github.com/users/{u}/repos?sort=pushed&per_page=100',headers={'User-Agent':'curl'}),timeout=20))
    except Exception as e: print('==',u,'ERR',e); continue
    new=[r for r in d if r['pushed_at']>=since]
    print(f"== {u}: {len(d)} repos, newest {d[0]['pushed_at'] if d else '-'}, new {len(new)}")
    for r in new: print('   ',r['pushed_at'],r['full_name'],(r['description'] or '')[:80]); hot.append((r['full_name'],r['size']))
json.dump(hot,open(W+'/hot.json','w'))
