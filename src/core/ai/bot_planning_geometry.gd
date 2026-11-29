class_name BotPlanningGeometry
extends RefCounted
## Single-entry cache owned by serial speculative jobs. Main thread may
## read counters only after the worker joins. Never hold live objects.
var _description: Dictionary={}
var _board: Board
var _export_cursor: Dictionary={}
var hits:=0
var rebuilds:=0


func board_for(description: Dictionary) -> Board:
	if _board!=null and _description==description:
		hits+=1
		return _board
	# Separate the comparison key from arrays/dictionaries owned by Board.
	_description=description.duplicate(true)
	_export_cursor.clear()
	_board=BattleSnapshotParts.make_board(description.duplicate(true))
	rebuilds+=1
	return _board


func export_delta() -> Dictionary:
	return {} if _board==null else _board.floor_geometry().export_geometry_delta(_export_cursor)
