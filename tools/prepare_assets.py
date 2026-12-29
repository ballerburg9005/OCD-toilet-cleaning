#!/usr/bin/env python3
"""Stage the supplied original room, and bake ceramic collision height from its glTF mesh.
No original source files are modified. No third-party model is redistributed.
"""
import argparse, json, math, shutil, struct
from pathlib import Path
import array
ROOT = Path(__file__).resolve().parents[1]
SIZE = 192
X0, X1 = -0.75, -0.055
Z0, Z1 = -1.378, -0.835

def read_accessor(doc, buffer, index):
    a=doc['accessors'][index]; bv=doc['bufferViews'][a['bufferView']]
    fmt={5121:'B',5123:'H',5125:'I',5126:'f'}[a['componentType']]
    components={'SCALAR':1,'VEC3':3}[a['type']]
    fmt='<'+fmt*components; elem=struct.calcsize(fmt)
    offset=bv.get('byteOffset',0)+a.get('byteOffset',0)
    stride=bv.get('byteStride',elem)
    if stride==elem:
        return list(struct.iter_unpack(fmt,buffer[offset:offset+a['count']*elem]))
    return [struct.unpack_from(fmt,buffer,offset+i*stride) for i in range(a['count'])]

def bake(doc, buf, dest):
    main=next(n for n in doc['nodes'] if n['name']=='uploads_files_4217571_Vonia')
    prim=next(p for p in doc['meshes'][main['mesh']]['primitives']
              if 'wckeramika_' in doc['materials'][p['material']]['name'].lower())
    verts=read_accessor(doc,buf,prim['attributes']['POSITION'])
    inds=read_accessor(doc,buf,prim['indices'])
    heights=[-9.0]*(SIZE*SIZE)
    sx=(X1-X0)/SIZE; sz=(Z1-Z0)/SIZE
    for i in range(0,len(inds),3):
        a,b,c=(verts[inds[i+j][0]] for j in range(3))
        ax,ay,az=a; bx,by,bz=b; cx,cy,cz=c
        denom=(bz-cz)*(ax-cx)+(cx-bx)*(az-cz)
        if abs(denom)<1e-12:continue
        lo_x=max(0,math.ceil((min(ax,bx,cx)-X0)/sx-.5)); hi_x=min(SIZE-1,math.floor((max(ax,bx,cx)-X0)/sx-.5))
        lo_z=max(0,math.ceil((min(az,bz,cz)-Z0)/sz-.5)); hi_z=min(SIZE-1,math.floor((max(az,bz,cz)-Z0)/sz-.5))
        for iz in range(lo_z,hi_z+1):
            z=Z0+(iz+.5)*sz
            for ix in range(lo_x,hi_x+1):
                x=X0+(ix+.5)*sx
                w=((bz-cz)*(x-cx)+(cx-bx)*(z-cz))/denom
                u=((cz-az)*(x-cx)+(ax-cx)*(z-cz))/denom
                v=1-w-u
                if min(w,u,v)>=-1e-6:
                    y=w*ay+u*by+v*cy
                    heights[iz*SIZE+ix]=max(y,heights[iz*SIZE+ix])
    # No projected ceramic means exterior, not a drain through the floor.
    heights=[h if h>-5 else -1.00 for h in heights]
    dest.write_bytes(struct.pack('<'+'f'*len(heights),*heights))
    print('Bowl heights:', min(heights), max(heights), 'meters; sample map (dark = deep):')
    for z in range(0,SIZE,8):
        print(''.join(' .:-=+*#%@'[max(0,min(9,int((heights[z*SIZE+x]+1.53)*20)))] for x in range(0,SIZE,4)))
    for x,z in [(-.4,-1.11),(-.32,-1.11),(-.25,-1.11),(-.48,-1.11),(-.4,-1.02),(-.4,-1.21)]:
        ix=int((x-X0)/sx); iz=int((z-Z0)/sz)
        print(f'  {x:.2f} {z:.2f} -> {heights[iz*SIZE+ix]:.4f}')
    return heights

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('source',type=Path,help='old/assets or original project root')
    args=parser.parse_args()
    source=args.source.resolve()
    if (source/'assets/bathroom.gltf').exists(): source=source/'assets'
    doc=json.loads((source/'bathroom.gltf').read_text())
    target=ROOT/'assets/room';target.mkdir(parents=True,exist_ok=True)
    for name in ['bathroom.gltf']+[b['uri'] for b in doc['buffers']]+[i['uri'] for i in doc['images']]:
        if '/' in name or '\\' in name or name.startswith('.'):raise ValueError('Unexpected asset URI')
        shutil.copy2(source/name,target/name)
    bake(doc,(source/doc['buffers'][0]['uri']).read_bytes(),target/'bowl_height.bin')
    # The original model is one joined mesh and the toilet cover is closed.
    # Split exactly its existing cover primitive into a named node so Godot
    # can hinge it without touching the ceramic, textures or vertex data.
    main_node=next(n for n in doc['nodes'] if n['name']=='uploads_files_4217571_Vonia')
    mesh=doc['meshes'][main_node['mesh']]
    covers=[p for p in mesh['primitives'] if 'wcdangtis' in doc['materials'][p['material']]['name'].lower()]
    if covers:
        mesh['primitives']=[p for p in mesh['primitives'] if p not in covers]
        lid_mesh=len(doc['meshes'])
        doc['meshes'].append({'name':'Original toilet cover','primitives':covers})
        lid_node=len(doc['nodes'])
        doc['nodes'].append({'name':'toilet_lid','mesh':lid_mesh})
        doc['scenes'][doc.get('scene',0)]['nodes'].append(lid_node)
        (target/'bathroom.gltf').write_text(json.dumps(doc,separators=(',',':')))
        print('Original cover primitive split for functional hinge; original glTF untouched.')
    print('Original scene and collision grid staged:',target)
if __name__=='__main__':main()
