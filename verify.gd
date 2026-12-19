extends SceneTree

## Steam 拡張が無い環境でも落ちず、必ず答えることを保証する。

const STEAM_PATH := "res://addons/gmorn_steam/gmorn_steam.gd"
const SETTINGS_PATH := "res://addons/gmorn_steam/gmorn_steam_settings.gd"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var service_script: GDScript = load(STEAM_PATH)
	var service: Node = service_script.new()
	root.add_child(service)
	await process_frame

	# 拡張が無ければ不活性で、識別子も表示名も空のまま。
	if not Engine.has_singleton("Steam"):
		assert(not service.active, "拡張が無いのに活性になっている")
		assert(service.user_id.is_empty(), "識別子が %s" % service.user_id)
		assert(service.persona_name.is_empty(), "表示名が %s" % service.persona_name)

	# 不活性なら保存先を分けない。
	if not service.active:
		assert(service.save_subdirectory().is_empty(),
			"不活性なのに %s へ分けている" % service.save_subdirectory())

	# 実績の通知は不活性でも落ちない。
	service.unlock_achievement("TEST_ACHIEVEMENT")
	service.unlock_achievement("")

	# 活性側の経路は拡張の無い環境では通らないので、値を差し替えて通す。
	var kept_active: bool = service.active
	var kept_user: String = service.user_id
	service.active = true
	service.user_id = "76561190000000000"
	assert(service.save_subdirectory() == "steam/76561190000000000",
		"利用者ごとの置き場が %s" % service.save_subdirectory())

	# 識別子が取れないときは分けない。
	service.user_id = ""
	assert(service.save_subdirectory().is_empty(), "識別子が無いのに分けている")

	# 活性でも拡張が無ければ実績の呼び出しで落ちない。
	service.user_id = kept_user
	service.unlock_achievement("TEST_ACHIEVEMENT")
	service.active = kept_active

	# DLC は不活性なら閉じ、ストアはブラウザで開く。
	var opened: Array[String] = []
	service._open_url = func(url: String) -> void: opened.append(url)
	service.active = false
	assert(service.ui_language().is_empty())
	assert(not service.is_dlc_installed(1234), "不活性なのに DLC が開いた")
	service.open_store_page(1234)
	service.open_store_page(0)
	assert(opened == ["https://store.steampowered.com/app/1234"], "ブラウザで開いた先が %s" % [opened])

	# 活性なら拡張へ渡す。拡張の代わりに偽物を差す。
	var fake := FakeSteam.new()
	var kept_steam: Object = service._steam
	service._steam = fake
	service.active = true
	assert(service.ui_language() == "japanese")
	assert(service.is_dlc_installed(1234), "持っている DLC が閉じた")
	assert(not service.is_dlc_installed(999), "持っていない DLC が開いた")
	assert(not service.is_dlc_installed(0), "番号 0 が開いた")
	opened.clear()
	service.open_store_page(1234)
	assert(fake.store == [1234] and opened.is_empty(), "オーバーレイへ渡っていない")
	service.open_store_page(0)
	assert(fake.store == [1234] and opened.is_empty(), "番号 0 でストアを開いた")
	# オーバーレイが切れていればブラウザ。
	fake.overlay = false
	service.open_store_page(1234)
	assert(opened == ["https://store.steampowered.com/app/1234"], "オーバーレイが無いのにブラウザで開かない")
	# 拡張の DLC 通知を中継する。
	var heard: Array[int] = []
	service.dlc_installed.connect(func(id: int) -> void: heard.append(id))
	service._connect_signals()
	service._connect_signals()
	fake.dlc_installed.emit(1234)
	assert(heard == [1234], "DLC の通知が中継されない（二重につながっても同じ）: %s" % [heard])
	# ストアの口が無い版ではウェブページの口へ。
	var web := FakeWebOnly.new()
	service._steam = web
	assert(service.ui_language().is_empty())
	opened.clear()
	service.open_store_page(1234)
	assert(web.pages == ["https://store.steampowered.com/app/1234"] and opened.is_empty(),
		"ウェブページの口へ渡っていない")
	service._steam = kept_steam
	service.active = kept_active

	# 切ってあれば、拡張があっても初期化しない。
	ProjectSettings.set_setting("gmorn_steam/disabled", true)
	ProjectSettings.set_setting("gmorn_steam/app_id", 480)
	var settings_script: GDScript = load(SETTINGS_PATH)
	var settings: RefCounted = settings_script.new()
	settings.load_from_environment()
	assert(settings.disabled, "切る設定が読めていない")
	assert(settings.app_id == 480, "アプリ番号が %d" % settings.app_id)
	var stopped: Node = service_script.new()
	root.add_child(stopped)
	await process_frame
	assert(not stopped.active, "切ってあるのに活性になった")

	print("拡張=%s 活性=%s" % [Engine.has_singleton("Steam"), service.active])
	print("GMORN STEAM VERIFY: PASS")
	quit(0)


class FakeSteam extends RefCounted:
	signal dlc_installed(app_id: int)

	var overlay := true
	var store: Array[int] = []

	func getSteamUILanguage() -> String:
		return "japanese"

	func isDLCInstalled(app_id: int) -> bool:
		return app_id == 1234

	func isOverlayEnabled() -> bool:
		return overlay

	func activateGameOverlayToStore(app_id: int) -> void:
		store.append(app_id)


class FakeWebOnly extends RefCounted:
	var pages: Array[String] = []

	func activateGameOverlayToWebPage(url: String) -> void:
		pages.append(url)
