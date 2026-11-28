class_name CharacterLook
extends Resource
## Visual de um tipo de personagem. Todos os tipos usam a MESMA base voxel
## (VoxelCharacter); este arquivo só troca cores e algumas peças.
## Para criar um tipo novo: duplique um .tres em data/characters/looks/ e
## mude as cores no Inspector.

enum Footwear { BOOTS, SANDALS }
enum BeltStyle { LEATHER, ROPE }

@export var display_name: String = "Personagem"

@export_group("Pele")
@export var skin_color: Color = Color("e39a6e")
@export var nose_color: Color = Color("e0614f")
@export var eye_color: Color = Color("1b1412")

@export_group("Roupa")
@export var shirt_color: Color = Color("7a3a35")
## Cor da barra da camisa (aparece abaixo do cinto).
@export var shirt_hem_color: Color = Color("d8d0c0")
## Camisa rasgada: furos mostram a pele e a barra fica irregular.
@export var shirt_torn: bool = false
## Desenha um "X" no peito (cordão da gola).
@export var chest_mark: bool = false
@export var chest_mark_color: Color = Color("4a2420")
@export var pants_color: Color = Color("5a3530")
## Bermuda: a perna fica de fora abaixo do joelho.
@export var shorts: bool = false

@export_group("Acessórios")
@export var footwear: Footwear = Footwear.BOOTS
@export var footwear_color: Color = Color("7a3f33")
@export var has_gloves: bool = true
@export var glove_color: Color = Color("6b3a30")
@export var belt_style: BeltStyle = BeltStyle.LEATHER
@export var belt_color: Color = Color("5c3424")
@export var buckle_color: Color = Color("d9a630")

@export_group("Acabamento")
## Variação de brilho por cubo, para o visual voxel não ficar chapado.
@export_range(0.0, 0.2) var color_jitter: float = 0.05
