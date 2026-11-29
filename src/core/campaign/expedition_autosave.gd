class_name ExpeditionAutosave
extends RefCounted
## Single isolated checkpoint writer. The scene captures settled rule state on
## the main thread; only detached plain data and a fixed path enter the worker.
const MIN_INTERVAL_MS:=1800
const REPLAY_LIMIT:=24
var _worker: Thread
var _stamp:=""
var _pending:=""
var _last_request:=-MIN_INTERVAL_MS
var failed:=false


static func stamp(c: GameController,watch: bool) -> String:
	var s:=c.state
	return "%d:%d:%d:%d:%d:%d"%[s.turn,s.phase,s.active_id,c.history.size(),c.command_history.size(),int(watch)]


func request(c: GameController,scenario: String,fingerprint: String,watch: bool,force: bool=false,location: String="") -> bool:
	poll()
	if _worker!=null or fingerprint.is_empty() or not BattleSnapshot.can_save(c):
		return false
	var key:=stamp(c,watch)
	if key==_stamp:
		return false
	var now:=Time.get_ticks_msec()
	if not force and now-_last_request<MIN_INTERVAL_MS:
		return false
	var data:=BattleSnapshot.capture(c,{"scenario":scenario,"campaign":true,"campaign_hash":fingerprint,"watch":watch},true,REPLAY_LIMIT)
	if data.is_empty():
		return false
	_last_request=now
	_pending=key
	_worker=Thread.new()
	var destination:=CampaignBattleCheckpoint.path() if location.is_empty() else location
	var result:=_worker.start(BattleSnapshot.write_data.bind(data,destination))
	if result!=OK:
		_worker=null
		_pending=""
		failed=true
		return false
	return true


func poll() -> void:
	if _worker!=null and not _worker.is_alive():
		finish()


## Called before replacing the controller, reading or deleting a checkpoint.
func finish() -> void:
	if _worker==null:
		return
	var ok: bool=_worker.wait_to_finish()
	_worker=null
	failed=not ok
	if ok:
		_stamp=_pending
	_pending=""


func reset() -> void:
	finish()
	_stamp=""
	_last_request=-MIN_INTERVAL_MS
	failed=false
