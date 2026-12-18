class_name Chunk extends StaticBody3D

@export var mat: Material
#voxels é o dado: quais células existem e o que são. É uma tabela "posição → cor".
#O mesh é o desenho (e a colisão), derivado desse dado.
#Hoje os dois estão em Chunk.gd (generate_data e generate_mesh). O ChunkManager só cria chunks e organiza as threads.
#Separar em ChunkData (só dados, sem Node) e um "mesher" (dados → arrays) deixa você trocar o algoritmo de malha sem mexer nos dados. Isso é exatamente o que o greedy meshing vai fazer: substituir só o generate_mesh.

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var mesh_instance: MeshInstance3D = $MeshInstance

var chunk_size : int = 0
var voxels: PackedByteArray = PackedByteArray()
var voxel_palette: Array[Color] = []
#array onde os outros arrays vão ser armazenados,conectados para fazer o bloco no commit
var surface_array : Array = []
var vertices = PackedVector3Array()
var normals = PackedVector3Array()
var colors = PackedColorArray()

var cube_vertices : Array[Vector3] = [
	Vector3(-0.5,-0.5,0.5),
	Vector3(0.5,-0.5,0.5),
	Vector3(0.5,-0.5,-0.5),
	Vector3(-0.5,-0.5,-0.5),
	Vector3(-0.5,0.5,0.5),
	Vector3(0.5,0.5,0.5),
	Vector3(0.5,0.5,-0.5),
	Vector3(-0.5,0.5,-0.5),
]
#enum Face dá nomes legíveis às 6 direções. Por baixo é só um inteiro (BOTTOM=0, FRONT=1...).
enum Face{BOTTOM, FRONT, RIGHT, TOP, LEFT, BACK}
#face_indices diz, para cada face, quais vértices do cubo formam seus 2 triângulos, que juntos fazem o quadrado da face. Os números são índices em cube_vertices.
var face_indices: Dictionary[Face,Array] = {
	Face.FRONT: [[0,4,5],[0,5,1]],
	Face.BACK: [[2,7,3],[2,6,7]],
	Face.LEFT: [[3,7,4],[3,4,0]],
	Face.RIGHT: [[1,5,6],[1,6,2]],
	Face.BOTTOM: [[3,0,1],[3,1,2]],
	Face.TOP: [[4,7,6],[4,6,5]],
}
#face_normals tem dois usos: a luz (o vetor vai para o array de normais) e achar o vizinho (position + normal).
var face_normals: Dictionary[Face,Vector3] = {
	Face.FRONT: Vector3(0,0,1),
	Face.BACK: Vector3(0,0,-1),
	Face.LEFT: Vector3(-1,0,0),
	Face.RIGHT: Vector3(1,0,0),
	Face.BOTTOM: Vector3(0,-1,0),
	Face.TOP: Vector3(0,1,0),
}

func _ready() -> void:
	surface_array.resize(Mesh.ARRAY_MAX)
	mesh_instance.mesh = ArrayMesh.new()
	if vertices.is_empty(): return
	# Mandar arrays vazios para add_surface_from_arrays e criar colisão de um mesh vazio gera erros no console.
	# Isso acontece com frequência, porque os chunks lá em cima, acima do terreno, ficam vazios.
	commit_mesh()

func get_voxel_index(x: int, y: int, z: int) -> int:
	return x + y * chunk_size + z * chunk_size * chunk_size

func get_voxel(x:int, y:int, z:int) ->int :
	if x < 0 or x >= chunk_size:
		return 0
	if y < 0 or y >= chunk_size:
		return 0
	if z <0 or z >= chunk_size:
		return 0
	return voxels[get_voxel_index(x,y,z)]
#preenche voxels.
func generate_data(size: int, max_height: int, noise: Noise, color_array: Array[Color]) -> void:
	chunk_size = size
	if color_array.is_empty():
		push_error("Cores não configuradas")
		return
	if color_array.size() > 255:
		push_error("Limite de 255 cores ultrapassado")
		return
	voxel_palette = color_array.duplicate()
	voxels.resize(chunk_size**3)
	voxels.fill(0)
	for x in range(size):
		for z in range(size):
			var global_pos = Vector2(x + position.x, z + position.z) #converte a posição local do voxel (0 a 31) em posição do mundo, somando a posição do chunk. Assim o ruído é contínuo entre chunks. Sem isso cada chunk repetiria o mesmo relevo.
			var rand = ((noise.get_noise_2d(global_pos.x,global_pos.y) + #A conta do rand soma 3 camadas de ruído (oitavas), 
			 0.5 * noise.get_noise_2d(global_pos.x*2, global_pos.y*2) +#cada uma com o dobro da frequência e metade da força, e normaliza para 0 a 1.
			 0.25*noise.get_noise_2d(global_pos.x*4,global_pos.y*4))/1.75 + 1)/2
			 #detalhe, o global_pos.y é o z, o .y é a segunda posição do parenteses e não coordenada do chunk
			
			var rand_p = pow(rand, 2.1) #achata os vales e afina os picos.
			var height = max_height * rand_p
			
			if height < position.y: continue #pula a coluna se o terreno nem chega a esse chunk. não entendi a explicação
			
			var local_height = height - position.y
			var block_count = clampi(int(ceil(local_height)), 0, chunk_size)
			
			for y in range(block_count):
				var world_y = int(position.y) + y
				var block_id = world_y % color_array.size() + 1 
				
				voxels[get_voxel_index(x,y,z)] = block_id
			
#lê voxels e preenche os arrays vertices, normals e colors.
func generate_mesh() -> void:
	if voxels.is_empty(): return  #precisa desse check?
	vertices.clear()
	normals.clear()
	colors.clear()
	
	for x in range(chunk_size):
		for y in range(chunk_size):
			for z in range(chunk_size):
				var block_id = get_voxel(x,y,z)
				if block_id == 0 : continue
				var voxel_pos = Vector3(x,y,z)
				var color = voxel_palette[block_id - 1]
				
				if not has_neighbour(Face.FRONT,voxel_pos):
					add_face(Face.FRONT, voxel_pos,color)
				if not has_neighbour(Face.BACK,voxel_pos):
					add_face(Face.BACK, voxel_pos,color)
				if not has_neighbour(Face.LEFT,voxel_pos):
					add_face(Face.LEFT, voxel_pos,color)
				if not has_neighbour(Face.RIGHT,voxel_pos):
					add_face(Face.RIGHT, voxel_pos,color)
				if not has_neighbour(Face.TOP,voxel_pos):
					add_face(Face.TOP, voxel_pos,color)
				if not has_neighbour(Face.BOTTOM,voxel_pos):
					add_face(Face.BOTTOM, voxel_pos,color)
	#commit_mesh(), ficava aqui antes do thread, mas agora vai para o ready

func has_neighbour(face: Face, position: Vector3) -> bool:
	
	var neighbour_position = position + face_normals[face]
	return get_voxel(int(neighbour_position.x),(neighbour_position.y),(neighbour_position.z)) != 0
	
func add_face(face: Face, position_face: Vector3, color: Color) -> void:
	var indices = face_indices[face]
	for triangle in indices:
		for index in triangle:
			vertices.append(cube_vertices[index] + position_face)
			normals.append(face_normals[face])
			colors.append(color)

func commit_mesh() -> void:
	surface_array[Mesh.ARRAY_VERTEX] = vertices
	surface_array[Mesh.ARRAY_NORMAL] = normals
	surface_array[Mesh.ARRAY_COLOR] = colors
	
	mesh_instance.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface_array)
	mesh_instance.mesh.surface_set_material(0,mat)
	
	collision_shape.shape = mesh_instance.mesh.create_trimesh_shape()
