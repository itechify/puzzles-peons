"""Prepare local public caches; never writes to either the game or BiSpector.
Use the prior-art cache when present, otherwise fetch the public listfile/TACTKeys.
"""
import sys,shutil,urllib.request
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from common import OUT,REPO
prior=REPO.parent/'bispector/_scratch/extract'
urls={'listfile.csv':'https://github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv','TACTKeys_WoW.txt':'https://raw.githubusercontent.com/wowdev/TACTKeys/master/WoW.txt'}
for name,url in urls.items():
 dest=OUT/'net'/name;dest.parent.mkdir(parents=True,exist_ok=True)
 if not dest.exists():
  src=prior/'net'/name
  if src.exists():shutil.copyfile(src,dest)
  else:dest.write_bytes(urllib.request.urlopen(url,timeout=120).read())
(OUT/'dbd').mkdir(parents=True,exist_ok=True)
if (prior/'dbd').exists():
 for src in (prior/'dbd').glob('*.dbd'):
  dest=OUT/'dbd'/src.name
  if not dest.exists():shutil.copyfile(src,dest)
print('Prepared',OUT)
