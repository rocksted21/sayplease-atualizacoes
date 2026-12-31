"""Monta o DMG do Mac aqui no Windows, sem precisar de um Mac.

Uso: python site/dmg.py <SayPlease.zip do Godot> <SayPlease.dmg>

O DMG é um disco HFS+ (o formato de disco da Apple) comprimido em pedaços (UDIF). O Godot só faz .dmg num Mac, e o .zip dele não mostra a
janela de "arraste para Aplicativos" nem o recado de como abrir da primeira vez. Janela e fundo: site/lancador/mac/janela.py.
"""
import base64, hashlib, lzma, math, os, struct, sys, time, zipfile, zlib
from concurrent.futures import ThreadPoolExecutor

AQUI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "lancador", "mac")
NOME = "Say Please"
BLOCO = 4096
NASCEU = 1798700000 + 2082844800          # data do disco, no relógio da Apple (desde 1904). Fixa: a janela guardada confere por ela


class Coisa:
    def __init__(self, nome, modo, dado=None, tipo=b"\0" * 8, marcas=0):
        self.nome, self.modo, self.dado, self.tipo, self.marcas, self.filhos, self.pai, self.id, self.onde = nome, modo, dado, tipo, marcas, [], None, 0, 0

    def poe(self, c):
        c.pai = self
        self.filhos.append(c)
        return c


def arvore(zip_do_godot):
    raiz = Coisa(NOME, 0o40755, marcas=0x0400)          # 0x0400 = o disco tem ícone próprio
    le = lambda a: open(os.path.join(AQUI, a), "rb").read()
    fundo = raiz.poe(Coisa(".background", 0o40755, marcas=0x4000))          # primeiro: a janela guardada espera que ele seja o número 16
    fundo.poe(Coisa("fundo.png", 0o100644, le("fundo.png")))
    raiz.poe(Coisa(".DS_Store", 0o100644, le("janela.DS_Store"), marcas=0x4000))
    raiz.poe(Coisa("Applications", 0o120755, b"/Applications", b"slnkrhap"))
    pastas = {"": raiz}

    def pasta(caminho):
        if caminho not in pastas:
            de, _, nome = caminho.rpartition("/")
            pastas[caminho] = pasta(de).poe(Coisa(nome, 0o40755))
        return pastas[caminho]

    with zipfile.ZipFile(zip_do_godot) as z:
        for i in z.infolist():
            modo = i.external_attr >> 16
            de, _, nome = i.filename.rstrip("/").rpartition("/")
            if i.is_dir():
                pasta(i.filename.rstrip("/"))
            elif modo & 0o170000 == 0o120000:
                pasta(de).poe(Coisa(nome, 0o120755, z.read(i), b"slnkrhap"))
            else:
                pasta(de).poe(Coisa(nome, 0o100755 if modo & 0o111 else 0o100644, z.read(i)))
                if nome == "icon.icns":
                    raiz.poe(Coisa(".VolumeIcon.icns", 0o100644, z.read(i), marcas=0x4000))
    assert any(f.nome == NOME + ".app" for f in raiz.filhos), "o .zip não tem o " + NOME + ".app"
    return raiz


def uni(nome):
    assert nome.isascii(), nome          # com acento a Apple guarda de outro jeito; aqui não precisa
    return struct.pack(">H", len(nome)) + nome.encode("utf-16-be")


def fork(tam, inicio, blocos):
    return struct.pack(">QII", tam, 0, blocos) + (struct.pack(">II", inicio, blocos) if blocos else b"\0" * 8) + b"\0" * 56


def btree(registros, no, maior_chave, marcas, compara):
    """registros: [(chave, dado)] já em ordem. Folhas primeiro, depois os níveis de cima, e o nó 0 com o resumo."""
    nos, nivel, altura = [b""], [], 0
    atual = [(c, d) for c, d in registros]
    folhas = (0, 0)
    while atual:
        altura += 1
        grupos, g, cheio = [], [], 14 + 2
        for c, d in atual:
            t = len(c) + len(d) + 2
            if cheio + t > no:
                grupos.append(g)
                g, cheio = [], 14 + 2
            g.append((c, d))
            cheio += t
        grupos.append(g)
        primeiro = len(nos)
        for i, g in enumerate(grupos):
            corpo, onde = b"", [14]
            for c, d in g:
                corpo += c + d
                onde.append(14 + len(corpo))
            n = struct.pack(">IIbBHH", primeiro + i + 1 if i + 1 < len(grupos) else 0, primeiro + i - 1 if i else 0, -1 if altura == 1 else 0, altura, len(g), 0) + corpo
            pes = b"".join(struct.pack(">H", o) for o in reversed(onde))
            nos.append(n + b"\0" * (no - len(n) - len(pes)) + pes)
        if altura == 1:
            folhas = (primeiro, len(nos) - 1)
        atual = [(g[0][0], struct.pack(">I", primeiro + i)) for i, g in enumerate(grupos)] if len(grupos) > 1 else []
    total = math.ceil(len(nos) * no / BLOCO) * BLOCO // no
    usados = len(nos)
    mapa = bytearray(no - 256)
    assert total <= len(mapa) * 8
    for i in range(usados):
        mapa[i // 8] |= 0x80 >> (i % 8)
    cab = struct.pack(">IIbBHH", 0, 0, 1, 0, 3, 0)
    cab += struct.pack(">HIIIIHHIIHIBBI", altura, usados - 1 if altura else 0, len(registros), folhas[0], folhas[1], no, maior_chave, total, total - usados, 0, BLOCO, 0, compara, marcas) + b"\0" * 64
    nos[0] = cab + b"\0" * 128 + bytes(mapa) + struct.pack(">HHHH", no - 8, 248, 120, 14)
    return b"".join(nos) + b"\0" * ((total - usados) * no)


def disco(raiz):
    todos = []
    raiz.id = 2

    def numera(c):          # .background é o 16 e fundo.png o 17: a janela guardada confia nisso
        for f in c.filhos:
            f.id = 16 + len(todos)
            todos.append(f)
            numera(f)
    numera(raiz)
    n = 16 + len(todos)
    arquivos = [c for c in todos if c.dado is not None]
    nb = lambda t: math.ceil(t / BLOCO)

    def catalogo():
        l = []
        for c in [raiz] + todos:
            pai = c.pai.id if c.pai else 1
            chave = struct.pack(">I", pai) + uni(c.nome)
            datas = struct.pack(">IIIII", NASCEU, NASCEU, NASCEU, NASCEU, 0)
            dono = struct.pack(">IIBBHI", 99, 99, 0, 0, c.modo, 1 if c.dado is not None else 0)
            if c.dado is None:
                r = struct.pack(">hHII", 1, 0, len(c.filhos), c.id) + datas + dono + b"\0" * 8 + struct.pack(">H", c.marcas) + b"\0" * 6 + b"\0" * 24
            else:
                r = struct.pack(">hHII", 2, 2, 0, c.id) + datas + dono + c.tipo + struct.pack(">H", c.marcas) + b"\0" * 6 + b"\0" * 24
                r += fork(len(c.dado), c.onde, nb(len(c.dado))) + fork(0, 0, 0)
            assert len(r) == (88 if c.dado is None else 248)
            l.append(((pai, c.nome.lower()), struct.pack(">H", len(chave)) + chave, r))
            volta = struct.pack(">I", c.id) + uni("")
            l.append(((c.id, ""), struct.pack(">H", len(volta)) + volta, struct.pack(">hhI", 3 if c.dado is None else 4, 0, pai) + uni(c.nome)))
        l.sort(key=lambda x: x[0])
        return btree([x[1:] for x in l], 8192, 516, 6, 0xCF)

    extensoes = btree([], 4096, 10, 2, 0)
    onde = {}
    cat = nb(len(catalogo()))
    dados = sum(nb(len(c.dado)) for c in arquivos)
    mapa = 1
    while True:
        total = 1 + mapa + nb(len(extensoes)) + cat + dados + 16 + 1          # 16 de folga; o último guarda a cópia do cabeçalho
        if nb(math.ceil(total / 8)) <= mapa:
            break
        mapa += 1
    p = 1 + mapa
    onde["ext"], p = p, p + nb(len(extensoes))
    onde["cat"], p = p, p + cat
    for c in arquivos:
        c.onde = p if c.dado else 0
        p += nb(len(c.dado))
    d = bytearray(total * BLOCO)
    bits = bytearray(mapa * BLOCO)
    for i in list(range(p)) + [total - 1]:
        bits[i // 8] |= 0x80 >> (i % 8)
    d[BLOCO:BLOCO + len(bits)] = bits
    d[onde["ext"] * BLOCO:onde["ext"] * BLOCO + len(extensoes)] = extensoes
    t = catalogo()
    d[onde["cat"] * BLOCO:onde["cat"] * BLOCO + len(t)] = t
    for c in arquivos:
        d[c.onde * BLOCO:c.onde * BLOCO + len(c.dado)] = c.dado
    v = struct.pack(">2sHI4sI", b"H+", 4, 0x100, b"10.0", 0) + struct.pack(">IIII", NASCEU, NASCEU, 0, NASCEU)
    v += struct.pack(">IIIIIIIIII", len(arquivos), len(todos) - len(arquivos), BLOCO, total, total - p - 1, p, BLOCO, BLOCO, n, 1) + struct.pack(">Q", 1)
    v += struct.pack(">II", 0, 2) + b"\0" * 16 + hashlib.md5(NOME.encode()).digest()[:8]          # 2: o Finder já abre a janela do disco
    v += fork(mapa * BLOCO, 1, mapa) + fork(len(extensoes), onde["ext"], nb(len(extensoes))) + fork(len(t), onde["cat"], cat) + fork(0, 0, 0) + fork(0, 0, 0)
    assert len(v) == 512
    d[1024:1536] = v
    d[-1024:-512] = v
    return bytes(d)


def udif(d, saida):
    """Pedaços de 1 MB em LZMA (macOS 10.15 em diante; o jogo pede o 11)."""
    PEDACO = 1 << 20
    soma = lambda x: struct.pack(">II", 2, 32) + struct.pack(">I", x) + b"\0" * 124

    def aperta(i):
        cru = d[i:i + PEDACO]
        return None if not any(cru) else lzma.compress(cru, lzma.FORMAT_XZ, lzma.CHECK_CRC32, preset=6)

    with ThreadPoolExecutor(4) as p:
        partes = list(p.map(aperta, range(0, len(d), PEDACO)))
    corpo, lista = [], b""
    onde = 0
    for i, z in enumerate(partes):
        setores = min(PEDACO, len(d) - i * PEDACO) // 512
        lista += struct.pack(">IIQQQQ", 0x80000008 if z else 2, 0, i * PEDACO // 512, setores, onde, len(z or b""))
        corpo.append(z or b"")
        onde += len(z or b"")
    lista += struct.pack(">IIQQQQ", 0xFFFFFFFF, 0, len(d) // 512, 0, onde, 0)
    corpo = b"".join(corpo)
    crc = zlib.crc32(d)
    mish = struct.pack(">4sIQQQII", b"mish", 1, 0, len(d) // 512, 0, PEDACO // 512 + 8, 0) + b"\0" * 24 + soma(crc) + struct.pack(">I", len(partes) + 1) + lista
    b64 = base64.encodebytes(mish).decode().replace("\n", "\n\t\t\t\t")
    xml = ('<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">\n<dict>\n'
           '\t<key>resource-fork</key>\n\t<dict>\n\t\t<key>blkx</key>\n\t\t<array>\n\t\t\t<dict>\n\t\t\t\t<key>Attributes</key>\n\t\t\t\t<string>0x0050</string>\n'
           '\t\t\t\t<key>CFName</key>\n\t\t\t\t<string>whole disk (Apple_HFS : 0)</string>\n\t\t\t\t<key>Data</key>\n\t\t\t\t<data>\n\t\t\t\t%s</data>\n'
           '\t\t\t\t<key>ID</key>\n\t\t\t\t<string>0</string>\n\t\t\t\t<key>Name</key>\n\t\t\t\t<string>whole disk (Apple_HFS : 0)</string>\n\t\t\t</dict>\n\t\t</array>\n'
           '\t\t<key>plst</key>\n\t\t<array/>\n\t</dict>\n</dict>\n</plist>\n' % b64).encode()
    k = struct.pack(">4sIIIQQQQQII", b"koly", 4, 512, 1, 0, 0, len(corpo), 0, 0, 1, 1) + hashlib.md5(corpo).digest()
    k += soma(zlib.crc32(corpo)) + struct.pack(">QQ", len(corpo), len(xml)) + b"\0" * 120
    k += soma(zlib.crc32(struct.pack(">I", crc))) + struct.pack(">IQIII", 1, len(d) // 512, 0, 0, 0)
    assert len(k) == 512
    with open(saida, "wb") as f:
        f.write(corpo + xml + k)


if __name__ == "__main__":
    t = time.time()
    d = disco(arvore(sys.argv[1]))
    udif(d, sys.argv[2])
    print("   DMG: %.0f MB (%.0f MB aberto), %.0f s" % (os.path.getsize(sys.argv[2]) / 1e6, len(d) / 1e6, time.time() - t))
