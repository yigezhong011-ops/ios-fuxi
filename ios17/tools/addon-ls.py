"""addon-ls.py IMG... : names, sizes and hashes of the gpuaddon entries (iOS 17 gzip payload)"""
import re,sys,importlib.util,struct,zlib,hashlib
src=open('/mnt/e/DSH-Fuxi/dump/wsl/nm17-swap.py').read()
print(src[src.index("fl = "):][:2600])
