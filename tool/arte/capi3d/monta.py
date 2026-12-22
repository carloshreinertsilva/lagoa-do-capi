"""Blender: prepara o modelo alinhado e grava PASTA/capi_base.blend.

    blender -b --factory-startup --python-use-system-env -P monta.py -- PASTA MODELO.fbx

A pintura é projetada na malha a partir da câmera. Cada quadro mostra essa cor
multiplicada por luz-da-pose / luz-do-repouso: parado, o 3D é a pintura.
"""
import bmesh
from mathutils.bvhtree import BVHTree

from comum import *  # noqa: F403

P = "mixamorig:"
CORPO, MAO = np.array([0.604, 0.262, 0.089]), np.array([0.150, 0.062, 0.045])  # lineares


def tira_soltos(me):
    """467 lascas soltas de pelo faziam riscos pretos."""
    bm = bmesh.new()
    bm.from_mesh(me)
    vistos, fora = set(), []
    for v in bm.verts:
        if v in vistos:
            continue
        vistos.add(v)
        ilha, pilha = [v], [v]
        while pilha:
            q = pilha.pop()
            for e in q.link_edges:
                o = e.other_vert(q)
                if o not in vistos:
                    vistos.add(o)
                    pilha.append(o)
                    ilha.append(o)
        if len(ilha) < 100:
            fora += ilha
    bmesh.ops.delete(bm, geom=fora, context="VERTS")
    bm.to_mesh(me)
    bm.free()
    if "custom_normal" in me.attributes:
        me.attributes.remove(me.attributes["custom_normal"])
    me.shade_smooth()
    me.update()


def refaz_pesos(arm, malha):
    """Braços sem puxar o rosto nem o tronco, dedos juntos, orelhas com osso."""
    me, v = malha.data, le_mundo(malha)
    n = len(v)
    nomes = [g.name.split(":")[-1] for g in malha.vertex_groups]
    pesos = {}
    for vert in me.vertices:
        for g in vert.groups:
            k = nomes[g.group]
            if "Hand" in k:
                k = k.split("Hand")[0] + "Hand"
            if "Toe" in k:
                k = k.split("Toe")[0] + "Foot"
            pesos.setdefault(k, np.zeros(n))[vert.index] += g.weight

    def passa(de, para, f):
        d = pesos[de] * f
        pesos[de] = pesos[de] - d
        pesos[para] = pesos.get(para, 0) + d

    for lado, sg in (("Left", 1), ("Right", -1)):
        # O peso do ombro vai para o braço perto do eixo dele; o resto, tronco.
        raiz, ponta = np.array([sg * 0.225, 0.07, 0.405]), np.array([sg * 0.375, 0.05, 0.25])
        e = (ponta - raiz) / np.linalg.norm(ponta - raiz)
        t = (v - raiz) @ e
        dist = np.linalg.norm(v - raiz - t[:, None] * e, axis=1)
        f = degrau(-0.005, 0.085, t) * (1 - degrau(0.085, 0.13, dist)) * (1 - degrau(0.43, 0.475, v[:, 2]))
        passa(lado + "Shoulder", lado + "Arm", f)
        passa(lado + "Shoulder", "Spine2", 1)
        del pesos[lado + "Shoulder"]
        # Corte na axila: por dentro da linha é tronco.
        corte = np.interp(v[:, 2], [0.20, 0.27, 0.34, 0.40, 0.46], [0.325, 0.312, 0.285, 0.262, 0.245])
        dentro = 1 - degrau(corte - 0.022, corte + 0.03, v[:, 0] * sg)
        for k in ("Arm", "ForeArm", "Hand"):
            baixo = v[:, 2] < 0.36
            total = pesos[lado + k].copy()
            passa(lado + k, "Spine1", dentro * baixo)
            pesos["Spine2"] += total * dentro * ~baixo
            pesos[lado + k] -= total * dentro * ~baixo
    # Acima do vinco do pescoço, só a cabeça.
    alto = degrau(0.435, 0.485, v[:, 2])
    for lado in ("Left", "Right"):
        for k in ("Arm", "ForeArm", "Hand"):
            passa(lado + k, "Head", alto * (abs(v[:, 0]) < 0.34))
    for k in ("Spine2", "Neck", "Spine1", "Spine"):
        passa(k, "Head", alto)
    for lado, sg in (("Left", 1), ("Right", -1)):
        c, base = np.array([sg * 0.232, 0.03, 0.925]), np.array([sg * 0.185, 0.05, 0.865])
        t = (v - base) @ (c - base) / np.linalg.norm(c - base)
        passa("Head", lado + "Ear", degrau(0, 0.05, t) * (v[:, 0] * sg > 0.12) * (np.linalg.norm(v - c, axis=1) < 0.105))

    chaves = list(pesos)
    x = media(np.stack([pesos[k] for k in chaves], 1), arestas(me), 4)
    x /= x.sum(1, keepdims=True)
    malha.vertex_groups.clear()
    bpy.context.view_layer.objects.active = arm
    for o in bpy.data.objects:
        o.select_set(o == arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for lado, sg in (("Left", 1), ("Right", -1)):
        b = eb[P + lado + "Arm"]
        b.use_connect = False
        b.head = Vector((sg * 0.235, 0.07, 0.40)) * 100
        for f in b.children:
            f.use_connect = False
        o = eb.new(P + lado + "Ear")
        o.head, o.tail = Vector((sg * 0.19, 0.045, 0.87)) * 100, Vector((sg * 0.235, 0.03, 0.93)) * 100
        o.parent = eb[P + "Head"]
    bpy.ops.object.mode_set(mode="OBJECT")
    for j, k in enumerate(chaves):
        vg = malha.vertex_groups.new(name=P + k)
        for i in np.nonzero(x[:, j] > 0.004)[0]:
            vg.add([int(i)], float(x[i, j]), "REPLACE")


def arvore(me, v):
    return BVHTree.FromPolygons([Vector(a) for a in v], [tuple(q.vertices) for q in me.polygons])


def alisa_boca(me, v, cx=308, cy=348, rx=84, ry=46):
    """A abertura e os dentes viram superfície contínua: a boca é só pintura e
    as outras bocas não herdam o relevo do sorriso."""
    p = projeta(v)
    q = np.hypot((p[:, 0] - cx) / rx, (p[:, 1] - cy) / ry)
    cabeca = (v[:, 1] < -0.08) & (v[:, 2] > 0.40)
    bv, olho, anel = arvore(me, v), Vector(OLHO), []
    for i in np.nonzero(cabeca & (q > 1) & (q < 1.35))[0]:
        h = bv.ray_cast(olho, (Vector(v[i]) - olho).normalized())
        if h[0] is not None and (h[0] - Vector(v[i])).length < 0.004:
            anel.append(i)

    def base(p):
        x, y = ((p - [cx, cy]) / 80).T
        return np.stack([np.ones(len(p)), x, y, x**2, y**2, x * y, x**2 * y, y**3], 1)

    co = np.linalg.lstsq(base(p[anel]), v[anel, 1], rcond=None)[0]
    f = (1 - degrau(0.85, 1.12, q)) * (cabeca & (q < 1.12))
    y = v[:, 1] * (1 - f) + base(p) @ co * f
    k = (y - OLHO[1]) / (v[:, 1] - OLHO[1])
    return np.stack([v[:, 0] * k, y, OLHO[2] + (v[:, 2] - OLHO[2]) * k], 1)


def quanto_da_pintura(me, v, normal):
    """1 onde a pintura vê o modelo, 0 no que ficou escondido."""
    d = OLHO - v
    d /= np.linalg.norm(d, axis=1)[:, None]
    frente = (normal * d).sum(1)
    bv, visto = arvore(me, v), np.zeros(len(v))
    for i in np.nonzero(frente > 0)[0]:
        o = Vector(v[i] + normal[i] * 0.004 + d[i] * 0.004)
        visto[i] = bv.ray_cast(o, Vector(d[i]))[0] is None
    m = degrau(0.12, 0.37, frente) * visto
    # Tufo de pelo escondido no meio do visível também usa a pintura.
    m = np.maximum(m, degrau(0.38, 0.62, media(m, arestas(me), 7)))
    # Olhos e boca sempre, para as expressões valerem inteiras.
    p, rosto = projeta(v), degrau(0.02, -0.06, v[:, 1]) * (v[:, 2] > 0.42)
    for cx, cy, rx, ry in ((172, 152, 62, 66), (442, 152, 62, 66), (308, 320, 112, 88)):
        m = np.maximum(m, rosto * degrau(1.0, 0.8, np.hypot((p[:, 0] - cx) / rx, (p[:, 1] - cy) / ry)))
    return m


def amostra(im, uv):
    w, h = im.size
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    x = np.clip((uv[:, 0] * w).astype(int), 0, w - 1)
    y = np.clip((uv[:, 1] * h).astype(int), 0, h - 1)
    c = px.reshape(h, w, 4)[y, x, :3].astype(float)
    return np.where(c < 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def tinta_escondida(malha, mask, uv_pintura, textura, pintura):
    """Cor das partes que a pintura não mostra: continua a da vizinhança; da
    textura do modelo fica só o desenho do pelo. Devolve a cor e o brilho médio
    da textura."""
    me = malha.data
    uv, vi = np.empty(len(me.loops) * 2), np.empty(len(me.loops), int)
    me.uv_layers["UV"].data.foreach_get("uv", uv)
    me.loops.foreach_get("vertex_index", vi)
    uvv = np.zeros((len(mask), 2))
    uvv[vi] = uv.reshape(-1, 2)
    e, certo, vista = arestas(me), mask > 0.95, amostra(pintura, uv_pintura)
    cor = media(np.where(certo[:, None], vista, vista[certo].mean(0)), e, 500, certo)
    solto = ~certo[:, None]
    f = degrau_reto(0.06, 0.14, cor.mean(1))[:, None] * 0.8 * solto
    cor = cor * (1 - f) + CORPO * f
    maos = {g.index for g in malha.vertex_groups if g.name.endswith("Hand")}
    f = np.array([sum(g.weight for g in a.groups if g.group in maos) for a in me.vertices])
    f = degrau(0.35, 0.75, f)[:, None] * solto
    cor = cor * (1 - f) + MAO * f
    return cor, np.maximum(media(amostra(textura, uvv), e, 12).mean(1), 0.01)


def degrau_reto(a, b, x):
    return np.clip((x - a) / (b - a), 0, 1)


def atributo(me, nome, tipo, valor):
    a = me.attributes.new(nome, tipo, "POINT")
    a.data.foreach_set("value" if tipo == "FLOAT" else "vector", valor.ravel())


def material(malha, textura, pintura):
    nt = malha.data.materials[0].node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)

    def no(tipo, *liga, **conf):
        n = nt.nodes.new("ShaderNode" + tipo)
        for k, x in conf.items():
            setattr(n, k, x)
        for i, x in liga:
            if isinstance(x, (int, float, tuple)):
                n.inputs[i].default_value = x
            else:
                nt.links.new(x, n.inputs[i])
        return n

    def attr(nome, saida):
        return no("Attribute", attribute_name=nome).outputs[saida]

    difuso = no("BsdfDiffuse", (0, (1, 1, 1, 1)), name="DIFUSO")
    no("OutputMaterial", (0, difuso.outputs[0]), name="SAIDA")
    tex = no("TexImage", (0, no("UVMap", uv_map="UV").outputs[0]), image=textura)
    pin = no("TexImage", (0, attr("proj", "Vector")), name="ROSTO", image=pintura, extension="EXTEND")
    cor = no("SeparateColor", (0, tex.outputs[0]))
    soma = no("Math", (0, cor.outputs[0]), (1, cor.outputs[1]), operation="ADD")
    soma = no("Math", (0, soma.outputs[0]), (1, cor.outputs[2]), operation="ADD")
    brilho = no("Math", (0, soma.outputs[0]), (1, 3.0), operation="DIVIDE")
    pelo = no("Math", (0, brilho.outputs[0]), (1, attr("medio", "Fac")), operation="DIVIDE")
    pelo = no("Clamp", (0, pelo.outputs[0]), (1, 0.72), (2, 1.22))
    cinza = no("CombineColor", *[(i, pelo.outputs[0]) for i in range(3)])
    escondida = no(
        "Mix", (0, 1.0), (6, cinza.outputs[0]), (7, attr("tinta", "Vector")), data_type="RGBA", blend_type="MULTIPLY"
    )
    junta = no("Mix", (0, attr("mask", "Fac")), (6, escondida.outputs[2]), (7, pin.outputs[0]), data_type="RGBA")
    no("Emission", (0, junta.outputs[2]), (1, attr("razao", "Fac")), name="COR")


def main():
    arm, malha = importa(ARGS[1])
    me = malha.data
    poe_mundo(malha, np.load(PASTA + "verts.npy"))
    tira_soltos(me)
    normal = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("normal", normal)
    normal = normal.reshape(-1, 3) @ np.array(malha.matrix_world)[:3, :3].T
    normal /= np.linalg.norm(normal, axis=1)[:, None]
    refaz_pesos(arm, malha)
    v = alisa_boca(me, le_mundo(malha))
    poe_mundo(malha, v)
    mask, p = quanto_da_pintura(me, v, normal), projeta(v)
    # rostos.py deixa 120 px de margem em volta da pintura.
    uv = np.stack([(p[:, 0] + 120) / (PINTURA[0] + 240), 1 - (p[:, 1] + 120) / (PINTURA[1] + 240)], -1)

    nt = me.materials[0].node_tree
    textura = next(l.from_node.image for l in nt.links if l.to_socket.name == "Base Color")
    pintura = bpy.data.images.load(PASTA + "rosto_feliz.png")
    tinta, medio = tinta_escondida(malha, mask, uv, textura, pintura)
    atributo(me, "mask", "FLOAT", mask)
    atributo(me, "proj", "FLOAT2", uv)
    atributo(me, "tinta", "FLOAT_VECTOR", tinta)
    atributo(me, "medio", "FLOAT", medio)
    atributo(me, "razao", "FLOAT", np.ones(len(v)))
    me.color_attributes.new("luz", "FLOAT_COLOR", "POINT")
    material(malha, textura, pintura)

    ceu(0.55)
    sc = bpy.context.scene
    luz = bpy.data.objects.new("luz", bpy.data.lights.new("luz", "AREA"))
    sc.collection.objects.link(luz)
    luz.location, luz.data.size, luz.data.energy = (-1.3, -2.6, 2.6), 1.8, 70
    luz.rotation_euler = (Vector((0, 0, 0.5)) - luz.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.bake.target, sc.render.bake.use_pass_color = "VERTEX_COLORS", False
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=PASTA + "capi_base.blend")


main()
