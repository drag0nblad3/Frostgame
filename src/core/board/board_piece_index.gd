class_name BoardPieceIndex
extends RefCounted
## Coarse grid of terrain pieces so point and short-segment queries skip the
## whole-board scan. Each cell lists, in board order, every piece whose
## rectangle grown by REACH overlaps it. Built from a snapshot of the pieces:
## Board drops it in invalidate_terrain().

const CELL := 2.0
## Any point within this distance of a piece's rectangle finds the piece.
const REACH := 1.0

var _cells: Array[Array] = []
var _cols := 1
var _rows := 1


func _init(pieces: Array[TerrainPiece], size: Vector2) -> void:
	_cols = maxi(1, ceili(size.x / CELL))
	_rows = maxi(1, ceili(size.y / CELL))
	for i in _cols * _rows:
		var cell: Array[TerrainPiece] = []
		_cells.append(cell)
	for piece in pieces:
		var footprint:=piece.rect
		# Radial rules use x diameter even when the authored z size differs.
		if piece.circular or piece.kind.id in ["red_king_sinkhole_orb","reality_portal","reality_hoof"]:
			var circle:=Rect2(piece.rect.get_center()-Vector2.ONE*piece.rect.size.x*0.5,Vector2.ONE*piece.rect.size.x)
			footprint=footprint.merge(circle)
		var r:=footprint.grow(REACH)
		var lo := _coords(r.position)
		var hi := _coords(r.end)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				_cells[x * _rows + y].append(piece)


func near(p: Vector2) -> Array[TerrainPiece]:
	var c := _coords(p)
	return _cells[c.x * _rows + c.y]


## Off-table points clamp to the edge cells, which keeps queries a superset.
func _coords(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori(p.x / CELL), 0, _cols - 1), clampi(floori(p.y / CELL), 0, _rows - 1))
