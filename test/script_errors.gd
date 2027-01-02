extends Logger
## After an error in a script Godot goes on without the rest of that function, and with it go the checks that it had. This
## counts such errors, so that a test fails for them instead of saying that all is well.

var _lock := Mutex.new()
var _count := 0


static func watch() -> Logger:
	var out := new()
	OS.add_logger(out)
	return out


func count() -> int:
	_lock.lock()
	var out := _count
	_lock.unlock()
	return out


## They can come from any thread.
func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_SCRIPT:
		_lock.lock()
		_count += 1
		_lock.unlock()
