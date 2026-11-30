#!/usr/bin/env python3
# gds -> png with klayout
# usage: render_layout.py <gds> <lyp> <out.png> [x1 y1 x2 y2]
import sys
import klayout.lay as lay
import klayout.db as db

gds, lyp, out = sys.argv[1:4]

v = lay.LayoutView()
v.set_config("background-color", "#000000")
v.set_config("grid-visible", "false")
v.set_config("text-visible", "false")
v.load_layout(gds, True)
v.load_layer_props(lyp)
v.max_hier()
v.add_missing_layers()

# li1, met1-met5 and the cell outlines only
keep = {(67, 20), (68, 20), (69, 20), (70, 20), (71, 20), (72, 20), (235, 4)}
it = v.begin_layers()
while not it.at_end():
    lp = it.current().dup()
    lp.visible = (lp.source_layer, lp.source_datatype) in keep
    if (lp.source_layer, lp.source_datatype) == (67, 20):
        lp.transparent = True
    v.set_layer_properties(it, lp)
    it.next()

if len(sys.argv) == 8:
    x1, y1, x2, y2 = map(float, sys.argv[4:8])
    v.zoom_box(db.DBox(x1, y1, x2, y2))
else:
    v.zoom_fit()
v.save_image(out, 1600, 1600)
print("wrote", out)
