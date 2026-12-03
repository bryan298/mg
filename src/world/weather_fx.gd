class_name WeatherFx
extends Node3D
## Todo lo que el clima dibuja alrededor de la cámara, en un solo lugar: la lluvia, la
## nevada, las hojas y pétalos que caen, los rayos y las líneas de viento. Cada efecto lee
## el WeatherState (y la noche de Atmosphere); Main arma este nodo y nada más.

var rain: RainView = null
var snow: SnowView = null
var leaves: LeafView = null
var bolts: LightningView = null
var streaks: WindStreaks = null

func setup(weather: WeatherState, atmosphere: Atmosphere, rig: Node3D, terrain: TerrainData, crowns: Array) -> void:
	rain = RainView.new()
	rain.name = "Lluvia"
	add_child(rain)
	rain.setup(weather, atmosphere, rig)
	snow = SnowView.new()
	snow.name = "Nevada"
	add_child(snow)
	snow.setup(weather, atmosphere, rig)
	leaves = LeafView.new()   # hojas en otoño y pétalos en primavera, de los árboles cercanos
	leaves.name = "HojasQueCaen"
	add_child(leaves)
	leaves.setup(weather, rig, crowns)
	bolts = LightningView.new()
	bolts.name = "Rayos"
	add_child(bolts)
	bolts.setup(weather, rig, terrain)
	streaks = WindStreaks.new()   # líneas blancas de viento cerca de la cámara
	streaks.name = "LineasDeViento"
	add_child(streaks)
	streaks.setup(weather, atmosphere, rig, terrain)
