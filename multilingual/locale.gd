extends Node
# UI-only localization. No save data, gameplay state or input bindings are modified.
var base = get_script().resource_path.get_base_dir()+"/"
var words = {}
var hand = FontFile.new()
var pixel = FontFile.new()
var normal = SystemFont.new()
var fallback = SystemFont.new()
var tracked = {}
var speakers = {}
var cache = {}
var sprites = {}
var sounds = {}
var shop: Control
var caption: Label
var until = 0
var cooldown = {}

var english = RegEx.new()
var key_template = "{key}: {action}"
var cues: Dictionary = {}
var radio_cue = ""
var latin_locale = true
var fonts_ok = false
var shapes = {}

var fields = ["upgradeName","upgradeDescription","description","cutsceneText","text"]
func _enter_tree():
 process_mode=Node.PROCESS_MODE_ALWAYS
 process_priority=9999
 english.compile("[A-Za-z]{2}")
 var data=JSON.parse_string(FileAccess.get_file_as_string(base+"locale.json"))
 if not data is Dictionary or not data.get("words") is Dictionary:
  push_error("Selkie language data is missing or damaged.")
  set_process(false)
  set_physics_process(false)
  return
 words=data["words"]
 cues=data["cues"]
 radio_cue=data["radio"]
 key_template=data["key_template"]
 latin_locale=data["locale"] not in ["zh-TW","ja","ko","ru"]
 normal.font_names=PackedStringArray(data["fonts"])+PackedStringArray(["Segoe UI","Noto Sans","sans-serif"])
 fallback.font_names=PackedStringArray(data["fonts"])+PackedStringArray(["Arial Unicode MS","Segoe UI Symbol","sans-serif"])
 normal.allow_system_fallback=true
 fallback.allow_system_fallback=true
 hand.load_dynamic_font(base+"hand.ttf")
 pixel.load_dynamic_font(base+"pixel.ttf")
 pixel.antialiasing=TextServer.FONT_ANTIALIASING_NONE
 pixel.hinting=TextServer.HINTING_NONE
 pixel.subpixel_positioning=TextServer.SUBPIXEL_POSITIONING_DISABLED
 pixel.fallbacks=[fallback]
 hand.fallbacks=[pixel,fallback]
 normal.fallbacks=[pixel,fallback]
 fonts_ok=true
 get_tree().node_added.connect(added)
 get_tree().node_removed.connect(removed)
 for n in get_tree().root.find_children("*","",true,false):added(n)
 setup.call_deferred()
func removed(n):
 speakers.erase(n)
 tracked.erase(n)
 sounds.erase(n)
func added(n):
 if is_ancestor_of(n):return
 if n is Control and n.name=="UpgradeName":shop=n
 if n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D:
  sounds[n]=""
 if n is MeshInstance3D or n is Sprite3D or n is TextureRect or n is Sprite2D:art(n)
 if n is Control and not n.tooltip_text.is_empty():
  n.tooltip_text=trline(n.tooltip_text)
  n.add_theme_font_override("font", normal)
 if n is Label or n is Button or n is RichTextLabel or n is Label3D:
  if n.name=="CNCaption":return
  tracked[n]=null
  style(n)
  update_text(n)
 elif n.get_script():
  var p=n.get_script().resource_path.get_file()
  # Localize the pool before the dialogue manager counts characters.
  if p=="ScMouseTalk.gd" and "_text_array" in n:
   speakers[n]=true
   var lines=n.get("_text_array")
   if lines is Array or lines is PackedStringArray:
    var localized=lines.duplicate()
    for i in localized.size():
     if localized[i] is String:localized[i]=trline(localized[i])
    n.set("_text_array",localized)
  if p in ["ScUIUpgrade.gd","ScTrinketSpot.gd","ScInteractable.gd","ScMouseTalk.gd","ScShopInteract.gd","ScDialogueNode.gd","ScDialogueQuestion.gd","sc_stat_display.gd","ScTrigger.gd","ScBoatCommand.gd","scfishnetlever.gd"] or n.name=="ObjTrinket":
   for field in fields:
    if field in n and n.get(field) is String:
     var s=n.get(field)
     var v=trline(s)
     if s!=v:n.set(field,v)
func style(n):
 if n is Label3D:
  n.font=normal
  n.font_size=mini(27,n.font_size)
  if n.name=="NoFuelSign":n.font_size=20
  return
 var rich=n is RichTextLabel
 var talk=rich and n.name=="Text"
 var orig=n.get_theme_font_size("normal_font_size" if rich else "font_size")
 var size=clampi(roundi(orig*0.86),16,32)
 var face: Font=normal
 if talk:
  face=lettering_font()
  size=21
  n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  n.add_theme_constant_override("line_separation",0)
 elif n.name=="UpgradeDescription":
  size=16
  n.add_theme_constant_override("line_separation",0)
  n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 elif n.name=="Description":
  size=21
  n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 elif n.name=="Tutorial":
  size=17
  n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 elif n is Button and n.name in ["Play","Credits","Settings","Exit","MainMenu","Resume","Back"]:
  size=32 if n.name!="Back" else 25
  face=lettering_font()
 elif n is CheckBox:size=16
 elif n.get_parent().name=="Credits":size=21
 elif n.name in ["UpgradeName","EmptySlot","Playtime","Gold"] or (n is Button and orig>=36):
  size=24 if orig<36 else 30
  face=pixel if latin_locale and size==24 else lettering_font()
 elif n.name in ["GOLD","Mass","PlaytimeVar","CostName","Distance"] or (n.name=="Label" and n.get_parent().name!="Credits" and n.text.is_valid_int()):return
 elif n is Button and orig>=20:size=17
 if n is Label and n.label_settings:
  n.label_settings=n.label_settings.duplicate()
  n.label_settings.font=face
  n.label_settings.font_size=size
 elif rich:
  for k in ["normal","bold","italics","bold_italics","mono"]:
   n.add_theme_font_override(k+"_font",face)
   n.add_theme_font_size_override(k+"_font_size",size)
 else:
  n.add_theme_font_override("font",face)
  n.add_theme_font_size_override("font_size",size)
 if face==pixel:n.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
func trline(s:String)->String:
 if s.is_empty():return s
 if cache.has(s):return cache[s]
 var v=words.get(s.sha256_text(),"")
 if v=="":v=words.get(s.strip_edges().sha256_text(),"")
 if v=="" and s.contains("’"):v=words.get(s.strip_edges().replace("’","'").sha256_text(),"")
 if v=="":
  v=s
  if s.contains("]") and s.contains("[/") and s.find("[/")>s.find("]"):
   var i=s.rfind("]",s.find("[/")-1)
   var j=s.find("[/")
   if i>=0 and j>i+1:v=s.left(i+1)+trline(s.substr(i+1,j-i-1))+s.substr(j)
  if s.begins_with("CELL ") and s.ends_with(" CLEARED\n+1TP"):
   v=words.get("CELL ".sha256_text(),"CELL ")+s.trim_prefix("CELL ").trim_suffix(" CLEARED\n+1TP")+words.get(" CLEARED\n+1TP".sha256_text()," CLEARED\n+1TP")
  if s.ends_with(" - Fully Cleared!"):
   v=trline(s.trim_suffix(" - Fully Cleared!"))+words.get(" - Fully Cleared!".sha256_text()," - Fully Cleared!")
  if v==s and s.contains("\n"):
   var lines=s.split("\n")
   for i in lines.size():lines[i]=trline(lines[i])
   v="\n".join(lines)
  elif v==s and not s.contains("[/"):
   for k in ["SKY POLLUTION","OCEAN POLLUTION","Fuel Use","Cell Clear","Difficulty","Drills","Fuel","Delete File","Are you sure?","Are you sure","Playtime","Hold to skip","Hold to Skip","Press any key","TRICKSHOT","PERFECT CATCH","PERFECT!","OVERLOAD","MAX LEVEL"]:
    if v.contains(k):v=v.replace(k,words.get(k.sha256_text(),k))
   if v.contains("Press ") and v.contains(" to "):
    var a=v.split(" to ",true,1)
    var b=words.get(a[1].sha256_text(),"")
    if b!="" and a[0].begins_with("Press "):v=key_template.format({"key":a[0].trim_prefix("Press "),"action":b})
 if cache.size()>2048:cache.clear()
 cache[s]=v
 return v
func update_text(n):
 var s=n.text
 if s==tracked[n]:return
 var v=s
 if english.search(s):
  v=trline(s)
 if s!=v:n.text=v
 tracked[n]=v
# Animation branches bypass the pool. Keep the typewriter length in sync.
func sync_speakers():
 for speaker in speakers:
  var line=speaker.dialogue_node
  if is_instance_valid(line) and not line.text.is_empty() and english.search(line.text):
   var translated=trline(line.text)
   if translated!=line.text:line.text=translated
func _physics_process(_dt):
 sync_speakers()
func _process(_dt):
 if not fonts_ok:return
 sync_speakers()
 for n in tracked:
  if n.text!=tracked[n]:update_text(n)
 if is_instance_valid(caption) and cues_enabled:
  audio_tick()


var layouts={}
var waiting=[]
func lettering_font() -> Font:
 return hand if latin_locale else pixel
func art_font(value: String) -> Font:
 if not latin_locale:return pixel
 if shapes.has(value):return shapes[value]
 var f: Font=hand
 for i in value.length():
  var code=value.unicode_at(i)
  if code>=32 and not hand.has_char(code):
   f=pixel
   break
 shapes[value]=f
 return f
func fit_art(face: Font,value: String,preferred: int,area: Vector2) -> int:
 var lines=value.split("\n")
 for px in range(preferred,5,-1):
  if face.get_height(px)*lines.size()>area.y:continue
  var fits=true
  for line in lines:
   if face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>area.x:
    fits=false
    break
  if fits:return px
 return 6

var cues_enabled=true
func setup():
 cues_enabled=not FileAccess.file_exists(base+"disable-cues.txt")
 var layer=CanvasLayer.new()
 layer.layer=100
 add_child(layer)
 caption=Label.new()
 caption.name="CNCaption"
 caption.visible=false
 caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
 caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 caption.add_theme_font_override("font",normal)
 caption.add_theme_font_size_override("font_size",17)
 caption.add_theme_constant_override("outline_size",5)
 caption.add_theme_color_override("font_outline_color",Color("#151618"))
 layer.add_child(caption)
 caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
 caption.offset_left=-225
 caption.offset_right=225
 caption.offset_top=36
 caption.offset_bottom=66
 layouts=JSON.parse_string(FileAccess.get_file_as_string(base+"art.json"))
 var layers={}
 for key in layouts:
  var d=layouts[key]
  var vp=SubViewport.new()
  vp.size=Vector2i(int(d[0])*2,int(d[1])*2)
  vp.transparent_bg=true
  vp.disable_3d=true
  vp.render_target_update_mode=SubViewport.UPDATE_ONCE
  add_child(vp)
  layers[key]=vp
  for r in d[3]:
   var l=Label.new()
   l.position=Vector2(r[0],r[1])*2
   l.size=Vector2(r[2],r[3])*2
   l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
   l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
   var face=art_font(r[5])
   l.add_theme_font_override("font",face)
   l.add_theme_font_size_override("font_size",fit_art(face,r[5],int(r[4]*2),l.size))
   if key=="logo_no_selkie":
    l.add_theme_constant_override("outline_size",6)
    l.add_theme_color_override("font_outline_color",Color(d[2]))
   l.add_theme_color_override("font_color",Color(d[2]))
   l.add_theme_constant_override("line_spacing",0)
   l.text=r[5]
   vp.add_child(l)
 await RenderingServer.frame_post_draw
 for k in layers:
  var vp=layers[k]
  var overlay=vp.get_texture().get_image()
  overlay.convert(Image.FORMAT_RGBA8)
  sprites[k]=overlay
  vp.queue_free()
 for n in waiting:
  if is_instance_valid(n):art(n)
 waiting.clear()
var ready_textures={}
func draw_ui(tex):
 if not tex:return tex
 var k=tex.resource_path.get_file().get_basename()
 if not sprites.has(k):return tex
 if ready_textures.has(k):return ready_textures[k]
 var im=tex.get_image()
 if im.is_compressed():im.decompress()
 im.clear_mipmaps()
 im.convert(Image.FORMAT_RGBA8)
 var d=layouts[k]
 var overlay=sprites[k]
 im.resize(overlay.get_width(),overlay.get_height(),Image.INTERPOLATE_NEAREST)
 var blank
 if k.begins_with("tex_blueprint"):
  blank=load("res://2Graphics/Environment/tex_blueprint.png").get_image()
  if blank.is_compressed():blank.decompress()
  blank.convert(Image.FORMAT_RGBA8)
  blank.resize(im.get_width(),im.get_height(),Image.INTERPOLATE_NEAREST)
 for r in d[3]:
  var area=Rect2i(int(r[0])*2,int(r[1])*2,int(r[2])*2,int(r[3])*2)
  if blank:im.blit_rect(blank,area,area.position)
  elif k=="tex_message":im.fill_rect(area,Color.TRANSPARENT)
  elif k=="tex_chalkboard":im.fill_rect(area,im.get_pixel(10,350))
  elif k=="logo_no_selkie":im.fill_rect(area,Color("#998979"))
  else:im.fill_rect(area,Color("#fffefd"))
 im.blend_rect(overlay,Rect2i(Vector2i.ZERO,overlay.get_size()),Vector2i.ZERO)
 if k=="tex_blueprint2":im.fill_rect(Rect2i(104,96,390,6),Color("#dddfff"))
 im.generate_mipmaps()
 var res=ImageTexture.create_from_image(im)
 ready_textures[k]=res
 return res
func art(n):
 if sprites.is_empty():
  waiting.append(n)
  return
 if n is Sprite3D or n is TextureRect or n is Sprite2D:
  if n.texture:
   var pic=draw_ui(n.texture)
   if pic!=n.texture:
    if n is Sprite3D:n.pixel_size*=float(n.texture.get_width())/pic.get_width()
    elif n is Sprite2D:n.scale*=float(n.texture.get_width())/pic.get_width()
    n.texture=pic
 elif n is MeshInstance3D and n.mesh:
  for i in n.mesh.get_surface_count():
   var m=n.get_active_material(i)
   if m is BaseMaterial3D and m.albedo_texture:
    var pic=draw_ui(m.albedo_texture)
    if pic!=m.albedo_texture:
     var clone=m.duplicate()
     clone.albedo_texture=pic
     n.set_surface_override_material(i,clone)
func audio_tick():
 var now=Time.get_ticks_msec()
 if now>=until:caption.hide()
 elif caption.visible:
  var y=177 if is_instance_valid(shop) and shop.is_visible_in_tree() else 36
  caption.offset_top=y
  caption.offset_bottom=y+44
 for n in sounds:
  if not n.playing or not n.stream:
   sounds[n]=""
   continue
  var id=n.stream.resource_path.get_file().get_basename()
  if sounds[n]==id:continue
  sounds[n]=id
  if not cues.has(id) and not id.begins_with("snd_radiohost"):continue
  if now<cooldown.get(id,0):continue
  if id=="snd_outofammo":continue
  caption.text="["+cues.get(id,radio_cue)+"]"
  until=now+1650
  cooldown[id]=now+2200
  var ypos=177 if is_instance_valid(shop) and shop.is_visible_in_tree() else 36
  caption.offset_top=ypos
  caption.offset_bottom=ypos+44
  caption.show()

