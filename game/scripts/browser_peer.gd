extends MultiplayerPeerExtension
# The broker looks up room codes. Native browser WebRTC data channels carry game RPCs.
signal ready
signal failed(message: String)
signal status_changed(message: String)
var room_code = ""
var _wire
var _server = false
var _id = 0
var _status = CONNECTION_DISCONNECTED
var _mode = TRANSFER_MODE_RELIABLE
var _channel = 0
var _target = 0
var _refuse = false
var _incoming = []

static func available() -> bool:
 return OS.has_feature("web") and JavaScriptBridge.get_interface("DownstackNet") != null

func start(hosting: bool, code: String) -> Error:
 if not available(): return ERR_UNAVAILABLE
 _server = hosting
 _status = CONNECTION_CONNECTING
 var api = JavaScriptBridge.get_interface("DownstackNet")
 _wire = api.openRoom(hosting,code)
 status_changed.emit("Creating browser room..." if hosting else "Finding browser room...")
 return OK

func _poll():
 if _wire == null: return
 for i in 256:
  if _wire == null: break
  var event = _wire.nextEvent()
  if event == null: break
  match str(event.kind):
   "ready":
    _id = int(event.id)
    room_code = str(event.code)
    _status = CONNECTION_CONNECTED
    ready.emit()
    if not _server and _wire != null: peer_connected.emit(1)
   "join": peer_connected.emit(int(event.id))
   "leave":
    var peer = int(event.id)
    _incoming = _incoming.filter(func(p): return p.peer != peer)
    peer_disconnected.emit(peer)
   "status": status_changed.emit(str(event.message))
   "error":
    var message = str(event.message)
    _close()
    failed.emit(message)
   "packet":
    if _incoming.size() < 512:
     _incoming.append({"peer":int(event.id),"mode":int(event.mode),"channel":int(event.channel),"bytes":JavaScriptBridge.js_buffer_to_packed_byte_array(event.bytes)})
    elif int(event.mode) == TRANSFER_MODE_RELIABLE:
     if _server: _disconnect_peer(int(event.id),true)
     else:
      _close()
      failed.emit("Receive queue full. Rejoin the room.")

func _put_packet_script(bytes: PackedByteArray) -> Error:
 if _wire == null or _status != CONNECTION_CONNECTED: return ERR_UNCONFIGURED
 if bytes.is_empty() or bytes.size() > 65536: return ERR_INVALID_PARAMETER
 return OK if _wire.sendPacket(_target,_mode,_channel,Marshalls.raw_to_base64(bytes)) else ERR_CONNECTION_ERROR

func _get_packet_script() -> PackedByteArray: return _incoming.pop_front().bytes if not _incoming.is_empty() else PackedByteArray()
func _get_available_packet_count() -> int: return _incoming.size()
func _get_packet_peer() -> int: return _incoming[0].peer if not _incoming.is_empty() else 0
func _get_packet_mode() -> MultiplayerPeer.TransferMode: return _incoming[0].mode if not _incoming.is_empty() else TRANSFER_MODE_RELIABLE
func _get_packet_channel() -> int: return _incoming[0].channel if not _incoming.is_empty() else 0
func _get_max_packet_size() -> int: return 65536
func _set_target_peer(value: int): _target = value
func _set_transfer_channel(value: int): _channel = value
func _get_transfer_channel() -> int: return _channel
func _set_transfer_mode(value: MultiplayerPeer.TransferMode): _mode = value
func _get_transfer_mode() -> MultiplayerPeer.TransferMode: return _mode
func _get_unique_id() -> int: return _id
func _is_server() -> bool: return _server
func _is_server_relay_supported() -> bool: return false
func _get_connection_status() -> MultiplayerPeer.ConnectionStatus: return _status
func _is_refusing_new_connections() -> bool: return _refuse
func _set_refuse_new_connections(value: bool):
 _refuse = value
 if _wire != null: _wire.refuse = value
func _disconnect_peer(id: int,_force: bool):
 if _wire != null: _wire.dropPeer(id)
func _close():
 _status = CONNECTION_DISCONNECTED
 _incoming.clear()
 if _wire != null:
  _wire.close()
  _wire = null
