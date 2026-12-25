# Looking for torn or badly moved bodies

1. `record.gd` writes the final bone matrices of every person in every clip to /tmp/def (needs a real renderer: xvfb-run and `--rendering-driver opengl3`; split the work with PART and OF).
2. `an.py` lists who is stretched most, in which clip. `view.py out.jpg id:clip ...` paints the worst moment with torn triangles red. `seq.py out.jpg id clip ...` draws six moments of each clip.
3. `look.gd` takes real pictures: SPEC=female:w_bella:idle:0,... (model, face, action or walk/run, angle, steps).
The weights are put right by tools/whole_weights.py inside tools/whole_people.py, BEFORE the limbs are turned into the shared pose; doing it afterwards bends the body. On 25 December the sum over all people fell from about 850 to 210, standing to 0.
Posture (build.gd `_ease`): nearly straight knees, arms beside the body; the angle is measured for every body in `_measure_hang`.
