extends Node

## Steam 拡張（GodotSteam）へ触る唯一の場所。拡張が無い配布形態でも必ず答える。
##
## `Steam.〜` を直に書くと、拡張の無いビルドが起動しない。
## 在り処（`Engine.has_singleton()`）だけでなく `has_method()` も見る。版の違う
## 拡張では在るのに関数が無いことがある。

signal initialized_changed(active: bool)
## 起動中に DLC が入ったとき。不活性なら流れない。
signal dlc_installed(app_id: int)

const SETTINGS := preload("gmorn_steam_settings.gd")
const STORE_URL := "https://store.steampowered.com/app/%d"

## 拡張が無い、初期化に失敗した、切ってある、のいずれでも false。
var active := false
## 不活性なら空。
var user_id := ""
## 不活性なら空。
var persona_name := ""

var settings: RefCounted
var _steam: Object
## 検証で差し替える。既定は OS の既定ブラウザ。
var _open_url: Callable = OS.shell_open

func _ready() -> void:
	settings = SETTINGS.new()
	settings.load_from_environment()
	_initialize()

func _initialize() -> void:
	if settings.disabled:
		return
	if not Engine.has_singleton("Steam"):
		return
	_steam = Engine.get_singleton("Steam")
	if _steam == null or not _steam.has_method("steamInitEx"):
		return
	var result: Variant = _steam.callv("steamInitEx", [settings.app_id, true])
	# 返る形は版によって違う（辞書か真偽値）。
	if result is Dictionary:
		active = int((result as Dictionary).get("status", 1)) == 0
	else:
		active = bool(result)
	if not active:
		return
	if _steam.has_method("getSteamID"):
		user_id = str(_steam.call("getSteamID"))
	if _steam.has_method("getPersonaName"):
		persona_name = str(_steam.call("getPersonaName"))
	_connect_signals()
	initialized_changed.emit(true)

## Steam client language, independent of the current game's language.
func ui_language() -> String:
	if not active or _steam == null or not _steam.has_method("getSteamUILanguage"):
		return ""
	return str(_steam.call("getSteamUILanguage"))

## 不活性なら何も起きない。呼ぶ側に `if` を書かせない。
func unlock_achievement(api_name: String) -> void:
	if not active or api_name.is_empty():
		return
	if _steam == null or not _steam.has_method("setAchievement"):
		return
	_steam.call("setAchievement", api_name)
	# 解除しただけでは Steam へ送られない。
	if _steam.has_method("storeStats"):
		_steam.call("storeStats")

## 不活性なら false。Steam を通さず起動した版では DLC がすべて閉じる（持ち主かを確かめる手段が無い）。
func is_dlc_installed(app_id: int) -> bool:
	if not active or app_id <= 0:
		return false
	if _steam == null or not _steam.has_method("isDLCInstalled"):
		return false
	return bool(_steam.call("isDLCInstalled", app_id))

## Steam のオーバーレイでストアを開く。オーバーレイが使えなければ既定のブラウザで同じページを開く。
func open_store_page(app_id: int) -> void:
	if app_id <= 0:
		return
	if active and _steam != null and _overlay_enabled():
		if _steam.has_method("activateGameOverlayToStore"):
			_steam.call("activateGameOverlayToStore", app_id)
			return
		if _steam.has_method("activateGameOverlayToWebPage"):
			_steam.call("activateGameOverlayToWebPage", STORE_URL % app_id)
			return
	_open_url.call(STORE_URL % app_id)

## Steam クライアント外の起動や設定でオーバーレイが切れていると、呼んでも何も出ない。
## 起動直後の数秒はオーバーレイが掛かる前で false が返り、その間はブラウザで開く。
func _overlay_enabled() -> bool:
	if not _steam.has_method("isOverlayEnabled"):
		return true
	return bool(_steam.call("isOverlayEnabled"))

func _connect_signals() -> void:
	if _steam.has_signal("dlc_installed") and not _steam.is_connected("dlc_installed", _on_dlc_installed):
		_steam.connect("dlc_installed", _on_dlc_installed)

func _on_dlc_installed(app_id: int) -> void:
	dlc_installed.emit(app_id)

## 利用者ごとに分ける保存先の下の階層。不活性・識別子なしでは分けない。分けると
## 拡張の有無で保存先が変わり、それまでの進行が見えなくなる。
func save_subdirectory() -> String:
	if not active or user_id.is_empty():
		return ""
	return "steam/" + user_id
