"""O que os scripts do Blender dividem: importar o modelo, a câmera casada com
a pintura feliz.webp e a leitura da malha.

O passo a passo inteiro está no começo de anima.py.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1 :]
PASTA = os.path.abspath(ARGS[0]).replace("\\", "/") + "/"

# Câmera: um pixel do render em escala 1 é um pixel da pintura (616 x 720).
PINTURA = (616, 720)
EIXO = (308.0, 358.0)  # onde o eixo da câmera cai na pintura
FOCO = 2215.0  # distância focal em pixels
OLHO = np.array([0, -3, 0.5])


def degrau(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def placa():
    p = bpy.context.preferences.addons["cycles"].preferences
    p.compute_device_type = "OPTIX"
    p.get_devices()
    for d in p.devices:
        d.use = d.type == "OPTIX"


def importa(fbx):
    """O FBX traz dois mapas UV e só o segundo vale."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=fbx)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    malha = next(o for o in bpy.data.objects if o.type == "MESH")
    arm.animation_data_clear()
    uv = malha.data.uv_layers
    uv[1].active = uv[1].active_render = True
    uv.remove(uv[0])
    uv[0].name = "UV"
    placa()
    sc = bpy.context.scene
    sc.render.engine, sc.cycles.device = "CYCLES", "GPU"
    sc.view_settings.view_transform = "Standard"
    sc.render.film_transparent = True
    return arm, malha


def camera(folga=(0, 0, 0, 0), escala=1.0):
    """[folga]: pixels a mais (esquerda, cima, direita, baixo) além da pintura."""
    sc = bpy.context.scene
    w, h = PINTURA[0] + folga[0] + folga[2], PINTURA[1] + folga[1] + folga[3]
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location, cam.rotation_euler = OLHO, (math.pi / 2, 0, 0)
    d = cam.data
    d.sensor_fit, d.sensor_width, d.lens = "HORIZONTAL", 36, FOCO * 36 / w
    d.shift_x = (w / 2 - EIXO[0] - folga[0]) / w
    d.shift_y = (EIXO[1] + folga[1] - h / 2) / w
    sc.render.resolution_x, sc.render.resolution_y = round(w * escala), round(h * escala)


def projeta(v):
    """Mundo -> pixel da pintura."""
    z = v[:, 1] - OLHO[1]
    return np.stack([EIXO[0] + FOCO * v[:, 0] / z, EIXO[1] - FOCO * (v[:, 2] - OLHO[2]) / z], -1)


def le_mundo(malha):
    co = np.empty(len(malha.data.vertices) * 3)
    malha.data.vertices.foreach_get("co", co)
    m = np.array(malha.matrix_world)
    return co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


def poe_mundo(malha, v):
    m = np.linalg.inv(np.array(malha.matrix_world))
    malha.data.vertices.foreach_set("co", (v @ m[:3, :3].T + m[:3, 3]).ravel())
    malha.data.update()


def arestas(me):
    e = np.empty(len(me.edges) * 2, int)
    me.edges.foreach_get("vertices", e)
    return e.reshape(-1, 2)


def media(v, e, vezes, preso=None):
    """Espalha um valor por vértice pelos vizinhos; os de [preso] não mudam."""
    n = np.bincount(e.ravel(), minlength=len(v)) + 1
    n = n.reshape(-1, *[1] * (v.ndim - 1))
    ori = v
    for _ in range(vezes):
        s = v.copy()
        np.add.at(s, e[:, 0], v[e[:, 1]])
        np.add.at(s, e[:, 1], v[e[:, 0]])
        v = s / n
        if preso is not None:
            v = np.where(preso.reshape(-1, *[1] * (v.ndim - 1)), ori, v)
    return v


def ceu(forca):
    w = bpy.data.worlds.new("ceu")
    bpy.context.scene.world = w
    w.use_nodes = True
    fundo = w.node_tree.nodes["Background"]
    fundo.inputs[0].default_value, fundo.inputs[1].default_value = (1, 1, 1, 1), forca


def tira(nome):
    bpy.context.scene.render.filepath = PASTA + nome
    bpy.ops.render.render(write_still=True)


