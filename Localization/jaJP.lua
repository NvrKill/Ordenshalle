-- UTF-8 packed translations: escaped key<TAB>escaped value per line.
-- Escapes: \\, \t, \r, \n. Keep the final newline.
local _, OH = ...
OH.RegisterLocale("jaJP", [==[
 eigene / beworbene Gruppen	 自分のグループ／応募済み
 insgesamt	 合計
 offene Bewerbungen · nur Gilde	 保留中の応募 · ギルド限定
 sichtbare Gruppenausschreibungen	 表示中の募集
 · Bewerber: %d · Probezeit: %d (%d fällig)	 · 応募者：%d · 試用：%d（期限到来 %d）
%d Einträge	%d 件
%d Mitglieder · %d Yards	%d 人 · %d ヤード
%d durch Stufenfilter ausgeblendet	レベルフィルターで %d 件非表示
%d online / %d Charaktere	オンライン %d / キャラクター %d
%s online von %d Charakteren · %d Spieler · %d mit Addon	オンライン %s / キャラクター %d · プレイヤー %d · アドオン利用 %d
/oh – Fenster · /oh profil · /oh gruppe · /oh dungeon · /oh gruppe <wofür> · /oh karte (Position teilen an/aus) · /oh sync · /oh syncui · /oh sicherheit · /oh status · /oh assistent · /oh diagnose	/oh – ウィンドウ · /oh profile · /oh dungeon · /oh gruppe <テキスト> · /oh map（共有切替）· /oh sync · /oh syncui · /oh security · /oh status · /oh wizard · /oh diagnose · /oh language [locale]
0 angezeigt	表示 0 件
14 Tage ignorieren	14 日間無視
@Name hervorheben	@名前 のメンションを強調
AS_ABSENT	欠席
AS_ACCEPTED	承認済み
AS_ALLOW	閲覧許可／従来の編集
AS_APPLICANT	応募者
AS_ATTENDED	参加済み
AS_AWARD	DKP 付与
AS_BALANCE	公開済み手動台帳残高
AS_CANCEL	キャンセル
AS_CLEAR_LOCAL	ローカルコピーを削除
AS_CONFIRM	このデータセット（または空の置換データ）をゲーム標準のオフィサーチャンネルに公開しますか？チャンネルの全受信者が閲覧できます。非公開メモは除外され、原本は変更されません。
AS_DECLINED	拒否済み
AS_DENY	範囲の権限を拒否
AS_DIAG	待機メッセージ：%d / 受信ページ：%d / %d
AS_DONATION	寄付
AS_EXPENSE	支出
AS_FAILED	不合格
AS_INCOME	収入
AS_INHERIT	従来の編集／閲覧不可
AS_LOOT	戦利品
AS_NEW	新規
AS_NONE	なし
AS_NO_ACCESS	アクセス不可：ゲーム標準のオフィサー権限とランクへの明示的な許可が必要です。
AS_NO_DATA	最新の公開スナップショットがありません。ギルドマスターに公開を依頼するか、コピーを要求してください。
AS_OPENING	開始残高
AS_PASSED	合格
AS_PUBLISH	コピーを公開
AS_QUEUED	ローカルで受理／待機中
AS_RECRUIT_SUM	応募者 %d · 試用中 %d
AS_REJECTED	未受理／後で再試行
AS_REQUEST	コピーを要求
AS_REVERSAL	取消仕訳
AS_REVIEW	審査中
AS_REVOKE	空のコピーを公開
AS_ROWS	件の記録
AS_SCOPE	ランクの権限範囲
AS_SPEND	DKP 減算
AS_TITLE	役員同期
AS_TRIAL	試用期間
AS_VOID	取消済み
AS_WARNING	読み取り専用コピー。公開するとゲーム標準のオフィサーチャンネルに名前と記録詳細を共有します。UI 権限は暗号化ではありません。非公開メモは除外。原本は変更されません。
AS_raid	レイド記録
AS_recruitment	募集
AS_treasury	ギルド会計
Abgelehnt	拒否済み
Abgleich mit der Gilde gestartet.	ギルド同期を開始しました。
Abklingzeit	クールダウン
Abklingzeiten	クールダウン
Ablehnen / entfernen	拒否／削除
Abwesend bis	不在期限
Abwesenheit beenden	不在を終了
Abwesenheiten	不在
Addon-Status	アドオン状態
Aktion	操作
Aktion nicht möglich. Eingaben und Rechte prüfen.	操作できません。入力と権限を確認してください。
Aktive Gruppen	募集中のグループ
Aktive Suche: 	募集中：
Aktivitäten	活動
Aktualisieren	更新
Aktuelle Version	現在のバージョン
Alcaz Prison	アルカズの監獄
Alchemy	錬金術
Alle Charaktere	全キャラクター
Alle Fächer	全タブ
Alle Klassen	全クラス
Alle Rollen	全ロール
Alle Skillungen	全専門化
Alle Stufen anzeigen	全レベルを表示
Alle aufklappen	すべて展開
Alle zuklappen	すべて折りたたむ
Alliance	アライアンス
Als Main festlegen	メインに設定
Als gelesen markieren	既読にする
Andere Version	異なるバージョン
Anderes Ziel:	別の目的地：
Angefragt	申請済み
Angenommen	承認済み
Ankündigungen	お知らせ
Ankündigungen: %d (%d ungelesen) · Abwesend: %d	告知：%d（未読 %d）· 不在：%d
Annehmen	承認
Ansicht konnte nicht geladen werden.	このページを読み込めませんでした。
Anteil	割合
Anz.	件数
Anzahl	数量
Anzeigedauer (Sek.)	表示時間（秒）
Arkan	秘術
Assistent	設定ウィザード
Auf Wunschlisten	希望リスト内
Auf die Wunschliste	ウィッシュリストに追加
Ausführen	実行
Auswahl	選択
Auswertung	表示
Automatisch	自動
BL_DEPOSIT	預け入れ
BL_EMPTY	まだ記録がありません。ギルドバンクと標準ログを開くか、ログを同期してください。
BL_GOLD	ゴールド
BL_INFO	28日間 · 公開タブは共有、非公開はローカル · 概算時刻
BL_LOCAL	ローカル
BL_LOG	銀行ログ
BL_MOVE	移動
BL_REPAIR	修理
BL_STOCK	銀行の在庫
BL_SYNC	ログを同期
BL_TIME	時刻（概算）
BL_WITHDRAW	引き出し
Bei Twinks den Main zeigen	サブにメイン名を表示
Bei kleinen Bildschirmen wird die Oberfläche automatisch verkleinert.	小さな画面では UI が自動縮小されます。
Berechtigungen pro Gildenrang	ギルドランク別権限
Bereit	準備完了
Beruf	職業スキル
Berufe	職業スキル
Betroffen	対象
Bewerben	申請
Bewerbung	応募
Bewerbung derzeit nicht möglich.	現在は応募できません。
Bewerbung nicht mehr verfügbar oder Rolle voll.	応募できないか、ロール枠が埋まっています。
Bewerbungen	申請
Bewerbungen und Entscheidungen melden	申請と結果を通知
Bis zu fünf Ankündigungen pro Autor; 30 Tage sichtbar.	作成者ごとに最大5件の告知。30日間表示。
Bitte Dungeons, Levelbereich und Spielstil prüfen.	ダンジョン、レベル範囲、プレイスタイルを確認してください。
Blackmaw Hold	ブラックモウ砦
Blacksmithing	鍛冶
Burg Schattenfang	シャドウファング砦
CO_ASSIGN	割り当て
CO_ASSIGNEE	キャラクターのフルネーム。空欄で割当解除
CO_BOARD	掲示板
CO_BOARD_HINT	ギルド向け公開投稿。機密情報を含めないでください。
CO_BODY	説明
CO_CLEAR	履歴を消去
CO_COMPLETE	完了
CO_DELETE	削除
CO_DONE	完了
CO_ENDS	終了
CO_ENTRIES	件
CO_ERROR	操作が拒否されました。項目と権限を確認してください。
CO_FAVORITE	お気に入りに追加
CO_FAVORITES	お気に入り
CO_FAVORITES_HINT	お気に入りはローカルのみ。項目の更新で登録が解除されます。
CO_FIELD_TITLE	タイトル
CO_HISTORY	通知
CO_HISTORY_HINT	任意のローカル通知履歴（100件、30日）。プロフィールコメントを含む場合があります。チャットの記録は行いません。
CO_HISTORY_OFF	履歴を無効化
CO_HISTORY_ON	履歴を有効化
CO_LIBRARY	資料室
CO_LIBRARY_HINT	ギルド向け公開記事、ヒント、ガイド。許可された作成者のみ。
CO_LOADING	ギルド名簿を読み込み中です。
CO_MILESTONE	実績
CO_MILESTONE_HINT	公開の表彰と節目。許可された作成者のみ。
CO_NEW	新規
CO_OPEN	未完了
CO_OPTIONS	セミコロン区切りの2～4項目（7日間）
CO_POLL	投票
CO_POLL_HINT	匿名ではありません。投票内容はアドオンメッセージに含まれます。選択肢2–4個、7日間。
CO_PUBLISH	公開
CO_REOPEN	再開
CO_SAVE	保存
CO_SAVED	操作が完了しました。
CO_SUMMARY	投票：%d · タスク：%d · お気に入り：%d · 通知：%d
CO_SYNC	同期を要求
CO_TASK	タスク
CO_TASK_HINT	共有タスクを作成し、志願者を受け付け、作成者として割当または完了します。
CO_TITLE	コミュニティ
CO_UNASSIGNED	未割り当て
CO_UNFAVORITE	お気に入りから削除
CO_VOLUNTEER	志願する
CO_VOLUNTEERS	志願者
CO_VOTE	投票
CO_VOTE_FIELD	選択肢の番号を入力（1～4）
CO_WITHDRAW	取り消す
Charakter	キャラクター
Charaktere	キャラクター
Chronik	年代記
City of Dalaran	ダラランの街
Classic Warcraft	クラシック Warcraft
Client-Sprache	クライアント言語
Cooking	料理
DB_EXTERNAL	ギルド外のパーティメンバー：%d 人
DB_LOC_Alcaz Prison	ダストワロウ湿地
DB_LOC_Blackmaw Hold	アズシャラ
DB_LOC_Burg Schattenfang	シルバーパインの森
DB_LOC_City of Dalaran	アルタラック山脈
DB_LOC_Das Verlies	ストームウィンド
DB_LOC_Der Flammenschlund	オルグリマー
DB_LOC_Die Höhlen des Wehklagens	バーレンズ
DB_LOC_Die Tiefschwarze Grotte	アシェンヴェイル
DB_LOC_Die Todesminen	ウェストフォール
DB_LOC_Die Versunkene Stadt	ストラングルソーン谷
DB_LOC_Düsterbruch Nord	フェララス
DB_LOC_Düsterbruch Ost	フェララス
DB_LOC_Düsterbruch West	フェララス
DB_LOC_Excavation Site: Wetlands	湿地
DB_LOC_Gnomeregan	ダン・モロ
DB_LOC_Hall of Thanes	ダン・モロ（アイアンフォージ）
DB_LOC_Hügel von Razorfen	バーレンズ
DB_LOC_Kral von Razorfen	バーレンズ
DB_LOC_Krol'dok Stronghold	河川地帯
DB_LOC_Maraudon	デソレイス
DB_LOC_Obere Schwarzfelsspitze	ブラックロック山
DB_LOC_Ruins of Lordaeron	ティリスファル
DB_LOC_Scharlachrote Bibliothek	ティリスファル
DB_LOC_Scharlachrote Waffenkammer	ティリスファル
DB_LOC_Scharlachroter Friedhof	ティリスファル
DB_LOC_Scharlachrotes Kloster – Kathedrale	ティリスファル
DB_LOC_Scholomance	西プレイグランド
DB_LOC_Schwarzfelstiefen	ブラックロック山
DB_LOC_Shaper's Terrace	ウンゴロ・クレーター
DB_LOC_Stratholme Dienstbotentor	東プレイグランド
DB_LOC_Stratholme Haupttor	東プレイグランド
DB_LOC_Uldaman	バッドランズ
DB_LOC_Untere Schwarzfelsspitze	ブラックロック山
DB_LOC_Versunkener Tempel	悲しみの沼
DB_LOC_Zul’Farrak	タナリス
DB_OCCUPIED	枠：%d/5
DB_PARTY_LISTING	募集：%d/5 枠 · 未選択ロール %d 件
DB_PARTY_STATUS	パーティ検出：%s · 他のメンバー：%d
DB_ROLE_ASSIGN_PROMPT	%s のロールを割り当ててください。
DB_ROLE_CHECK	ロール確認
DB_ROLE_LATER	後で
DB_ROLE_PENDING	ロール選択待ち
DB_ROLE_PICK	ロールを選択
DB_ROLE_PROMPT	%s がパーティ募集を掲載しました。どのロールを担当しますか？
DB_ROLE_QUERY	保留中のロール確認はありません。パーティデータを要求しました。
DB_ROLE_SENT	ロール選択を送信しました。グループ一覧で確認をお待ちください。
DB_ROLE_UNAVAILABLE	ロールが利用できないか、パーティが変更されました。
DD (offen)	DPS（未指定）
Darstellung	外観
Das Verlies	ストッケード
Das geflickte Schild	継ぎはぎの盾
Dashboard	ダッシュボード
Datenabgleich starten	同期を開始
Datenschutz / Rechte …	プライバシー / 権限 …
Datum	日付
Deckkraft	不透明度
Deine Bewerbungsrolle	応募時のロール
Deine Rolle	自分のロール
Der Dungeonbrowser ist in einem separaten Fenster geöffnet.	ダンジョン検索は別ウィンドウで開いています。
Der Flammenschlund	レイジファイア峡谷
Der Metkrug	蜂蜜酒のジョッキ
Design	テーマ
Die Höhlen des Wehklagens	嘆きの洞窟
Die Tiefschwarze Grotte	ブラックファゾムの深淵
Die Todesminen	デッドマイン
Die Versunkene Stadt	沈んだ都市
Die ewige Sanduhr	永遠の砂時計
Ding! Level	レベルアップ！ レベル
Discord und Geburtstag teilen	Discord名と誕生日を共有
Disziplin	規律
Druide	ドルイド
Du bist in keiner Gilde.	ギルドに所属していません。
Dungeon	ダンジョン
Dungeonbrowser	ダンジョン検索
Dungeonbrowser …	ダンジョン検索…
Dungeons auswählen (Mehrfachauswahl)	ダンジョン選択（複数可）
Dämonologie	悪魔学
Düsterbruch	ダイアモール
Düsterbruch Nord	ダイアモール（北）
Düsterbruch Ost	ダイアモール（東）
Düsterbruch West	ダイアモール（西）
EC_ADD	記録を追加
EC_AMOUNT	金額（ゴールド）
EC_ASSIGNED	割当済み
EC_ASSIGNED_TO_YOU	製作依頼が割り当てられました
EC_BALANCE	帳簿残高（ローカル）
EC_CANCELLED	取消
EC_COMPLETED	完了
EC_CONTRIBUTORS	記録上の主な寄付者
EC_CRAFTER	製作者
EC_DEMAND	素材需要
EC_DONATION	寄付
EC_ECONOMY	ギルド経済
EC_ERROR	操作できません。入力、権限、同期を確認してください。
EC_ERR_CRAFTER	有効なギルドキャラクター名を入力してください。
EC_ERR_ITEM	無効なアイテムです。ID を入力するか、リンクを貼り付けるか、バッグからドラッグしてください。
EC_ERR_QTY	1～1,000,000 の整数を入力してください。
EC_ERR_READY	ギルド名簿の準備ができていません。
EC_ERR_RIGHTS	この操作を行う権限がありません。
EC_ERR_SEND	送信が拒否されたか待機列に追加できませんでした。再試行してください。
EC_ERR_SLOTS	5 枠すべて使用中です。先に既存の項目を削除してください。
EC_ERR_STATUS	有効な注文ステータスを選択してください。
EC_EXPENSE	支出
EC_FUNDED	申告資金
EC_GOAL	目標（ゴールド）
EC_HINT_demand	ギルドの素材依頼。アクセス可能な銀行タブのみ集計します。
EC_HINT_ledger	このキャラクター専用の手動台帳。実際の所持金ではなく、記録は送信されません。
EC_HINT_order	ギルドの依頼。依頼者が状態と製作者を管理し、自動製作や支払いは行いません。
EC_HINT_project	ギルドのプロジェクト。資金は作成者の手動申告であり、実際の銀行残高ではありません。
EC_HINT_wish	既存の個人希望リストはギルドに共有されます。数量 0 で自分の希望を削除します。
EC_INCOME	収入
EC_ITEM	アイテム ID / リンク
EC_KNOWN_CRAFTERS	既知の製作者
EC_LEDGER	帳簿（ローカル）
EC_LOCAL_PROJECT	同名プロジェクトのローカル記録
EC_MISSING	残り
EC_MISSING_VISIBLE	需要から表示在庫を引いた数
EC_MY_WISH	自分の希望
EC_NEW_demand	新しい素材リクエスト
EC_NEW_order	新しい製作注文
EC_NEW_project	新しいプロジェクト
EC_NO_SEND_ERROR	このセッションで失敗なし
EC_OPEN	募集中
EC_OPENING	期首残高
EC_OPEN_ORDER_QTY	未割当の製作依頼数量
EC_ORDERS	制作依頼
EC_ORDER_INPUT_HELP	アイテム ID やリンクを入力、またはバッグのアイテムを欄へドラッグします。確定割当には「割当済み」を選択。未割当の注文では製作者は任意です。
EC_PENDING_COUNT	ゲーム API に未送信：%d
EC_PERSON	キャラクター名
EC_PRIVATE_NOTE	非公開メモ
EC_PROJECTS	プロジェクト
EC_PROJECT_REF	プロジェクト名（任意）
EC_PUBLIC_HELP	種類・作成者ごとに最大5件。有効期間90日。メモはギルドに公開されます。
EC_PUBLIC_NOTE	公開メモ
EC_PUBLIC_PENDING	ローカルに保存しました。送信に失敗しました。再同期してください。
EC_PUBLIC_QUEUED	ローカルに保存しました。ギルドへの送信を要求しました（配信未確認）。
EC_QTY	数量
EC_RETRY_FAILED	一部の項目を送信できませんでした。ローカル保存済み。再試行してください。
EC_RETRY_QUEUED	再送を要求しました（配信未確認）。
EC_REVERSAL	取消仕訳
EC_REVERSE	記録を取り消す
EC_SAVED	変更を保存しました。
EC_STATUS_LINE	経済：保留 %d 件、最後の送信失敗：%s
EC_STOCK	表示中の銀行在庫
EC_SUMMARY	プロジェクト：%d · 依頼：%d · 注文：%d · 希望品：%d
EC_SYNC_RECENT	直前に同期を要求済みです。オンラインの作成者を待っています（120 秒間隔）。
EC_SYNC_REQUESTED	同期を要求しました。オンラインの作成者が応答でき、結果は自動表示されます。
EC_TOAST_SETTING	製作依頼の割当を通知
EC_TOTAL_WISH	依頼合計
EC_TRANSPORT_CODE	技術コード：%s
EC_TYPE	記録タイプ
EC_WISHES	ウィッシュリスト
EC_WISH_HELP	アイテム ID またはリンクを入力。数量 0 で希望を削除します。
Eigene Suche beenden	自分の募集を終了
Ein Satz über dich (sieht die Gilde in der Liste):	自己紹介の一文（ギルドに公開）：
Einladen	招待
Einstellungen werden pro Charakter gespeichert.	設定はキャラクターごとに保存されます。
Eintrag schreiben	記録を書く
Elementar	エレメンタル
Enchanting	付呪
Engineering	工学
Entfernen	削除
Entspannt	のんびり
Ereignis	イベント
Erweiterte Tooltips	拡張ツールチップ
Ewiges Wappen	永遠の紋章
Excavation Site: Wetlands	発掘現場：湿地
Fach	タブ
Farmrun	ファーム
Fehlend	不足
Fehler	エラー
Fenster & Design	ウィンドウとテーマ
Fenster bei Kampfbeginn ausblenden	戦闘開始時にウィンドウを隠す
Fensterlayout zurücksetzen	配置をリセット
Fensterposition und Größe fixieren	ウィンドウ位置とサイズを固定
Fensterverwaltung	ウィンドウ管理
Fernkampf-DD	遠隔DPS
Fertig	完了
Feuer	炎
First Aid	応急処置
Fishing	釣り
Flüstern	ささやき
Freiwillige Meldung an die Gilde; ohne Grund. Die Frist gilt nur für diesen Charakter.	ギルドへの任意の通知。理由は共有されません。期間はこのキャラクターにのみ適用。
Frost	氷
Furor	狂怒
Gebrechen	苦痛
Gegenstand	アイテム
Gekreuzte Klingen	交差する刃
Gerade auf / Zuletzt	現在／最終確認
Gespeicherten Gildenchat weitergeben	保存済みギルドチャットを共有
Gezinkter W20	いかさま d20
Gildenbank	ギルド銀行
Gildenchat	ギルドチャット
Gildenchat lokal speichern (30 Tage)	ギルドチャットをローカル保存（30日間）
Gildenchat-Log	ギルドチャットログ
Gildenchronik	ギルド年代記
Gildeninfos im Spieler-Tooltip	プレイヤーツールチップにギルド情報
Gildenkarte	ギルドマップ
Gildenliste wird geladen.	ギルド名簿を読み込み中です。
Gildenmeister	ギルドマスター
Gildenmitglieder	ギルドメンバー
Gildenverwaltung	ギルド管理
Gildenwappen …	ギルド紋章…
Gildenweit sichtbar. Nur berechtigte Mitglieder veröffentlichen.	ギルドに公開。許可されたメンバーのみ投稿できます。
Gildies auf der Karte	マップ上のギルドメンバー
Gildies auf der Minimap zeigen	ミニマップにギルドメンバーを表示
Gildies auf der Weltkarte zeigen	世界地図にギルドメンバーを表示
Gleichgewicht	バランス
Gnomeregan	ノームレガン
Grund	理由
Gruppe ausschreiben	グループ掲載
Gruppe erstellen	グループ作成
Gruppen finden	グループ検索
Gruppenleiter	グループリーダー
Gruppensuchen der Gilde (mein Levelbereich)	ギルドのグループ募集（自分のレベル帯）
HERALD_ON_CHARACTER	キャラクター：
HQ_ALT_OF	サブのメイン
HQ_BUFFERS	受信バッファ
HQ_CALENDAR	月間カレンダー
HQ_CAL_HINT	括弧内の数字はイベント数です。現地時刻はPCのタイムゾーンを使用します。タイムゾーンの切替で編集画面がリセットされます。
HQ_CANCELLED	置換されたタイマー
HQ_CHUNKS	保留チャンク
HQ_DROPPED	破棄された送信
HQ_ERRORS	捕捉されたエラー
HQ_EXECUTED	実行済みタイマー
HQ_FRI	金
HQ_INVALID_MAIN	メインを保存できませんでした。
HQ_IS_MAIN	これがメインです
HQ_LATER	後で
HQ_LOCAL	現地時間
HQ_LOCAL_HELP	イベントを選択または作成。現地時刻を YYYY-MM-DD HH:MM で入力します。夏時間切替で曖昧または存在しない時刻は UTC で入力してください。
HQ_LOCAL_START	開始（現地時刻）
HQ_MAIN_QUESTION	メインキャラクター（任意）
HQ_MEMORY	アドオンメモリ
HQ_MESSAGES	待機メッセージ
HQ_MON	月
HQ_NO_EVENTS	この日の予定はありません。
HQ_PRINT	チャットに表示
HQ_PRIVACY_HINT	共有は任意です。設定で変更できます。
HQ_PROFILE_COMMENT	プロフィールコメント（任意）
HQ_QA_HINT	セッション内の測定値です。必要に応じて更新。CPU プロファイリングは無効です。
HQ_RECEIVED	受信メッセージ
HQ_ROLE_QUESTION	希望ロール（任意）
HQ_SAT	土
HQ_SAVE_SETUP	設定を保存
HQ_SELECT_DAY	日付を選択
HQ_SELECT_EVENT	イベントを選択して参加登録を開きます。
HQ_SELECT_MAIN	メインを選択…
HQ_SENT	送信パケット
HQ_SERIES	+3 週間（UTC）
HQ_SERIES_DONE	シリーズ：作成 %d 件、既存 %d 件。
HQ_SERIES_PARTIAL	シリーズ停止：作成 %d 件、既存 %d 件。イベント上限と日付を確認してください。
HQ_SETUP_DONE	設定を保存しました。/oh で Ordenshalle を開きます。
HQ_SHARE_POSITION	自分の位置をギルドに共有
HQ_SHARE_PROFILE	自分のプロフィールをギルドに共有
HQ_SUN	日
HQ_THROTTLED	レート制限
HQ_THU	木
HQ_TIMERS	予定タイマー
HQ_TODAY	今日
HQ_TUE	火
HQ_UTC	UTC
HQ_WED	水
HQ_WELCOME	Ordenshalle へようこそ
Hall of Thanes	族長の広間
Hauptoverlay (HUD)	メインオーバーレイ (HUD)
Heiler	ヒーラー
Heilig	ホーリー
Herauslösen	切り離す
Herbalism	薬草学
Herold	伝令
Hersteller (mit Addon)	製作者（アドオン利用）
Hexenmeister	ウォーロック
Horde	ホード
Hybrid	ハイブリッド
Hügel von Razorfen	レイザーフェン・ダウンズ
I18N_ACTIVE	アクティブ（7 / 14 / 30 日）
I18N_ALT	サブ
I18N_ALTS	サブキャラクター
I18N_AVG_ILVL	平均アイテムレベル
I18N_AVG_LEVEL	平均レベル
I18N_CURRENT	現在
I18N_DIAG_COPY	診断レポートをコピー
I18N_DIAG_HINT	名前やチャット内容を含まない診断レポートです。Ctrl+C でコピー。
I18N_GROWTH	ギルド（記録、7 / 30 日）
I18N_ILVL_GROUPS	アイテムレベル帯
I18N_KNOWN_SPEC	既知の専門化
I18N_OFFLINE	オフライン
I18N_STAT_HINT	* プレイヤー数は既知のメインとサブの関連から推定。役割は推定または自己申告です。
I18N_UNKNOWN_LANGUAGE	不明な言語です。/oh language で選択してください。
Ich	個人
Inaktiv:	非アクティブ：
Inscription	碑文
Integrieren	ドッキング
Interface & Overlay	インターフェースとオーバーレイ
Interne Notiz (lokal)	内部メモ（ローカル）
Ja, das ist mein Main	はい、メインです
Jewelcrafting	宝飾細工
Jäger	ハンター
Kampf	戦闘
Kein Bestand. Bank öffnen; nur freigegebene Fächer werden geteilt.	在庫なし。銀行を開いてください。共有済みタブのみ同期されます。
Keine Aktivitäten vorhanden	活動なし
Keine Ergebnisse	結果なし
Keine Gilde	ギルドなし
Keine Gilde.	ギルドなし。
Keine aktive Abwesenheit	有効な不在通知なし
Keine aktiven Gruppen	募集中のグループなし
Keine eigene aktive Suche.	自分の有効な募集はありません。
Keine weiteren Details.	追加情報はありません。
Keiner	なし
Klasse	クラス
Klasse / Rolle	クラス / ロール
Klicks durch Overlays erlauben	クリック透過を許可
Kommentar	コメント
Kommentar / Biete	コメント／提供
Kontakt	連絡先
Kral von Razorfen	レイザーフェン・クラウル
Krieger	ウォリアー
Krol'dok Stronghold	クロルドクの要塞
Krone/Schild für Gildenmeister und Offiziere	ギルドマスターとオフィサーに王冠／盾
Leatherworking	革細工
Leitung	リーダー
Lesebestätigung senden	既読確認を送信
Lesebestätigungen	既読確認
Letzte Aktivitäten	最近の活動
Letzte Ansicht merken	最後のページを記憶
Letzte Änderung	最終更新
Level	レベル
Level von / bis:	レベル下限／上限：
Level vor dem Namen	名前の前にレベルを表示
Level-Rennen	レベル競争
Levelbereich	レベル帯
Linksklick: Ordenshalle · Rechtsklick: Menü	左クリック：Ordenshalle · 右クリック：メニュー
Lokale Spielerakten und vorhandene Gildenchronik. Rangänderungen erfolgen weiterhin manuell.	ローカルメンバー記録と既存のギルド年代記。ランク変更は引き続き手動です。
MAP_QUEUED	位置を待機列に追加
MAP_SEND_FAILED	位置送信失敗
MAP_SENT	位置をゲームに渡しました
MAP_SHARE_HINT	有効化した場合のみ共有。ダンジョン／レイド内では共有しません。/oh mapstatus で状態表示。
MAP_SHARE_OFF	位置共有無効
MAP_STATUS	マップ：現在のギルド位置 %d 件 · 自分の共有：%s · マップ提供元準備：%s
MAP_UNAVAILABLE	位置取得不可（インスタンスまたはクライアント API）
MAP_VIEW_HINT	位置共有が有効で座標を取得できるメンバーのみ表示します。
MAP_WAITING	まだ位置を送信していません
MG_ACCEPTED	承認
MG_DECLINED	却下
MG_EVENT_join	加入
MG_EVENT_leave	脱退
MG_EVENT_level	レベルアップ
MG_EVENT_rank	ランク変更
MG_FAILED	不合格
MG_NEW	新規
MG_NONE	なし
MG_PASSED	合格
MG_REVIEW	審査中
MG_TRIAL	試用中
Magier	メイジ
Main	メイン
Main / Twink zuordnen …	メイン／サブを関連付け…
Maraudon	マラウドン
Maximal 12 Ziele auswählen.	目的地は最大12件まで選択できます。
Maximieren / Wiederherstellen	最大化 / 復元
Mehr Details über Eure Gruppe (optional):	グループ詳細（任意）：
Mein Main …	自分のメイン…
Mein Profil	自分のプロフィール
Mein Profil bearbeiten	プロフィールを編集
Mein Profil …	自分のプロフィール…
Mein persönliches Profil teilen	自分のプロフィールを共有
Meine Abwesenheit	自分の不在
Meine Gruppe	自分のグループ
Meine Position auf der Gildenkarte teilen	ギルドマップに自分の位置を共有
Meine Position mit der Gilde teilen	ギルドに現在地を共有
Meldung bei Levelaufstieg	レベルアップを通知
Meldung, wenn Gildies offline gehen	ギルドメンバーのログアウトを通知
Meldung, wenn Gildies online kommen	ギルドメンバーのログインを通知
Meucheln	暗殺
MicroBar	MicroBar
Minimieren	最小化
Mining	採掘
Mitglied auswählen	メンバーを選択
Mitglieder	メンバー
Modern Dark	モダンダーク
Nachricht	メッセージ
Nahkampf-DD	近接DPS
Name	名前
Namen in Klassenfarbe	クラスカラーで名前を表示
Navigation ein-/ausklappen	ナビゲーション開閉
Navigation einklappen	ナビゲーションを折りたたむ
Neu	新規
Neue Ankündigung	新しい告知
Neue Bewerbung	新規申請
Neue Gruppenausschreibung	新規グループ募集
Neuer Bewerber	新規応募者
Nicht mehr in Gruppe	パーティから離脱
Normal	通常
Nur Mains	メインのみ
Nur Online	オンラインのみ
Nur der Gildenmeister kann das Wappen festlegen.	ギルドマスターのみ紋章を選択できます。
Nur lokal gespeichert. Keine automatische Einladung oder Beförderung.	ローカル保存のみ。自動招待や昇格は行いません。
Obere Schwarzfelsspitze	ブラックロック尖塔上層
Offen	保留中
Offizier …	オフィサー…
Offiziere	オフィサー
Offiziersnotiz	オフィサーメモ
Offline zeigen	オフラインを表示
Online	オンライン
Online-Mitglieder	オンラインメンバー
Optionen	設定
Orden	ギルド
Ordenshalle %s · /oh hilfe zeigt alle Befehle	Ordenshalle %s · /oh help で全コマンド表示
Ordenshalle · Datenschutz und Berechtigungen	Ordenshalle · プライバシーと権限
Ordenshalle öffnen/schließen	Ordenshalle を開閉
Ordenshalle – Dungeonbrowser	Ordenshalle – ダンジョン検索
Ordensradar	ギルドレーダー
Ordenssymbole auf Namensplaketten	ネームプレートにギルド紋章
Overlay-Layout zurücksetzen	レイアウトをリセット
Overlay-Positionen fixieren	位置を固定
Overlays im Kampf ausblenden	戦闘中に非表示
Overlays in Instanzen ausblenden	インスタンス内で非表示
PROF_COOLDOWN_HINT	職業スキル画面を開いたときにクールダウンを取得します。
PROF_DATA_HINT	主要職業はギルド名簿と同期データに基づきます。レシピと副職業は共有データが必要です。各職業を一度開いてください。
PROF_NO_CRAFTERS	製作者が見つかりません
PROF_QUERY_HINT	ゲームにギルド製作者を照会中…
PROF_READY	準備完了
PROF_SEARCH_HINT	%d 件 · クリックで Blizzard に製作者を照会（アドオン未使用者を含む）。
Paladin	パラディン
Passende Dungeongruppen melden	条件に合うダンジョングループを通知
Persönlicher Datenschutz	個人のプライバシー
Position teilen	位置を共有
Position teilen: 	位置共有：
Positionsfreigabe	位置共有
Priester	プリースト
Probezeit	試用期間
Probezeit:	試用期間：
Profil	プロフィール
Profil zeigen	プロフィール表示
Profil öffnen	プロフィールを開く
QA_MEMORY	アドオンメモリ：%.1f KiB
QA_MEMORY_UNKNOWN	アドオンメモリ：取得不可
QA_PANELS	読込済みタブ：%d / %d
QA_QUEUE	待機メッセージ：%d | 残り断片：%d | 受信バッファ：%d
QA_TIMERS	タイマー予約：%d | 置換：%d | 実行：%d | エラー：%d
QA_TITLE	パフォーマンス診断
QA_TRANSPORT	送信：%d | 受信：%d | 制限：%d | 破棄：%d
Quelle	出典
Questlauf	クエスト周回
RE_ABSENT	欠席
RE_AGENDA	カレンダー／予定表
RE_ALL	すべてのイベント（過去を含む）
RE_ATTENDED	参加済み
RE_AWARD	DKP を付与
RE_CANCEL_EVENT	イベントを中止
RE_CAPACITY	タンク／ヒーラー／DPS
RE_CHOOSE	選択
RE_CONFIRMED	確定（ロール枠）
RE_D	ダメージ
RE_DAMAGE	DPS
RE_DATE	開始（UTC）
RE_DUNGEON	ダンジョン
RE_DURATION	所要時間（分）
RE_ERROR	操作が拒否されました。項目、権限、接続を確認してください。
RE_EVENT_NAME	イベント名
RE_H	ヒーラー
RE_HEALERS	ヒーラー
RE_HELP	イベントを選択、または許可があれば作成。日時：YYYY-MM-DD HH:MM UTC。ロール枠合計1–40。メモは公開されます。
RE_ITEM	アイテム ID
RE_JOURNAL	レイド記録（ローカル）
RE_LOCAL_ONLY	ローカル記録のみ。ギルド同期なし。
RE_LOOT	戦利品記録済み
RE_MAYBE	未定
RE_NEW	新規／クリア
RE_NEW_EVENT	新しいギルドイベント
RE_NO	不参加
RE_NOTE	メモ
RE_NO_CREATE	イベントを管理する権限がありません。
RE_NO_EVENT	イベント未選択
RE_PERSON	キャラクター（フルネーム）
RE_POINTS	DKP ポイント
RE_RAID	レイド
RE_READY	準備完了
RE_REMINDER	ギルドイベントが15分以内に始まります
RE_REMINDERS	レイド通知
RE_REPEAT	7日後に繰り返す
RE_RESPONSE	回答
RE_ROLE	ロール
RE_ROSTER	参加登録
RE_RSVP	回答を送信
RE_SAVE	保存
RE_SAVED	操作が完了しました。
RE_SELECT_EVENT	先にカレンダーでイベントを選択してください。
RE_SOCIAL	ギルドイベント
RE_SPEND	DKP 消費
RE_STATS	統計を更新
RE_SUMMARY	今後のギルドイベント %d 件 · UTC 時刻
RE_SYNC	リクエストを同期
RE_T	タンク
RE_TANKS	タンク
RE_TITLE	レイドとイベント
RE_TYPE	種類
RE_UPCOMING	今後のイベント
RE_VOID	記録を無効化
RE_VOIDED	無効化済み
RE_WAITLIST	待機リスト
RE_YES	参加
Radar-Reichweite (Yards)	レーダー範囲（ヤード）
Raidbereit	レイド準備完了
Raidbereit (Selbstauskunft)	レイド準備完了（自己申告）
Rang	ランク
Rang auswählen	ランク選択
Rang setzen	ランク設定
Rang-Regeln	ランクルール
Rassen-Icon vor dem Namen	名前の前に種族アイコン
Rechte …	権限…
Rechtsklick: auf die Wunschliste	右クリック：希望リストに追加
Rekrutierung	募集
Rekrutierungsbedarf	募集状況
Rezept	レシピ
Rezept oder Gegenstand suchen …	レシピやアイテムを検索 …
Rolle	ロール
Rolle (automatisch oder manuell)	ロール（自動または手動）
Rollen basieren auf bekannten Skillungen und Selbstauskünften.	ロールは判明している専門化と自己申告に基づきます。
Rollenverteilung der Mains	メインのロール分布
Ruins of Lordaeron	ローデロンの廃墟
SYNC_ACK_HINT	ACK = メッセージ処理済み、全体の一致は保証しません。右クリック：直接同期。監査はローカル。
SYNC_BUSY	同期相手の探索はすでに進行中です。
SYNC_DATA_COUNTS	プロフィール：%d · レシピ：%d · 関連付け：%d · 年代記：%d · 銀行タブ：%d\n待機列：%d · ACK 待ち：%d · 確認済み：%d · 再試行：%d · 失敗：%d · 拒否：%d · 競合：%d
SYNC_DIRECT	%s との直接同期を要求しました。
SYNC_DIRECT_NONE	直接同期できる相手がいません。
SYNC_DISCOVERING	同期相手の探索を要求しました。応答待ち。
SYNC_FULL_PROMPT	同期相手に全記録を再要求しますか？ローカルデータは削除されません。
SYNC_NEW_VERSION	新しいバージョンを検出：%s
SYNC_NO_GUILD	ギルドなし。
SYNC_NO_PEERS	接続可能なアドオン利用者がいません。メンバーのログイン後に再試行してください。
SYNC_PARTNERS	同期相手を発見し、データ交換を要求しました。
SYNC_SEND_FAILED	同期要求を待機列に追加できませんでした。
SYNC_START	開始
SYNC_STATUS_COUNTS	既知：%d / %d · 同一バージョン：%d · その他：%d · 不明：%d\n同期相手：%d · 最終受信：%s · 最終 ACK：%s
SYNC_WAIT_ROSTER	ギルド名簿が未準備です。更新を要求しました。
Schaden	ダメージ
Schamane	シャーマン
Scharlachrote Bibliothek	スカーレット修道院（図書館）
Scharlachrote Waffenkammer	スカーレット修道院（武器庫）
Scharlachroter Friedhof	スカーレット修道院（墓地）
Scharlachrotes Kloster – Kathedrale	スカーレット修道院（大聖堂）
Schatten	シャドウ
Schließe zuerst deine aktive Suche.	先に有効な募集を終了してください。
Schließen	閉じる
Schnell	高速
Schnelle Gruppensuche …	クイックグループ検索…
Scholomance	スカロマンス
Schurke	ローグ
Schutz	防御
Schwarzfelstiefen	ブラックロック深淵
Shaper's Terrace	造形者のテラス
Sicherung erstellen	バックアップ作成
Skillung	専門化
Skillung: Automatisch	専門化：自動
Skinning	皮剥ぎ
Speichern	保存
Spieler	プレイヤー
Spieler & Twinks	プレイヤーと別キャラ
Spielerakten	メンバー記録
Spielstil	プレイスタイル
Sprache	言語
Sprache gespeichert. /reload zum Anwenden.	言語を保存しました。/reload で適用します。
Später	後で
Status	状態
Stratholme Dienstbotentor	ストラソルム（通用口）
Stratholme Haupttor	ストラソルム（正門）
Stufe	レベル
Stufen (ca.)	レベル（目安）
Suche beenden	募集終了
Sync	同期
Sync: %d ausstehend · %d bekannte Kontakte	同期：保留 %d · 既知の連絡先 %d
Synchronisationscenter · Protokoll 3	同期センター · プロトコル 3
T / H / DD	タンク／ヒール／DPS
Tage (0–90)	日（0–90）
Tage (1–90)	日（1–90）
Tailoring	裁縫
Tank	タンク
Teilnehmer / Bewerber	メンバー／応募者
Testbenachrichtigung	テスト通知
Tierherrschaft	ビーストマスタリー
Titel	タイトル
Toast-Benachrichtigungen	ポップアップ通知
Ton bei @Erwähnung	@メンション時の音
Tooltips & Button	ツールチップとボタン
Treffsicherheit	射撃
Twink von …	サブのメイン…
Twinks:	サブ：
Typ	種類
Täuschung	隠密
Töne für Meldungen	通知音
UI-Skalierung	UIスケール
Uldaman	ウルダマン
Unbekannt	不明
Untere Schwarzfelsspitze	ブラックロック尖塔下層
Vergeltung	報復
Verpassten Gildenchat abrufen / anzeigen	見逃したギルドチャットを取得／表示
Verpassten Gildenchat beim Einloggen zeigen	ログイン時に見逃したギルドチャットを表示
Verstärkung	強化
Versunkener Tempel	沈んだ寺院
Verwaltung	管理
Veröffentlichen	公開
Voicechat	ボイスチャット
Vollabgleich …	完全同期…
Vorschlag	提案
Vorschläge	提案
Waffen	武器
Wappen an der Minimap	ミニマップの紋章
Wappen für die ganze Gilde	ギルド全体の紋章
Was spielst du am liebsten?	何をプレイするのが好きですか？
Weitere Statistiken (aktuelle Auswahl)	その他の統計（現在の選択）
Wer	誰
Wieder integrieren	再ドッキング
Wiederherstellen …	復元…
Wiederherstellung	回復
Wilder Kampf	野性戦闘
Willkommen	ようこそ
Wirtschaft	経済
WoW-Sprachchat	WoW ボイスチャット
Wunsch	希望
Wunsch löschen	希望アイテムを削除
Wunschliste der Gilde	ギルドのウィッシュリスト
Wähle eine Gruppe aus der Liste aus.	一覧からグループを選択してください。
Wähle eine Rolle und trete einer Gilde bei.	ロールを選択し、ギルドに加入してください。
Wähle links jemanden aus.	左側でキャラクターを選択してください。
Zeit	時刻
Zerstörung	破壊
Ziehen: verschieben	ドラッグで移動
Ziele für bekannte Main-Rollen. Unbekannte Skillungen werden separat ausgewiesen.	判明しているメインのロール目標。不明な専門化は別表示されます。
Zone / Zuletzt	ゾーン／最終確認
Zuletzt online	最終ログイン
Zul’Farrak	ズルファラック
Zurückziehen	取り消す
Zusage im Browser ≠ WoW-Einladung. Rechtsklick auf Spieler öffnet das Profil.	承認しても WoW の招待は送られません。プレイヤーを右クリックするとプロフィールが開きます。
an	オン
aus	オフ
gerade eben	たった今
gestern	昨日
ist offline	オフライン
ist online	オンライン
unbekannt	不明
vor %d Min.	%d 分前
vor %d Monaten	%d か月前
vor %d Std.	%d 時間前
vor %d Tagen	%d 日前
|cffff5050Aus der Gilde entfernen|r	|cffff5050ギルドから除名|r
Änderung gespeichert.	変更を保存しました。
Überleben	サバイバル
Übersicht	概要
„Gilde kann herstellen“ und Gildenbank im Item-Tooltip	アイテムツールチップにギルド製作・銀行情報
]==])
