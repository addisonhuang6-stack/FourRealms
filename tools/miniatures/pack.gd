extends SceneTree
## Pack the transparent Blender renders into smaller lossless atlases. Keep the
## original cell centres so different weapons never shift the feet.
const PAD := 8
const COLUMNS := 35
const DIRECTIONS := 8
var errors:=0

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Pass the absolute render directory and the packed output directory.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[1])
	for file in DirAccess.get_files_at(args[0]):
		if file.get_extension()!="json":continue
		var src:=args[0].path_join(file.get_basename())
		var dest:=args[1].path_join(file.get_basename())
		if FileAccess.get_modified_time(dest+".json")>FileAccess.get_modified_time(src+".json"):continue
		if not pack(src,dest):
			push_error("Could not pack "+file)
			errors+=1
	quit(1 if errors else 0)

func pack(src:String,dest:String) -> bool:
	var meta:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(src+".json"))
	var atlas:=Image.load_from_file(src+".png")
	var side:=int(meta.size)
	if atlas==null or atlas.get_size()!=Vector2i(COLUMNS,DIRECTIONS)*side:return false
	atlas.convert(Image.FORMAT_RGBA8)
	var cells:Array[Dictionary]=[]
	var frames:=[]
	var bounds:=[]
	var area:=0
	for row in DIRECTIONS:
		for col in COLUMNS:
			var origin:=Vector2i(col,row)*side
			var frame:=atlas.get_region(Rect2i(origin,Vector2i.ONE*side))
			var box:=frame.get_used_rect()
			if not box.has_area() or not Rect2i(1,1,side-2,side-2).encloses(box):return false
			if col==0:bounds.append([box.position.x,box.position.y,box.end.x,box.end.y])
			cells.append({"idx":frames.size(),"box":box,"origin":origin})
			frames.append([])
			area+=(box.size.x+2*PAD)*(box.size.y+2*PAD)
	cells.sort_custom(func(a,b):return a.box.size.y>b.box.size.y if a.box.size.y!=b.box.size.y else a.idx<b.idx)
	var width:=clampi(ceili(sqrt(area)/64.0)*64,512,3584)
	var x:=PAD
	var y:=PAD
	var height:=0
	for cell in cells:
		var rect:Rect2i=cell.box
		if x+rect.size.x+PAD>width:
			y+=height+2*PAD
			x=PAD
			height=0
		frames[cell.idx]=[x,y,rect.size.x,rect.size.y,rect.position.x,rect.position.y]
		height=maxi(height,rect.size.y)
		x+=rect.size.x+2*PAD
	var used_height:=ceili((y+height+PAD)/4.0)*4
	if used_height>4096:return false
	var out:=Image.create(width,used_height,false,Image.FORMAT_RGBA8)
	for cell in cells:
		var dst:Array=frames[cell.idx]
		var rect:Rect2i=cell.box
		rect.position+=cell.origin
		out.blit_rect(atlas,rect,Vector2i(dst[0],dst[1]))
	if out.save_png(dest+".png")!=OK:return false
	meta.frames=frames
	meta.bounds=bounds
	meta.columns=COLUMNS
	var info:=FileAccess.open(dest+".json",FileAccess.WRITE)
	info.store_string(JSON.stringify(meta))
	print("PACKED ",src.get_file()," ",width," x ",used_height)
	return true
