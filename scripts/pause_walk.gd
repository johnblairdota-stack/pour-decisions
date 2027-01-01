## Dev `--pausewalk`: for the rl_pause set scene (tools/replay/scenes.txt). 20 s into the pour
## the Smoko menu opens as a person's Start would (the game pauses), moves down its rows, opens
## Settings, Sound and Swap jobs in turn, and goes back to work, a page every couple of seconds.
## It prints "[autotest] pause walk: <page>" at each, for the take's trigger. It drives the
## real pause menu (pause.gd), and nothing else.
extends Node

const START := 20.0         # s into the pour
const ROW_T := 0.7          # s on each row
const PAGES := [["main", 4], ["settings", 6], ["sound", 4], ["swap", 3]]

var game
var _t := -1.0
var _step := 0
var _row := 0
var _row_t := 0.0

func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS     # (it runs on while the menu has the game paused)

func _process(delta: float) -> void:
	if game == null or game.pause_menu == null:
		return
	if _t < 0.0:
		if game.phase == "pour" and float(game.phase_t) > START:
			_t = 0.0
			game.pause_menu.toggle(1)
			_open(0)
		return
	if _step >= PAGES.size():
		return
	_row_t += delta
	if _row_t < ROW_T:
		return
	_row_t = 0.0
	_row += 1
	if _row < int(PAGES[_step][1]):
		game.pause_menu._select(_row)
		return
	_step += 1
	if _step < PAGES.size():
		_open(_step)
	else:
		game.pause_menu.close()
		print("[autotest] pause walk: back to work")

func _open(i: int) -> void:
	var page: String = PAGES[i][0]
	if game.pause_menu._page != page:
		game.pause_menu._build_page(page)
	_row = 0
	game.pause_menu._select(0)
	print("[autotest] pause walk: %s" % page)
