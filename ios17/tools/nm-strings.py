import re,sys
d=open(sys.argv[1],'rb').read()
for x in sorted({m.decode() for m in re.findall(rb'[\x20-\x7e]{6,}',d)}):
    if re.search(r'IOConnect|IOService|IOKit|[Mm]ock|Adreno740|[Tt]ransport',x): print(x[:120])
