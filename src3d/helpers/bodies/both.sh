bash /tmp/bodies/make.sh; WHO=male TOPS=${M:-flannel_shirt,big_tee,ribbed_top,teal_tee,hoodie} OUT=man1 bash /tmp/style/ui.sh /tmp/heads/man.gd 2>&1 | grep -E "SCRIPT|Invalid"; WHO=female TOPS=${F:-flannel_shirt,ribbed_top,summer_dress,hoodie,biker_jacket} OUT=man2 bash /tmp/style/ui.sh /tmp/heads/man.gd 2>&1 | grep -E "SCRIPT|Invalid"; python3 -c "
from PIL import Image
o=Image.new('RGB',(1500,2000)); o.paste(Image.open('/tmp/heads/man1.png'),(0,0)); o.paste(Image.open('/tmp/heads/man2.png'),(0,1000)); o.resize((1200,1600)).save('/tmp/heads/mm.png')"
