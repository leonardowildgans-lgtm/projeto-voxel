extends Node3D

#tudo até agora seguiu o tutorial. 
#o próximo vídeo vai ensinar "greedy meshing"
var count_cubes:int = 0
@onready var Player: CharacterBody3D = $CharacterBody3D
@onready var chunk_manager: ChunkManager = $ChunkManager

func _ready() -> void:
	Player.process_mode = Node.PROCESS_MODE_DISABLED
	Player.position = chunk_manager.get_spawn_point(chunk_manager.dimensions.x/2,chunk_manager.dimensions.z/2)
	chunk_manager.world_ready.connect(func(): Player.process_mode = Node.PROCESS_MODE_INHERIT)
	Performance.add_custom_monitor("game/vertices",func(): return chunk_manager.total_vertices)
	Performance.add_custom_monitor("game/triangles",func(): return chunk_manager.total_vertices/3)
	Performance.add_custom_monitor("game/chunks",func(): return chunk_manager.total_chunks)
	
	
