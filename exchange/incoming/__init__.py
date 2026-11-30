bl_info = {
    "name": "FM3 3DBlock Importer",
    "author": "Dedok179",
    "version": (1, 0, 0),
    "blender": (2, 90, 0),
    "location": "File > Import > 3DBlock (.3dblock)",
    "description": "Imports 3DBlock models from .3dblock files",
    "support": 'COMMUNITY',
    "category": "Import-Export",
}

if "bpy" in locals():
    import importlib
    
import os
import bpy
import struct
from mathutils import Vector
import math
import ctypes
import bmesh

from bpy.props import (
        BoolProperty,
        IntProperty,
        FloatProperty,
        StringProperty,
        EnumProperty,
        )
from bpy_extras.io_utils import (
        ImportHelper,
        ExportHelper,
        orientation_helper,
        path_reference_mode,
        axis_conversion,
        )

class BufferedBinaryReader:
    def __init__(self, buffer):
        self.buffer = buffer
        self.buffer_offset = 0
        self.buffer_size = len(buffer)
    
    def ReadByte(self):
        val = self.buffer[self.buffer_offset:self.buffer_offset + 1][0]
        self.buffer_offset += 1
        
        return val
    
    def ReadBytes(self, count = 1):
        val = self.buffer[self.buffer_offset:self.buffer_offset + count]
        self.buffer_offset += count
        
        return val       
    
    def ReadInt16(self):
        val = struct.unpack_from('<h', self.buffer, self.buffer_offset)[0]
        self.buffer_offset += 2
        
        return val
        
    def ReadUInt16(self):
        val = struct.unpack_from('<H', self.buffer, self.buffer_offset)[0]
        self.buffer_offset += 2
        
        return val
        
    def ReadInt32(self):
        val = struct.unpack_from('<i', self.buffer, self.buffer_offset)[0]
        self.buffer_offset += 4
        
        return val
        
    def ReadUInt32(self):
        val = struct.unpack_from('<I', self.buffer, self.buffer_offset)[0]
        self.buffer_offset += 4
        
        return val
    
    def WriteByte(self, offset, val):
        self.buffer[self.buffer_offset + offset] = ctypes.c_ubyte(val).value;
        
    def WriteInt16(self, offset, val):
        self.buffer[self.buffer_offset + offset] = ctypes.c_ubyte(val).value;
        self.buffer[self.buffer_offset + offset + 1] = ctypes.c_ubyte(val >> 8).value;
        
    def WriteInt32(self, offset, val):
        self.buffer[self.buffer_offset + offset] =  ctypes.c_ubyte(val).value
        self.buffer[self.buffer_offset + offset + 1] = ctypes.c_ubyte(val >> 8).value;
        self.buffer[self.buffer_offset + offset + 2] = ctypes.c_ubyte(val >> 16).value;
        self.buffer[self.buffer_offset + offset + 3] = ctypes.c_ubyte(val >> 24).value;
    
    def Position(self):
        return self.buffer_offset
        
    def Length(self):
        return self.buffer_size
    
    def Seek(self, offset, origin):
        if origin == "Begin":
            self.buffer_offset = int(offset)
        elif origin == "Current":
            self.buffer_offset += int(offset)
        elif origin == "End":
            self.buffer_offset = self.buffer_size - int(offset)       

class Link:
    def __init__(self, x = 0, y = 0, z = 0, id = 0):
        self.x = x
        self.y = y
        self.z = z
        self.id = id
        
class BaseBlock:
    def __init__(self):
        self.block_type = 0
        self.block_flag = 0
        self.block_size = 0
        self.block_data = 0
        
class ModelBlock (BaseBlock):
    def __init__(self):
        super().__init__()
        self.model_id = 0
        self.links_count = 0
        self.unk1 = 0
        self.unk2 = 0
        self.unk3 = 0
        self.scale_factor = 0
        self.unk4 = 0
        self.link_data = []
        self.data_count = [0] * 8
        self.extra_count = 0
        self.extra_offset = 0
        self.vert_data = []
        self.norm_data = []
        self.faces_data = []
        
class TextureBlock (BaseBlock):
    def __init__(self):
        super().__init__()
        self.factor_w = 0
        self.factor_h = 0
        self.tex_w = 0
        self.tex_h = 0
        
class BasePoly:
    def __init__(self):
        self.vert_idx = [0] * 4
        self.poly_type = 0
        
class FT3Ex (BasePoly):
    def __init__(self):
        super().__init__()
        self.poly_type = 2
        self.uvs = []
        self.clut_ptr = 0
        self.tpage_ptr = 0
        
class FT4Ex (BasePoly):
    def __init__(self):
        super().__init__()
        self.poly_type = 3
        self.uvs = []
        self.clut_ptr = 0
        self.tpage_ptr = 0
        self.unk1 = 0
        self.unk2 = 0

class F3 (BasePoly):
    def __init__(self):
        super().__init__()
        self.poly_type = 4
        self.color = [128, 128, 128, 255]
        
class F4 (BasePoly):
    def __init__(self):
        super().__init__()
        self.poly_type = 5
        self.color = [128, 128, 128, 255]
        
class FT3 (BasePoly):
    def __init__(self):
        super().__init__()
        self.poly_type = 6
        self.uvs = []
        self.clut_ptr = 0
        self.tpage_ptr = 0
        
class FT4 (BasePoly):
    def __init__(self):
        super().__init__()
        self.poly_type = 7
        self.uvs = []
        self.clut_ptr = 0
        self.tpage_ptr = 0

def SetBlockData (b, r):
    b.block_type = r.ReadByte()
    b.block_flag = r.ReadByte()
    b.block_size = r.ReadInt16()
    
    if b.block_type == 0x3:
        b.model_id = r.ReadByte()
        b.links_count = r.ReadByte()
        b.unk1 = r.ReadInt16()
        b.unk2 = r.ReadInt16()
        b.unk3 = r.ReadInt16()
        b.scale_factor = r.ReadInt16()
        b.unk4 = r.ReadInt16()
        
        for _ in range(b.links_count):
            b.link_data.append(Link(r.ReadInt16(), r.ReadInt16(), r.ReadInt16(), r.ReadInt16()))
        
        b.data_count = r.ReadBytes(0x8)
        b.extra_count = r.ReadUInt16()
        b.extra_offset = r.ReadUInt16()
        
        b.vert_data = []
        for _ in range(b.data_count[0]):
            b.vert_data.append(r.ReadInt32())

        b.norm_data = []
        for _ in range(b.data_count[1]):
            b.norm_data.append(r.ReadInt32())
            
        b.faces_data = []
        for _ in range(b.data_count[4]):
            p = F3()
            SetPolyData(p, r)
            b.faces_data.append(p)

        for _ in range(b.data_count[5]):
            p = F4()
            SetPolyData(p, r)
            b.faces_data.append(p)

        for _ in range(b.data_count[6]):
            p = FT3()
            SetPolyData(p, r)
            b.faces_data.append(p)

        for _ in range(b.data_count[7]):
            p = FT4()
            SetPolyData(p, r)
            b.faces_data.append(p)

        for _ in range(b.data_count[2]):
            p = FT3Ex()
            SetPolyData(p, r)
            b.faces_data.append(p)

        for _ in range(b.data_count[3]):
            p = FT4Ex()
            SetPolyData(p, r)
            b.faces_data.append(p)
        
    elif b.block_type == 0x8:
        b.factor_w = r.ReadByte()
        b.factor_h = r.ReadByte()
        b.tex_w = r.ReadByte()
        b.tex_h = r.ReadByte()
        b.block_data = r.ReadBytes(b.block_size - 0x8)
        
    else:
        b.block_data = r.ReadBytes(b.block_size - 0x4)

def SetPolyData (p, r):
    p.vert_idx = r.ReadBytes(0x4)
    
    if p.poly_type == 0x4: #F3 - Flat colored triangle
        p.color = r.ReadBytes(0x4)
        
    elif p.poly_type == 0x5: #F4 - Flat colored quad
        p.color = r.ReadBytes(0x4)
        
    elif p.poly_type == 0x6: #FT3 - Flat textured triangle
        p.uvs.append(r.ReadBytes(2))
        p.clut_ptr = r.ReadInt16()
        p.uvs.append(r.ReadBytes(2))
        p.tpage_ptr = r.ReadInt16()
        p.uvs.append(r.ReadBytes(2))
        p.uvs.append(r.ReadBytes(2))
        
    elif p.poly_type == 0x7: #FT4 - Flat textured quad
        p.uvs.append(r.ReadBytes(2))
        p.clut_ptr = r.ReadInt16()
        p.uvs.append(r.ReadBytes(2))
        p.tpage_ptr = r.ReadInt16()
        p.uvs.append(r.ReadBytes(2))
        p.uvs.append(r.ReadBytes(2))
    
    elif p.poly_type == 0x2: #FT3Ex - Flat textured triangle with add params
        p.uvs.append(r.ReadBytes(2))
        p.clut_ptr = r.ReadInt16()
        p.uvs.append(r.ReadBytes(2))
        p.tpage_ptr = r.ReadInt16()
        p.uvs.append(r.ReadBytes(2))
        p.uvs.append(r.ReadBytes(2))
    
    elif p.poly_type == 0x3: #FT4Ex - Flat textured quad with add params
        p.uvs.append(r.ReadBytes(2))
        p.clut_ptr = r.ReadInt16()
        p.uvs.append(r.ReadBytes(2))
        p.tpage_ptr = r.ReadInt16()
        p.unk1 = r.ReadInt16()
        p.unk2 = r.ReadInt16()
        p.uvs.append(r.ReadBytes(2))
        p.uvs.append(r.ReadBytes(2))
    
def IntToVector(vert_data):
    p = ctypes.c_uint(ctypes.c_int(vert_data << 0x16).value >> 0x6).value >> 0x10
    s = (ctypes.c_int(vert_data << 0xC).value >> 0x16) << 0x10
    xy = ctypes.c_int(p | s).value
    
    x = ctypes.c_short(xy & 0xFFFF).value
    y = ctypes.c_short(xy >> 0x10).value
    z = ctypes.c_short(ctypes.c_int(vert_data << 0x2).value >> 0x16).value
    
    xf = ctypes.c_float(x << 8).value / 10000
    yf = ctypes.c_float(y << 8).value / 10000
    zf = ctypes.c_float(z << 8).value / 10000
    
    return Vector((-xf, zf, yf))
    
def IntToVectorExtra(vert_data, link):
    p = ctypes.c_uint(ctypes.c_int(vert_data << 0x16).value >> 0x6).value >> 0x10
    s = (ctypes.c_int(vert_data << 0xC).value >> 0x16) << 0x10
    xy = ctypes.c_int(p | s).value
    
    x = ctypes.c_short(xy & 0xFFFF).value
    y = ctypes.c_short(xy >> 0x10).value
    z = ctypes.c_short(ctypes.c_int(vert_data << 0x2).value >> 0x16).value
    
    xf = ctypes.c_float(x << 8).value / 10000
    yf = ctypes.c_float(y << 8).value / 10000
    zf = ctypes.c_float(z << 8).value / 10000
    
    xp =  ctypes.c_float(link.x << 8).value / 20000
    yp =  ctypes.c_float(link.y << 8).value / 20000
    zp =  ctypes.c_float(link.z << 8).value / 20000
    
    return Vector((-(xf - xp), zf - zp, yf - yp))

def ResetPolySelection(bm):
    for face in bm.faces:
        face.select = False
    for edge in bm.edges:
        edge.select = False
    for vertex in bm.verts:
        vertex.select = False
    
def SetMaterialIndex(bm, index):
    for face in bm.faces:
        if face.select:
            face.material_index = index
            
def SelectPolygonRange(bm, start, end):
    for face in bm.faces[start:end]:
        face.select = True

def TextureParser(buffer, ex_pals, timdata, w, h, clut, flag):
    name = f"TEX_{clut:X}"
    
    if w == 255:
        w = 256
    if h == 255:
        h = 256
        
    if flag == 0x20:
        w = 256
        h = 248
    
    if name in bpy.data.images:
        image = bpy.data.images[name]
    else:
        image = bpy.data.images.new(name, w, h, alpha=True)
        image.file_format = 'PNG'
        image.alpha_mode = 'STRAIGHT'
        image.filepath = f"{name}.png"
        
        r = BufferedBinaryReader(buffer)
        r_ex = BufferedBinaryReader(ex_pals.block_data)
        
        if flag != 0x20: #Internal FM3 texture
            palette = []
            pixels = []
            
            if (ex_pals.block_size == 0x8): #Internal pal                
                palette = GetInternalPalette(r, clut, w, h)
            else: #External pal
                palette = GetExternalPalette(r_ex, 0x4);
            
            for _ in range(h):
                for _ in range(int(w / 4)):
                    b = r.ReadUInt16();
                    
                    p1 = (b & 0xF);
                    p2 = (b & 0xF0) >> 4;
                    p3 = (b & 0xF00) >> 8;
                    p4 = (b & 0xF000) >> 12;
                    
                    pixels.extend(palette[p1])
                    pixels.extend(palette[p2])
                    pixels.extend(palette[p3])
                    pixels.extend(palette[p4])                       
            
            image.pixels = pixels_flip_y(pixels, w, h)
            
        else: #External TIM texture
            r_tim = BufferedBinaryReader(timdata)           
            palette = []
            pixels = []
            
            clutRectOfs = 0
            clutColorsOfs = 0
            imgRectOfs = 0
            imgIndicesOfs = 0
            imgIndices2Ofs = 0

            clutWidth = 0
            clutHeight = 0
            imageWidth = 0
            imageHeight = 0
            
            if r_tim.ReadInt32() == 0x10:
                flag = r_tim.ReadUInt32()
                hasPalette = (flag & 0x8) != 0
                
                if hasPalette:                  
                    clutRectOfs = r_tim.Position() + 0x4
                    clutColorsOfs = r_tim.Position() + 0xC

                    r_tim.Seek(r_tim.ReadInt32() - 0x4, "Current")                   
                else:                   
                    clutRectOfs = 0
                    clutColorsOfs = 0;                      
                
                imgRectOfs = r_tim.Position() + 0x04
                imgIndicesOfs = r_tim.Position() + 0x0C
                imgIndices2Ofs = (r_tim.Position() - 0x0C + r_tim.ReadInt32() + 0x0B) & -4
                
                if clutRectOfs != 0:
                    if (flag & 0x20) == 0:
                        r_tim.Seek(clutRectOfs + 0x04, "Begin")

                        clutWidth = r_tim.ReadInt16()
                        clutHeight = r_tim.ReadInt16()
                    else:
                        clutWidth = 16
                        
                        if 16 < r_tim.ReadInt16():
                            clutWidth = 256;
                    
                    r_tim.Seek(clutColorsOfs, "Begin");
                    
                    for i in range(clutHeight * clutWidth):
                        color16 = r_tim.ReadUInt16()
        
                        r0 = (color16 & 0x1F)
                        g0 = (color16 & 0x3E0) >> 5
                        b0 = (color16 & 0x7C00) >> 10
                
                        r8 = ctypes.c_ubyte(r0 << 3).value
                        g8 = ctypes.c_ubyte(g0 << 3).value
                        b8 = ctypes.c_ubyte(b0 << 3).value
                        a = 255
                        
                        if i == 0:
                            if color16 >> 15 == 0:
                                if r8 == 0 and g8 == 0 and b8 == 0:
                                    a = 0                              
                                else:
                                    a = 255
                            else:
                                if r8 == 0 and g8 == 0 and b8 == 0:
                                    a = 127
                                else:
                                    a = 127
                                    
                        palette.append([r8 / 255, g8 / 255, b8 / 255, a / 255])
                    
                    r_tim.Seek(imgRectOfs + 0x04, "Begin")
                    
                    imageWidth = r_tim.ReadInt16()
                    imageHeight = r_tim.ReadInt16()
                    
                    for _ in range(imageHeight):
                        for _ in range(imageWidth):
                            b = r_tim.ReadUInt16();
                            
                            p1 = (b & 0xF);
                            p2 = (b & 0xF0) >> 4;
                            p3 = (b & 0xF00) >> 8;
                            p4 = (b & 0xF000) >> 12;
                            
                            pixels.extend(palette[p1])
                            pixels.extend(palette[p2])
                            pixels.extend(palette[p3])
                            pixels.extend(palette[p4])

                    image.pixels = pixels_flip_y(pixels, w, h)
                    
    return image
     
def GetInternalPalette(r, clut, w, h):
    clut_x = ((clut >> 0) & 0x3F) * 16
    clut_y = ((clut >> 6) & 0x1FF)
    x_coef = int(clut_x / 64)
    x_pos = (clut_x - (x_coef * 64)) * 2
    y_pos = int(clut_y / 4)
    pal_ofs = (int(w / 2) * y_pos) + x_pos
    
    pal = []
    
    r.Seek(pal_ofs, "Begin");
    
    for i in range(16):
        color16 = r.ReadUInt16()
        
        r0 = (color16 & 0x1F)
        g0 = (color16 & 0x3E0) >> 5
        b0 = (color16 & 0x7C00) >> 10

        r8 = ctypes.c_ubyte(r0 << 3).value
        g8 = ctypes.c_ubyte(g0 << 3).value
        b8 = ctypes.c_ubyte(b0 << 3).value
        a = 255
        
        if i == 0:
            if color16 >> 15 == 0:
                if r8 == 0 and g8 == 0 and b8 == 0:
                    a = 0
                elif r8 == 248 and g8 == 152 and b8 == 56:
                    a = 0
                else:
                    a = 255
            else:
                if r8 == 0 and g8 == 0 and b8 == 0:
                    a = 127
                else:
                    a = 127
                    
        pal.append([r8 / 255, g8 / 255, b8 / 255, a / 255])
        
    r.Seek(0, "Begin");
    
    return pal

def GetExternalPalette(r, offset):
    pal = []
    
    r.Seek(offset, "Begin");
    
    for i in range(16):
        color16 = r.ReadUInt16()
        
        r0 = (color16 & 0x1F)
        g0 = (color16 & 0x3E0) >> 5
        b0 = (color16 & 0x7C00) >> 10

        r8 = ctypes.c_ubyte(r0 << 3).value
        g8 = ctypes.c_ubyte(g0 << 3).value
        b8 = ctypes.c_ubyte(b0 << 3).value
        a = 255
        
        if i == 0:
            if color16 >> 15 == 0:
                if r8 == 0 and g8 == 0 and b8 == 0:
                    a = 0
                else:
                    a = 255
            else:
                if r8 == 0 and g8 == 0 and b8 == 0:
                    a = 127
                else:
                    a = 127
                    
        pal.append([r8 / 255, g8 / 255, b8 / 255, a / 255])
        
    r.Seek(0, "Begin");
    
    return pal    
    
def CreateTexMat(image, clut):
    mname = f"TEX_{clut:X}"
    
    if mname in bpy.data.materials:
        material = bpy.data.materials[mname]
    else:
        material = bpy.data.materials.new(name = mname)
        material.use_nodes = True
        material.blend_method = 'CLIP'
        
        nodes = material.node_tree.nodes
        links = material.node_tree.links
        nodes.clear()
        
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        output = nodes.new("ShaderNodeOutputMaterial")
        tex_image = nodes.new("ShaderNodeTexImage")
        
        tex_image.image = image
        tex_image.interpolation = 'Closest'
        
        links.new(tex_image.outputs["Alpha"], bsdf.inputs["Alpha"])
        links.new(tex_image.outputs["Color"], bsdf.inputs["Base Color"])
        links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])
    
    return material
    
def CreateColorMat(color, key):
    mname = f"COLOR_{key:X}"
    
    if mname in bpy.data.materials:
        material = material = bpy.data.materials[mname]
    else:
        material = bpy.data.materials.new(name = mname)
        material.use_nodes = True
        
        nodes = material.node_tree.nodes
        links = material.node_tree.links
        nodes.clear()
        
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        output = nodes.new("ShaderNodeOutputMaterial")
        
        bsdf.inputs["Base Color"].default_value = (srgb_to_rgb(color[0] / 255), srgb_to_rgb(color[1] / 255), srgb_to_rgb(color[2] / 255), 1)
        
        links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])
        
    return material

def srgb_to_rgb(color):
    if color <= 0.04045:
        rgb = color / 12.92
    else:
        rgb = math.pow((color + 0.055) / 1.055, 2.4)
    
    return rgb
    
def pixels_flip_y(pixels, w, h):   
    flip_pixels = [0] * len(pixels)
    
    for y in range(h):
        mirror_y = h - 1 - y        
        for x in range(w):
            src_idx = (y * w + x) * 4
            dst_idx = (mirror_y * w + x) * 4            
            
            flip_pixels[dst_idx] = pixels[src_idx]
            flip_pixels[dst_idx + 1] = pixels[src_idx + 1]
            flip_pixels[dst_idx + 2] = pixels[src_idx + 2]
            flip_pixels[dst_idx + 3] = pixels[src_idx + 3]
            
    return flip_pixels
    
class ImportFm3Model(bpy.types.Operator, ImportHelper):
    bl_idname = "import_mesh.fm3"
    bl_label = 'Import 3DBlock'
    bl_description = "Import model data from FM3 3DBlock"
    bl_options = {'PRESET'}

    filename_ext = ".3dblock"
    filter_glob: StringProperty(default="*.3dblock", options={'HIDDEN'},)   
    
    path_mode: path_reference_mode
    check_extension = True
    
    def execute(self, context):
        with open(self.filepath, 'rb') as f:
            filedata = f.read()
            
        with open(f"{os.path.dirname(os.path.realpath(__file__))}\items.tim", 'rb') as f:
            timdata = f.read()
                        
        tF = 10000
        pF = 20000
        content = []
        models_id = []
        texture_id = 0       
        links_converted = [Link() for _ in range(0x40)]
        links_original = [Link() for _ in range(0x40)]
        
        r = BufferedBinaryReader(filedata)
        scratch_data = BufferedBinaryReader(bytearray(0x400))
        
        b_pos = 0
        b_type = 0
        b_flag = 0
        b_size = 0
        b_idx = 0
        
        while b_flag != 0x80:
            b_pos = r.Position()
            b_type = r.ReadByte()
            b_flag = r.ReadByte()
            b_size = r.ReadInt16()
            
            self.report({'INFO'}, f"Type: {hex(b_type)}, Flag: {hex(b_flag)}, Size: {hex(b_size)}, InFileOfs: {hex(b_pos)}")
            
            if(b_type == 0x2):
                r.Seek(b_pos + 0x4, "Begin");
                hc = r.ReadBytes(0x2)
                r.ReadBytes(0xA)
                
                if hc[1] != 0:
                    for i in range(hc[1]):
                        x = r.ReadInt16()
                        y = r.ReadInt16()
                        z = r.ReadInt16()
                        id = r.ReadInt16()
                        
                        model_id = hc[0]
                        
                        if model_id > 0x40:
                            model_id -= 0x80
                            
                        links_converted[id].x = (ctypes.c_float(x << 8).value / pF) + links_converted[model_id].x
                        links_converted[id].y = (ctypes.c_float(y << 8).value / pF) + links_converted[model_id].y
                        links_converted[id].z = (ctypes.c_float(z << 8).value / pF) + links_converted[model_id].z
                        links_converted[id].id = id

                        links_original[id].x = x
                        links_original[id].y = y
                        links_original[id].z = z
                        links_original[id].id = id
                        
                r.Seek(b_pos, "Begin")
                root_base = BaseBlock()
                SetBlockData(root_base, r)
                content.append(root_base)
                
            elif(b_type == 0x3):
                r.Seek(b_pos, "Begin")
                models_id.append(b_idx)
                bl_model = ModelBlock()
                SetBlockData(bl_model, r)
                content.append(bl_model)
                
                for i in range(bl_model.links_count):
                    model_id = bl_model.model_id
                    
                    if model_id > 0x40:
                        model_id -= 0x80

                    link = bl_model.link_data[i]
                    links_converted[link.id].id = link.id
                    links_converted[link.id].x = (ctypes.c_float(link.x << 8).value / pF) + links_converted[model_id].x
                    links_converted[link.id].y = (ctypes.c_float(link.y << 8).value / pF) + links_converted[model_id].y
                    links_converted[link.id].z = (ctypes.c_float(link.z << 8).value / pF) + links_converted[model_id].z

                    links_original[link.id].x = link.x
                    links_original[link.id].y = link.y
                    links_original[link.id].z = link.z
                    links_original[link.id].id = link.id
                
            elif(b_type == 0x8):
                r.Seek(b_pos, "Begin")
                texture_id = b_idx
                bl_texture = TextureBlock()
                SetBlockData(bl_texture, r)
                content.append(bl_texture)
                
            else:
                r.Seek(b_pos, "Begin")
                bl_base = BaseBlock()
                SetBlockData(bl_base, r)
                content.append(bl_base)
            
            b_idx += 1;
            r.Seek(b_pos + b_size, "Begin");
        
        for i in range(len(models_id)):
            model = content[models_id[i]]
            
            m_id = model.model_id;

            if (m_id > 0x40):
                m_id -= 0x80
            
            ex_pals = content[0]
            texture = TextureBlock
            
            w = 0
            h = 0
            
            if texture_id != 0 | model.block_flag != 0x20:
                texture = content[texture_id]
                w = texture.tex_w
                h = texture.tex_h
                
                if (w == 0):
                    w = 255
                    
            else:
                texture.block_data = timdata
                texture.factor_w = 0
                texture.factor_h = 0
                w = 255
                h = 248
            
            mat_dict = {}
            faces_dict = {}
            uvs_dict = {}
            keys = []
            
            verts = []
            scratch_data.Seek(model.extra_count * 0x4, "Begin");
            
            for v in range(model.data_count[0]):
                scratch_data.WriteInt32(v * 0x4, model.vert_data[v])
                
            scratch_data.Seek(0, "Begin");
            
            if model.extra_count != 0:
                lnk = links_original[m_id]
                
                for _ in range(model.extra_count):
                    verts.append(IntToVectorExtra(scratch_data.ReadInt32(), lnk))
                    
            for _ in range(model.data_count[0]):
                    verts.append(IntToVector(scratch_data.ReadInt32()))
            
            faces = []
            for i in range(len(model.faces_data)):
                p = model.faces_data[i]
                
                if model.block_flag == 0x20:
                    if hasattr(p, 'clut_ptr'):
                        p.clut_ptr = 0x54494D
                
                if p.poly_type == 0x4:
                    
                    p4_key = ctypes.c_uint(ctypes.c_int(0xff).value | ctypes.c_int(p.color[2] << 8).value | ctypes.c_int(p.color[1] << 16).value | ctypes.c_int(p.color[0] << 24).value).value
                    
                    if(p4_key not in keys):
                        keys.append(p4_key)
                        faces_dict[p4_key] = []
                        mat_dict[p4_key] = CreateColorMat(p.color, p4_key)
                        uvs_dict[p4_key] = []
                        
                    faces_dict[p4_key].append([p.vert_idx[2], p.vert_idx[1], p.vert_idx[0]])                  
                
                elif p.poly_type == 0x5:
                    
                    p5_key = ctypes.c_uint(ctypes.c_int(0xff).value | ctypes.c_int(p.color[2] << 8).value | ctypes.c_int(p.color[1] << 16).value | ctypes.c_int(p.color[0] << 24).value).value
                    
                    if(p5_key not in keys):      
                        keys.append(p5_key)
                        faces_dict[p5_key] = []
                        mat_dict[p5_key] = CreateColorMat(p.color, p5_key)
                        uvs_dict[p5_key] = []
                        
                    faces_dict[p5_key].append([p.vert_idx[3], p.vert_idx[1], p.vert_idx[0], p.vert_idx[2]])                   
                    
                elif p.poly_type == 0x6:
                    
                    if(p.clut_ptr not in keys):
                        keys.append(p.clut_ptr)
                        faces_dict[p.clut_ptr] = []
                        img = TextureParser(texture.block_data, ex_pals, timdata, w, h, p.clut_ptr, model.block_flag)
                        mat_dict[p.clut_ptr] = CreateTexMat(img, p.clut_ptr)
                        uvs_dict[p.clut_ptr] = []                      
                        
                    faces_dict[p.clut_ptr].append([p.vert_idx[2], p.vert_idx[1], p.vert_idx[0]])
                    uvs_dict[p.clut_ptr].append(p.uvs)
                    
                elif p.poly_type == 0x7:
                    
                    if(p.clut_ptr not in keys):
                        keys.append(p.clut_ptr)
                        faces_dict[p.clut_ptr] = []
                        img = TextureParser(texture.block_data, ex_pals, timdata, w, h, p.clut_ptr, model.block_flag)
                        mat_dict[p.clut_ptr] = CreateTexMat(img, p.clut_ptr)
                        uvs_dict[p.clut_ptr] = []
                        
                    faces_dict[p.clut_ptr].append([p.vert_idx[3], p.vert_idx[1], p.vert_idx[0], p.vert_idx[2]])
                    uvs_dict[p.clut_ptr].append(p.uvs)
                    
                elif p.poly_type == 0x2:
                    
                    if(p.clut_ptr not in keys):
                        keys.append(p.clut_ptr)
                        faces_dict[p.clut_ptr] = []
                        img = TextureParser(texture.block_data, ex_pals, timdata, w, h, p.clut_ptr, model.block_flag)
                        mat_dict[p.clut_ptr] = CreateTexMat(img, p.clut_ptr)  
                        uvs_dict[p.clut_ptr] = []                        
                        
                    faces_dict[p.clut_ptr].append([p.vert_idx[2], p.vert_idx[1], p.vert_idx[0]])
                    uvs_dict[p.clut_ptr].append(p.uvs)
                
                elif p.poly_type == 0x3:
                    
                    if(p.clut_ptr not in keys):
                        keys.append(p.clut_ptr)
                        faces_dict[p.clut_ptr] = []
                        img = TextureParser(texture.block_data, ex_pals, timdata, w, h, p.clut_ptr, model.block_flag)
                        mat_dict[p.clut_ptr] = CreateTexMat(img, p.clut_ptr)      
                        uvs_dict[p.clut_ptr] = []
                        
                    faces_dict[p.clut_ptr].append([p.vert_idx[3], p.vert_idx[1], p.vert_idx[0], p.vert_idx[2]])
                    uvs_dict[p.clut_ptr].append(p.uvs)
                            
            poly_ranges = []
            poly_counter = 0
            
            for i in range(len(keys)):
                faces.extend(faces_dict[keys[i]])
                poly_ranges.append([poly_counter, poly_counter + len(faces_dict[keys[i]])])
                poly_counter += len(faces_dict[keys[i]])               
            
            mesh = bpy.data.meshes.new(f"MODEL_{m_id:02X}")
            obj = bpy.data.objects.new(f"MODEL_{m_id:02X}", mesh)
            obj.location = (-links_converted[m_id].x,links_converted[m_id].z,links_converted[m_id].y)
            bpy.context.collection.objects.link(obj)
            mesh.from_pydata(verts, [], faces)
            mesh.update(calc_edges=True)
            
            mesh.uv_layers.new(name = "FM3 UV")
            
            for i in range(len(keys)):
                obj.data.materials.append(mat_dict[keys[i]])
                
            for i in range(len(poly_ranges)):
                bm = bmesh.new()
                bm.from_mesh(mesh)
                
                ResetPolySelection(bm)                   
                SelectPolygonRange(bm, poly_ranges[i][0], poly_ranges[i][1])
                SetMaterialIndex(bm, i)                              
                ResetPolySelection(bm)
                
                bm.to_mesh(mesh)
                bm.free()            
                            
            for i in range(len(keys)):
                if len(uvs_dict[keys[i]]) != 0:
                    idx = 0
                    
                    for face in obj.data.polygons[poly_ranges[i][0]:poly_ranges[i][1]]:
                        flen = len(face.vertices)
                        
                        if flen == 3:
                            obj.data.uv_layers.active.data[face.loop_indices[0]].uv.x = (uvs_dict[keys[i]][idx][2][0] - texture.factor_w) / w
                            obj.data.uv_layers.active.data[face.loop_indices[0]].uv.y = 1 - (uvs_dict[keys[i]][idx][2][1] - texture.factor_h) / h
                            
                            obj.data.uv_layers.active.data[face.loop_indices[1]].uv.x = (uvs_dict[keys[i]][idx][1][0] - texture.factor_w) / w
                            obj.data.uv_layers.active.data[face.loop_indices[1]].uv.y = 1 - (uvs_dict[keys[i]][idx][1][1] - texture.factor_h) / h
                            
                            obj.data.uv_layers.active.data[face.loop_indices[2]].uv.x = (uvs_dict[keys[i]][idx][0][0] - texture.factor_w) / w
                            obj.data.uv_layers.active.data[face.loop_indices[2]].uv.y = 1 - (uvs_dict[keys[i]][idx][0][1] - texture.factor_h) / h

                        elif flen == 4:
                            obj.data.uv_layers.active.data[face.loop_indices[0]].uv.x = (uvs_dict[keys[i]][idx][3][0] - texture.factor_w) / w
                            obj.data.uv_layers.active.data[face.loop_indices[0]].uv.y = 1 - (uvs_dict[keys[i]][idx][3][1] - texture.factor_h) / h
                            
                            obj.data.uv_layers.active.data[face.loop_indices[3]].uv.x = (uvs_dict[keys[i]][idx][2][0] - texture.factor_w) / w
                            obj.data.uv_layers.active.data[face.loop_indices[3]].uv.y = 1 - (uvs_dict[keys[i]][idx][2][1] - texture.factor_h) / h
                            
                            obj.data.uv_layers.active.data[face.loop_indices[1]].uv.x = (uvs_dict[keys[i]][idx][1][0] - texture.factor_w) / w
                            obj.data.uv_layers.active.data[face.loop_indices[1]].uv.y = 1 - (uvs_dict[keys[i]][idx][1][1] - texture.factor_h) / h
                            
                            obj.data.uv_layers.active.data[face.loop_indices[2]].uv.x = (uvs_dict[keys[i]][idx][0][0] - texture.factor_w) / w
                            obj.data.uv_layers.active.data[face.loop_indices[2]].uv.y = 1 - (uvs_dict[keys[i]][idx][0][1] - texture.factor_h) / h
                        
                        idx += 1
                
        return {'FINISHED'}
    
    def draw(self, context):
        pass

def menu_func_import(self, context):
    self.layout.operator(ImportFm3Model.bl_idname, text="FM3 3DBlock (.3dblock)")

classes = (ImportFm3Model,)
   
def register():
    for c in classes:
        bpy.utils.register_class(c)
        
    bpy.types.TOPBAR_MT_file_import.append(menu_func_import)

def unregister():
    for c in classes:
        bpy.utils.unregister_class(c)
    
    bpy.types.TOPBAR_MT_file_import.remove(menu_func_import)
    
if __name__ == "__main__":
    register()