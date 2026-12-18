class_name Chunk extends StaticBody3D

@export var mat: Material
#o que o voxels está fazendo exatamente? o que separar o voxels do mesh rendering em um chunck manager faria?
# agora os 2 estão em que scripts?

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
#PRA QUE ESSE ENUM? OQUE ELE FAZ DE FATO?
enum Face{BOTTOM, FRONT, RIGHT, TOP, LEFT, BACK}
#PRA QUE ESSE DICIONARIO
var face_indices: Dictionary[Face,Array] = {
	Face.FRONT: [[0,4,5],[0,5,1]],
	Face.BACK: [[2,7,3],[2,6,7]],
	Face.LEFT: [[3,7,4],[3,4,0]],
	Face.RIGHT: [[1,5,6],[1,6,2]],
	Face.BOTTOM: [[3,0,1],[3,1,2]],
	Face.TOP: [[4,7,6],[4,6,5]],
}
#PRA QUE ESSE DICIONARIO?
var face_normals: Dictionary[Face,Vector3] = {
	Face.FRONT: Vector3(0,0,1),
	Face.BACK: Vector3(0,0,-1),
	Face.LEFT: Vector3(-1,0,0),
	Face.RIGHT: Vector3(1,0,0),
	Face.BOTTOM: Vector3(0,-1,0),
	Face.TOP: Vector3(0,1,0),
}

var face_colors: Dictionary[Face,Color] = {
	Face.BOTTOM: Color.RED,
	Face.FRONT: Color.ORANGE,
	Face.RIGHT: Color.YELLOW,
	Face.TOP: Color.SEA_GREEN,
	Face.LEFT: Color.ALICE_BLUE,
	Face.BACK: Color.PLUM
}

func _ready() -> void:
	surface_array.resize(Mesh.ARRAY_MAX)
	mesh_instance.mesh = ArrayMesh.new()
	if voxels.is_empty():return #por que precisa dessa linha?
	#quando fica vazio e o que aconteceria se rodasse vazio?
	commit_mesh()

func generate_data(chunk_size: int, max_height: int, noise: Noise, color_array: Array[Color]) -> void:
	for x in range(chunk_size):
		for z in range(chunk_size):
			var global_pos = Vector2(x + position.x, z + position.z) #o que isso aqui está fazendo?
			var rand = ((noise.get_noise_2d(global_pos.x,global_pos.y) +
			 0.5 * noise.get_noise_2d(global_pos.x*2, global_pos.y*2) +
			 0.25*noise.get_noise_2d(global_pos.x*4,global_pos.y*4))/1.75 + 1)/2
			 #detalhe, o global_pos.y é o z, o .y é a segunda posição do parenteses e não coordenada do chunk
			
			var rand_p = pow(rand, 2.1)
			var height = max_height * rand_p
			
			if height < position.y: continue
			
			var local_height = height - position.y
			for y in range(min(local_height, chunk_size)):
				voxels[Vector3(x, y, z)] = color_array[y % color_array.size()]
			
func generate_mesh() -> void:
	if voxels.is_empty(): return  #como o voxels ficaria vazio? onde está sendo adicionado coisas nele?
	# como é o fluxo nele nesse programa?
	
	for position in voxels:
		var color = voxels[position]
		if not has_neighbour(voxels,Face.FRONT,position):
			add_face(Face.FRONT, position,color)
		if not has_neighbour(voxels,Face.BACK,position):
			add_face(Face.BACK, position,color)
		if not has_neighbour(voxels,Face.LEFT,position):
			add_face(Face.LEFT, position,color)
		if not has_neighbour(voxels,Face.RIGHT,position):
			add_face(Face.RIGHT, position,color)
		if not has_neighbour(voxels,Face.TOP,position):
			add_face(Face.TOP, position,color)
		if not has_neighbour(voxels,Face.BOTTOM,position):
			add_face(Face.BOTTOM, position,color)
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
