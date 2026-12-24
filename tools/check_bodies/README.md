# Looking for torn or badly moved bodies

1. `record.gd` writes the final bone matrices of every person in every clip to /tmp/def (needs a real renderer: xvfb-run and `--rendering-driver opengl3`; split the work with PART and OF).
2. `an.py` lists who is stretched most, in which clip. `view.py out.jpg id:clip ...` paints the worst moment with torn triangles red. `seq.py out.jpg id clip ...` draws six moments of each clip.
Before tools/whole_weights.py the worst person had 145 points, after it 72 (a padded jacket with raised arms), most under 10.
