import sys, struct, plistlib, subprocess, os, re
sys.path.insert(0, "site")
import dmg
def olha(a):
    f = open(a, "rb").read(); k = f[-512:]
    print("--", a, len(f)); print("koly", k[:216].hex(), k[216:352].hex(), k[352:].hex())
    xo, xl = struct.unpack(">QQ", k[216:232]); p = plistlib.loads(f[xo:xo + xl])
    for n, l in p["resource-fork"].items():
        for r in l:
            d = r["Data"]; print(n, {c: v for c, v in r.items() if c != "Data"}, len(d), d[:204 + 80].hex(), "...", d[-80:].hex())
def tenta(a):
    r = subprocess.run(["hdiutil", "verify", a], capture_output=True, text=True); print("VERIFY", a, r.returncode, (r.stdout + r.stderr).strip()[-200:])
d = dmg.disco(dmg.arvore("mac.zip"))
open("/tmp/cru.img", "wb").write(d)
sh = lambda c: print("$", c, "\n", subprocess.run(c, shell=True, capture_output=True, text=True, errors="replace").stdout[-6000:])
sh("hdiutil attach -imagekey diskimage-class=CRawDiskImage -nomount /tmp/cru.img 2>&1 | tee /tmp/dev; D=$(awk '{print $1}' /tmp/dev | head -1); sudo fsck_hfs -fn ${D/disk/rdisk} 2>&1; hdiutil detach $D 2>&1")
for t in ("ULMO", "UDZO"):
    sh("rm -f /tmp/ref-%s.dmg; hdiutil convert -srcimagekey diskimage-class=CRawDiskImage /tmp/cru.img -format %s -o /tmp/ref-%s.dmg 2>&1 | tail -3; hdiutil imageinfo /tmp/ref-%s.dmg 2>&1 | head -40" % (t, t, t, t))
    if os.path.exists("/tmp/ref-%s.dmg" % t): olha("/tmp/ref-%s.dmg" % t); tenta("/tmp/ref-%s.dmg" % t)
dmg.udif(d, "/tmp/meu.dmg"); olha("/tmp/meu.dmg"); tenta("/tmp/meu.dmg")
f = open("/tmp/meu.dmg", "rb").read(); k = f[-512:]; xo, xl = struct.unpack(">QQ", k[216:232])
def troca(nome, xml=None, mexe=None):
    x = xml or f[xo:xo + xl]; q = bytearray(k); q[224:232] = struct.pack(">Q", len(x))
    if mexe: mexe(q)
    open("/tmp/%s.dmg" % nome, "wb").write(f[:xo] + x + bytes(q)); tenta("/tmp/%s.dmg" % nome)
x = f[xo:xo + xl]
plst = b"<array>\n<dict><key>Attributes</key><string>0x0050</string><key>Data</key><data>" + __import__("base64").b64encode(b"\0" * 1032) + b"</data><key>ID</key><string>0</string><key>Name</key><string></string></dict>\n</array>"
troca("com-plst", x.replace(b"<array/>", plst))
troca("sem-plst", re.sub(rb"\t\t<key>plst</key>\n\t\t<array/>\n", b"", x))
