"""Blender: anima os gestos de gestos.py e grava os quadros.

Passo a passo, da raiz do repositório (PASTA é a de trabalho, fora do git;
"blender" = blender -b --factory-startup --python-use-system-env, com
PYTHONPATH em tool/arte/capi3d):

    blender -P alinha_modelo.py -- PASTA MODELO.fbx
    python alinha_pintura.py PASTA
    blender -P alinha_modelo.py -- PASTA MODELO.fbx
    python rostos.py PASTA
    blender -P monta.py -- PASTA MODELO.fbx
    blender -P anima.py -- PASTA [gesto ...]
    python empacota.py PASTA

O pulso segue as chaves em arco em volta do ombro, o cotovelo é resolvido, os
pés ficam presos no chão e as orelhas chegam atrasadas, por uma mola.
"""
import random

from mathutils import Euler, Matrix, Quaternion

from comum import *  # noqa: F403
from gestos import FPS, G

# Ombro, cotovelo e pulso do braço esquerdo em repouso.
RAIZ, COTOVELO, PULSO = np.array([0.235, 0.07, 0.40]), np.array([0.32, 0.075, 0.328]), np.array([0.375, 0.055, 0.265])
BRACO, ANTEBRACO = np.linalg.norm(COTOVELO - RAIZ), np.linalg.norm(PULSO - COTOVELO)
NADA = [(0, (0, 0, 0))]


def giro(graus):
    return Euler([math.radians(a) for a in graus], "XYZ").to_quaternion()


def entre(chaves, t):
    """As duas chaves em volta de [t] e a fração suavizada entre elas."""
    for (a, x), (b, y) in zip(chaves, chaves[1:]):
        if a <= t <= b:
            return x, y, float(degrau(a, b, t))
    x = chaves[0][1] if t < chaves[0][0] else chaves[-1][1]
    return x, x, 0.0


def valor(chaves, t):
    x, y, f = entre(chaves, t)
    return np.array(x, float) * (1 - f) + np.array(y, float) * f


def pulso(chaves, t):
    x, y, f = entre(chaves, t)
    u, v = np.array(x) - RAIZ, np.array(y) - RAIZ
    q = Quaternion().slerp(Vector(u).rotation_difference(Vector(v)), f)
    tam = np.linalg.norm(u) * (1 - f) + np.linalg.norm(v) * f
    return RAIZ + np.array((q @ Vector(u)).normalized()) * tam


def orelhas(g):
    passos = int(g["seg"] * 240)

    def cabeca(t):
        return sum(valor(g.get(k, NADA), t) for k in ("cabeca", "tronco", "giroq"))[:2]

    e, vel = cabeca(0), np.zeros(2)
    for _ in range(3 if g.get("ciclo") else 1):
        fora = []
        for i in range(passos + 1):
            a = cabeca(i / passos)
            vel = vel + ((a - e) * 420 - vel * 16) / 240
            e = e + vel / 240
            fora.append(np.clip(e - a, -13, 13))
    return fora


def tempos(g):
    n = round(g["seg"] * FPS)
    if g.get("ciclo"):
        return [i / n for i in range(n)]
    if g.get("fica"):
        return [(i + 1) / n for i in range(n)]
    return [(i + 1) / (n + 1) for i in range(n)]


class Cena:
    def __init__(self):
        bpy.ops.wm.open_mainfile(filepath=PASTA + "capi_base.blend")
        placa()
        self.arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        self.malha = next(o for o in bpy.data.objects if o.type == "MESH")
        self.me, self.sc = self.malha.data, bpy.context.scene
        self.nt = self.me.materials[0].node_tree
        self.e = arestas(self.me)
        self.osso = {b.name.split(":")[-1]: b for b in self.arm.pose.bones}
        for n, b in self.osso.items():
            b.rotation_mode = "QUATERNION"
            b.bone.inherit_scale = "NONE" if "Arm" in n or "Hand" in n else "FULL"
        for o in bpy.data.objects:
            o.select_set(o == self.malha)
        bpy.context.view_layer.objects.active = self.malha
        self.repouso = self.luz()

    # Luz -------------------------------------------------------------------

    def mostra(self, no):
        self.nt.links.new(self.nt.nodes[no].outputs[0], self.nt.nodes["SAIDA"].inputs[0])

    def luz(self):
        """A luz direta em cada vértice, na pose de agora, sem o relevo miúdo."""
        self.mostra("DIFUSO")
        c = self.sc.cycles
        c.samples, c.max_bounces, c.diffuse_bounces = 48, 0, 0
        cor = self.me.color_attributes["luz"]
        self.me.color_attributes.active_color = cor
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT"}, use_clear=True)
        v = np.empty(len(self.me.vertices) * 4)
        self.me.color_attributes["luz"].data.foreach_get("color", v)
        return media(np.minimum(v.reshape(-1, 4)[:, :3].mean(1), 1.3), self.e, 25)

    def tira(self, nome):
        r = np.clip(((self.luz() + 0.15) / (self.repouso + 0.15)) ** 0.75, 0.62, 1.12)
        self.me.attributes["razao"].data.foreach_set("value", r)
        self.me.update()
        self.mostra("COR")
        c = self.sc.cycles
        c.samples, c.use_denoising, c.max_bounces = 64, False, 4
        tira(nome)

    def rosto(self, nome):
        im = bpy.data.images.get("R_" + nome) or bpy.data.images.load(f"{PASTA}rosto_{nome}.png")
        im.name = "R_" + nome
        self.nt.nodes["ROSTO"].image = im

    # Pose ------------------------------------------------------------------

    def poe(self, nome, q, tam=(1, 1, 1), desloca=(0, 0, 0)):
        """Giro e deslocamento em eixos do mundo, a partir do repouso."""
        b = self.osso[nome]
        r = b.bone.matrix_local.to_quaternion()
        b.rotation_quaternion = r.inverted() @ q @ r
        b.location = r.inverted() @ (Vector(desloca) * 100)
        b.scale = tam

    def braco(self, lado, alvo, ombro, mao, tam):
        """Leva o pulso até [alvo] (x positivo = para fora), com o tronco parado
        como referência. O braço curto estica quando precisa."""
        nome, m = (("Left", np.array([1, 1, 1.0])), ("Right", np.array([-1, 1, 1.0])))[lado]
        ombro = np.array(ombro)
        raiz, alvo_m = (RAIZ + ombro) * m, np.array(alvo) * m
        v = alvo_m - raiz
        d = np.linalg.norm(v)
        u = v / d
        k = max(1, d / ((BRACO + ANTEBRACO) * 0.995))
        a, b = BRACO * k, ANTEBRACO * k
        cos = np.clip((a * a + d * d - b * b) / (2 * a * d), -1, 1)

        def fora_da_linha(q):
            r = PULSO - RAIZ
            q = q - RAIZ - ((q - RAIZ) @ r) / (r @ r) * r
            return q / np.linalg.norm(q)

        # Perto do repouso vale o cotovelo do modelo.
        f = degrau(0, 0.12, np.linalg.norm(np.array(alvo) - PULSO))
        polo = (fora_da_linha(COTOVELO) * (1 - f) + np.array([1, 0, -0.6]) / math.hypot(1, 0.6) * f) * m
        polo = polo - u * (polo @ u)
        polo /= np.linalg.norm(polo)
        cot = raiz + u * a * cos + polo * a * math.sqrt(1 - cos * cos)
        q1 = Vector((COTOVELO - RAIZ) * m).rotation_difference(Vector(cot - raiz))
        q2 = Vector((PULSO - COTOVELO) * m).rotation_difference(Vector(alvo_m - cot))
        h = giro((mao[0], mao[1] * m[0], mao[2] * m[0]))
        self.poe(nome + "Arm", q1, (1, k, 1), ombro * m)
        self.poe(nome + "ForeArm", q1.inverted() @ q2, (1, k, 1))
        self.poe(nome + "Hand", q2.inverted() @ h @ q2, (tam, tam, tam))

    def pes(self, desloca):
        """Os pés não saem do lugar quando o quadril balança."""
        bpy.context.view_layer.update()
        q = self.osso["Hips"]
        segue = q.matrix @ q.bone.matrix_local.inverted()
        for sg, lado in ((1, "Left"), (-1, "Right")):
            preso = Matrix.Translation(Vector((desloca[0] * sg, desloca[1], desloca[2])) * 100)
            for n, f in (("UpLeg", 0.45), ("Leg", 0.8), ("Foot", 1)):
                b = self.osso[lado + n]
                l1, q1, _ = (segue @ b.bone.matrix_local).decompose()
                l2, q2, _ = (preso @ b.bone.matrix_local).decompose()
                b.matrix = Matrix.LocRotScale(l1.lerp(l2, f), q1.slerp(q2, f), None)
                bpy.context.view_layer.update()

    def gesto(self, nome):
        g = G[nome]
        mola, sorte = orelhas(g), random.Random(3)

        def v(k, t):
            return valor(g.get(k, NADA), t)

        for i, t in enumerate(tempos(g)):
            treme = np.array([sorte.uniform(-1, 1) for _ in range(3)])
            treme *= g.get("treme", 0) * (0.15 < t < 0.85)
            tam = float(valor(g["tam"], t))
            for lado, k in enumerate(("esq", "dir")):
                chaves = g.get(k) or g["bracos"]
                self.braco(lado, pulso(chaves, t), v("ombro", t), v("mao", t), tam)
            self.poe("Spine1", giro(v("tronco", t)))
            self.poe("Head", giro(v("cabeca", t) + treme * 250))
            o = mola[round(t * (len(mola) - 1))]
            cai = float(valor(g.get("orelha", [(0, 0)]), t))
            self.poe("LeftEar", giro((o[0] * 0.6, o[1] + cai, 0)))
            self.poe("RightEar", giro((o[0] * 0.6, o[1] - cai, 0)))
            self.poe("Hips", giro(v("giroq", t)), desloca=v("quadril", t) + treme)
            self.pes(v("pes", t))
            self.rosto([n for a, n in g["rosto"] if a <= t][-1])
            self.tira(f"quadros/{nome}_{i:02d}.png")


if __name__ == "__main__":
    os.makedirs(PASTA + "quadros", exist_ok=True)
    c = Cena()
    camera((190, 170, 190, 50), 0.5)  # a folga também está em empacota.py
    for nome in ARGS[1:] or G:
        c.gesto(nome)
