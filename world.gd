extends Node3D

#tudo até agora seguiu o tutorial. 
#o próximo vídeo vai ensinar "greedy meshing"
var count_cubes:int = 0

func _ready() -> void:
	Performance.add_custom_monitor("game/cubes",func(): return count_cubes)
	
	var start_time = Time.get_ticks_usec()
	

	var end_time = Time.get_ticks_usec()
	var gen_time = (end_time - start_time)/1000000.0
	print_debug("Blocks in world: ", count_cubes, " Gen time: ", gen_time)
	
	
