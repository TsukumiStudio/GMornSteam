# GMornSteam

## 概要

Steam拡張（GodotSteam）が入っていない環境でも落ちないように、拡張へ触る場所を1つにまとめるGodotアドオン。

拡張の無いビルドで `Steam.〜` を直に書くとその1行で起動しなくなるため、触るのはこの部品だけにして、外へは「拡張が無くても必ず答える口」を出す。呼ぶ側に `if` を書かせない。

## 動作環境

- Godot 4.x（4.7で確認）
- [GodotSteam](https://godotsteam.com/)（無くても動く。そのとき不活性のまま）

## 何ができるか

- **無い環境で落ちない**。在り処に加えて `has_method()` も見るので、版の違う拡張でも落ちない。
- **呼ぶ側に分岐を書かせない**。`unlock_achievement()` は不活性なら何も起きない。`is_dlc_installed()` は不活性なら `false`、`open_store_page()` はブラウザへ落ちる。
- **保存先を勝手に分けない**。不活性のとき、識別子が取れないときは空を返す。拡張の有無で保存先が変わると、それまでの進行が見えなくなる。
- **切って確かめられる**。`GMORN_STEAM_DISABLED=1` を付ければ、拡張が入っていてもつながない状態を作れる。

## 使い方

### 1. 取り込む

アドオン一式をリポジトリ直下へ置いてある。取り込む側の `addons/gmorn_steam` へそのまま submodule として足せる。

```
git submodule add https://github.com/TsukumiStudio/GMornSteam.git addons/gmorn_steam
```

Godotのエディタで「プロジェクト設定 → プラグイン」から `GMornSteam` を有効にする。自動読み込みへ `GMornSteam` が登録される。

**リポジトリ直下に `project.godot` は置かない。** 置くとGodotがそこを別のプロジェクトと見なし、submoduleとして取り込んだ側の書き出しからフォルダごと外れる。

### 2. アプリ番号を書く

`project.godot` に足す。0 のままだと初期化しない。

```
[gmorn_steam]

app_id=480
```

リポジトリ直下の `steam_appid.txt` にも同じ番号を書く。手元でSteamクライアント経由でなく起動したとき、拡張はそのファイルから番号を読む。

### 3. 呼ぶ

```gdscript
var steam := get_node_or_null("/root/GMornSteam")
if steam != null:
    steam.unlock_achievement("FIRST_CLEAR")
```

実績の一覧はこの部品では持たない。どの実績があるかは作品ごとに違うので、呼ぶ側が持つ。

保存先を利用者ごとに分けるならこうなる。

```gdscript
func save_path() -> String:
    var steam := get_node_or_null("/root/GMornSteam")
    var sub := steam.save_subdirectory() if steam != null else ""
    return "user://".path_join(sub).path_join("save.json")
```

### 4. 動かし方を変える

| 項目 | プロジェクト設定 | 環境変数 | 既定 |
| --- | --- | --- | --- |
| アプリ番号 | `gmorn_steam/app_id` | — | `0`（初期化しない） |
| つながない | `gmorn_steam/disabled` | `GMORN_STEAM_DISABLED=1` | `false` |

### その他の口

- `ui_language()` は Steam クライアントの言語名を返す。未接続または未対応のときは空文字。

| 呼び出し | 何をするか |
| --- | --- |
| `active` | Steam が使えるか |
| `user_id` | 利用者の識別子。不活性なら空 |
| `persona_name` | 利用者の表示名。不活性なら空 |
| `unlock_achievement(api_name)` | 実績を解除して送る。不活性なら何も起きない |
| `is_dlc_installed(app_id)` | DLC を持っているか。不活性なら `false`（Steam を通さない起動では DLC が閉じる） |
| `open_store_page(app_id)` | ストアのページを Steam のオーバーレイで開く。不活性・オーバーレイ無しなら既定のブラウザで開く |
| `dlc_installed(app_id)` | 起動中に DLC が入ったときに流れる。不活性なら流れない |
| `save_subdirectory()` | 保存先に足す下の階層。不活性・識別子なしなら空 |
| `initialized_changed(active)` | 使えるようになったときに流れる |

### 手を入れる

`verify.sh` で、拡張が無い側での約束をヘッドレスで確かめる。

```
./verify.sh
```

## ライセンス

Unlicense（パブリックドメイン）。
