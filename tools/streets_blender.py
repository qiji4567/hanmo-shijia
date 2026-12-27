"""Blender 4.5, run from the project root to build an editable mesh layout."""
import bpy
from pathlib import Path
from math import radians

folder = Path.home() / 'Documents' / '汉末美术工具'
folder.mkdir(exist_ok=True, parents=True)
target = folder / '汉末街巷第二版.blend'
if target.exists():
    raise FileExistsError("Move the existing file before rebuilding: " + str(target))
bpy.ops.wm.read_homefile(use_empty=True)
scene = bpy.context.scene
for asset in ['market', 'people']:
    bpy.ops.import_scene.gltf(filepath=str(Path('luoyang', asset + '.glb').resolve()))
models = {obj.name: obj for obj in scene.objects if obj.type == 'MESH'}
places = {
    'Gate':(0,20,0), 'Watch':(19,17,0), 'Arch':(-18,15,0),
    'Tree':(22,0,0), 'Cart':(11,-9,0), 'Litter':(-13,-9,0),
    'Fence':(13,-6,0), 'Brackets':(-10,-12,1), 'Lantern':(-8,-12,1.8),
    'Ridges':(0,90,0)
}
for i in range(3):
    places['Shop'+str(i)] = (10*i-10,0,0)
    places['House'+str(i)] = (10*i-10,35,0)
    places['Stall'+str(i)] = (6*i-6,-7,0)
    places['Flag'+str(i)] = (6*i-7.8,-8,0)
for name, xyz in places.items():
    if name in models:
        models[name].location = xyz
count = {}
def piece(name, offset, side=0):
    source = models[name]
    if count.get(name,0):
        part = source.copy()
        scene.collection.objects.link(part)
    else:
        part = source
    count[name] = count.get(name,0) + 1
    part.parent = group
    part.location = offset
    part.rotation_euler = (0,0,0)
    if name == 'Hand':
        part.scale.x = side
        part.rotation_euler.z = side*.37
    if name.startswith('Upper'):
        part.scale.x = .88
for i in range(5):
    group = bpy.data.objects.new('衣装 %02d' % (i+1),None)
    scene.collection.objects.link(group)
    group.empty_display_size = .17
    group.location = ((i-2)*1.55,-13,0)
    suffix = str(i)
    piece('Head'+suffix,(0,0,1.48))
    piece('Tunic'+suffix,(0,0,0))
    piece('Hem'+suffix,(0,0,0))
    for side in [-1,1]:
        x = (.177 if i in (1,4) else .203)*side
        piece('Upper'+suffix,(x,0,1.346))
        piece('Cuff'+suffix,(x,0,1.043))
        piece('Hand',(x,0,1.043),side)
        piece('Leg'+suffix,(side*.088,0,.9))
        piece('Shin'+suffix,(side*.088,0,.47))
        piece('Shoe',(side*.088,0,.045))
unplaced = set(models)-set(places)-set(count)
assert not unplaced, unplaced
textures = {'Woman':'young_asian_female','Man':'young_asian_male','Elder':'old_asian_male',
    'short04':'short04_diffuse','ponytail01':'ponytail01_diffuse','Eyes':'brown_eye',
    'eyelashes01':'eyelashes01','eyebrow001':'eyebrow001','eyebrow003':'eyebrow003'}
for mat in bpy.data.materials:
    if not mat.use_nodes: continue
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    if not bsdf: continue
    key = mat.name.split('.')[0]
    if key in textures:
        node = mat.node_tree.nodes.new('ShaderNodeTexImage')
        node.image = bpy.data.images.load(str(Path('luoyang',textures[key]+'.png').resolve()),check_existing=True)
        node.image.pack()
        mat.node_tree.links.new(node.outputs['Alpha'],bsdf.inputs['Alpha'])
    else:
        node = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    node.location = (-480,230)
    mat.node_tree.links.new(node.outputs[0],bsdf.inputs[0])
from mathutils import Euler
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        space = area.spaces.active
        space.region_3d.view_location = (0,-13,1)
        space.region_3d.view_rotation = Euler((radians(83),0,0)).to_quaternion()
        space.region_3d.view_distance = 7
        space.shading.color_type = 'VERTEX'
        space.shading.show_cavity = True
bpy.ops.object.select_all(action='DESELECT')
print('Meshes:', sum(obj.type=='MESH' for obj in scene.objects))
bpy.ops.wm.save_as_mainfile(filepath=str(target),compress=True)
