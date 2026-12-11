"""Pretty-prints data/*.json so short lists stay on one line. Usage: python3 tools/format_data.py"""
import json, glob, sys

def fmt(v, ind=0):
    t = "\t"
    if isinstance(v, dict):
        if not v:
            return "{}"
        inner = ",\n".join(f"{t*(ind+1)}{json.dumps(k)}: {fmt(x, ind+1)}" for k, x in v.items())
        return "{\n" + inner + "\n" + t*ind + "}"
    if isinstance(v, list):
        if all(not isinstance(x, (dict, list)) for x in v):
            return "[" + ", ".join(json.dumps(x, ensure_ascii=False) for x in v) + "]"
        inner = ",\n".join(t*(ind+1) + fmt(x, ind+1) for x in v)
        return "[\n" + inner + "\n" + t*ind + "]"
    return json.dumps(v, ensure_ascii=False)

for p in sorted(glob.glob("data/*.json")):
    d = json.load(open(p))
    open(p, "w").write(fmt(d) + "\n")
