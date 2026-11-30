"""Builds the plain base legend (neutral colours) -> assets/models/legends/legend_base.glb.

    blender --background --factory-startup --python tools/blender/build_legend_base.py -- <out.glb> [--renders <dir>]
Godot uses it for any Supreme Legend whose bespoke model is not exported yet.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import legend_base as lb  # noqa: E402


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = argv[0] if argv else os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "legends", "legend_base.glb")
    renders = argv[argv.index("--renders") + 1] if "--renders" in argv else None
    col = lb.new_scene()
    P = lb.params()
    rig = lb.build_rig(P, col)
    mats = lb.make_materials()
    mb = lb.MeshBuilder("body", mats)
    lb.build_base_body(mb, P)
    mb.finish(col, rig)
    lb.build_face(P, mats, col, rig)
    lb.build_screen(P, mats, col, rig)
    lb.author_clips(rig, P)
    print("LEGEND tris:", lb.tri_count(col))
    if renders:
        lb.render_previews("legend_base", renders, col, rig, P)
    lb.export_glb(os.path.abspath(out), col)
    print("LEGEND exported:", os.path.abspath(out))


main()
