extends SceneTree
const Board = preload("res://scripts/board.gd")
const Peer = preload("res://scripts/eos_peer.gd")
const Session = preload("res://scripts/session.gd")
const Fixture = preload("res://tests/eos_transport_test.gd")
const SaveApp = preload("res://tests/pb_failure.gd")
const TICK = 1000.0/120.0
var errors = 0

class BusyGuest extends Session:
 var sends = 0
 func _send_admission_request() -> Error:
  sends += 1
  if sends == 1: return ERR_BUSY
  return super._send_admission_request()

class RefreshOnContact extends Fixture.Wire:
 func flush():
  for p in pending:
   if early_rejections >= 1 and p.from == "client" and p.to == "host" and not "client" in endpoints.host.visible_members:
    # Existing native callback refreshes the lobby details on an unknown peer's request.
    endpoints.host.visible_members = PackedStringArray(["host","client"])
    endpoints.host.room_members_changed.emit(endpoints.host.get_members())
  super.flush()

func check(ok: bool,label: String):
 print(("PASS " if ok else "FAIL ")+label)
 if not ok: errors += 1

func _initialize(): run.call_deferred()

func run():
 var board = Board.new(5,{"soft_drop":0.0})
 board._spawn(1)
 board.step(TICK,Board.SOFT)
 for tick in 1200:
  var mask = Board.SOFT
  if tick%12 == 0:
   var turn = [Board.CW,Board.CCW,Board.CCW,Board.CW][int(tick/12)%4]
   mask |= turn
  board.step(TICK,mask)
  if board.pieces > 0: break
 check(board.pieces == 1 and board.lock_resets == 15,"floor-kick cycle locks after the fifteen reset allowance")
 for method in ["hard","instant","finite","gravity"]:
  board = Board.new(3,{"soft_drop":0.0 if method=="instant" else 120.0})
  board._spawn(1)
  board.pos = Vector2i(3,25)
  board.rotate(1)
  board.grid[37][3] = 8
  board.grid[39].fill(8)
  board.grid[39][4] = 0
  for i in 2200:
   if method=="hard": board.step(TICK,Board.HARD)
   elif method=="gravity": board.step(TICK,0)
   else: board.step(TICK,Board.SOFT)
   if board.pieces > 0: break
  check(board.lines == 1 and board.b2b == -1 and board.label == "SINGLE",method+" produces ordinary single after vertical travel")
 board = Board.new()
 board._spawn(1)
 board.rotation = 1
 board.pos = Vector2i(3,37)
 board.grid[37][3] = 8
 board.grid[39].fill(8)
 board.grid[39][4] = 0
 board.last_rotate = true
 board.step(TICK,Board.HARD)
 check(board.b2b == 0 and board.label.contains("MINI"),"zero-distance hard drop preserves the final rotation")
 var app = SaveApp.new()
 root.add_child(app)
 app.config.set_value("sprint","best_ms",30000.0)
 board.completed = true
 board.elapsed = 24000.0
 app._finish_sprint(board)
 check(app.play_top.text.contains("COULD NOT SAVE") and app.config.get_value("sprint","best_ms")==30000.0,"failed record save preserves the prior record")
 app.reject_save = false
 app._finish_sprint(board)
 var fresh = ConfigFile.new()
 check(app.play_top.text.contains("NEW BEST") and fresh.load("user://preferences.cfg")==OK and fresh.get_value("sprint","best_ms")==24000.0,"record survives successful save and reload")
 board.elapsed = 23000.0
 app._finish_sprint(board)
 fresh.clear()
 check(fresh.load("user://preferences.cfg")==OK and fresh.get_value("sprint","best_ms")==23000.0,"second saved record replaces existing preferences")
 app.queue_free()
 await process_frame
 var wire = RefreshOnContact.new()
 wire.enforce_membership = true
 var hb = Fixture.Bridge.new(wire,"host")
 var cb = Fixture.Bridge.new(wire,"client")
 hb.visible_members = PackedStringArray(["host"])
 var host = Peer.new()
 var guest = Peer.new()
 host.start(true,"",hb)
 host.poll()
 host.poll()
 guest.start(false,host.room_code,cb)
 for i in 8:
  host.poll()
  guest.poll()
 guest._next_probe_at = 0
 for i in 4:
  guest.poll()
  host.poll()
 check(wire.early_rejections == 1 and guest.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING,"a stale host membership response permits a bounded retry")
 guest._next_probe_at = 0
 for i in 10:
  host.poll()
  guest.poll()
 check(guest.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED,"same guest session connects when membership catches up")
 host.close()
 guest.close()
 wire.endpoints.clear()
 var room = Session.new()
 root.add_child(room)
 var failures = []
 room.closed.connect(func(message): failures.append(message))
 room.online = true
 room._admission_started = 100
 room._poll_admission(101+Session.ADMISSION_TIMEOUT_MS)
 check(not room.online and failures.size()==1 and failures[0].contains("admission timed out"),"missing host admission ends the wait with a specific reason")
 room.queue_free()
 await check_admission_retry()
 print("FIX1 REGRESSION END: "+str(errors)+" failures")
 finish_after_cleanup.call_deferred()

func finish_after_cleanup():
 await process_frame
 await process_frame
 quit(1 if errors else 0)

func check_admission_retry():
 var bus = Fixture.Wire.new()
 var scopes = []
 var rooms = []
 var bridges = []
 for who in ["host","guest"]:
  var scope = Node.new()
  scope.name = who
  root.add_child(scope)
  var api = SceneMultiplayer.new()
  api.root_path = scope.get_path()
  set_multiplayer(api,scope.get_path())
  var room = Session.new() if who == "host" else BusyGuest.new()
  room.name = "Session"
  scope.add_child(room)
  room.net = Peer.new()
  room.transport_kind = "eos"
  room.hosting = who == "host"
  room.net.ready.connect(room._eos_connected)
  scopes.append(scope)
  rooms.append(room)
  bridges.append(Fixture.Bridge.new(bus,who))
 var host = rooms[0]
 var guest = rooms[1]
 host.net.start(true,"",bridges[0])
 for i in 3: await process_frame
 guest.net.start(false,host.room_code,bridges[1])
 for i in 16: await process_frame
 check(guest.sends == 1 and not guest._admitted and host.ready_peers.is_empty(),"initial admission send failure stays pending")
 guest._next_hello_at = 0
 for i in 16: await process_frame
 check(guest.sends == 2 and guest._admitted and host.ready_peers.size()==1,"retry reaches host and lobby acknowledgment stops retries")
 host.change_player(-1,"Host","keyboard",150,30)
 host.begin()
 for i in 10: await process_frame
 host.packet_counter = 19
 guest.packet_counter = 27
 guest._send_admission_request()
 for i in 10: await process_frame
 check(guest.running and guest.packet_counter==27 and host.packet_counter==19,"duplicate admission preserves ongoing match")
 guest.close_session()
 host.close_session()
 for scope in scopes:
  set_multiplayer(null,scope.get_path())
  scope.queue_free()
 bus.endpoints.clear()
