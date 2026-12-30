from pathlib import Path
import xml.etree.ElementTree as ET
import sys
root=ET.parse('original.rbxlx')
def visit(node,path):
 for item in node.findall('Item'):
  folder=path/item.findtext('Properties/string[@name="Name"]')
  src=item.find('Properties/string[@name="Source"]')
  if src is not None:
   file=folder.with_suffix('.luau')
   if '--extract' in sys.argv:
    path.mkdir(parents=True,exist_ok=True)
    file.write_text(src.text)
   src.text=file.read_text()
  visit(item,folder)
visit(root,Path('src'))
root.write('CozyBakery.rbxlx',encoding='utf-8')
ET.parse('CozyBakery.rbxlx')
