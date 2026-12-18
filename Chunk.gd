class_name Chunk extends StaticBody3D

@export var mat: Material
#voxels é o dado: quais células existem e o que são. É uma tabela "posição → cor".
#O mesh é o desenho (e a colisão), derivado desse dado.
#Hoje os dois estão em Chunk.gd (generate_data e generate_mesh). O ChunkManager só cria chunks e organiza as threads.
#Separar em ChunkData (só dados, sem Node) e um "mesher" (dados → arrays) deixa você trocar o algoritmo de malha sem mexer nos dados. Isso é exatamente o que o greedy meshing vai fazer: substituir só o generate_mesh.

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var mesh_instance: MeshInstance3D = $MeshInstance

var voxels: Dictionary[Vector3,Color] = {}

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
	if voxels.is_empty():return #Um chunk sem voxels não tem vértices.
	# Mandar arrays vazios para add_surface_from_arrays e criar colisão de um mesh vazio gera erros no console.
	# Isso acontece com frequência, porque os chunks lá em cima, acima do terreno, ficam vazios.
	commit_mesh()


#preenche voxels.
func generate_data(chunk_size: int, max_height: int, noise: Noise, color_array: Array[Color]) -> void:
	for x in range(chunk_size):
		for z in range(chunk_size):
			var global_pos = Vector2(x + position.x, z + position.z) #converte a posição local do voxel (0 a 31) em posição do mundo, somando a posição do chunk. Assim o ruído é contínuo entre chunks. Sem isso cada chunk repetiria o mesmo relevo.
			var rand = ((noise.get_noise_2d(global_pos.x,global_pos.y) + #A conta do rand soma 3 camadas de ruído (oitavas), 
			 0.5 * noise.get_noise_2d(global_pos.x*2, global_pos.y*2) +#cada uma com o dobro da frequência e metade da força, e normaliza para 0 a 1.
			 0.25*noise.get_noise_2d(global_pos.x*4,global_pos.y*4))/1.75 + 1)/2
			 #detalhe, o global_pos.y é o z, o .y é a segunda posição do parenteses e não coordenada do chunk
			
			var rand_p = pow(rand, 2.1) #achata os vales e afina os picos.
			var height = max_height * rand_p
			
			if height < position.y: continue #pula a coluna se o terreno nem chega a esse chunk. não entendi a explicação
			
			var local_height = height - position.y
			for y in range(min(local_height, chunk_size)):
				voxels[Vector3(x, y, z)] = color_array[y % color_array.size()]
			
#lê voxels e preenche os arrays vertices, normals e colors.
func generate_mesh() -> void:
	if voxels.is_empty(): return  #como o voxels ficaria vazio? onde está sendo adicionado coisas nele?
	# como é o fluxo nele nesse programa?
	
	for voxel_pos in voxels:
		var color = voxels[voxel_pos]
		if not has_neighbour(voxels,Face.FRONT,voxel_pos):
			add_face(Face.FRONT, voxel_pos,color)
		if not has_neighbour(voxels,Face.BACK,voxel_pos):
			add_face(Face.BACK, voxel_pos,color)
		if not has_neighbour(voxels,Face.LEFT,voxel_pos):
			add_face(Face.LEFT, voxel_pos,color)
		if not has_neighbour(voxels,Face.RIGHT,voxel_pos):
			add_face(Face.RIGHT, voxel_pos,color)
		if not has_neighbour(voxels,Face.TOP,voxel_pos):
			add_face(Face.TOP, voxel_pos,color)
		if not has_neighbour(voxels,Face.BOTTOM,voxel_pos):
			add_face(Face.BOTTOM, voxel_pos,color)
	#commit_mesh(), ficava aqui antes do thread, mas agora vai para o ready

func has_neighbour(data: Dictionary[Vector3, Color], face: Face, position: Vector3) -> bool:
	 #aqui ela ensinou um data com vetor 3 e cor. ela deu a entender que cor 
	#é um placeholder e talvez de para ser outra coisa, gostaria de entender. 
	#por isso o data do world.gd mudou de array para dictionary.
	var neighbour_position = position + face_normals[face]
	if data.has(neighbour_position): return true
	return false
	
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
