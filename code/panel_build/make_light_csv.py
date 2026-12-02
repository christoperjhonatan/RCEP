import pandas as pd
import time

LOCAL = r"C:\Users\chris\AppData\Local\Temp\claude\G--My-Drive-RCEP\8ad493d9-27dc-4551-8eac-c2c266005e9d\scratchpad"
IN = LOCAL + r"\rcep15_MASTER_LONG.csv"
OUT = LOCAL + r"\rcep15_MASTER_LONG_light.csv"

DROP_COLS = ['hs02_desc','hs04_desc','hs06_desc','sitc4_desc','bec4_desc','sna_desc']

t0 = time.time()
first = True
total = 0
for i, chunk in enumerate(pd.read_csv(IN, chunksize=2_000_000, low_memory=False)):
    chunk = chunk.drop(columns=[c for c in DROP_COLS if c in chunk.columns])
    chunk.to_csv(OUT, mode="w" if first else "a", header=first, index=False)
    first = False
    total += len(chunk)
    print(f"  chunk {i+1}: cumulative {total:,}  (t={time.time()-t0:.1f}s)", flush=True)

print(f"\nDONE. total={total:,}  time={time.time()-t0:.1f}s", flush=True)
print("columns kept:", list(chunk.columns), flush=True)
