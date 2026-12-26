extends SceneTree

# Synthetic fixture only: no original game files or game scenes are used.
func _init():
 call_deferred("check")

func check():
 var overlay=load("res://locale.gd").new()
 root.add_child(overlay)
 var words: Dictionary=overlay.words
 if words.size()!=420:
  push_error("Language did not load all 420 lookups.")
  quit(1)
  return
 var menu=Label.new()
 menu.name="Play"
 menu.text="Play"
 root.add_child(menu)
 var result=Label.new()
 result.text="CELL 7 CLEARED\n+1TP"
 root.add_child(result)
 var expected=words["CELL ".sha256_text()]+"7"+words[" CLEARED\n+1TP".sha256_text()]
 if menu.text!=words["Play".sha256_text()] or result.text!=expected:
  push_error("Overlay failed to translate a new label or dynamic sector label.")
  quit(1)
  return
 if overlay.trline("Unknown fixture string")!="Unknown fixture string":
  push_error("A missing string did not preserve the source text.")
  quit(1)
  return
 var mock=load("res://ScMouseTalk.gd").new()
 root.add_child(mock)
 if mock._text_array!=[words["Yes".sha256_text()],words["No".sha256_text()]]:
  push_error("Dialogue text was not replaced in source order before display.")
  quit(1)
  return
 var prompt=overlay.trline("Press E to Interact")
 var key_text=overlay.key_template.format({"key":"E","action":words["Interact".sha256_text()]})
 if prompt!=key_text:
  push_error("Dynamic key label did not keep localized action and key.")
  quit(1)
  return
 var layouts=JSON.parse_string(FileAccess.get_file_as_string("res://art.json"))
 for name in layouts:
  for row in layouts[name][3]:
   var lines=row[5].split("\n")
   if row[5].is_empty():continue
   var face=overlay.art_font(row[5])
   var area=Vector2(row[2]*2,row[3]*2)
   var px=overlay.fit_art(face,row[5],int(row[4]*2),area)
   if face.get_height(px)*lines.size()>area.y:
    push_error("Art height exceeds overlay box: "+name+" ("+row[5]+")")
    quit(1)
    return
   for line in lines:
    if face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>area.x:
     push_error("Art width exceeds overlay box: "+name+" ("+line+")")
     quit(1)
     return
 print("PASS: 420 keys; menu, dynamic labels, dialogue order, fallback and 7 texture layouts.")
 quit()
