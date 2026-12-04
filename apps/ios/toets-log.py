# Alle [Toets]-regels en fouten van een run, in volgorde (python3 toets-log.py build-toets/<tijd>).
import json,os,sys,subprocess
d=sys.argv[1]
m=json.load(open(os.path.join(d,"manifest.json")))
for t in m:
  print("##", t.get("testIdentifier"))
  for a in sorted(t.get("attachments",[]), key=lambda a: a.get("timestamp",0)):
    n=a.get("suggestedHumanReadableName","")
    if n.startswith("log"):
      for kand in (a["exportedFileName"], n):
        p=os.path.join(d,kand)
        if os.path.exists(p): print(open(p).read().strip()); break
r=subprocess.run(["xcrun","xcresulttool","get","test-results","tests","--path",d+".xcresult"],capture_output=True,text=True)
def w(n):
  if n.get("nodeType")=="Failure Message": print("FOUT:", n.get("name","")[:300])
  for c in n.get("children",[]): w(c)
try:
  for t in json.loads(r.stdout)["testNodes"]: w(t)
except Exception: pass
