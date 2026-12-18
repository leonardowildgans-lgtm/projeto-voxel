class_name ChunkManager extends Node


@export var colors: Array[Color] = []
@export var dimensions: Vector3 = Vector3(128,64,128)
@export var chunk_size: int = 32
@export var noise_seed: int = 0

var noise_generator = FastNoiseLite.new()
var number_of_chunks: Vector3
const chunk_class = preload("res://chunk.tscn")

func _ready() -> void:
	
	noise_generator.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise_generator.frequency = 0.0003 ## AQUI SE MOLDA A 
	##AMPLITUDE DO TERRENO. QUANTO MAIS PROXIMO DE 1,
	## MAIS MACRO, QUANTO MAIS PROXIMO DE 0, MAIS MICRO
	
	number_of_chunks = dimensions / chunk_size #dimensions tem que ser divisivel 
	#por chunk size. mas tem como fazer dar certo de alguma forma, 
	#não ser divisivel
	
	generate_chunks(Vector3(0,0,0))
	
func generate_chunks(pos: Vector3) -> void: #agora editando
	#para fazer carregar os chunks
	var chunks: Vector3 = number_of_chunks/2 #dividindo o world em 4
	#cada pedaço carrega separado? é isso que é 4 threads?
	for x in range(number_of_chunks.x):
		for z in range(number_of_chunks.z):
			for y in range(number_of_chunks.y):
				var new_chunk = chunk_class.instantiate()
				new_chunk.position = Vector3(x, y, z)* chunk_size + pos #como esse +pos aqui está ajudando?
				add_child(new_chunk)
				new_chunk.generate_data(chunk_size, dimensions.y, noise_generator, colors)
				new_chunk.generate_mesh()
