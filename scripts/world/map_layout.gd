class_name MapLayout
extends RefCounted
## Planta do mundo: limites, ruas e os lotes com quintal. O Hub constrói a partir
## daqui e o minimapa desenha a partir daqui, então os dois nunca discordam.
## Coordenadas no chão: Rect2(x, z, largura, profundidade). Norte = z negativo.

## Área onde se pode andar.
const BOUNDS := Rect2(-62.0, -45.0, 124.0, 79.0)

## Ruas de terra (4 m de largura).
const ROADS: Array[Rect2] = [
	Rect2(-2, -20, 4, 38),     # Rua Principal (quintal → fazenda)
	Rect2(-58, 2, 116, 4),     # Rua do Comércio
	Rect2(-58, -18, 116, 4),   # Rua de Cima
	Rect2(-58, 24, 46, 4),     # Rua de Baixo (oeste)
	Rect2(12, 24, 46, 4),      # Rua de Baixo (leste)
	Rect2(-60, -18, 4, 46),    # travessas do oeste
	Rect2(-38, -18, 4, 46),
	Rect2(-16, -18, 4, 46),
	Rect2(12, 6, 4, 22),       # travessas do leste
	Rect2(34, -18, 4, 46),
	Rect2(56, -18, 4, 46),
]

## Casas dos vizinhos, cada uma com quintal amplo na frente.
## facing: +1 = porta para o sul (+Z), -1 = porta para o norte.
const LOTS := [
	{"name": "Dona Cida", "house": Vector3(-47, 0, -11.5), "facing": 1, "yard": Rect2(-55, -9, 16, 10),
		"wall": "f4e3a1", "roof": "b5553a", "shirt": "c8486a", "pants": "3b4a7a"},
	{"name": "Seu Tonho", "house": Vector3(-25, 0, -11.5), "facing": 1, "yard": Rect2(-33, -9, 16, 10),
		"wall": "cfe6d0", "roof": "8f4a2e", "shirt": "e0e0d0", "pants": "6b5032"},
	{"name": "Juvenal", "house": Vector3(-25, 0, 19.5), "facing": -1, "yard": Rect2(-33, 7, 16, 10),
		"wall": "f3c9a8", "roof": "a9452f", "shirt": "3a7a4a", "pants": "2f3a5a"},
	{"name": "Nhá Rosa", "house": Vector3(-47, 0, 19.5), "facing": -1, "yard": Rect2(-55, 7, 16, 10),
		"wall": "d8d8f0", "roof": "b5553a", "shirt": "e8a23a", "pants": "5a3a5a"},
]

## Casas de enfeite (ninguém atende): posição e lado da porta.
const FILLER_HOUSES := [
	[Vector3(47, 0, -8), 1], [Vector3(47, 0, 12), -1], [Vector3(47, 0, 19), 1],
	[Vector3(24, 0, 19), 1], [Vector3(-7, 0, -9), 1],
]

## Construções fora dos lotes, só para o minimapa: [centro, tamanho (x, z), cor].
const BUILDINGS := [
	[Vector3(10, 0, -1.5), Vector2(6, 4.5), "3f7a3a"],    # Loja Agro
	[Vector3(18.5, 0, -1.5), Vector2(5.5, 4.5), "8f3a2a"],  # Buteco do Zé
	[Vector3(25.5, 0, 9.5), Vector2(3, 2.5), "2f4f7f"],   # Banca
	[Vector3(26, 0, -1.5), Vector2(4.5, 4.0), "2a2230"],  # Mercado Negro
	[Vector3(0, 0, 28.5), Vector2(7, 4.5), "b5553a"],     # Sua casa
	[Vector3(-6.5, 0, 22.5), Vector2(3.2, 2.4), "7a4b2a"],  # Galinheiro
	[Vector3(-10, 0, -30), Vector2(8, 6), "b33a2e"],      # Celeiro
	[Vector3(7, 0, -28), Vector2(8, 8), "c9a06a"],        # Arena
]


static func is_road(x: float, z: float) -> bool:
	for r: Rect2 in ROADS:
		if r.has_point(Vector2(x, z)):
			return true
	return false


static func lot_of(giver: String) -> Dictionary:
	for lot: Dictionary in LOTS:
		if lot["name"] == giver:
			return lot
	return {}


static func clamp_inside(point: Vector3, margin: float) -> Vector3:
	point.x = clampf(point.x, BOUNDS.position.x + margin, BOUNDS.end.x - margin)
	point.z = clampf(point.z, BOUNDS.position.y + margin, BOUNDS.end.y - margin)
	return point
