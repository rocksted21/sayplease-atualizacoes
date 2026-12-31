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
# ---- mais variantes: compressão antiga, pedaço menor e com mapa de partição; a primeira que o Mac aceitar segue para o teste inteiro
import zlib, math, base64, shutil
def udif(d, saida, tipo="lzma", pedaco=1 << 20, plst_cheio=True, buffers=None):
    soma = lambda x: struct.pack(">II", 2, 32) + struct.pack(">I", x) + b"\0" * 124
    ap = (lambda c: __import__("lzma").compress(c, 1, 1, preset=6)) if tipo == "lzma" else (lambda c: zlib.compress(c, 6))
    corpo, lista, onde, n = [], b"", 0, 0
    for i in range(0, len(d), pedaco):
        c = d[i:i + pedaco]; z = ap(c) if any(c) else b""
        lista += struct.pack(">IIQQQQ", (0x80000008 if tipo == "lzma" else 0x80000005) if z else 2, 0, i // 512, len(c) // 512, onde, len(z)); corpo.append(z); onde += len(z); n += 1
    lista += struct.pack(">IIQQQQ", 0xFFFFFFFF, 0, len(d) // 512, 0, onde, 0); corpo = b"".join(corpo); crc = zlib.crc32(d)
    mish = struct.pack(">4sIQQQII", b"mish", 1, 0, len(d) // 512, 0, buffers or pedaco // 512 + 8, 0) + b"\0" * 24 + soma(crc) + struct.pack(">I", n + 1) + lista
    r = {"resource-fork": {"blkx": [{"Attributes": "0x0050", "CFName": "whole disk (Apple_HFS : 0)", "Data": mish, "ID": "0", "Name": "whole disk (Apple_HFS : 0)"}]}}
    if plst_cheio: r["resource-fork"]["plst"] = [{"Attributes": "0x0050", "Data": b"\0" * 1032, "ID": "0", "Name": ""}]
    xml = plistlib.dumps(r); k = struct.pack(">4sIIIQQQQQII", b"koly", 4, 512, 1, 0, 0, len(corpo), 0, 0, 1, 1) + b"\1" * 16
    k += soma(zlib.crc32(corpo)) + struct.pack(">QQ", len(corpo), len(xml)) + b"\0" * 120 + soma(zlib.crc32(struct.pack(">I", crc))) + struct.pack(">IQIII", 1, len(d) // 512, 0, 0, 0)
    open(saida, "wb").write(corpo + xml + k); tenta(saida)
udif(d, "/tmp/v-lzma.dmg"); udif(d, "/tmp/v-zlib.dmg", "zlib"); udif(d, "/tmp/v-zlib256.dmg", "zlib", 1 << 18)
for a in ("meu", "com-plst", "sem-plst", "v-lzma", "v-zlib", "v-zlib256", "ref-ULMO", "ref-UDZO"):
    a = "/tmp/%s.dmg" % a
    if os.path.exists(a) and subprocess.run(["hdiutil", "verify", a], capture_output=True).returncode == 0:
        print("ESCOLHIDO", a); shutil.copy(a, "SayPlease.dmg"); break
