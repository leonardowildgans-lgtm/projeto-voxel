class_name ChunkManager extends Node

signal world_ready

@export var colors: Array[Color] = []
@export var dimensions: Vector3 = Vector3(128,64,128)
@export var chunk_size: int = 32
@export var noise_seed: int = 0
@export var applied_voxel_size: float = 0.2

var mutex := Mutex.new()
var total_chunks: int = 0
var done_chunks: int = 0
var total_vertices: int = 0
var start_usec: int = 0

var noise_generator = FastNoiseLite.new()
var number_of_chunks: Vector3


var loading_threads: Array[Thread] = [Thread.new(),Thread.new(),Thread.new(),Thread.new()]
const chunk_class = preload("res://chunk.tscn")

var stop_requested: bool = false

func _ready() -> void: #inicia as threads
	
	noise_generator.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise_generator.frequency = 0.0009 ## AQUI SE MOLDA A 
	##AMPLITUDE DO TERRENO. QUANTO MAIS PROXIMO DE 1,
	## MAIS MACRO, QUANTO MAIS PROXIMO DE 0, MAIS MICRO
	
	number_of_chunks = dimensions / chunk_size #dimensions tem que ser divisivel 
	#por chunk size. mas tem como fazer dar certo de alguma forma, 
	#não ser divisivel
	total_chunks = int(number_of_chunks.x * number_of_chunks.z)
	start_usec = Time.get_ticks_usec()
	#Na thread, generate_chunks instancia o chunk e define a posição. como essa posição está sendo feita? esses vector 3 estão confusos
	loading_threads[0].start(generate_chunks.bind(Vector3(0,0,0)))
	loading_threads[1].start(generate_chunks.bind(Vector3(dimensions.x/2,0,0)))
	loading_threads[2].start(generate_chunks.bind(Vector3(0,0,dimensions.z/2)))
	loading_threads[3].start(generate_chunks.bind(Vector3(dimensions.x/2,0,dimensions.z/2))) 
	#nesses bind /\, eu não entendi a lógica dessas coordenadas
	
func get_spawn_point(wx:float,wz:float) -> Vector3:
	var h = Chunk.terrain_height(noise_generator, wx, wz, int(dimensions.y))
	return Vector3(wx, h, wz) * applied_voxel_size  + Vector3(0, 100, 0)
func generate_chunks(quadrant_origin: Vector3) -> void: #agora editando
	#para fazer carregar os chunks
	var chunks: Vector3 = number_of_chunks/2 #dividindo o world em 4
	#cada pedaço carrega separado? é isso que é 4 threads?
	#ela recomenda usar só 2 threads no lugar de 4, ela disse que usou 4
	#como demo, tem motivo pra isso? e como faria para mudar?
	for x in range(chunks.x):
		for z in range(chunks.z):
				if stop_requested: return
				var new_chunk = chunk_class.instantiate()
				new_chunk.voxel_size = applied_voxel_size
				new_chunk.voxel_origin = Vector3i(x, 0, z) * chunk_size + Vector3i(quadrant_origin)
				new_chunk.position = Vector3(new_chunk.voxel_origin) * applied_voxel_size
				
				#precisa do _ready do chunk.gd rodando antes do new_chunk.generate_mesh, antes do commit.
				new_chunk.generate_data(chunk_size, int(dimensions.y), noise_generator, colors)
				new_chunk.generate_mesh()
				
				#Ele não espera as threads. Ele manda a chamada rodar na thread principal, mais tarde.
				# A árvore de cenas não é thread-safe, então add_child direto de dentro de uma thread é arriscado. 
				add_child.call_deferred(new_chunk) #agenda a entrada do chunk na árvore, na thread principal.
				mutex.lock()
				done_chunks += 1
				total_vertices += new_chunk.vertices.size()
				var finished = done_chunks == total_chunks
				mutex.unlock()
				if finished: 
					var secs = (Time.get_ticks_usec() - start_usec)/1000000.0
					print("Geração: ", secs,"s, vértices: ", total_vertices)
					world_ready.emit.call_deferred()
				
func _exit_tree() -> void: #quando que acontece o exit tree nesse njode??
	stop_requested = true
	for thread in loading_threads:
		thread.wait_to_finish()
