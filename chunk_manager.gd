class_name ChunkManager extends Node


@export var colors: Array[Color] = []
@export var dimensions: Vector3 = Vector3(128,64,128)
@export var chunk_size: int = 32
@export var noise_seed: int = 0

var noise_generator = FastNoiseLite.new()
var number_of_chunks: Vector3

var loading_threads: Array[Thread] = [Thread.new(),Thread.new(),Thread.new(),Thread.new()]
const chunk_class = preload("res://chunk.tscn")

func _ready() -> void:
	
	noise_generator.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise_generator.frequency = 0.0003 ## AQUI SE MOLDA A 
	##AMPLITUDE DO TERRENO. QUANTO MAIS PROXIMO DE 1,
	## MAIS MACRO, QUANTO MAIS PROXIMO DE 0, MAIS MICRO
	
	number_of_chunks = dimensions / chunk_size #dimensions tem que ser divisivel 
	#por chunk size. mas tem como fazer dar certo de alguma forma, 
	#não ser divisivel
	
	#atualmente está gerando 2 linhas separadas, em 2 blocos de y, de baixo pra cima. será porque só tem coordenada positiva e as outras
	#2 threads não tem conteúdo para carregar?
	loading_threads[0].start(generate_chunks.bind(Vector3(0,0,0)))
	loading_threads[1].start(generate_chunks.bind(Vector3(dimensions.x/2,0,0)))
	loading_threads[2].start(generate_chunks.bind(Vector3(0,0,dimensions.z/2)))
	loading_threads[3].start(generate_chunks.bind(Vector3(dimensions.x/2,0,dimensions.z/2))) 
	#nesses bind /\, eu não entendi a lógica dessas coordenadas
	
func generate_chunks(pos: Vector3) -> void: #agora editando
	#para fazer carregar os chunks
	var chunks: Vector3 = number_of_chunks/2 #dividindo o world em 4
	#cada pedaço carrega separado? é isso que é 4 threads?
	#ela recomenda usar só 2 threads no lugar de 4, ela disse que usou 4
	#como demo, tem motivo pra isso? e como faria para mudar?
	for x in range(number_of_chunks.x):
		for z in range(number_of_chunks.z):
			for y in range(number_of_chunks.y):
				var new_chunk = chunk_class.instantiate()
				new_chunk.position = Vector3(x, y, z)* chunk_size + pos #como esse +pos aqui está ajudando?
				#call_deferred("add_child", new_chunk) #esse call deferred eu sabia o que faz
				# mas não estou lembrando direito. tem a ver com esperar as threads carregarem?
				#precisa do _ready do chunk.gd rodando antes do new_chunk.generate_mesh, antes do commit.
				#o que o commit significa? não a palavra em ingles, mas no contexto desse código?
				new_chunk.generate_data(chunk_size, dimensions.y, noise_generator, colors)
				new_chunk.generate_mesh()
				#mudou para cá, antes gera os dados, depois o mesh e por ultimo
				#o chunk é add como um child do chunk manager
				#como uma deferred call #thread safe api??? não sei exatamente
				call_deferred("add_child", new_chunk)
func _exit_tree() -> void: #quando que acontece o exit tree nesse njode??
	for thread in loading_threads:
		thread.wait_to_finish()
