N="$@"
/tmp/style/fit.sh female $N >/tmp/style/fit.log; /tmp/style/fit.sh male $N >>/tmp/style/fit.log; grep -E "^[a-z]|closed|unseen|triang|cleared|Error" /tmp/style/fit.log | paste -sd' ' | sed 's/  / /g' | head -c 2500
/tmp/style/imp.sh; /tmp/style/render.sh /tmp/style/j4.json 1200x700 | grep -v ERR | wc -l; cd /tmp/style; python3 grid.py cc.png 2 c_f_oxford_shirt.png c_m_oxford_shirt.png c_f_varsity_jacket.png c_m_varsity_jacket.png c_f_denim_jacket.png c_m_denim_jacket.png c_f_blazer.png c_m_blazer.png c_f_knit_sweater.png c_m_knit_sweater.png
