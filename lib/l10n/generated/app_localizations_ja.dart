// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Kikite';

  @override
  String get commonCancel => 'キャンセル';

  @override
  String get commonSave => '保存';

  @override
  String get commonDelete => '削除';

  @override
  String get commonClose => '閉じる';

  @override
  String get commonOk => 'OK';

  @override
  String get commonDone => '完了';

  @override
  String get commonRetry => '再試行';

  @override
  String get commonConfirm => '確認';

  @override
  String get commonEdit => '編集';

  @override
  String get commonCreate => '作成';

  @override
  String get commonAdd => '追加';

  @override
  String get commonRemove => '削除';

  @override
  String get commonReset => 'リセット';

  @override
  String get commonSearch => '検索';

  @override
  String get commonRefresh => '更新';

  @override
  String get commonPlay => '再生';

  @override
  String get commonPause => '一時停止';

  @override
  String get commonShuffle => 'シャッフル';

  @override
  String get commonQueue => 'キュー';

  @override
  String get commonNext => '次へ';

  @override
  String get commonPrevious => '前へ';

  @override
  String get commonBack => '戻る';

  @override
  String get commonContinue => '続行';

  @override
  String get commonClear => 'クリア';

  @override
  String get commonCopy => 'コピー';

  @override
  String get commonCopied => 'コピーしました';

  @override
  String get commonShare => '共有';

  @override
  String get commonDownload => 'ダウンロード';

  @override
  String get commonDownloaded => 'ダウンロード済み';

  @override
  String get commonDownloading => 'ダウンロード中';

  @override
  String get commonApply => '適用';

  @override
  String get commonAuto => '自動';

  @override
  String get commonNone => 'なし';

  @override
  String get commonAll => 'すべて';

  @override
  String get commonUnknown => '不明';

  @override
  String get commonLoading => '読み込み中…';

  @override
  String get commonError => 'エラー';

  @override
  String get commonOffline => 'オフライン';

  @override
  String get commonOnline => 'オンライン';

  @override
  String get commonSeeAll => 'すべて表示';

  @override
  String get commonPlayAll => 'すべて再生';

  @override
  String get commonShuffleAll => 'すべてシャッフル';

  @override
  String get commonSignOut => 'サインアウト';

  @override
  String get commonConnect => '接続';

  @override
  String get commonDisconnect => '切断';

  @override
  String get navHome => 'ホーム';

  @override
  String get navSearch => '検索';

  @override
  String get navLibrary => 'ライブラリ';

  @override
  String get navDownloads => 'ダウンロード';

  @override
  String get navStats => '統計';

  @override
  String get navListeningStats => '再生統計';

  @override
  String get navSettings => '設定';

  @override
  String get navOnzoku => 'Onzoku';

  @override
  String get navLocalLibrary => 'ローカルライブラリ';

  @override
  String get navPlaylists => 'プレイリスト';

  @override
  String get navAlbums => 'アルバム';

  @override
  String get navArtists => 'アーティスト';

  @override
  String get navGenres => 'ジャンル';

  @override
  String get navFavorites => 'お気に入り';

  @override
  String get navSongs => '曲';

  @override
  String get navRadio => 'ラジオ';

  @override
  String get navQueue => 'キュー';

  @override
  String get navLyrics => '歌詞';

  @override
  String get navNowPlaying => '再生中';

  @override
  String get navBack => '戻る';

  @override
  String get navForward => '進む';

  @override
  String get navCollapseSidebar => 'サイドバーを折りたたむ';

  @override
  String get navExpandSidebar => 'サイドバーを展開';

  @override
  String get navToggleRightPanel => 'キューと歌詞パネルを切り替え';

  @override
  String get navSearchPlaceholder => '曲、アルバム、アーティストを検索…';

  @override
  String get navListenAlong => '一緒に聴く';

  @override
  String get navWorkspaces => 'ワークスペース';

  @override
  String get navLocalFoldersMode => 'ローカルフォルダ';

  @override
  String get homeGoodMorning => 'おはようございます';

  @override
  String get homeGoodAfternoon => 'こんにちは';

  @override
  String get homeGoodEvening => 'こんばんは';

  @override
  String get homeQuickPicks => 'クイックピック';

  @override
  String get homeRecentlyPlayed => '最近再生した曲';

  @override
  String get homeRecentlyAdded => '最近追加した項目';

  @override
  String get homeMostPlayed => 'よく再生する曲';

  @override
  String get homeFavoriteTracks => 'お気に入りの曲';

  @override
  String get homeRandomAlbums => 'アルバムを発見';

  @override
  String get homePinnedPlaylists => 'プレイリスト';

  @override
  String get homeEmptyTitle => 'ライブラリの準備ができました';

  @override
  String get homeEmptySubtitle => '再生を始めると、あなた向けのホームフィードが作成されます。';

  @override
  String get homeLocalEmptyTitle => 'ローカルの音楽が見つかりません';

  @override
  String get homeLocalEmptySubtitle => '設定で音楽フォルダを追加すると、オフラインで閲覧・再生できます。';

  @override
  String get searchHint => '曲、アルバム、アーティスト、プレイリストを検索…';

  @override
  String get searchTracks => '曲';

  @override
  String get searchAlbums => 'アルバム';

  @override
  String get searchArtists => 'アーティスト';

  @override
  String get searchPlaylists => 'プレイリスト';

  @override
  String get searchNoResults => '一致する結果がありません';

  @override
  String searchNoResultsFor(String query) {
    return '「$query」の検索結果はありません';
  }

  @override
  String get searchRecent => '最近の検索';

  @override
  String get searchClearHistory => '履歴をクリア';

  @override
  String get searchFilterAll => 'すべて';

  @override
  String get searchFilterDownloaded => 'ダウンロード済み';

  @override
  String get libraryTitle => 'ライブラリ';

  @override
  String get librarySongs => '曲';

  @override
  String get libraryAlbums => 'アルバム';

  @override
  String get libraryArtists => 'アーティスト';

  @override
  String get libraryPlaylists => 'プレイリスト';

  @override
  String get libraryGenres => 'ジャンル';

  @override
  String get libraryFolders => 'フォルダ';

  @override
  String get libraryStarred => 'お気に入り';

  @override
  String get librarySortBy => '並び替え';

  @override
  String get librarySortTitle => 'タイトル';

  @override
  String get librarySortArtist => 'アーティスト';

  @override
  String get librarySortAlbum => 'アルバム';

  @override
  String get librarySortYear => '年';

  @override
  String get librarySortRecent => '追加日順';

  @override
  String get librarySortMostPlayed => '再生回数順';

  @override
  String get libraryViewGrid => 'グリッド表示';

  @override
  String get libraryViewTable => 'テーブル表示';

  @override
  String get libraryEmpty => 'まだ何もありません';

  @override
  String trackCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲',
      zero: '0曲',
    );
    return '$_temp0';
  }

  @override
  String albumCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countアルバム',
      zero: '0アルバム',
    );
    return '$_temp0';
  }

  @override
  String folderCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countフォルダ',
      zero: '0フォルダ',
    );
    return '$_temp0';
  }

  @override
  String get actionPlayNext => '次に再生';

  @override
  String get actionAddToQueue => 'キューに追加';

  @override
  String get actionAddToPlaylist => 'プレイリストに追加';

  @override
  String get actionRemoveFromPlaylist => 'プレイリストから削除';

  @override
  String get actionGoToAlbum => 'アルバムへ移動';

  @override
  String get actionGoToArtist => 'アーティストへ移動';

  @override
  String get actionStartRadio => 'ラジオを開始';

  @override
  String get actionInstantMix => 'インスタントミックス';

  @override
  String get actionSongInfo => '曲の情報';

  @override
  String get actionEditTags => 'タグを編集';

  @override
  String get actionStarTrack => 'お気に入りに追加';

  @override
  String get actionUnstarTrack => 'お気に入りから削除';

  @override
  String get actionCreatePlaylist => '新規プレイリスト';

  @override
  String get actionRenamePlaylist => 'プレイリスト名を変更';

  @override
  String get actionDeletePlaylist => 'プレイリストを削除';

  @override
  String get playlistNameHint => 'プレイリスト名';

  @override
  String get downloadsTitle => 'ダウンロード';

  @override
  String get downloadsActive => '進行中';

  @override
  String get downloadsCompleted => '完了';

  @override
  String get downloadsQueued => '待機中';

  @override
  String get downloadsFailed => '失敗';

  @override
  String get downloadsClearAll => 'すべてクリア';

  @override
  String get downloadsPauseAll => 'すべて一時停止';

  @override
  String get downloadsResumeAll => 'すべて再開';

  @override
  String get downloadsEmptyTitle => 'ダウンロード済みの曲はありません';

  @override
  String get downloadsEmptySubtitle => 'アルバムやプレイリスト、曲をダウンロードしてオフラインで再生できます。';

  @override
  String get downloadsOfflineMode => 'オフラインモード';

  @override
  String get downloadsOfflineModeSubtitle => 'この端末にキャッシュされた曲のみを表示・再生します';

  @override
  String get downloadsWifiOnly => 'Wi-Fi 接続時のみダウンロード';

  @override
  String get downloadsAutoSync => 'ダウンロードを自動同期';

  @override
  String get playerNothingPlaying => '再生していません';

  @override
  String get playerUpNext => '次に再生';

  @override
  String get playerQueueEmpty => 'キューは空です';

  @override
  String get playerClearQueue => 'キューをクリア';

  @override
  String get playerSaveAsPlaylist => 'プレイリストとして保存';

  @override
  String get playerRepeatOff => 'リピートオフ';

  @override
  String get playerRepeatAll => '全曲リピート';

  @override
  String get playerRepeatOne => '1曲リピート';

  @override
  String get playerShuffleOn => 'シャッフルオン';

  @override
  String get playerShuffleOff => 'シャッフルオフ';

  @override
  String get playerLyrics => '歌詞';

  @override
  String get playerNoLyrics => '歌詞がありません';

  @override
  String get playerSyncedLyrics => '同期歌詞';

  @override
  String get playerPlainLyrics => '通常歌詞';

  @override
  String get playerSearchLyrics => '歌詞を検索';

  @override
  String get playerAudioSpecs => 'オーディオ仕様';

  @override
  String get playerSleepTimer => 'スリープタイマー';

  @override
  String get playerEqualizer => 'イコライザー';

  @override
  String get playerVolume => '音量';

  @override
  String get playerMute => 'ミュート';

  @override
  String get playerUnmute => 'ミュート解除';

  @override
  String get playerExpand => 'プレーヤーを拡大';

  @override
  String get playerCollapse => 'プレーヤーを縮小';

  @override
  String get playerCast => 'キャスト';

  @override
  String get playerLayouts => 'プレーヤーレイアウト';

  @override
  String get playerVisualizer => 'オーディオビジュアライザー';

  @override
  String get onboardingWelcome => 'Kikite へようこそ';

  @override
  String get onboardingSubtitle =>
      'Onzoku または OpenSubsonic 音楽サーバーに接続するか、ローカルフォルダから直接再生できます。';

  @override
  String get onboardingConnectServer => 'サーバーに接続';

  @override
  String get onboardingLocalFolders => 'ローカルフォルダから再生';

  @override
  String get onboardingLocalFoldersSubtitle =>
      'サーバー不要 — この端末内の音楽ファイルを直接スキャンします';

  @override
  String get onboardingServerUrl => 'サーバー URL';

  @override
  String get onboardingUsername => 'ユーザー名';

  @override
  String get onboardingPassword => 'パスワード';

  @override
  String get onboardingSignIn => 'サインイン';

  @override
  String get onboardingTestConnection => '接続テスト';

  @override
  String get onboardingAddFolder => '音楽フォルダを追加';

  @override
  String get onboardingRescanFolders => 'フォルダを再スキャン';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsCategoryServer => 'サーバーとアカウント';

  @override
  String get settingsCategoryLocalLibrary => 'ローカルライブラリ';

  @override
  String get settingsCategoryAppearance => '外観';

  @override
  String get settingsCategoryPlayerLayouts => 'プレーヤーとレイアウト';

  @override
  String get settingsCategoryPlayback => '再生とオーディオ';

  @override
  String get settingsCategoryDownloads => 'ダウンロードとキャッシュ';

  @override
  String get settingsCategoryDiscord => 'Discord Rich Presence';

  @override
  String get settingsCategoryAdvanced => '詳細設定';

  @override
  String get settingsCategoryAbout => 'このアプリについて';

  @override
  String get settingsNoServerConnected => 'サーバー未接続';

  @override
  String get settingsLocalFoldersBadge => 'ローカルフォルダ';

  @override
  String get settingsNoFoldersAdded => 'フォルダ未追加';

  @override
  String get settingsConnected => '接続済み';

  @override
  String get settingsRichPresence => 'Rich Presence';

  @override
  String get settingsAdvancedDesktopSubtitle => '拡張機能、ショートカット、ログ';

  @override
  String get settingsAdvancedMobileSubtitle => '拡張機能、ログ、診断';

  @override
  String get settingsLanguage => '言語';

  @override
  String get settingsLanguageSubtitle => 'Kikite の表示言語を選択するか OS の言語設定に従います';

  @override
  String get languageSystem => 'システム設定に従う';

  @override
  String get settingsFollowSystemTheme => 'システムのライト/ダークに追従';

  @override
  String get settingsFollowSystemThemeSubtitle =>
      'OS の外観変更に合わせて選択したライト・ダークテーマを自動で切り替えます';

  @override
  String get settingsTheme => 'テーマ';

  @override
  String get settingsThemeSubtitle => 'Kikite 全体のベースカラーパレットを選択します';

  @override
  String get settingsLightModeTheme => 'ライトモードのテーマ';

  @override
  String get settingsLightModeThemeSubtitle => 'システムがライトモードのときに使用します';

  @override
  String get settingsDarkModeTheme => 'ダークモードのテーマ';

  @override
  String get settingsDarkModeThemeSubtitle => 'システムがダークモードのときに使用します';

  @override
  String get settingsAccentColor => 'アクセントカラー';

  @override
  String get settingsAccentColorFallbackSubtitle =>
      'OS が動的アクセントカラーを提供しない場合の代替シードカラー';

  @override
  String get settingsAccentColorSubtitle => '選択中のコントロールやインジケーター、フォーカスの強調色';

  @override
  String get settingsBackgroundAmbience => '背景アンビエンス';

  @override
  String get settingsBackgroundAmbienceSubtitle =>
      '詳細画面やプレーヤー背面にアートワーク由来の背景を適用します';

  @override
  String get settingsTvMode => 'TV / 大画面モード';

  @override
  String get settingsTvModeSubtitle => 'テレビや大画面向けの D-pad 操作インターフェース';

  @override
  String get settingsCustomTitleBar => 'カスタムタイトルバー（フレームレス）';

  @override
  String get settingsCustomTitleBarSubtitle =>
      'OS のウィンドウ枠を非表示にし、上部バーで移動・最小化・最大化・終了を行います。';

  @override
  String get settingsCustomTitleBarRestart =>
      '新しいタイトルバースタイルを適用するには Kikite を再起動してください。';

  @override
  String get settingsTransparentWindow => '透過ウィンドウ';

  @override
  String get settingsTransparentWindowSubtitle =>
      'デスクトップでウィンドウ背景を半透明にします（すべてのテーマとコンポジタのぼかしに対応）';

  @override
  String get settingsWindowOpacity => 'ウィンドウの不透明度';

  @override
  String settingsWindowOpacitySubtitle(int percent) {
    return 'ウィンドウ透過有効時の背景不透明度（$percent%）';
  }

  @override
  String get settingsMinimizeToTray => 'システムトレイに最小化';

  @override
  String get settingsMinimizeToTraySubtitle =>
      'ウィンドウを閉じても Kikite をシステムトレイで実行し続けます';

  @override
  String get settingsTopSearchBar => 'デスクトップ上部検索バー';

  @override
  String get settingsTopSearchBarSubtitle => 'デスクトップ画面の上部にフローティング検索バーを表示します';

  @override
  String get settingsDynamicAppIcon => 'ダイナミックアプリアイコン';

  @override
  String get settingsDynamicAppIconSubtitle =>
      'ランチャーアイコンをアクセントカラーに合わせます（変更時に一時的に更新されます）';

  @override
  String get tvNowPlaying => '再生中';

  @override
  String get tvLibrary => 'ライブラリ';

  @override
  String get tvSearch => '検索';

  @override
  String get tvSettings => '設定';

  @override
  String get tvExitTvMode => 'TV モードを終了';

  @override
  String get tvPressOkToPlay => 'OK を押して再生';

  @override
  String get settingsSearchHint => '設定を検索…';

  @override
  String get settingsCategoryServerDesc => '接続中のサーバー、アカウント、ライブラリスキャン、共有を管理します。';

  @override
  String get settingsCategoryLocalLibraryDesc =>
      'この端末のローカル音楽フォルダ、スキャン、M3U プレイリストを管理します。';

  @override
  String get settingsCategoryAppearanceDesc =>
      'テーマ、アクセントカラー、アンビエンス、ウィンドウ外観を設定します。';

  @override
  String get settingsCategoryPlayerLayoutsDesc =>
      'プリセット、サブレイアウト、アスペクト比、配色、共有、プレーヤー表示設定。';

  @override
  String get settingsCategoryPlaybackDesc =>
      'ストリーミング音質、ReplayGain、クロスフェード、イコライザー、出力デバイス、スリープタイマー。';

  @override
  String get settingsCategoryDownloadsDesc => '保存先、容量上限、Wi-Fi ルール、オフライン曲の管理。';

  @override
  String get settingsCategoryDiscordDesc => 'デスクトップ向けローカル IPC Rich Presence。';

  @override
  String get settingsCategoryAdvancedDesc =>
      'OpenSubsonic プロトコル拡張、キーボードショートカット、診断ログ、歌詞準拠チェック。';

  @override
  String get settingsCategoryAboutDesc => 'アプリバージョン、自動アップデート、プロジェクトリンク。';

  @override
  String get settingsManageLocalFolders => 'ローカル音楽フォルダを管理';

  @override
  String get settingsManageLocalFoldersSubtitle =>
      'この端末上のフォルダを追加、有効化、再スキャン、削除します';

  @override
  String get settingsConnectRemoteServer => 'リモートサーバーに接続';

  @override
  String get settingsConnectRemoteServerSubtitle =>
      'サーバーを切り替えるか、Onzoku / OpenSubsonic サーバーを追加します';

  @override
  String get settingsAccount => 'アカウント';

  @override
  String get settingsAccountSubtitle => 'ユーザー名、メールアドレス、パスワードを管理します';

  @override
  String get settingsLibraryScanStatus => 'ライブラリスキャン状況';

  @override
  String get settingsLibraryScanStatusSubtitle => 'インデックス済みの曲数を確認し、スキャンを実行します';

  @override
  String get settingsUploadMusic => '音楽をアップロード';

  @override
  String get settingsUploadMusicSubtitle => '音声ファイルやアーカイブをサーバーに送信します';

  @override
  String get settingsManageShares => '共有を管理';

  @override
  String get settingsManageSharesSubtitle => '共有メディアリンクの確認、コピー、取り消しを行います';

  @override
  String get settingsApiKeys => 'API キー';

  @override
  String get settingsApiKeysSubtitle => 'アカウント用の個人 API キーを作成・失効します';

  @override
  String get settingsPairTvDevice => 'TV / デバイスをペアリング';

  @override
  String get settingsPairTvDeviceSubtitle => '別の画面に表示された 6 文字のペアリングコードを承認します';

  @override
  String get settingsOpenInKikiteApp => 'Kikite アプリで開く';

  @override
  String get settingsOpenInKikiteAppSubtitle => 'ネイティブアプリでこのサーバーにサインインします';

  @override
  String get settingsServerAdmin => 'サーバー管理';

  @override
  String get settingsServerAdminSubtitle => '概要、スキャン、ユーザー、キー、音響解析、トランスコード、ログ';

  @override
  String get settingsSignOutSubtitle => 'サーバーを削除して現在のセッションを終了します';

  @override
  String get settingsOnzokuManager => 'Onzoku マネージャー';

  @override
  String get settingsOnzokuManagerSubtitle =>
      '専用の Onzoku タグ編集、アップロード、音響解析、サーバーツールに切り替えます';

  @override
  String get settingsConnectedServer => '接続中のサーバー';

  @override
  String get settingsLocalFoldersActiveSubtitle =>
      'ローカルフォルダを使用中 — リモートサーバーへ切り替えまたは接続';

  @override
  String get settingsSwitchServersSubtitle => 'サーバー接続の切り替え、追加、編集を行います';

  @override
  String get settingsMusicFolders => '音楽フォルダ';

  @override
  String get settingsRescanFolder => 'フォルダを再スキャン';

  @override
  String get settingsRemoveFolder => 'フォルダを削除';

  @override
  String get settingsLocalFoldersManageTitle => 'ローカル音楽フォルダ';

  @override
  String get settingsLocalFoldersManageSubtitle => 'オフライン再生用の端末内フォルダを管理します';

  @override
  String get settingsAddFolderSubtitle =>
      'この端末上のフォルダを選択またはドロップして音楽ファイルをインデックス化します';

  @override
  String get settingsRescanLocalLibrary => 'ローカルライブラリを再スキャン';

  @override
  String get settingsRescanLocalLibrarySubtitle =>
      '設定済みのローカルフォルダから新規・更新された曲をスキャンします';

  @override
  String get settingsImportM3u => 'M3U プレイリストをインポート';

  @override
  String get settingsImportM3uSubtitle =>
      '.m3u または .m3u8 プレイリストをローカル音楽にインポートします';

  @override
  String get settingsLayoutsTitle => 'レイアウト';

  @override
  String get settingsSubLayoutsTitle => 'サブレイアウト (_)';

  @override
  String get settingsSubLayoutsSubtitle => '他のレイアウト内のレイアウトボタンから呼び出されます';

  @override
  String get settingsPlayerDisplayOptions => 'プレーヤー表示オプション';

  @override
  String get settingsDefaultSidePanelTab => 'デフォルトのサイドパネルタブ';

  @override
  String get settingsDefaultSidePanelTabSubtitle =>
      '拡大プレーヤーのサイドパネルを開いたときに最初に表示するタブ';

  @override
  String get settingsShowInlineAudioSpecs => 'オーディオ仕様をインライン表示';

  @override
  String get settingsShowInlineAudioSpecsSubtitle =>
      'コーデック、サンプルレート、ビット深度、ビットレートをプレーヤー上に表示します';

  @override
  String get settingsShowPersistentBottomBar => '常時表示ボトムバー';

  @override
  String get settingsShowPersistentBottomBarSubtitle =>
      '下部の再生コントロールとシークバーを常に表示します';

  @override
  String get settingsShowSidePanel => 'サイドパネルを表示（キュー / 歌詞）';

  @override
  String get settingsShowSidePanelSubtitle => 'ワイド画面でアートワークの横にサイドパネルを表示します';

  @override
  String get settingsShowAmbientVisualizer => 'アンビエントビジュアライザーを表示';

  @override
  String get settingsShowAmbientVisualizerSubtitle =>
      '拡大プレーヤーの背面に音に反応する控えめなアンビエンスを描画します';

  @override
  String get settingsPreviewLayout => 'レイアウトをプレビュー';

  @override
  String get settingsEditLayout => 'レイアウトを編集';

  @override
  String get settingsLayoutOptions => 'レイアウトオプション';

  @override
  String get settingsLayoutName => 'レイアウト名';

  @override
  String get settingsPreviousPreset => '前のプリセット';

  @override
  String get settingsNextPreset => '次のプリセット';

  @override
  String get settingsClosePreview => 'プレビューを閉じる';

  @override
  String get settingsReplayGain => 'ReplayGain';

  @override
  String get settingsReplayGainSubtitle => 'トラックまたはアルバムのゲインタグを使って再生音量を均一化します';

  @override
  String get settingsGaplessPlayback => 'ギャップレス再生';

  @override
  String get settingsGaplessPlaybackSubtitle => '連続する曲の間を途切れなくシームレスに再生します';

  @override
  String get settingsAutoExtendQueue => 'キューを自動延長';

  @override
  String get settingsAutoExtendQueueSubtitle => '残りが 2 曲未満になったら似た曲を自動で追加します';

  @override
  String get settingsPrioritizeServerQueue => 'サーバーキューを優先';

  @override
  String get settingsPrioritizeServerQueueSubtitle =>
      '起動時や一時停止状態からの復帰時に、ローカルキューよりサーバーの再生キューを優先します';

  @override
  String get settingsSwipeDownMiniPlayer => 'ミニプレーヤーを下にスワイプして停止';

  @override
  String get settingsSwipeDownMiniPlayerSubtitle =>
      '下部のミニプレーヤーを下にスライドして再生を停止し、キューをクリアします';

  @override
  String get settingsDeviceName => 'デバイス名';

  @override
  String get settingsNetworkAdaptiveQuality => 'ネットワーク適応音質';

  @override
  String get settingsKeepScreenOn => '再生中は画面をオンに保つ';

  @override
  String get settingsKeepScreenOnSubtitle => 'オーディオ再生中に画面がスリープしないようにします';

  @override
  String get settingsPreventSleep => '再生中はスリープを防止';

  @override
  String get settingsPreventSleepSubtitle => '再生中はシステムのスリープを防止します';

  @override
  String get settingsDisableBatteryOptimization => 'バッテリー最適化を無効にする';

  @override
  String get settingsAudioOutputDevice => 'オーディオ出力デバイス';

  @override
  String get settingsAudioOutputDeviceSubtitle => '再生音を出力するオーディオデバイスを選択します。';

  @override
  String get settingsDownloadFormat => 'ダウンロード形式';

  @override
  String get settingsOfflineStorageLimit => 'オフラインストレージ上限';

  @override
  String get settingsOfflineStorageLimitSubtitle =>
      '上限を超えると、最後に再生してから最も時間が経ったオフライン曲から自動削除されます。';

  @override
  String get settingsAutoSyncCollections => 'ダウンロード済みコレクションを自動同期';

  @override
  String get settingsAutoSyncCollectionsSubtitle =>
      'Wi-Fi 接続時に、ダウンロード済みのプレイリストやアルバムに追加された新曲を自動取得します';

  @override
  String get settingsAutoDownloadStarred => 'お気に入りの曲を自動ダウンロード';

  @override
  String get settingsAutoDownloadStarredSubtitle =>
      'お気に入りに追加した曲をオフライン再生用に自動保存します';

  @override
  String get settingsOfflineStorageAndDownloads => 'オフラインストレージとダウンロード';

  @override
  String get settingsCacheAndStorage => 'キャッシュとストレージ';

  @override
  String get settingsAudioStreamCache => 'オーディオストリームキャッシュ';

  @override
  String get settingsAudioStreamCacheSubtitle =>
      '次に再生する曲をディスクに先読みキャッシュして即座に再生します。上限を超えると最も古く使われた曲から削除されます。';

  @override
  String get settingsCoverArtCache => 'カバーアートキャッシュ';

  @override
  String get settingsCoverArtCacheSubtitle =>
      'ディスクにキャッシュされたアルバムやアーティストのアートワーク。上限を超えると最も古く使われた画像から削除されます。';

  @override
  String get settingsDesktopRichPresenceHeading =>
      'デスクトップ Rich Presence（ローカル IPC）';

  @override
  String get settingsDiscordRpcSubtitle =>
      'ローカル IPC 経由で再生中の曲を Discord クライアントに表示します';

  @override
  String get settingsShowWhenPaused => '一時停止中も表示';

  @override
  String get settingsShowWhenPausedSubtitle => '一時停止中もプレゼンスを表示し続けます';

  @override
  String get settingsShowTimestamps => 'タイムスタンプを表示';

  @override
  String get settingsShowTimestampsSubtitle =>
      'Discord 上に経過時間・残り時間のプログレスバーを表示します';

  @override
  String get settingsDiscordStatusDisplay => 'Discord ステータス表示';

  @override
  String get settingsDiscordStatusDisplaySubtitle => 'メインのステータス行に表示する内容を選択します';

  @override
  String get settingsActivityType => 'アクティビティの種類';

  @override
  String get settingsActivityTypeSubtitle =>
      'Discord プロフィールで Kikite の横に表示される動詞';

  @override
  String get settingsCoverArtSource => 'カバーアートのソース';

  @override
  String get settingsDiscordClientId => 'Discord Client ID';

  @override
  String get settingsDiscordAppClientId => 'Discord アプリケーション / Client ID';

  @override
  String get settingsServerDiscordHeading => 'サーバー側 Discord プレゼンス（全デバイス）';

  @override
  String get settingsEnableServerDiscord => 'サーバー側 Discord プレゼンスを有効化';

  @override
  String get settingsEnableServerDiscordSubtitle =>
      'Onzoku 経由で Web・モバイル・デスクトップから Discord ステータスを更新します';

  @override
  String get settingsStatusDisplayText => 'ステータス表示テキスト';

  @override
  String get settingsOpenSubsonicExtensions => 'OpenSubsonic 拡張機能';

  @override
  String get settingsExtFormPost => 'POST リクエストを使用 (formPost)';

  @override
  String get settingsExtSongLyrics => '構造化歌詞 (songLyrics)';

  @override
  String get settingsExtSongLyricsV2 => '単語同期歌詞 (songLyrics v2)';

  @override
  String get settingsExtSonicSimilarity => '音響類似性 (sonicSimilarity)';

  @override
  String get settingsExtIndexBasedQueue => 'インデックスベースキュー (indexBasedQueue)';

  @override
  String get settingsExtPlaybackReport => '再生レポート (playbackReport)';

  @override
  String get settingsExtTranscodeOffset => 'トランスコード時間オフセット (transcodeOffset)';

  @override
  String get settingsToolsAndDiagnostics => 'ツールと診断';

  @override
  String get settingsKeyboardShortcuts => 'キーボードショートカット';

  @override
  String get settingsKeyboardShortcutsSubtitle =>
      'Space/K で再生・一時停止、矢印キーでシーク・音量、Shift+矢印で曲送り';

  @override
  String get settingsAppLogs => 'アプリログ';

  @override
  String get settingsAppLogsSubtitle => 'クライアントログの表示、フィルター、エクスポートを行います';

  @override
  String get settingsCheckLyricsConformance => '歌詞準拠性をチェック';

  @override
  String get settingsDesktopHeading => 'デスクトップ';

  @override
  String get settingsResetToDefault => 'デフォルトに戻す';

  @override
  String get settingsCheckUpdatesAuto => 'アップデートを自動確認';

  @override
  String get settingsCheckUpdatesAutoSubtitle =>
      'バックグラウンドで定期的に GitHub Releases を確認します';

  @override
  String get settingsLinksHeading => 'リンク';

  @override
  String get settingsGitHubRepo => 'GitHub リポジトリ';

  @override
  String get settingsReleases => 'リリース';

  @override
  String get settingsReleasesSubtitle => 'ビルドのダウンロードとリリースノートの確認';

  @override
  String get settingsReportIssue => '問題を報告';

  @override
  String get settingsReportIssueSubtitle => 'GitHub でバグ報告や機能リクエストを送信します';

  @override
  String get settingsReCheckShizuku => 'Shizuku の状態を再確認';

  @override
  String get ambienceOff => 'オフ';

  @override
  String get ambienceSolid => '単色';

  @override
  String get ambienceGradient => 'グラデーション';

  @override
  String get ambienceBlur => 'ぼかし';

  @override
  String get tvModeAuto => '自動';

  @override
  String get tvModeOn => 'オン';

  @override
  String get tvModeOff => 'オフ';

  @override
  String get detailAddTracks => '曲を追加';

  @override
  String get detailClearFilter => 'フィルターをクリア';

  @override
  String get detailClonePlaylist => 'プレイリストを複製…';

  @override
  String get detailFilterPlaylist => 'プレイリストを絞り込み…';

  @override
  String get detailFilterTracks => '曲を絞り込み…';

  @override
  String get detailMoreOptions => 'その他のオプション…';

  @override
  String get detailPlaylistTools => 'プレイリストツール';

  @override
  String get detailRemoveDuplicates => '重複を削除';

  @override
  String get detailSavePlaylist => 'プレイリストを保存';

  @override
  String get detailSimilarArtists => '似たアーティスト';

  @override
  String get detailSinglesAndEps => 'シングルと EP';

  @override
  String get detailSortAndSaveOrder => '並び替えて順序を保存…';

  @override
  String get detailPlaylistEmpty => 'このプレイリストにはまだ曲がありません。';

  @override
  String get detailTopSongs => '人気の曲';

  @override
  String get detailTrackOptions => '曲のオプション';

  @override
  String get detailUndo => '元に戻す';

  @override
  String get lyricsAddOrEdit => '歌詞を追加 / 編集';

  @override
  String get lyricsBilingual => '二言語表示';

  @override
  String get lyricsCopyLine => '行をコピー';

  @override
  String get lyricsCopyQuote => '共有用の引用をコピー';

  @override
  String get lyricsLoadError => '歌詞を読み込めませんでした';

  @override
  String get lyricsFollow => '追従';

  @override
  String get lyricsInstrumental => 'インストゥルメンタル';

  @override
  String get lyricsOptions => '歌詞オプション';

  @override
  String get lyricsTrack => '歌詞トラック';

  @override
  String get lyricsNoneFound => '歌詞が見つかりませんでした';

  @override
  String get lyricsNoTrackPlaying => '再生中の曲はありません';

  @override
  String get lyricsOpenSyncedEditor => '同期歌詞エディタを開く';

  @override
  String get lyricsInstrumentalNotice => 'この録音はソースでインストゥルメンタルとして登録されています。';

  @override
  String get lyricsStartPlayingHint => '曲を再生すると同期歌詞を読み込みます。';

  @override
  String get lyricsTapToReset => 'タップしてリセット';

  @override
  String get lyricsTimingOffset => 'タイミングオフセット（曲ごとに保存）';

  @override
  String get trackInfoTitle => '曲の情報とクレジット';

  @override
  String get trackInfoAudioSpecs => 'オーディオ仕様';

  @override
  String get trackInfoFormat => 'フォーマット';

  @override
  String get trackInfoBitrate => 'ビットレート';

  @override
  String get trackInfoResolution => '解像度';

  @override
  String get trackInfoChannels => 'チャンネル';

  @override
  String get trackInfoDuration => '再生時間';

  @override
  String get trackInfoFileSize => 'ファイルサイズ';

  @override
  String get trackInfoFilePath => 'ファイルパス';

  @override
  String get trackInfoMetadata => 'メタデータ';

  @override
  String get trackInfoTrackDisc => 'トラック / ディスク';

  @override
  String get trackInfoYear => '年';

  @override
  String get trackInfoBpm => 'BPM';

  @override
  String get trackInfoGenres => 'ジャンル';

  @override
  String get trackInfoMoods => 'ムード';

  @override
  String get trackInfoPlayCount => '再生回数';

  @override
  String get trackInfoLastPlayed => '最終再生日時';

  @override
  String get trackInfoAverageRating => '平均評価';

  @override
  String get trackInfoReplayGainTrack => 'ReplayGain（トラック）';

  @override
  String get trackInfoReplayGainAlbum => 'ReplayGain（アルバム）';

  @override
  String get trackInfoCredits => 'クレジットとライナーノーツ';

  @override
  String get trackInfoComposer => '作曲者';

  @override
  String get trackInfoComment => 'コメント';

  @override
  String get trackInfoNoDetails => '詳細情報はありません';

  @override
  String get eqTitle => 'イコライザーとオーディオ DSP';

  @override
  String get eq10Band => '10 バンドイコライザー';

  @override
  String get eqAudiophileDsp => 'オーディオファイル DSP';

  @override
  String get eqPreset => 'プリセット';

  @override
  String get eqSavePreset => 'プリセットを保存…';

  @override
  String get eqSavePresetTitle => 'EQ プリセットを保存';

  @override
  String get eqSavePresetSubtitle => '現在の 10 バンド EQ カーブとプリアンプを保存します';

  @override
  String get eqPreamp => 'プリアンプ';

  @override
  String get eqExclusiveMode => '排他 / ビットパーフェクトオーディオモード';

  @override
  String get eqExclusiveModeSubtitle =>
      'ビットパーフェクト出力のため、ソフトウェアEQ・DSP・ReplayGain・クロスフェード・再生速度・ビジュアライザーをバイパスします';

  @override
  String get eqExclusiveModeBypassNotice =>
      'ビットパーフェクト出力が有効です：ソフトウェアEQ、DSPフィルター、ReplayGain、クロスフェード、再生速度、ビジュアライザーはバイパスされます。アプリ音量は100%のままにし、DAC側で音量を調整してください。';

  @override
  String get eqExclusiveModeLinuxHint =>
      'Linux：PipeWire はネイティブのサンプルレートで無加工のPCMを受け取ります。ハードウェアを直接排他ロックするには、「設定 → 再生 → オーディオ出力デバイス」で ALSA デバイスを選択してください。';

  @override
  String get eqMonoDownmix => 'モノラルダウンミックス';

  @override
  String get eqMonoDownmixSubtitle => '左右チャンネルを均等にモノラルへ統合します';

  @override
  String get eqStereoBalance => '左右ステレオバランス';

  @override
  String get eqPitchShift => 'ピッチシフト';

  @override
  String get eqSkipSilence => '無音をスキップ';

  @override
  String get sessionTitle => 'リスニングセッション';

  @override
  String get sessionRefresh => 'セッションを更新';

  @override
  String get sessionListenHere => 'この端末で聴く';

  @override
  String get sessionListenHereSubtitle => 'この端末でも同期音声を再生します';

  @override
  String get sessionShareTitle => 'セッションを共有（一緒に聴く）';

  @override
  String get sessionShareSubtitle => 'このサーバーの他のユーザーがコードで参加できるようにします';

  @override
  String get sessionShowInDiscord => 'Discord RPC に表示';

  @override
  String get sessionGuestAccess => 'ゲストアクセス';

  @override
  String get sessionJoinCode => '参加コード';

  @override
  String get sessionJoin => '参加';

  @override
  String get sessionLeave => '退出';

  @override
  String get sessionLeaveFull => 'セッションを退出';

  @override
  String get sessionJoinRemoteGuest => 'ゲストとしてリモートの一緒に聴くに参加';

  @override
  String get sessionJoinAsGuestTitle => 'ゲストとして一緒に聴くに参加';

  @override
  String get sessionJoinAsGuestAction => 'ゲストとして参加';

  @override
  String get sessionDisplayName => '表示名';

  @override
  String get sessionGuestNotice => '一時的なゲストセッションです — サーバーアカウントは保存されません。';

  @override
  String get sessionControl => '操作権限';

  @override
  String get sessionListenOnly => '視聴のみ';

  @override
  String get sessionFullQueue => 'キュー全体を操作';

  @override
  String get playlistEdit => 'プレイリストを編集';

  @override
  String get playlistClone => 'プレイリストを複製';

  @override
  String get playlistDeleteConfirm => 'プレイリストを削除しますか？';

  @override
  String get playlistDescription => '説明';

  @override
  String get playlistDescriptionOptional => '説明（任意）';

  @override
  String get playlistPublic => '公開プレイリスト';

  @override
  String get playlistImport => 'インポート';

  @override
  String get playlistDuplicateTracks => '重複する曲';

  @override
  String get playlistAddAnyway => 'そのまま追加';

  @override
  String get playlistInPlaylist => 'プレイリストに追加済み';

  @override
  String get playlistAscending => '昇順';

  @override
  String get playlistDescending => '降順';

  @override
  String get playlistAppendTracks => '曲を追加';

  @override
  String get playlistReplaceTracks => '曲を置き換え';

  @override
  String get playlistNoDuplicates => '重複する曲は見つかりませんでした';

  @override
  String get smartPlaylistTemplates => 'テンプレート:';

  @override
  String get smartPlaylistAddRule => 'ルールを追加';

  @override
  String get smartPlaylistAddGroup => 'ルールグループを追加';

  @override
  String get smartPlaylistAllAnd => 'すべて一致 (AND)';

  @override
  String get smartPlaylistAnyOr => 'いずれかに一致 (OR)';

  @override
  String get smartPlaylistField => 'フィールド';

  @override
  String get smartPlaylistOperator => '演算子';

  @override
  String get smartPlaylistValue => '値';

  @override
  String get smartPlaylistMaxItems => '最大件数';

  @override
  String get smartPlaylistYes => 'はい';

  @override
  String get smartPlaylistNo => 'いいえ';

  @override
  String get sharesTitle => '共有';

  @override
  String get sharesCreateLink => '共有リンクを作成';

  @override
  String get sharesEditShare => '共有を編集';

  @override
  String get sharesDeleteShare => '共有を削除';

  @override
  String get sharesDeleteConfirm => '共有を削除しますか？';

  @override
  String get sharesCopyUrl => 'URL をコピー';

  @override
  String get sharesShowQr => 'QR コードを表示';

  @override
  String get sharesExpires => '有効期限';

  @override
  String get sharesNever => '無期限';

  @override
  String get sharesIn24Hours => '24 時間後';

  @override
  String get sharesIn7Days => '7 日後';

  @override
  String get sharesIn30Days => '30 日後';

  @override
  String get sharesPasswordOptional => 'パスワード（任意）';

  @override
  String get sharesLeaveBlankOpen => '空欄で公開リンクを作成';

  @override
  String get sharesRemovePassword => 'パスワード保護を解除';

  @override
  String get sharesUpdated => '共有を更新しました';

  @override
  String get sleepTimerEndOfTrack => '現在の曲の終了時';

  @override
  String get sleepTimerTurnOff => 'タイマーをオフ';

  @override
  String get paletteGoHome => 'ホームへ移動';

  @override
  String get paletteGoLibrary => 'ライブラリへ移動';

  @override
  String get paletteGoPlaylists => 'プレイリストへ移動';

  @override
  String get paletteGoDownloads => 'ダウンロードへ移動';

  @override
  String get paletteGoSettings => '設定へ移動';

  @override
  String get palettePlayPause => '再生 / 一時停止';

  @override
  String get paletteNextTrack => '次の曲';

  @override
  String get palettePreviousTrack => '前の曲';

  @override
  String get paletteToggleShuffle => 'シャッフルを切り替え';

  @override
  String get paletteCycleRepeat => 'リピートモードを切り替え';

  @override
  String get paletteCancelSleepTimer => 'スリープタイマーを解除';

  @override
  String get paletteCycleTheme => 'カラーテーマを切り替え';

  @override
  String get paletteCycleLayout => 'プレーヤーレイアウトを切り替え';

  @override
  String get paletteBookmarks => 'ブックマーク';

  @override
  String get paletteKeyboardShortcuts => 'キーボードショートカット';

  @override
  String get podcastsTitle => 'ポッドキャスト';

  @override
  String get podcastsSubtitle => '購読の管理、エピソードのダウンロード、再生';

  @override
  String get podcastsSubscribe => '購読';

  @override
  String get podcastsSubscribeTitle => 'ポッドキャストを購読';

  @override
  String get podcastsRssFeedUrl => 'RSS フィード URL';

  @override
  String get podcastsNoSubscriptions => '購読中のポッドキャストはありません';

  @override
  String get podcastsNoEpisodes => 'このチャンネルにはまだエピソードがありません。';

  @override
  String get podcastsNoRecentEpisodes => '最近のポッドキャストエピソードはありません';

  @override
  String get podcastsPlayEpisode => 'エピソードを再生';

  @override
  String get podcastsDownloadEpisode => 'サーバー上でエピソードをダウンロード';

  @override
  String get podcastsDeleteChannel => 'チャンネルを削除';

  @override
  String get podcastsDeleteEpisode => 'エピソードを削除';

  @override
  String get podcastsUnsubscribe => 'チャンネルの購読を解除';

  @override
  String get podcastsRefreshAll => 'サーバー上のすべてのポッドキャストを更新';

  @override
  String get radioTitle => 'インターネットラジオ';

  @override
  String get radioSubtitle => 'サーバーに設定されたライブインターネットラジオ局を再生します';

  @override
  String get radioAddStation => '放送局を追加';

  @override
  String get radioEditStation => '放送局を編集';

  @override
  String get radioDeleteStation => 'ラジオ局を削除';

  @override
  String get radioNoStations => 'インターネットラジオ局はありません';

  @override
  String get radioNoStationsHint => 'ストリーム URL を追加してライブラジオ局の再生を始めましょう。';

  @override
  String get radioStationName => '放送局名';

  @override
  String get radioStreamUrl => 'ストリーム URL';

  @override
  String get radioHomepageUrl => 'ホームページ URL（任意）';

  @override
  String get radioPlayStation => '放送局を再生';

  @override
  String get radioRefreshStations => '放送局を更新';

  @override
  String get radioLiveBadge => 'ライブ';

  @override
  String get tagEditorOpenTagging => 'タグ編集を開く';

  @override
  String get tagEditorArtists => 'アーティスト';

  @override
  String get tagEditorAlbumArtists => 'アルバムアーティスト';

  @override
  String get tagEditorAlbumTitle => 'アルバムタイトル';

  @override
  String get tagEditorGenre => 'ジャンル';

  @override
  String get tagEditorTrack => 'トラック';

  @override
  String get tagEditorTrackTotal => '総トラック数';

  @override
  String get tagEditorDisc => 'ディスク';

  @override
  String get tagEditorDiscTotal => '総ディスク数';

  @override
  String get tagEditorLabel => 'レーベル';

  @override
  String get tagEditorAutoTagBeets => 'Beets で自動タグ付け';

  @override
  String get tagEditorAutoTagAlbumBeets => 'Beets でアルバムを自動タグ付け';

  @override
  String get tagEditorAutoTagArtistBeets => 'Beets でアーティストを自動タグ付け';

  @override
  String get tagEditorNewArtistName => '新しいアーティスト名';

  @override
  String get uploadFilesTitle => 'ファイルをアップロード';

  @override
  String get uploadAddFiles => 'ファイルを追加';

  @override
  String get uploadAddFolder => 'フォルダを追加';

  @override
  String get uploadBrowse => '参照';

  @override
  String get uploadDestination => 'アップロード先';

  @override
  String get uploadDestinationFolder => '保存先フォルダ';

  @override
  String get uploadServerDefault => 'サーバーのデフォルト';

  @override
  String get uploadYourLibrary => '自分のアップロードライブラリ';

  @override
  String get uploadPrivate => '非公開';

  @override
  String get uploadVisibleToAll => '全員に公開';

  @override
  String get uploadDropHint => 'アップロードする音声ファイルまたはフォルダをドロップ';

  @override
  String get uploadNoFilesQueued => '待機中のファイルはまだありません';

  @override
  String get uploadScan => 'スキャン';

  @override
  String get authServers => 'サーバー';

  @override
  String get authAddServer => 'サーバーを追加';

  @override
  String get authEditServer => 'サーバーを編集';

  @override
  String get settingsReplayGainPreAmp => 'ReplayGain プリアンプ';

  @override
  String get settingsCrossfade => 'クロスフェード';

  @override
  String get settingsMobileDataQuality => 'モバイルデータ音質';

  @override
  String get settingsDownloadsFolder => 'ダウンロードフォルダー';

  @override
  String get settingsMetadataLyricsCache => 'メタデータと歌詞のキャッシュ';

  @override
  String get settingsAppUpdates => 'アプリのアップデート';

  @override
  String get settingsCheckForUpdates => 'アップデートを確認';

  @override
  String get admTabOverview => '概要';

  @override
  String get admTabUsers => 'ユーザー';

  @override
  String get admTabKeys => 'キー';

  @override
  String get admTabTagger => 'タガー';

  @override
  String get admTabSonic => 'Sonic';

  @override
  String get admTabTranscode => 'トランスコード';

  @override
  String get admTabLogs => 'ログ';

  @override
  String get admNoActiveServerConnected => '接続中のアクティブなサーバーがありません。';

  @override
  String get admNoActiveOnzokuServer => '接続中のアクティブな Onzoku サーバーがありません。';

  @override
  String get admExitAdmin => '管理画面を終了';

  @override
  String get admTitle => 'Onzoku 管理';

  @override
  String get admHeaderAdminBadge => '管理者';

  @override
  String get admLiveScanStatus => 'ライブスキャン状況';

  @override
  String get admManageScans => 'スキャンを管理';

  @override
  String get admScanningInProgress => 'スキャン実行中';

  @override
  String get admScanPaused => 'スキャン一時停止中';

  @override
  String get admIdle => '待機中';

  @override
  String get admLastCompletedScan => '前回の完了スキャン';

  @override
  String get admServerInfo => 'サーバー情報';

  @override
  String get admVersion => 'バージョン';

  @override
  String get admCommit => 'コミット';

  @override
  String get admBuilt => 'ビルド日時';

  @override
  String get admUptime => '稼働時間';

  @override
  String get admStorageTranscodeRuntime => 'ストレージとトランスコード環境';

  @override
  String get admDatabaseEngine => 'データベースエンジン';

  @override
  String get admSearchIndexFts => '検索インデックス (FTS)';

  @override
  String admFtsHealthy(int rows, int total) {
    return '正常 ($rows/$total)';
  }

  @override
  String admFtsDrift(int rows, int total) {
    return 'ずれあり ($rows/$total)';
  }

  @override
  String admNotFoundWithPath(String path) {
    return '見つかりません ($path)';
  }

  @override
  String get admLibraryTotals => 'ライブラリ合計';

  @override
  String get admLibraries => 'ライブラリ';

  @override
  String get admTracks => '曲数';

  @override
  String get admMediaSize => 'メディア容量';

  @override
  String get admTotalDuration => '合計再生時間';

  @override
  String get admScannerAndLibraries => 'スキャナーとライブラリ';

  @override
  String get admAddLibrary => 'ライブラリを追加';

  @override
  String get admTriggerScan => 'スキャンを開始';

  @override
  String get admNoLibrariesRegistered => '登録されたライブラリはありません。';

  @override
  String admRemoveLibraryConfirmTitle(String name) {
    return '「$name」を削除しますか？';
  }

  @override
  String admRemoveLibraryConfirmBody(String path) {
    return '$path の登録を Onzoku から解除します。ディスク上の音声ファイルは保持されます。';
  }

  @override
  String get admScanStateScanning => 'スキャン中';

  @override
  String admLibraryStatsSummary(
    int songs,
    int albums,
    int artists,
    String size,
  ) {
    return '$songs曲 · $albumsアルバム · $artistsアーティスト · $size';
  }

  @override
  String get admForceRescan => '強制再スキャン';

  @override
  String get admAddMusicLibraryTitle => '音楽ライブラリを追加';

  @override
  String get admServerDirectoryPath => 'サーバーのディレクトリパス';

  @override
  String get admRoleAdmin => '管理者';

  @override
  String get admRoleStream => 'ストリーミング';

  @override
  String get admRoleUpload => 'アップロード';

  @override
  String get admRoleJukebox => 'ジュークボックス';

  @override
  String get admRoleChat => 'チャット';

  @override
  String get admRoleCoverArt => 'カバーアート';

  @override
  String get admPasswordRequiredToCreateUser => 'ユーザーを作成するにはパスワードが必要です。';

  @override
  String admCopiedToClipboard(String label) {
    return '$labelをクリップボードにコピーしました。';
  }

  @override
  String admCopyLabel(String label) {
    return '$labelをコピー';
  }

  @override
  String get admPasswordResetLinkReady => 'パスワードリセットリンクを作成しました';

  @override
  String get admInviteLinkReady => '招待リンクを作成しました';

  @override
  String admResetLinkDescription(String username) {
    return 'この1回限りのリンクを $username に共有すると、新しいパスワードを設定できます。';
  }

  @override
  String admInviteLinkDescription(String username) {
    return 'この1回限りのリンクを $username に共有すると、自分でパスワードを設定してサインインできます。';
  }

  @override
  String get admWebSetupUrl => 'Web セットアップ URL';

  @override
  String get admKikiteAppLink => 'Kikite アプリリンク';

  @override
  String get admSingleUseLinkExpires => '1回限りのリンク · 72時間で期限切れになります。';

  @override
  String admDeleteUserConfirmTitle(String username) {
    return '「$username」を削除しますか？';
  }

  @override
  String get admDeleteUserConfirmBody => 'このアカウントおよびセッション・プレイリストをサーバーから削除します。';

  @override
  String admUsersCountTitle(int count) {
    return 'ユーザー ($count)';
  }

  @override
  String get admAddUser => 'ユーザーを追加';

  @override
  String get admNoUsersReturned => 'ユーザーが取得できませんでした。';

  @override
  String get admUserBadgeAdmin => '管理者';

  @override
  String get admUserBadgeUser => 'ユーザー';

  @override
  String admMaxBitrateShort(int bitrate) {
    return '最大 ${bitrate}k';
  }

  @override
  String admLastSeenDate(String date) {
    return '最終接続 $date';
  }

  @override
  String get admEditUser => 'ユーザーを編集';

  @override
  String get admDeleteUser => 'ユーザーを削除';

  @override
  String get admCreateUser => 'ユーザーを作成';

  @override
  String admEditUsername(String username) {
    return '$username を編集';
  }

  @override
  String get admSendInviteLink => '1回限りの招待リンクを発行';

  @override
  String get admSendInviteLinkSubtitle =>
      'ユーザー自身がパスワードを設定します（オフにすると手動でパスワードを設定）';

  @override
  String get admNewPasswordHint => '新しいパスワード（空欄で変更なし）';

  @override
  String get admGeneratePasswordResetLink => 'パスワードリセットリンクを生成';

  @override
  String get admEmailOptional => 'メールアドレス（任意）';

  @override
  String get admMaxBitrateKbpsHint => '最大ビットレート kbps（0 = 無制限）';

  @override
  String get admPermissionsHeader => '権限';

  @override
  String get admLibrariesHeader => 'ライブラリ';

  @override
  String get admCreateAndGenerateLink => '作成してリンクを生成';

  @override
  String get admKeyLabelRequired => 'キーのラベルは必須です。';

  @override
  String get admCopyApiKeyNow => '今すぐ API キーをコピーしてください（表示は1回限りです）:';

  @override
  String get admCreateApiKey => 'API キーを作成';

  @override
  String get admApiKeyLabelHint => 'Kikite Web';

  @override
  String get admCurrentUser => '現在のユーザー';

  @override
  String get admNeverExpires => '無期限';

  @override
  String get admExpiry30Days => '30日';

  @override
  String get admExpiry90Days => '90日';

  @override
  String get admExpiry1Year => '1年';

  @override
  String get admGenerateKey => 'キーを生成';

  @override
  String admActiveKeysCountTitle(int count) {
    return '有効なキー ($count)';
  }

  @override
  String get admNoApiKeysCreated => '作成された API キーはありません。';

  @override
  String admKeyCreatedDate(String date) {
    return '作成日 $date';
  }

  @override
  String admKeyExpiresDate(String date) {
    return '有効期限 $date';
  }

  @override
  String get admKeyNoExpiry => '無期限';

  @override
  String get admRevoke => '失効';

  @override
  String get admClearTranscodeCacheConfirmTitle => 'トランスコードキャッシュを削除しますか？';

  @override
  String admClearTranscodeCacheConfirmBodyWithStats(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'キャッシュされたトランスコードファイル $count 件（$size）をサーバーから削除します。',
      one: 'キャッシュされたトランスコードファイル 1 件（$size）をサーバーから削除します。',
    );
    return '$_temp0';
  }

  @override
  String get admClearTranscodeCacheConfirmBodyDefault =>
      'キャッシュされたすべてのトランスコード音声ファイルをサーバーから削除します。';

  @override
  String get admClearCache => 'キャッシュを削除';

  @override
  String admClearedTranscodeCacheSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'キャッシュされたトランスコードファイル $count 件を削除しました。',
      one: 'キャッシュされたトランスコードファイル 1 件を削除しました。',
    );
    return '$_temp0';
  }

  @override
  String admFailedToClearCache(String error) {
    return 'キャッシュの削除に失敗しました: $error';
  }

  @override
  String admTranscodeProfilesCountTitle(int count) {
    return 'トランスコードプロファイル ($count)';
  }

  @override
  String get admNewProfile => '新規プロファイル';

  @override
  String get admNoProfilesReturned => 'プロファイルが取得できませんでした。';

  @override
  String admTranscodeProfileBitrateTitle(String format, int bitrate) {
    return '$format · $bitrate kbps';
  }

  @override
  String admTranscodeProfileLosslessTitle(String format) {
    return '$format · ロスレス / コピー';
  }

  @override
  String admProfileBuiltIn(String id) {
    return '$id · 組み込み';
  }

  @override
  String admProfileCustom(String id) {
    return '$id · カスタム';
  }

  @override
  String get admDeleteProfile => 'プロファイルを削除';

  @override
  String admUserClientOverridesCountTitle(int count) {
    return 'ユーザー・クライアント別の個別設定 ($count)';
  }

  @override
  String get admAddOverride => '個別設定を追加';

  @override
  String get admNoOverridesConfigured => 'ユーザー別またはクライアント別のトランスコード個別設定はありません。';

  @override
  String get admAllClients => 'すべてのクライアント';

  @override
  String admTranscodeOverrideFormatBitrate(String format, int bitrate) {
    return '$format @ $bitrate kbps';
  }

  @override
  String get admTranscodeCacheFfmpegStatus => 'トランスコードキャッシュと FFmpeg の状態';

  @override
  String get admRefreshTranscodeStats => 'トランスコード統計を更新';

  @override
  String get admClearTranscodeCache => 'トランスコードキャッシュを削除';

  @override
  String admTranscodeStatsUnavailable(String error) {
    return 'トランスコード統計を取得できません: $error';
  }

  @override
  String get admNoTranscodeCacheData => 'トランスコードキャッシュのデータがありません。';

  @override
  String get admAvailable => '利用可能';

  @override
  String get admUnavailable => '利用不可';

  @override
  String get admFfmpegPath => 'FFmpeg パス';

  @override
  String get admCachedFiles => 'キャッシュ済みファイル';

  @override
  String get admCacheDiskUsage => 'キャッシュ使用容量';

  @override
  String get admMaxConcurrentJobs => '最大同時ジョブ数';

  @override
  String get admCacheDirectory => 'キャッシュディレクトリ';

  @override
  String get admCreateTranscodeProfile => 'トランスコードプロファイルを作成';

  @override
  String get admBitrateKbpsCopyHint => 'ビットレート kbps（0 = コピー / ロスレス）';

  @override
  String get admSetUserClientOverride => 'ユーザー / クライアント個別設定を追加';

  @override
  String get admClientNameBlankHint => 'クライアント名（空欄 = すべてのクライアント）';

  @override
  String get admClientNameExampleHint => 'Kikite Mobile';

  @override
  String get admBitrateKbpsLabel => 'ビットレート kbps';

  @override
  String get admSaveOverride => '個別設定を保存';

  @override
  String get admSettingsAppliedLive => '設定を即座に適用しました。';

  @override
  String get admSavedAndAppliedLive => '保存して即座に適用しました。';

  @override
  String get admChangesApplyLiveNotice => '変更は Onzoku を再起動せずに即座に反映されます。';

  @override
  String get admSaveChanges => '変更を保存';

  @override
  String get admPublicAccess => 'パブリックアクセス';

  @override
  String get admPublicUrl => '公開 URL';

  @override
  String get admPublicUrlSubtitle =>
      'ローカル IP で接続している場合でも、Discord のカバーアート、一緒に聴くリンク、公開共有、招待に使用されます。';

  @override
  String get admFederation => 'フェデレーション';

  @override
  String get admEnableFederation => 'フェデレーションを有効化';

  @override
  String get admEnableFederationSubtitle =>
      'サーバー間のリスニングセッション共有と楽曲ストリーミングを許可します。サーバー機能情報は自動更新されます。';

  @override
  String get admFederationEnabledLive => 'フェデレーションを即座に有効化しました。';

  @override
  String get admFederationDisabledLive => 'フェデレーションを即座に無効化しました。';

  @override
  String get admAllowPrivateLanPeers => 'プライベート / LAN ピアを許可';

  @override
  String get admAllowPrivateLanPeersSubtitle =>
      'RFC1918、ループバック、ローカルネットワークアドレスへのフェデレーション要求を許可します';

  @override
  String get admPrivatePeerPolicyUpdatedLive => 'プライベートピア設定を即座に更新しました。';

  @override
  String get admFederationCacheSizeMb => 'フェデレーションキャッシュ容量 (MB)';

  @override
  String get admFederationCacheSizeSubtitle =>
      '中継されたリモート曲やカバーアート用のディスクキャッシュ上限（10〜10240 MB）';

  @override
  String get admLibraryScannerAndWatcher => 'ライブラリスキャナーと監視';

  @override
  String get admWatchLibraryFolders => 'ライブラリフォルダを監視';

  @override
  String get admWatchLibraryFoldersSubtitle => 'ディスク上の音声ファイルの追加・変更・削除を自動検出します';

  @override
  String get admFolderWatcherEnabledLive => 'フォルダ監視を即座に有効化しました。';

  @override
  String get admFolderWatcherDisabledLive => 'フォルダ監視を即座に無効化しました。';

  @override
  String get admWatchDebounceSeconds => '監視デバウンス（秒）';

  @override
  String get admWatchDebounceSubtitle =>
      'ファイルシステム変更の収束後、差分スキャンを開始するまでの待機時間（1〜300秒）';

  @override
  String get admPeriodicScanInterval => '定期スキャン間隔';

  @override
  String get admPeriodicScanIntervalSubtitle =>
      '30m、6h、24h などの Go 期間表記（空欄または 0 で無効）';

  @override
  String get admPeriodicScanIntervalHint => '例: 6h';

  @override
  String get admComputeReplayGain => 'スキャン時に ReplayGain を計算';

  @override
  String get admComputeReplayGainSubtitle =>
      'ReplayGain メタデータがない曲の音圧タグを自動で計算します';

  @override
  String get admReplayGainSettingAppliedLive => 'ReplayGain スキャン設定を即座に適用しました。';

  @override
  String get admUploadsAndDiagnostics => 'アップロードと診断';

  @override
  String get admUploadFolder => 'アップロードフォルダ';

  @override
  String get admUploadFolderSubtitle =>
      'アップロードされた音声ファイルやアーカイブを保存するサーバーディレクトリパス';

  @override
  String get admLogLevel => 'ログレベル';

  @override
  String get admLogLevelSubtitle => 'サーバーログとライブログタブの出力詳細度';

  @override
  String get admLogLevelDebug => 'Debug';

  @override
  String get admLogLevelInfo => 'Info';

  @override
  String get admLogLevelWarn => 'Warn';

  @override
  String admLogLevelSetTo(String level) {
    return 'ログレベルを $level に設定しました。';
  }

  @override
  String get admUninstallSonicTitle => 'Sonic アナライザーをアンインストールしますか？';

  @override
  String get admUninstallSonicBody =>
      'サーバー管理の Sonic アナライザー仮想環境を削除します。音楽ライブラリファイルには一切影響しません。';

  @override
  String get admUninstall => 'アンインストール';

  @override
  String get admSonicUninstalled => 'Sonic アナライザーをアンインストールしました。';

  @override
  String admParallelWorkersUpdated(int count) {
    return '並列ワーカー数を $count に更新しました。';
  }

  @override
  String get admInstallingEllipsis => 'インストール中…';

  @override
  String get admAnalyzingEllipsis => '解析中…';

  @override
  String get admInstalled => 'インストール済み';

  @override
  String get admNotInstalled => '未インストール';

  @override
  String get admSonicAnalyzer => 'Sonic アナライザー';

  @override
  String get admSonicAnalyzerSubtitle =>
      'ライブラリ全体のテンポ、エネルギー、明るさ、ムード、音響フィンガープリントを抽出します。';

  @override
  String get admRefreshStatus => '状態を更新';

  @override
  String get admStatusAndActions => '状態と操作';

  @override
  String get admStatus => '状態';

  @override
  String get admMissing => '未検出';

  @override
  String admTracksAnalyzedProgress(String analyzed, String total) {
    return '$analyzed / $total 曲を解析済み';
  }

  @override
  String get admInstallingSonicVenv => 'サーバー仮想環境に Sonic アナライザーをインストールしています…';

  @override
  String admMissingServerDepsSonic(int count, String deps) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '不足しているサーバー依存関係: $deps。Sonic アナライザーを有効にするにはサーバーにインストールしてください。',
      one: '不足しているサーバー依存関係: $deps。Sonic アナライザーを有効にするにはサーバーにインストールしてください。',
    );
    return '$_temp0';
  }

  @override
  String get admSonicInstallStarted => 'Sonic アナライザーのインストールを開始しました。';

  @override
  String get admInstallSonicAnalyzer => 'Sonic アナライザーをインストール';

  @override
  String get admSonicAnalysisStopped => 'Sonic 解析を停止しました。';

  @override
  String get admStop => '停止';

  @override
  String get admSonicAnalysisStarted => 'Sonic 解析を開始しました。';

  @override
  String get admAnalyzeNew => '新規曲を解析';

  @override
  String get admFullSonicReanalysisStarted => '全曲の Sonic 再解析を開始しました。';

  @override
  String get admReanalyzeAll => 'すべて再解析';

  @override
  String get admConfiguration => '設定';

  @override
  String get admAutoAnalyzeAfterScan => 'スキャン後に自動解析';

  @override
  String get admAutoAnalyzeAfterScanSubtitle =>
      'ライブラリスキャン完了時に新しい曲の音響特徴を自動抽出します。';

  @override
  String get admAutoAnalyzeEnabled => 'スキャン後の自動解析を有効にしました。';

  @override
  String get admAutoAnalyzeDisabled => 'スキャン後の自動解析を無効にしました。';

  @override
  String get admParallelWorkers => '並列ワーカー数';

  @override
  String get admParallelWorkersSubtitle => 'ライブラリ解析時に同時実行する解析プロセス数。';

  @override
  String admWorkersOfCores(int max, int active) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: '$max コア中 $active 個',
      one: '1 コア中 $active 個',
    );
    return '$_temp0';
  }

  @override
  String get admDecreaseWorkers => 'ワーカー数を減らす';

  @override
  String get admIncreaseWorkers => 'ワーカー数を増やす';

  @override
  String get admPerLibrarySonicStatsTitle => 'ライブラリ別の Sonic 統計と解析';

  @override
  String admSonicStatsSummaryWithProgress(
    String analyzed,
    String total,
    int percent,
  ) {
    return '$analyzed / $total 曲を解析済み（$percent%）。詳細な BPM・エネルギー・ムード分布やライブラリ別解析は「Onzoku マネージャー → Sonic」で確認できます。';
  }

  @override
  String get admSonicStatsSummaryDefault =>
      '詳細な BPM・エネルギー・ムード分布やライブラリ別解析は「Onzoku マネージャー → Sonic」で確認できます。';

  @override
  String get admOpenSonic => 'Sonic を開く';

  @override
  String get admInstallLog => 'インストールログ';

  @override
  String get admUninstallBeetsTitle => 'Beets タガーをアンインストールしますか？';

  @override
  String get admUninstallBeetsBody =>
      'サーバー管理の Beets 仮想環境を削除します。音楽ライブラリファイルには一切影響しません。';

  @override
  String get admTaggerSettingsSaved => 'タガー設定を保存しました';

  @override
  String get admBeetsBackend => 'Beets バックエンド';

  @override
  String get admRefreshTagger => 'タガーを更新';

  @override
  String get admPython3Ready => 'Python 3 準備完了';

  @override
  String get admPython3Missing => 'Python 3 未検出';

  @override
  String get admFpcalcReady => 'fpcalc 準備完了';

  @override
  String get admFpcalcMissing => 'fpcalc 未検出';

  @override
  String get admInstallingBeetsEllipsis => 'Beets をインストール中…';

  @override
  String admBeetsVersion(String version) {
    return 'Beets $version';
  }

  @override
  String get admBeetsInstalled => 'Beets インストール済み';

  @override
  String get admBeetsNotInstalled => 'Beets 未インストール';

  @override
  String get admInstallingBeetsVenv => 'サーバー仮想環境に Beets をインストールしています…';

  @override
  String get admWorkingEllipsis => '処理中…';

  @override
  String get admUninstallBeets => 'Beets をアンインストール';

  @override
  String get admInstallBeets => 'Beets をインストール';

  @override
  String get admTaggerSettings => 'タガー設定';

  @override
  String get admAutoTagUploads => 'アップロードを自動タグ付け';

  @override
  String get admAutoTagUploadsSubtitle => '新しくアップロードされた曲を Beets で自動的に識別します';

  @override
  String get admAlwaysReview => '常にレビューする';

  @override
  String get admAlwaysReviewSubtitle => 'タグを書き込む前にすべての候補をレビューキューで保留します';

  @override
  String get admOrganizeFiles => 'ファイルを整理';

  @override
  String get admOrganizeFilesSubtitle => '適用時にパステンプレートに従ってファイル名変更・移動を行います';

  @override
  String get admFetchCoverArt => 'カバーアートを取得';

  @override
  String get admFetchCoverArtSubtitle => '利用可能な場合はアルバムアートワークをダウンロードして埋め込みます';

  @override
  String get admAcoustIdFingerprinting => 'AcoustID フィンガープリント';

  @override
  String get admAcoustIdFingerprintingSubtitle =>
      'タグ未設定の音声に fpcalc 音響フィンガープリントを使用します';

  @override
  String get admPathTemplate => 'パステンプレート';

  @override
  String get admPreview => 'プレビュー';

  @override
  String get admLibraryTaggingReviewQueue => 'ライブラリタグ付けとレビューキュー';

  @override
  String get admLibraryTaggingReviewQueueBody =>
      '保留中の Beets 候補の確認や曲・アルバム・アーティストのタグ編集は「Onzoku マネージャー → タグ編集」で行えます。';

  @override
  String get admDownloadedOnzokuLog => 'onzoku.log をダウンロードしました';

  @override
  String admSavedLogsToPath(String path) {
    return 'ログを $path に保存しました';
  }

  @override
  String admLogDownloadFailed(String error) {
    return 'ログのダウンロードに失敗しました: $error';
  }

  @override
  String get admFilterTextHint => 'テキストで絞り込み…';

  @override
  String get admRefreshLogs => 'ログを更新';

  @override
  String get admNoMatchingLogEntries => '一致するログ項目がありません。';

  @override
  String admLogRingBufferFooter(int capacity, int showing) {
    return 'リングバッファ容量: $capacity 行 · 表示中 $showing 件';
  }

  @override
  String get admMgrUploadLabel => 'アップロードと取り込み';

  @override
  String get admMgrUploadSubtitle => '音声ファイル・アーカイブをアップロードしてライブラリへ取り込み';

  @override
  String get admMgrUploadDescription =>
      '音楽ファイルやアーカイブを Onzoku サーバーへ直接アップロードし、ライブラリまたは Beets タグ付けパイプラインへ送ります。';

  @override
  String get admMgrTaggingLabel => 'タグ編集と Beets';

  @override
  String get admMgrTaggingSubtitle => 'Beets レビューキュー、曲ごとの差分確認、ライブラリタグエディタ';

  @override
  String get admMgrTaggingDescription =>
      'Beets 候補の曲ごとのタグ差分を確認し、自動タグ付けや曲・アルバム・アーティストのメタデータを編集します。';

  @override
  String get admMgrSonicLabel => 'Sonic 音響解析';

  @override
  String get admMgrSonicSubtitle => '96次元音響埋め込み、ムード / BPM 統計、ライブラリ解析';

  @override
  String get admMgrSonicDescription =>
      'ライブラリの音響カバレッジ（ムード、BPM、エネルギー、明るさ）を確認し、音響類似性解析を実行します。';

  @override
  String get admMgrLyricsLabel => '歌詞と同期';

  @override
  String get admMgrLyricsSubtitle => 'プロバイダー優先順位、検索トレース、同期歌詞エディタ';

  @override
  String get admMgrLyricsDescription =>
      'Onzoku の歌詞プロバイダーを設定し、検索トレースの確認や単語・行同期歌詞の編集を行います。';

  @override
  String get admMgrIntegrationsLabel => '外部連携';

  @override
  String get admMgrIntegrationsSubtitle =>
      'ListenBrainz スクロブルと MusicBrainz メタデータ補完';

  @override
  String get admMgrIntegrationsDescription =>
      'サーバー側の ListenBrainz スクロブル、フィードバック同期、MusicBrainz メタデータ補完を管理します。';

  @override
  String get admMgrDiscordLabel => 'Discord プレゼンス';

  @override
  String get admMgrDiscordSubtitle => 'サーバー側 Discord ゲートウェイ Rich Presence';

  @override
  String get admMgrDiscordDescription =>
      'デスクトップアプリを開かずに Onzoku の再生状況を Discord へ直接配信します。';

  @override
  String get admMgrApiKeysLabel => 'API キー';

  @override
  String get admMgrApiKeysSubtitle => '個人用 Onzoku API キーの生成と失効';

  @override
  String get admMgrApiKeysDescription =>
      'Kikite クライアント、外部連携、自動化でサインインするための個人用 API キーを管理します。';

  @override
  String get admNotConnectedToOnzoku => 'Onzoku サーバーに接続していません';

  @override
  String get admNotConnectedToOnzokuSubtitle =>
      'タグ編集、アップロード、Sonic 解析、サーバーツールを利用するには Onzoku サーバーに接続してください。';

  @override
  String get admReturnToKikite => 'Kikite に戻る';

  @override
  String get admBackToKikite => 'Kikite へ戻る';

  @override
  String get admBackToPlayer => 'プレーヤーへ戻る';

  @override
  String get admUploadMusicFilesOrArchives => '音楽ファイルまたはアーカイブをアップロード';

  @override
  String admTargetLibrary(String name) {
    return '対象ライブラリ: $name';
  }

  @override
  String get admUploadMusicSubtitle => '音声ファイル、フォルダ、zip/tar アーカイブを Onzoku に送信';

  @override
  String get admUploadNotEnabled => 'このサーバーではあなたのアカウントにアップロード権限がありません';

  @override
  String get admReviewBeetsTaggingQueue => 'Beets タグ付けキューを確認';

  @override
  String get admReviewBeetsTaggingQueueSubtitle =>
      '取り込み済みのアップロードを確認し、曲ごとのタグ差分を比較・適用します';

  @override
  String get admManagePersonalApiKeys => '個人用 API キーを管理';

  @override
  String get admManagePersonalApiKeysSubtitle =>
      'Kikite クライアントや外部連携でサインインするための API キーを生成・失効します';

  @override
  String get miscAcceptInvite => '招待を受け入れる';

  @override
  String miscActiveListenAlongTargetCode(String code) {
    return 'アクティブな一緒に聴くターゲット（コード: $code）';
  }

  @override
  String miscActiveListenersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'アクティブなリスナー $count人',
      one: 'アクティブなリスナー 1人',
    );
    return '$_temp0';
  }

  @override
  String get miscActiveSessions => 'アクティブなセッション';

  @override
  String get miscAddHeader => 'ヘッダーを追加';

  @override
  String get miscAddToPlaylistTitle => 'プレイリストに追加';

  @override
  String get miscAddToQueueTitle => 'キューに追加';

  @override
  String miscAddedItemToFavorites(String name) {
    return '「$name」をお気に入りに追加しました';
  }

  @override
  String get miscAdvancedNetworking => '高度なネットワーク設定';

  @override
  String get miscAdvancedNetworkingSubtitle => 'LAN フェイルオーバー、カスタムヘッダー、自己署名 TLS';

  @override
  String get miscAllLibraries => 'すべてのライブラリ';

  @override
  String get miscAlwaysReadyTvTarget => '常時待機 TV ターゲットセッション';

  @override
  String get miscAlwaysReadyTvTargetSubtitle =>
      'スマホからこの TV へハンドオフできるよう、ソロの一緒に聴くセッションを自動公開します';

  @override
  String get miscApiToken => 'API トークン';

  @override
  String get miscApiTokenHelp => '推奨。サーバー設定で API キーを作成すると、すべてのエンドポイントで利用できます。';

  @override
  String get miscApiTokenUpper => 'API トークン';

  @override
  String get miscAppLogsTitle => 'アプリログ';

  @override
  String get miscApproveTv => 'TV を承認';

  @override
  String get miscApproveTvPairing => 'TV ペアリングを承認';

  @override
  String get miscApproving => '承認中…';

  @override
  String get miscAudioUpper => 'オーディオ';

  @override
  String get miscAuthenticationUpper => '認証';

  @override
  String get miscBookmarkNoteHint => '例: 最高のギターソロ、チャプター3の続き…';

  @override
  String miscBookmarkSavedAt(String position) {
    return '$position にブックマークを保存しました';
  }

  @override
  String get miscBookmarksSubtitle => '曲、オーディオブック、ミックスを前回の続きから再開できます';

  @override
  String get miscBrowseDownloads => 'ダウンロードを見る';

  @override
  String get miscBrowseMusic => '音楽を見る';

  @override
  String miscBulkAddedToFavorites(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲をお気に入りに追加しました。',
      one: '1曲をお気に入りに追加しました。',
    );
    return '$_temp0';
  }

  @override
  String miscBulkAddedToQueue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲をキューに追加しました。',
      one: '1曲をキューに追加しました。',
    );
    return '$_temp0';
  }

  @override
  String miscBulkPlayingNext(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲を次に再生します。',
      one: '1曲を次に再生します。',
    );
    return '$_temp0';
  }

  @override
  String miscBulkQueuedForDownload(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲をダウンロードキューに追加しました。',
      one: '1曲をダウンロードキューに追加しました。',
    );
    return '$_temp0';
  }

  @override
  String miscBulkRemovedFromFavorites(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲をお気に入りから削除しました。',
      one: '1曲をお気に入りから削除しました。',
    );
    return '$_temp0';
  }

  @override
  String get miscCastAndAirPlay => 'キャストと AirPlay';

  @override
  String get miscCastPlaybackSubtitle => 'スピーカーやテレビに再生をキャスト';

  @override
  String get miscCastToDevice => 'デバイスにキャスト';

  @override
  String get miscCastingActive => 'キャスト中';

  @override
  String miscCastingToDevice(String deviceName) {
    return '$deviceName にキャスト中';
  }

  @override
  String get miscClearLogsTooltip => 'ログをクリア';

  @override
  String get miscClearSearch => '検索をクリア';

  @override
  String get miscClearSelection => '選択を解除';

  @override
  String get miscClearedRating => '評価をクリアしました';

  @override
  String get miscClosePanel => 'パネルを閉じる';

  @override
  String get miscCodeExpiredUpper => 'コード期限切れ';

  @override
  String get miscCompleteSetupAndSignIn => 'セットアップを完了してサインイン';

  @override
  String get miscConfirmPassword => 'パスワードの確認';

  @override
  String get miscConnectMusicServer => '音楽サーバーに接続';

  @override
  String get miscConnectOnzokuServer => 'Onzoku サーバーに接続';

  @override
  String get miscConnectServer => 'サーバーに接続';

  @override
  String get miscConnectedTapToManage => '接続済み · タップして管理';

  @override
  String get miscConnectingEllipsis => '接続中…';

  @override
  String miscConnectionFailed(String error) {
    return '接続に失敗しました: $error';
  }

  @override
  String miscControllingDevice(String deviceName) {
    return '「$deviceName」を操作中';
  }

  @override
  String miscControllingRemote(String deviceName) {
    return '$deviceName を操作中';
  }

  @override
  String miscCopiedAllLogsCount(int count) {
    return '$count 件のログをクリップボードにコピーしました';
  }

  @override
  String miscCopiedFilteredLogsCount(int count, String level) {
    return '$count 件の $level ログをクリップボードにコピーしました';
  }

  @override
  String get miscCopiedLogEntry => 'ログ項目をクリップボードにコピーしました';

  @override
  String miscCopiedShareUrl(String url) {
    return '共有 URL をコピーしました: $url';
  }

  @override
  String get miscCopyAllLogsTooltip => 'すべてのログをコピー';

  @override
  String get miscCopyCode => 'コードをコピー';

  @override
  String get miscCopyEntry => '項目をコピー';

  @override
  String miscCopyFilteredLogsTooltip(String level) {
    return '$level ログをコピー';
  }

  @override
  String get miscCopyLink => 'リンクをコピー';

  @override
  String miscCouldNotAccessDocumentsFolder(String error) {
    return 'Documents フォルダにアクセスできませんでした: $error';
  }

  @override
  String miscCouldNotDeleteBookmark(String error) {
    return 'ブックマークを削除できませんでした: $error';
  }

  @override
  String miscCouldNotLoadAlbumTracks(String error) {
    return 'アルバムの曲を読み込めませんでした: $error';
  }

  @override
  String miscCouldNotLoadArtist(String error) {
    return 'アーティストを読み込めませんでした: $error';
  }

  @override
  String get miscCouldNotLoadFromServer => 'サーバーから読み込めませんでした';

  @override
  String get miscCouldNotLoadHandoffTrack => 'ハンドオフリンクから曲を読み込めませんでした。';

  @override
  String miscCouldNotLoadHomeFeed(String error) {
    return 'ホームフィードを読み込めませんでした: $error';
  }

  @override
  String miscCouldNotLoadLibrary(String error) {
    return 'ライブラリを読み込めませんでした: $error';
  }

  @override
  String miscCouldNotLoadPlaylist(String error) {
    return 'プレイリストを読み込めませんでした: $error';
  }

  @override
  String miscCouldNotOpenFolderPicker(String error) {
    return 'フォルダ選択画面を開けませんでした: $error';
  }

  @override
  String miscCouldNotPlayTrack(String error) {
    return '曲を再生できませんでした: $error';
  }

  @override
  String miscCouldNotSaveBookmark(String error) {
    return 'ブックマークを保存できませんでした: $error';
  }

  @override
  String miscCouldNotStartTvPairing(String error) {
    return 'TV ペアリングを開始できませんでした: $error';
  }

  @override
  String miscCouldNotUpdateFavorite(String error) {
    return 'お気に入りを更新できませんでした: $error';
  }

  @override
  String miscCouldNotUpdateFavorites(String error) {
    return 'お気に入りを更新できませんでした: $error';
  }

  @override
  String get miscCurrentSession => '現在のセッション';

  @override
  String get miscCustomHttpHeadersHelp =>
      'CF-Access-Client-Id や CF-Access-Client-Secret などの任意のプロキシ認証ヘッダー。';

  @override
  String get miscCustomHttpHeadersUpper => 'カスタム HTTP ヘッダー';

  @override
  String get miscDeleteBookmark => 'ブックマークを削除';

  @override
  String get miscDeviceFallback => 'デバイス';

  @override
  String get miscDevices => 'デバイス';

  @override
  String miscDiscNumberUpper(int disc) {
    return 'ディスク $disc';
  }

  @override
  String get miscDiscography => 'ディスコグラフィー';

  @override
  String get miscDismiss => '閉じる';

  @override
  String get miscDownloadFormatAac192 => 'AAC · 192 kbps';

  @override
  String get miscDownloadFormatAac192Subtitle => '192 kbps AAC (.m4a)';

  @override
  String get miscDownloadFormatAac256 => 'AAC · 256 kbps';

  @override
  String get miscDownloadFormatAac256Subtitle => '256 kbps AAC (.m4a)';

  @override
  String get miscDownloadFormatFlac => 'FLAC · ロスレス';

  @override
  String get miscDownloadFormatFlacSubtitle => 'ロスレス FLAC トランスコード';

  @override
  String get miscDownloadFormatMp3Kbps128 => 'MP3 · 128 kbps';

  @override
  String get miscDownloadFormatMp3Kbps128Subtitle => '容量を抑えた 128 kbps MP3';

  @override
  String get miscDownloadFormatMp3Kbps192 => 'MP3 · 192 kbps';

  @override
  String get miscDownloadFormatMp3Kbps192Subtitle => '192 kbps MP3';

  @override
  String get miscDownloadFormatMp3Kbps320 => 'MP3 · 320 kbps';

  @override
  String get miscDownloadFormatMp3Kbps320Subtitle => '高い互換性の 320 kbps MP3';

  @override
  String get miscDownloadFormatOpus128 => 'OPUS · 128 kbps';

  @override
  String get miscDownloadFormatOpus128Subtitle =>
      'オフライン容量を節約するコンパクトな 128 kbps Opus';

  @override
  String get miscDownloadFormatOpus192 => 'OPUS · 192 kbps';

  @override
  String get miscDownloadFormatOpus192Subtitle => '高効率な 192 kbps Opus';

  @override
  String get miscDownloadFormatOpus256 => 'OPUS · 256 kbps';

  @override
  String get miscDownloadFormatOpus256Subtitle => '原音に近い高音質の 256 kbps Opus';

  @override
  String get miscDownloadFormatOriginal => 'オリジナル（ロスレス / 原盤）';

  @override
  String get miscDownloadFormatOriginalSubtitle => 'トランスコードせずに元のソースファイルを保存します';

  @override
  String get miscDownloadFormatSameAsStreaming => 'ストリーミング音質と同じ';

  @override
  String get miscDownloadFormatSameAsStreamingSubtitle => '現在のストリーミング音質設定に従います';

  @override
  String get miscEditShareLower => '共有を編集';

  @override
  String get miscEmailOptional => 'メールアドレス（任意）';

  @override
  String get miscEnterCodeToApproveUpper => '承認するにはこのコードを入力';

  @override
  String get miscEnterCredentialsSubtitle => '認証情報を入力して再生を始めましょう。';

  @override
  String get miscEnterNewPasswordToReplace => '置き換える新しいパスワードを入力';

  @override
  String get miscEnterOnzokuServerUrl => 'Onzoku サーバーの URL を入力してください。';

  @override
  String get miscEnterSharePassword => '再生するには共有パスワードを入力してください。';

  @override
  String get miscEnterValidServerUrl =>
      '有効なサーバー URL を入力してください（例: https://music.example.com）';

  @override
  String get miscExitMiniPlayer => 'ミニプレーヤーを終了';

  @override
  String get miscExitTvModeSubtitle => '標準の Kikite インターフェースに戻ります';

  @override
  String get miscExpired => '期限切れ';

  @override
  String miscExpiresDate(String date) {
    return '有効期限 $date';
  }

  @override
  String miscExpiresIn(String countdown) {
    return '残り $countdown';
  }

  @override
  String get miscExternalLinkApiKeyPrompt =>
      '外部リンクが API キーを使ってこのサーバーへのサインインを要求しています:';

  @override
  String miscFailedToConnectPairedKey(String error) {
    return 'ペアリング済みキーでの接続に失敗しました: $error';
  }

  @override
  String miscFailedToDeleteShare(String error) {
    return '共有の削除に失敗しました: $error';
  }

  @override
  String miscFailedToSaveLogs(String error) {
    return 'ログの保存に失敗しました: $error';
  }

  @override
  String miscFailedToSetRating(String error) {
    return '評価の設定に失敗しました: $error';
  }

  @override
  String miscFailedToShareLogs(String error) {
    return 'ログの共有に失敗しました: $error';
  }

  @override
  String miscFailedToUpdateShare(String error) {
    return '共有の更新に失敗しました: $error';
  }

  @override
  String get miscFavoriteAlbums => 'お気に入りのアルバム';

  @override
  String get miscFavoriteArtists => 'お気に入りのアーティスト';

  @override
  String get miscFavoriteSongs => 'お気に入りの曲';

  @override
  String get miscFieldRequired => '必須';

  @override
  String get miscFilterByMusicLibrary => '音楽ライブラリで絞り込み';

  @override
  String get miscFullPlayer => 'フルプレーヤー';

  @override
  String get miscGenerateCode => 'コードを生成';

  @override
  String get miscGenerateNewCode => '新しいコードを生成';

  @override
  String get miscGeneratingEllipsis => '生成中…';

  @override
  String get miscGoOnline => 'オンラインに戻る';

  @override
  String get miscGoToKikite => 'Kikite へ移動';

  @override
  String get miscGuestCouldNotJoin => 'ゲストセッションに参加できませんでした。';

  @override
  String get miscGuestDisplayNameHint => 'セッション内での表示名';

  @override
  String get miscGuestEnterJoinCode => 'セッション参加コードを入力してください。';

  @override
  String get miscGuestEnterServerUrl => 'Onzoku サーバーの URL を入力してください。';

  @override
  String miscGuestHostLabel(String host) {
    return 'ゲスト · $host';
  }

  @override
  String miscGuestListenAlongCount(String countLabel) {
    return 'ゲストと一緒に聴く（$countLabel）';
  }

  @override
  String get miscGuestShareMode => 'ゲスト共有モード';

  @override
  String get miscHeaderName => 'ヘッダー名';

  @override
  String get miscHidePassword => 'パスワードを隠す';

  @override
  String get miscHideQr => 'QR を隠す';

  @override
  String get miscHideQueueLyricsPanelShortcut => 'キューと歌詞パネルを隠す (Q)';

  @override
  String get miscHistoryUnavailableSubtitle =>
      'お使いのサーバーは getScrobbles.view を公開していません。スクロブル履歴が有効なサーバーに接続してください。';

  @override
  String get miscHistoryUnavailableTitle => '再生履歴を利用できません';

  @override
  String get miscImplicitSessionHint => 'この端末の自動セッション · 他の端末からいつでも共有・参加できます';

  @override
  String get miscIncorrectPasswordRetry => 'パスワードが正しくありません。もう一度お試しください。';

  @override
  String get miscInvalidPairingPayload => 'サーバーから無効なペアリングデータが返されました。';

  @override
  String get miscInvalidServerUrl => '無効なサーバー URL';

  @override
  String miscInviteAssignedAccount(String username) {
    return '割り当てアカウント: $username';
  }

  @override
  String get miscInviteChecking => '招待リンクを確認しています…';

  @override
  String get miscInviteEnterNewPassword => '新しいパスワードを入力してください。';

  @override
  String get miscInviteInvalidDefault => 'この招待リンクは無効か、期限切れ、またはすでに使用されています。';

  @override
  String miscInviteLoadError(String error) {
    return '招待を読み込めませんでした: $error';
  }

  @override
  String miscInvitePasswordResetFor(String username) {
    return '$username のパスワードリセット';
  }

  @override
  String get miscInvitePasswordsMismatch => 'パスワードが一致しません。';

  @override
  String get miscInviteResetPasswordTitle => 'パスワードをリセット';

  @override
  String get miscInviteServerUrlMissing =>
      'この招待リンクにはサーバー URL が含まれていません。続行するには以下に Onzoku サーバーの URL を入力してください。';

  @override
  String get miscInviteSetupAccountTitle => 'アカウントを設定';

  @override
  String miscInviteSetupFailed(String error) {
    return 'セットアップを完了できませんでした: $error';
  }

  @override
  String get miscInviteUnavailable => '招待リンクを利用できません';

  @override
  String get miscInviteUsernameEmpty => 'ユーザー名は空にできません。';

  @override
  String get miscJoinCodeHelpFederated =>
      'CODE、またはフェデレーションサーバーの場合は CODE@server.example.com を入力します。';

  @override
  String get miscJoinCodeHelpGuest =>
      'リモートの Onzoku 一緒に聴くセッションに一時ゲストとして参加するには、CODE@server.example.com を入力してください。';

  @override
  String get miscJoinCodeHintFederated =>
      'K7M9P2 または K7M9P2@server.example.com';

  @override
  String get miscJoinListenAlongGuest => 'ゲストとして一緒に聴くに参加';

  @override
  String get miscJoinWithCode => 'コードで参加';

  @override
  String miscKeepCurrentExpiryDate(String date) {
    return '現在の設定を維持（$date）';
  }

  @override
  String get miscKeepCurrentExpiryNever => '現在の設定を維持（無期限）';

  @override
  String get miscKikiteDocuments => 'Kikite Documents';

  @override
  String get miscKikiteTv => 'Kikite TV';

  @override
  String miscKikiteUpdateAvailable(String version) {
    return 'Kikite v$version が利用可能です';
  }

  @override
  String get miscLegacyUpAuth => 'レガシー u/p 認証';

  @override
  String get miscLegacyUpAuthSubtitle => 'トークン認証非対応の古い Subsonic サーバー専用';

  @override
  String miscLibraryFolderFallback(String id) {
    return 'ライブラリ $id';
  }

  @override
  String miscListenerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'リスナー $count人',
      one: 'リスナー 1人',
    );
    return '$_temp0';
  }

  @override
  String miscListeningCount(int count) {
    return '$count人が再生中';
  }

  @override
  String get miscListeningHistorySubtitle => '最近再生した曲を時系列で表示します';

  @override
  String get miscListeningHistoryTitle => '再生履歴';

  @override
  String miscListeningTogetherCount(String countLabel) {
    return '一緒に聴く（$countLabel）';
  }

  @override
  String get miscLiveActivitySubtitle => 'このサーバーで現在音楽を聴いているユーザー';

  @override
  String get miscLiveActivityTitle => 'サーバーのライブアクティビティ';

  @override
  String get miscLoadMore => 'さらに読み込む';

  @override
  String get miscLocalBadge => 'ローカル';

  @override
  String get miscLocalFoldersOnDevice => 'この端末のローカルフォルダ';

  @override
  String get miscLocalLanUrlHelp =>
      'ローカルネットワーク上で到達可能な場合に自動使用され、到達できない場合はメイン URL へフォールバックします。';

  @override
  String get miscLocalLanUrlOptionalUpper => 'ローカル LAN URL（任意）';

  @override
  String get miscLogLevelAllLower => 'すべて';

  @override
  String get miscLogLevelErrorLower => 'error';

  @override
  String get miscLogLevelWarn => 'Warn';

  @override
  String get miscLogLevelWarnLower => 'warn';

  @override
  String get miscLogsFileTypeLabel => 'ログ / テキストファイル';

  @override
  String get miscLogsShareSubject => 'Kikite アプリログ';

  @override
  String get miscLyricsEditor => '歌詞エディタ';

  @override
  String get miscManageLocalFolders => 'ローカルフォルダを管理';

  @override
  String get miscManualLogin => '手動ログイン';

  @override
  String get miscMaximize => '最大化';

  @override
  String get miscMiniPlayerAlwaysOnTop => 'ミニプレーヤー（常に最前面）';

  @override
  String get miscMinimize => '最小化';

  @override
  String get miscMoreActions => 'その他の操作';

  @override
  String get miscMoreOptions => 'その他のオプション';

  @override
  String get miscMusicServerFallback => '音楽サーバー';

  @override
  String get miscNameUpper => '名前';

  @override
  String get miscNetworkMobileData => 'モバイルデータ';

  @override
  String get miscNetworkWifiEthernet => 'Wi-Fi / 有線 LAN';

  @override
  String get miscNewPassword => '新しいパスワード';

  @override
  String get miscNewPasswordKeepBlank => '新しいパスワード（空欄で変更なし）';

  @override
  String get miscNextTrackLower => '次の曲';

  @override
  String get miscNoActiveListenersSubtitle => 'このサーバーの誰かが音楽を再生し始めるとここに表示されます。';

  @override
  String get miscNoActiveListenersTitle => '現在再生中のリスナーはいません';

  @override
  String get miscNoActiveServerConnected => '接続中のアクティブなサーバーがありません。';

  @override
  String get miscNoActiveSessionsHint =>
      'いずれかの端末で再生を始めるとライブリスニングセッションが自動作成されます。下のコード入力で参加することもできます。';

  @override
  String get miscNoActiveShares => '有効な共有はまだありません。曲・アルバム・プレイリストを右クリックして共有できます。';

  @override
  String get miscNoAlbumsFound => 'アルバムが見つかりません';

  @override
  String get miscNoArtistsFound => 'アーティストが見つかりません';

  @override
  String get miscNoBookmarksHint => '再生中メニューの「ブックマークを保存…」から現在の再生位置を保存できます。';

  @override
  String get miscNoBookmarksYet => '保存されたブックマークはまだありません';

  @override
  String get miscNoFavoritesYet => 'お気に入りはまだありません';

  @override
  String get miscNoFolderSelected => 'フォルダが選択されていません。設定からいつでも追加できます。';

  @override
  String get miscNoInternetOfflineBanner => 'インターネット未接続 — オフラインモード';

  @override
  String get miscNoListeningHistoryHint => '聴いた曲がタイムスタンプ付きでここに表示されます。';

  @override
  String get miscNoListeningHistoryYet => '再生履歴はまだありません';

  @override
  String get miscNoLogEntries => 'ログ項目はありません';

  @override
  String miscNoMatchesForQuery(String query) {
    return '「$query」に一致する項目はありません。';
  }

  @override
  String get miscNoPlaylistsFound => 'プレイリストが見つかりません';

  @override
  String get miscNoPlaylistsYet => 'プレイリストはまだありません';

  @override
  String get miscNoServersSavedPairAbove =>
      '保存済みのサーバーはありません。上からサーバーをペアリングしてください。';

  @override
  String get miscNoteOptional => 'メモ（任意）';

  @override
  String get miscNothingPlayingTvSubtitle =>
      'アルバム、プレイリスト、または曲を選んでテレビで再生を始めましょう。';

  @override
  String get miscNothingPlayingYet => 'まだ再生されていません';

  @override
  String get miscOfflineModeActiveBanner => 'オフラインモード有効 — ローカルダウンロードから再生中';

  @override
  String get miscOledBurnInPixelShift => 'OLED 焼き付き防止ピクセルシフト';

  @override
  String get miscOledBurnInPixelShiftSubtitle =>
      'スクリーンセーバー表示中に再生中画面の要素をわずかに動かします';

  @override
  String get miscOnlyContinueIfTrusted =>
      'ご自身でこのリンクを開き、このサーバーを信頼している場合のみ続行してください。';

  @override
  String get miscOnzokuServerUrl => 'Onzoku サーバー URL';

  @override
  String get miscOpenApp => 'アプリを開く';

  @override
  String get miscOpenInKikite => 'Kikite で開く';

  @override
  String get miscOpenLocalMode => 'ローカルモードを開く';

  @override
  String get miscOtherActiveSessions => 'その他のアクティブなセッション';

  @override
  String miscPairApproveError(String error) {
    return 'ペアリングコードを承認できませんでした: $error';
  }

  @override
  String get miscPairApproveSignInFirst =>
      'この TV を承認するには、先に Onzoku サーバーにサインインしてください。';

  @override
  String get miscPairApproveSuccess => 'TV をペアリングしました！テレビ画面に戻れます。';

  @override
  String get miscPairNewServer => '新しいサーバーをペアリング';

  @override
  String get miscPairSwitchServer => 'サーバーをペアリング / 切り替え';

  @override
  String get miscPairTv => 'TV をペアリング';

  @override
  String get miscPairTvDeviceTitle => 'TV / デバイスをペアリング';

  @override
  String get miscPairTvNow => '今すぐ TV をペアリング';

  @override
  String get miscPairTvPromptSubtitle =>
      'QR コードの読み取りまたは 6 桁のコードでこの TV を手軽にペアリングします。';

  @override
  String get miscPairTvSubtitle =>
      'スマートフォンで QR コードを読み取るかブラウザでコードを入力してください — TV での文字入力は不要です。';

  @override
  String get miscPairTvWithOnzoku => 'TV を Onzoku とペアリング';

  @override
  String get miscPairingApprovedConnecting => 'ペアリングが承認されました！TV に接続しています…';

  @override
  String get miscPairingMissingApiKey =>
      'ペアリングは承認されましたが、サーバーから API キーが返されませんでした。';

  @override
  String get miscPasswordProtected => 'パスワード保護';

  @override
  String get miscPasteApiKey => 'API キーを貼り付け';

  @override
  String get miscPlayAllTitle => 'すべて再生';

  @override
  String get miscPlayInInstalledApp => 'インストール済みアプリで再生';

  @override
  String get miscPlayNextTitle => '次に再生';

  @override
  String get miscPlayingAudio => 'オーディオ再生中';

  @override
  String get miscPlaylist => 'プレイリスト';

  @override
  String get miscPodcastChannelDeleted => 'ポッドキャストチャンネルを削除しました';

  @override
  String get miscPodcastCollapseEpisodes => 'エピソードを折りたたむ';

  @override
  String miscPodcastCouldNotDeleteChannel(String error) {
    return 'チャンネルを削除できませんでした: $error';
  }

  @override
  String miscPodcastCouldNotDeleteEpisode(String error) {
    return 'エピソードを削除できませんでした: $error';
  }

  @override
  String miscPodcastDeleteChannelBody(String title) {
    return '「$title」とサーバー上のエピソードを削除しますか？';
  }

  @override
  String miscPodcastDownloadRequestFailed(String error) {
    return 'ダウンロード要求に失敗しました: $error';
  }

  @override
  String miscPodcastDownloadRequested(String title) {
    return '「$title」のサーバーダウンロードを要求しました';
  }

  @override
  String miscPodcastEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countエピソード',
      one: '1エピソード',
    );
    return '$_temp0';
  }

  @override
  String miscPodcastEpisodeDeleted(String title) {
    return 'エピソード「$title」を削除しました';
  }

  @override
  String get miscPodcastInvalidRssUrl => '有効な http(s) RSS URL を入力してください';

  @override
  String get miscPodcastNoSubscriptionsHint =>
      'RSS フィード URL を購読してエピソードの閲覧・ストリーミングを始めましょう。';

  @override
  String miscPodcastRefreshFailed(String error) {
    return '更新に失敗しました: $error';
  }

  @override
  String get miscPodcastRefreshRequested => 'サーバー上でポッドキャスト更新を要求しました';

  @override
  String get miscPodcastShowEpisodes => 'エピソードを表示';

  @override
  String get miscPodcastStatusCompleted => '完了';

  @override
  String get miscPodcastStatusDownloading => 'ダウンロード中';

  @override
  String get miscPodcastStatusError => 'エラー';

  @override
  String get miscPodcastStatusSkipped => 'スキップ';

  @override
  String get miscPodcastSubscribeRssFeed => 'RSS フィードを購読';

  @override
  String get miscPodcastSubscribed => 'ポッドキャストフィードを購読しました';

  @override
  String miscPodcastSubscriptionFailed(String error) {
    return '購読に失敗しました: $error';
  }

  @override
  String get miscPodcastTabChannels => 'チャンネル';

  @override
  String get miscPodcastTabNewestEpisodes => '最新エピソード';

  @override
  String get miscPopularTracks => '人気の曲';

  @override
  String get miscPreviousTrackLower => '前の曲';

  @override
  String get miscProtectShareWithPassword => '共有をパスワードで保護';

  @override
  String get miscProtectedShare => 'パスワード保護された共有';

  @override
  String get miscQrShort => 'QR';

  @override
  String get miscQualityBalancedOpusLabel => 'バランス · 192 OPUS';

  @override
  String get miscQualityBalancedOpusSubtitle => '192 kbps Opus — 通信量に対して高効率';

  @override
  String get miscQualityDataSaverMp3Label => 'データ節約 · 192 MP3';

  @override
  String get miscQualityDataSaverMp3Subtitle => '低速回線向けの 192 kbps MP3';

  @override
  String get miscQualityHighMp3Label => '高音質 · 320 MP3';

  @override
  String get miscQualityHighMp3Subtitle => '幅広い互換性の 320 kbps MP3 トランスコード';

  @override
  String get miscQualityMaxLabel => '最高音質（オリジナル）';

  @override
  String get miscQualityMaxSubtitle => '元のロスレスまたはソースファイルをそのままストリーミング';

  @override
  String get miscQueueIsEmpty => 'キューは空です';

  @override
  String get miscQuickPick => 'クイックピック';

  @override
  String get miscRadioAddStationTitle => 'ラジオ局を追加';

  @override
  String miscRadioAddedStation(String name) {
    return '放送局「$name」を追加しました';
  }

  @override
  String miscRadioCouldNotDeleteStation(String error) {
    return '放送局を削除できませんでした: $error';
  }

  @override
  String miscRadioCouldNotSaveStation(String error) {
    return '放送局を保存できませんでした: $error';
  }

  @override
  String miscRadioDeleteConfirmBody(String name) {
    return '「$name」をインターネットラジオ局から削除しますか？';
  }

  @override
  String get miscRadioDeleteStationTooltip => '放送局を削除';

  @override
  String miscRadioDeletedStation(String name) {
    return '「$name」を削除しました';
  }

  @override
  String get miscRadioEditStationTitle => 'ラジオ局を編集';

  @override
  String get miscRadioInvalidStreamUrl => '有効な http(s) ストリーム URL を入力してください';

  @override
  String get miscRadioStationNameHint => '例: SomaFM Groove Salad';

  @override
  String miscRadioUpdatedStation(String name) {
    return '放送局「$name」を更新しました';
  }

  @override
  String miscRateItemTitle(String title) {
    return '「$title」を評価';
  }

  @override
  String miscRateOutOfFive(int star) {
    return '$star / 5 に評価';
  }

  @override
  String miscRatedOutOfFive(int rating) {
    return '評価: $rating / 5';
  }

  @override
  String get miscRecentlyAddedTitle => '最近追加した項目';

  @override
  String get miscRecentlyPlayedTitle => '最近再生した曲';

  @override
  String get miscRefreshBookmarks => 'ブックマークを更新';

  @override
  String get miscRefreshHistoryTooltip => '履歴を更新';

  @override
  String get miscRefreshLibrary => 'ライブラリを更新';

  @override
  String get miscRefreshLiveActivityTooltip => 'ライブアクティビティを更新';

  @override
  String miscReleaseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count作品',
      one: '1作品',
    );
    return '$_temp0';
  }

  @override
  String get miscRemoteControl => 'リモート操作';

  @override
  String miscRemoteDeviceCount(int count) {
    return 'リモート $count台';
  }

  @override
  String get miscRemoveHeader => 'ヘッダーを削除';

  @override
  String miscRemoveLocalLibraryBody(String name) {
    return '保存済みライブラリから「$name」を削除しますか？ディスク上の音声ファイルは削除されません。';
  }

  @override
  String get miscRemoveLocalMusicConfirm => 'ローカル音楽を削除しますか？';

  @override
  String get miscRemoveLocalMusicProfile => 'ローカル音楽プロファイルを削除';

  @override
  String miscRemoveSavedServerBody(String name, String url) {
    return '保存済みサーバーから「$name」（$url）を削除しますか？';
  }

  @override
  String get miscRemoveServer => 'サーバーを削除';

  @override
  String get miscRemoveServerConfirm => 'サーバーを削除しますか？';

  @override
  String miscRemovedBookmarkFor(String title) {
    return '「$title」のブックマークを削除しました';
  }

  @override
  String miscRemovedItemFromFavorites(String name) {
    return '「$name」をお気に入りから削除しました';
  }

  @override
  String get miscRequestFailed => 'リクエストに失敗しました';

  @override
  String get miscRequestingPairingCode => 'ペアリングコードを要求しています…';

  @override
  String get miscResetPasswordAndSignIn => 'パスワードをリセットしてサインイン';

  @override
  String get miscRestore => '元に戻す';

  @override
  String get miscRetryNow => '今すぐ再試行';

  @override
  String miscRevokeShareConfirm(String label) {
    return '共有リンク「$label」を取り消しますか？このリンクからはアクセスできなくなります。';
  }

  @override
  String get miscSaveAllLogsTooltip => 'すべてのログをファイルに保存';

  @override
  String get miscSaveBookmarkTitle => 'ブックマークを保存';

  @override
  String miscSaveFilteredLogsTooltip(String level) {
    return '$level ログをファイルに保存';
  }

  @override
  String miscSavedLogsToPath(String path) {
    return 'ログを $path に保存しました';
  }

  @override
  String miscSavedPlaylist(String name) {
    return 'プレイリスト「$name」を保存しました';
  }

  @override
  String get miscSavingEllipsis => '保存中…';

  @override
  String miscScanWithKikiteJoin(String code) {
    return 'Kikite で読み取って一緒に聴くに参加（$code）';
  }

  @override
  String get miscScanning => 'スキャン中';

  @override
  String miscScanningCount(int count) {
    return 'スキャン中 ($count)';
  }

  @override
  String get miscScanningFoldersEllipsis => 'フォルダをスキャン中…';

  @override
  String miscScanningProgress(int processed, int total) {
    return 'スキャン中 ($processed/$total)';
  }

  @override
  String get miscScreensaverDelay => 'スクリーンセーバー開始時間';

  @override
  String get miscScreensaverDelaySubtitle =>
      '再生中画面で無操作が続いたときにコントロールをフェードアウトします';

  @override
  String miscSearchFailed(String error) {
    return '検索に失敗しました: $error';
  }

  @override
  String get miscSelect => '選択';

  @override
  String get miscSelectAll => 'すべて選択';

  @override
  String get miscSelectArtist => 'アーティストを選択';

  @override
  String miscSelectedCount(int count) {
    return '$count件選択中';
  }

  @override
  String get miscServerNameHint => '自宅 Onzoku';

  @override
  String get miscServerUnreachableOfflineBanner => 'サーバーに接続できません — オフラインモード';

  @override
  String get miscServerUrlAndCredsRequired => 'サーバー URL と認証情報が必要です。';

  @override
  String miscSessionCouldNotJoinCode(String code) {
    return 'セッション $code に参加できませんでした。';
  }

  @override
  String miscSessionJoinedCode(String code) {
    return 'リスニングセッション $code に参加しました';
  }

  @override
  String get miscSessionLabel => 'セッション';

  @override
  String miscSetRatingTapAgain(int star) {
    return '評価を $star に設定（もう一度タップで解除）';
  }

  @override
  String get miscShareAllLogsTooltip => 'すべてのログを共有';

  @override
  String get miscShareAndCopy => '共有してコピー';

  @override
  String get miscShareDescriptionHint => 'アルバム / 曲のメモ';

  @override
  String miscShareFailed(String error) {
    return '共有に失敗しました: $error';
  }

  @override
  String miscShareFilteredLogsTooltip(String level) {
    return '$level ログを共有';
  }

  @override
  String get miscShareLoadFailed => 'この共有を読み込めませんでした。';

  @override
  String get miscShareNoPlayableTracks => 'この共有には再生可能な曲が含まれていません。';

  @override
  String get miscShareNoServerUrl => 'この共有リンクにはサーバー URL が指定されていません。';

  @override
  String get miscSharePassword => '共有パスワード';

  @override
  String miscShareSummary(int items, int visits) {
    return '$items件 · $visits回閲覧';
  }

  @override
  String miscShareSummaryWithExpiry(int items, int visits, String expiry) {
    return '$items件 · $visits回閲覧 · 期限 $expiry';
  }

  @override
  String get miscShareUnavailable => '共有を利用できません';

  @override
  String get miscSharedAlbum => '共有アルバム';

  @override
  String miscSharedBy(String username) {
    return '$username が共有';
  }

  @override
  String get miscSharedPlaylist => '共有プレイリスト';

  @override
  String get miscSharingEllipsis => '共有中…';

  @override
  String get miscShowInDiscordRpcSubtitle =>
      'フレンドの画面に「一緒に聴くに参加」ボタンが表示されます（自分のプロフィールでは非表示。https:// 公開 URL が必要）';

  @override
  String get miscShowPassword => 'パスワードを表示';

  @override
  String get miscShowQueueLyricsPanelShortcut => 'キューと歌詞パネルを表示 (Q)';

  @override
  String miscSignInFailed(String error) {
    return 'サインインに失敗しました: $error';
  }

  @override
  String get miscSignInToPlayTrack => 'この曲を再生するには先にサーバーへサインインしてください。';

  @override
  String miscSignInToServer(String serverName) {
    return '$serverName にサインイン';
  }

  @override
  String get miscSignInToServerGeneric => 'サーバーにサインイン';

  @override
  String get miscSignInToViewPlaylists => 'プレイリストを見るにはサインインしてください';

  @override
  String miscSignIntoServerQuestion(String serverName) {
    return '$serverName にサインインしますか？';
  }

  @override
  String miscSignedIntoServer(String serverName) {
    return '$serverName にサインインしました';
  }

  @override
  String get miscSleepTimerActiveEndOfTrack => '有効: 現在の曲の終了時に一時停止';

  @override
  String miscSleepTimerMinutes(int minutes) {
    return '$minutes分';
  }

  @override
  String miscSleepTimerRemaining(String countdown) {
    return '残り: $countdown';
  }

  @override
  String get miscSolo => 'ソロ';

  @override
  String get miscStar => 'お気に入り';

  @override
  String miscStarsOfFive(int rating) {
    return '5段階中 $rating';
  }

  @override
  String get miscStatsActivitySubtitle => 'このサーバー全体で現在再生中';

  @override
  String get miscStatsEmptySubtitle => '曲を再生すると、よく聴くアーティスト、アルバム、曲、ジャンルが表示されます。';

  @override
  String miscStatsEmptyTitle(String rangeLabel) {
    return '$rangeLabel の再生履歴はありません';
  }

  @override
  String get miscStatsHistorySubtitle => '最近のスクロブル（時系列）';

  @override
  String get miscStatsHoursListened => '総再生時間';

  @override
  String miscStatsPlaysCount(int count) {
    return '$count回再生';
  }

  @override
  String get miscStatsRange1yDesc => '過去 1 年間';

  @override
  String get miscStatsRange1yPill => '1年';

  @override
  String get miscStatsRange30dDesc => '過去 30 日間';

  @override
  String get miscStatsRange30dPill => '30日';

  @override
  String get miscStatsRange7dDesc => '過去 7 日間';

  @override
  String get miscStatsRange7dPill => '7日';

  @override
  String get miscStatsRange90dDesc => '過去 90 日間';

  @override
  String get miscStatsRange90dPill => '90日';

  @override
  String get miscStatsRangeAllDesc => '全期間';

  @override
  String get miscStatsRefreshTooltip => '統計を更新';

  @override
  String get miscStatsSaveTopTracksPlaylist => 'トップ曲をプレイリストとして保存';

  @override
  String get miscStatsSectionHistory => '履歴';

  @override
  String get miscStatsSectionLiveActivity => 'ライブアクティビティ';

  @override
  String get miscStatsSectionOverview => '概要';

  @override
  String get miscStatsTopAlbums => 'トップアルバム';

  @override
  String get miscStatsTopArtists => 'トップアーティスト';

  @override
  String get miscStatsTopGenres => 'トップジャンル';

  @override
  String get miscStatsTopTracks => 'トップ曲';

  @override
  String get miscStatsTotalPlays => '総再生回数';

  @override
  String get miscStatsUnavailableSubtitle =>
      '現在の Subsonic サーバーは /rest/onzoku/stats に対応していません。再生統計を表示するには Onzoku サーバーに接続してください。';

  @override
  String get miscStatsUnavailableTitle => 'このサーバーでは再生統計を利用できません';

  @override
  String get miscStatsUniqueAlbums => '再生アルバム数';

  @override
  String get miscStatsUniqueArtists => '再生アーティスト数';

  @override
  String get miscStatusPaused => '一時停止';

  @override
  String get miscStatusPlaying => '再生中';

  @override
  String get miscStreamToAirPlaySubtitle => 'AirPlay スピーカーや Apple TV にストリーミング';

  @override
  String get miscSwitch => '切り替え';

  @override
  String get miscSwitchServer => 'サーバーを切り替え';

  @override
  String get miscThisDevice => 'この端末';

  @override
  String miscTimeHoursAgo(int hours) {
    return '$hours時間前';
  }

  @override
  String miscTimeHoursMinutesAgo(int hours, int minutes) {
    return '$hours時間$minutes分前';
  }

  @override
  String get miscTimeJustNow => 'たった今';

  @override
  String miscTimeMinutesAgo(int minutes) {
    return '$minutes分前';
  }

  @override
  String miscTimeYesterdayAt(String time) {
    return '昨日 $time';
  }

  @override
  String get miscToggleShuffleLower => 'シャッフルを切り替え';

  @override
  String get miscTokenAuthHelp =>
      '下のレガシー u/p 認証を有効にしない限り、OpenSubsonic のソルト付きトークン認証 (MD5) を使用します。';

  @override
  String miscTracksCountRaw(int count) {
    return '$count曲';
  }

  @override
  String miscTracksWillBeAdded(int count) {
    return '$count曲が追加されます。';
  }

  @override
  String miscTranscodeProfileLabelBitrate(String format, int bitRate) {
    return '$format · $bitRate kbps';
  }

  @override
  String miscTranscodeProfileLabelLossless(String format) {
    return '$format · ロスレス';
  }

  @override
  String miscTranscodeProfileSubtitleBitrate(int bitRate, String format) {
    return 'サーバートランスコードプロファイル（$bitRate kbps $format）';
  }

  @override
  String miscTranscodeProfileSubtitleLossless(String format) {
    return 'サーバートランスコードプロファイル（$format）';
  }

  @override
  String get miscTrustSelfSignedTls => '自己署名 TLS 証明書を信頼する';

  @override
  String get miscTrustSelfSignedTlsSubtitle =>
      'セキュリティ注意: このサーバーに設定されたホスト名に対してのみ CA 検証をスキップします。信頼できるセルフホストサーバーでのみ有効にしてください。';

  @override
  String get miscTvSearchEmptyPrompt => '上にキーワードを入力してライブラリを検索してください。';

  @override
  String get miscTvSearchHint => '曲、アルバム、アーティストを検索…';

  @override
  String get miscTvSettings => 'TV 設定';

  @override
  String get miscUnknownArtist => '不明なアーティスト';

  @override
  String get miscUnknownTrack => '不明な曲';

  @override
  String get miscUnlock => 'ロック解除';

  @override
  String get miscUnrated => '未評価';

  @override
  String get miscUnstar => 'お気に入り解除';

  @override
  String miscUpNextCount(int count) {
    return '次に再生 ($count)';
  }

  @override
  String get miscUpdate => '更新';

  @override
  String get miscUpdateCredentials => '認証情報を更新';

  @override
  String miscUploadToServer(String serverName) {
    return '$serverName にアップロード';
  }

  @override
  String get miscUrlUpper => 'URL';

  @override
  String get miscUseKikiteDocumentsFolder => 'Kikite Documents フォルダを使用';

  @override
  String get miscUsernameAndPassword => 'ユーザー名とパスワード';

  @override
  String get miscUsernameHintLower => 'ユーザー名';

  @override
  String miscUsernameRequiredForAuthMode(String authMode) {
    return '$authMode にはユーザー名が必要です。';
  }

  @override
  String get miscVisualizer => 'ビジュアライザー';

  @override
  String get miscWindowTooNarrowForPanel =>
      'ウィンドウ幅が狭すぎるため、キューと歌詞パネルを固定表示できません。';

  @override
  String brwFailedToLoadAlbum(String error) {
    return 'アルバムを読み込めませんでした: $error';
  }

  @override
  String get brwShowAllResults => 'すべての結果を表示';

  @override
  String get brwLoadMore => 'さらに読み込む';

  @override
  String get brwLoadMoreSongs => 'さらに曲を読み込む';

  @override
  String get brwSearchYourLibrary => 'ライブラリを検索';

  @override
  String get brwScanningLocalFolders => 'ローカル音楽フォルダをスキャン中…';

  @override
  String get brwStatsCardSubtitle => 'よく聴くアーティスト、アルバム、曲、ジャンル';

  @override
  String get brwFeaturedPick => 'おすすめピックアップ';

  @override
  String get brwPlayInstantMix => 'インスタントミックスを再生';

  @override
  String get brwShuffleInstantMix => 'インスタントミックスをシャッフル';

  @override
  String get brwJumpBackIn => '続きから聴く';

  @override
  String brwRefreshSection(String title) {
    return '$title を更新';
  }

  @override
  String get brwScrollLeft => '左にスクロール';

  @override
  String get brwScrollRight => '右にスクロール';

  @override
  String brwNoTracksAvailableForMix(String title) {
    return '$title に利用できる曲がありません';
  }

  @override
  String brwCouldNotStartMix(String title) {
    return '$title を開始できませんでした';
  }

  @override
  String get brwMixFavoritesTitle => 'お気に入りミックス';

  @override
  String brwStarredTracksCount(int count) {
    return 'お気に入り $count曲';
  }

  @override
  String get brwMixFavoritesSub => 'お気に入りの曲';

  @override
  String get brwMixOnRepeatTitle => 'オンリピート';

  @override
  String get brwMixOnRepeatSub => 'よく再生するローテーション';

  @override
  String get brwMixForgottenTitle => '忘れられたお気に入り';

  @override
  String get brwMixForgottenSub => '最近あまり聴いていない名曲';

  @override
  String get brwMixNewUnplayedTitle => '新着・未再生';

  @override
  String get brwMixNewUnplayedSub => '最近追加された曲';

  @override
  String get brwMixesTitle => 'ミックス';

  @override
  String get brwQuickMix => 'クイックミックス';

  @override
  String brwPlayItemTooltip(String title) {
    return '$title を再生';
  }

  @override
  String get brwNoActiveServerConnected => '接続中のアクティブなサーバーがありません。';

  @override
  String get brwInvalidStartYear => '有効な開始年を入力してください。';

  @override
  String get brwInvalidEndYear => '有効な終了年を入力してください。';

  @override
  String get brwStartYearBeforeEndYear => '開始年は終了年より前にしてください。';

  @override
  String get brwNoTracksMatchedFilters => '条件に一致する曲がありませんでした。';

  @override
  String brwFailedBuildMix(String error) {
    return 'ミックスの作成に失敗しました: $error';
  }

  @override
  String get brwQuickMixBuilder => 'クイックミックス作成';

  @override
  String get brwGenreOptional => 'ジャンル（任意）';

  @override
  String get brwAnyGenreHint => '任意のジャンル（例: Rock、Jazz、Electronic）';

  @override
  String get brwClearGenre => 'ジャンルをクリア';

  @override
  String get brwYearRangeOptional => '年代範囲（任意）';

  @override
  String get brwFromYear => '開始年';

  @override
  String get brwToYear => '終了年';

  @override
  String get brwFavoritesOnly => 'お気に入りのみ';

  @override
  String get brwFavoritesOnlySub => 'お気に入り登録した曲から絞り込む';

  @override
  String get brwTrackCountLabel => '曲数';

  @override
  String get brwBuildingMix => 'ミックスを作成中…';

  @override
  String get brwPlayMix => 'ミックスを再生';

  @override
  String get brwCouldNotLoadAlbums => 'アルバムを読み込めませんでした';

  @override
  String get brwNoAlbumsFound => 'アルバムが見つかりません。';

  @override
  String get brwRetryLoadingAlbums => 'アルバムの再読み込み';

  @override
  String get brwLoadMoreAlbums => 'さらにアルバムを読み込む';

  @override
  String brwNoTracksFoundForGenre(String genre) {
    return '「$genre」の曲は見つかりませんでした。';
  }

  @override
  String brwCouldNotPlayGenre(String error) {
    return 'ジャンルを再生できませんでした: $error';
  }

  @override
  String get brwAllGenres => 'すべてのジャンル';

  @override
  String brwAlbumsCountPlus(int count) {
    return '$count+ アルバム';
  }

  @override
  String brwNoAlbumsTaggedWithGenre(String genre) {
    return '「$genre」タグの付いたアルバムはありません。';
  }

  @override
  String get brwNoGenresFound => 'ジャンルが見つかりません';

  @override
  String brwGenresCount(int count) {
    return '$countジャンル';
  }

  @override
  String brwFilteredGenresCount(int filtered, int total) {
    return '$totalジャンル中 $filtered件';
  }

  @override
  String get brwFilterGenresHint => 'ジャンルを絞り込み…';

  @override
  String brwNoGenresMatch(String query) {
    return '「$query」に一致するジャンルはありません';
  }

  @override
  String get brwDecadeBefore1960 => '1960年以前';

  @override
  String brwDecadeLabel(int year) {
    return '$year年代';
  }

  @override
  String get brwNewest => '新しい順';

  @override
  String get brwOldest => '古い順';

  @override
  String brwAlbumsInDecade(String count, String decade) {
    return '$decadeのアルバム $count件';
  }

  @override
  String brwNoAlbumsFromDecade(String decade) {
    return '$decadeのアルバムはありません。';
  }

  @override
  String get brwAllLibraries => 'すべてのライブラリ';

  @override
  String brwLibraryWithId(String id) {
    return 'ライブラリ $id';
  }

  @override
  String get brwUpOneFolder => '上のフォルダへ';

  @override
  String get brwRootFolder => 'ルート';

  @override
  String brwPlayWithCount(int count) {
    return '再生 ($count)';
  }

  @override
  String get brwFilterFolderHint => 'フォルダ内を絞り込み…';

  @override
  String get brwFolderEmpty => 'このフォルダは空です。';

  @override
  String brwNoItemsMatch(String query) {
    return '「$query」に一致する項目はありません。';
  }

  @override
  String get brwTracksTab => '曲';

  @override
  String get brwDecadesTab => '年代';

  @override
  String get brwSortNameAz => '名前 (A–Z)';

  @override
  String get brwSortNameZa => '名前 (Z–A)';

  @override
  String get brwSortHighestRated => '評価が高い順';

  @override
  String get brwSortArtistAzDash => 'アーティスト (A–Z)';

  @override
  String get brwSortMostReleases => '作品数が多い順';

  @override
  String get brwSortTitleAzDash => 'タイトル (A–Z)';

  @override
  String get brwSortTitleZaDash => 'タイトル (Z–A)';

  @override
  String get brwSortAlbumAzDash => 'アルバム (A–Z)';

  @override
  String get brwSortMostTracks => '曲数が多い順';

  @override
  String brwScanningTracksProgress(int count) {
    return 'スキャン中（$count曲）…';
  }

  @override
  String get brwScanLibrary => 'ライブラリをスキャン';

  @override
  String get brwLibraryScanStarted => 'ライブラリスキャンを開始しました';

  @override
  String brwScanFailed(String error) {
    return 'スキャンに失敗しました: $error';
  }

  @override
  String get brwHistory => '履歴';

  @override
  String get brwFilterEllipsis => '絞り込み…';

  @override
  String get brwLoadingAlbums => 'アルバムを読み込み中…';

  @override
  String brwFilteredAlbumsCount(int filtered, int total) {
    return '$totalアルバム中 $filtered件';
  }

  @override
  String brwAlbumsCountPlain(int count) {
    return '$countアルバム';
  }

  @override
  String get brwFilterAlbumsHint => 'アルバムを絞り込み…';

  @override
  String brwNoAlbumsMatch(String query) {
    return '「$query」に一致するアルバムはありません';
  }

  @override
  String get brwNoAlbums => 'アルバムがありません';

  @override
  String get brwNoArtists => 'アーティストがいません';

  @override
  String brwFilteredArtistsCount(int filtered, int total) {
    return '$totalアーティスト中 $filtered件';
  }

  @override
  String brwArtistsCount(int count) {
    return '$countアーティスト';
  }

  @override
  String get brwFilterArtistsHint => 'アーティストを絞り込み…';

  @override
  String brwNoArtistsMatch(String query) {
    return '「$query」に一致するアーティストはありません';
  }

  @override
  String brwReleasesCount(int count) {
    return '$count作品';
  }

  @override
  String get brwLoadingTracks => '曲を読み込み中…';

  @override
  String brwFilteredTracksCount(int filtered, int total) {
    return '$total曲中 $filtered曲';
  }

  @override
  String brwFilteredTracksCountPlus(int filtered, int total) {
    return '$total+曲中 $filtered曲';
  }

  @override
  String brwTracksCountPlain(int count) {
    return '$count曲';
  }

  @override
  String brwTracksCountPlus(int count) {
    return '$count+曲';
  }

  @override
  String get brwCouldNotLoadLibraryTracks => 'ライブラリの曲を読み込めませんでした';

  @override
  String brwNoTracksMatch(String query) {
    return '「$query」に一致する曲はありません';
  }

  @override
  String get brwNoTracksInLibrary => 'ライブラリに曲が見つかりません。';

  @override
  String get brwLoadMoreTracks => 'さらに曲を読み込む';

  @override
  String get brwRetryLoadingTracks => '曲の再読み込み';

  @override
  String get brwNoFavoritesYet => 'お気に入りはまだありません';

  @override
  String get brwFilterFavoritesHint => 'お気に入りを絞り込み…';

  @override
  String brwNoFavoritesMatch(String query) {
    return '「$query」に一致するお気に入りはありません';
  }

  @override
  String get brwStarredArtists => 'お気に入りアーティスト';

  @override
  String get brwStarredAlbums => 'お気に入りアルバム';

  @override
  String get brwStarredSongs => 'お気に入りの曲';

  @override
  String get brwM3uPlaylistsFileTypeSimple => 'M3U プレイリスト';

  @override
  String brwImportedLocalM3u(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$name」をインポートしました（$count曲）',
      one: '「$name」をインポートしました（1曲）',
    );
    return '$_temp0';
  }

  @override
  String brwFailedImportM3u(String error) {
    return 'M3U のインポートに失敗しました: $error';
  }

  @override
  String brwFilteredPlaylistsCount(int filtered, int total) {
    return '$totalプレイリスト中 $filtered件';
  }

  @override
  String brwPlaylistsCount(int count) {
    return '$countプレイリスト';
  }

  @override
  String get brwFilterPlaylistsHint => 'プレイリストを絞り込み…';

  @override
  String get brwImportM3u => 'M3U をインポート';

  @override
  String get brwImportM3u8 => 'M3U8 をインポート';

  @override
  String get brwNewSmartPlaylistLower => '新規スマートプレイリスト';

  @override
  String brwNoPlaylistsMatch(String query) {
    return '「$query」に一致するプレイリストはありません';
  }

  @override
  String get brwNoPlaylistsYet => 'プレイリストはまだありません';

  @override
  String get brwCreatePlaylist => 'プレイリストを作成';

  @override
  String get brwSmartPlaylistTooltip => 'スマートプレイリスト';

  @override
  String get brwPlaylistActions => 'プレイリストの操作';

  @override
  String get brwTableHeaderTime => '時間';

  @override
  String get brwAlbumOptions => 'アルバムのオプション';

  @override
  String get brwTableHeaderOwner => '作成者';

  @override
  String brwDiscTitle(int disc, String title) {
    return 'ディスク $disc — $title';
  }

  @override
  String brwDiscNumber(int disc) {
    return 'ディスク $disc';
  }

  @override
  String brwFilteredOfTotal(int filtered, int total) {
    return '$total件中 $filtered件';
  }

  @override
  String get brwDownloadForOffline => 'オフライン用にダウンロード';

  @override
  String get brwExportM3u8 => 'M3U8 をエクスポート';

  @override
  String brwQueuedArtistTracksOffline(int count, String artist) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$artist」の $count曲をオフラインダウンロードに追加しました',
      one: '「$artist」の 1曲をオフラインダウンロードに追加しました',
    );
    return '$_temp0';
  }

  @override
  String brwNoDownloadableTracksForArtist(String artist) {
    return '「$artist」のダウンロード可能な曲は見つかりませんでした';
  }

  @override
  String brwReleaseCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count作品',
      one: '1作品',
    );
    return '$_temp0';
  }

  @override
  String brwTopSongsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '人気の曲 $count曲',
      one: '人気の曲 1曲',
    );
    return '$_temp0';
  }

  @override
  String get brwShowLess => '表示を減らす';

  @override
  String brwShowAllCount(int count) {
    return 'すべて表示 ($count)';
  }

  @override
  String brwRemovedTracksFromPlaylist(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'プレイリストから$count曲を削除しました',
      one: 'プレイリストから1曲を削除しました',
    );
    return '$_temp0';
  }

  @override
  String brwFailedRemoveTracks(String error) {
    return '曲の削除に失敗しました: $error';
  }

  @override
  String brwFailedRestoreTrack(String title, String error) {
    return '「$title」の復元に失敗しました: $error';
  }

  @override
  String brwRemovedTrackFromPlaylist(String title) {
    return 'プレイリストから「$title」を削除しました';
  }

  @override
  String brwFailedRemoveTrack(String title, String error) {
    return '「$title」の削除に失敗しました: $error';
  }

  @override
  String brwFailedReorderPlaylist(String error) {
    return 'プレイリストの並び替えに失敗しました: $error';
  }

  @override
  String brwByOwner(String owner) {
    return '作成者: $owner';
  }

  @override
  String get brwPublicLabel => '公開';

  @override
  String get brwSmartBadge => 'スマート';

  @override
  String brwQuickPickNotAvailable(String id) {
    return 'クイックピック「$id」は利用できません。';
  }

  @override
  String get brwQuickPickInstantMixBadge => 'クイックピック · インスタントミックス';

  @override
  String brwBeetsQueuedSnackBar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件を Beets タグ付けキューに追加しました — Onzoku マネージャー → タグ編集で確認できます',
      one: '1件を Beets タグ付けキューに追加しました — Onzoku マネージャー → タグ編集で確認できます',
    );
    return '$_temp0';
  }

  @override
  String get brwNoActiveServerConnection => '接続中のアクティブなサーバーがありません。';

  @override
  String get brwTagEditorInvalidNumbers => '年、トラック、ディスクは整数で入力してください。';

  @override
  String get brwUpdatedSongTags => '曲のタグを更新しました';

  @override
  String get brwEditSongTags => '曲のタグを編集';

  @override
  String get brwSeparateArtistsHint => '複数のアーティストは ; で区切ってください';

  @override
  String get brwYearMustBeWholeNumber => '年は整数で入力してください。';

  @override
  String get brwNoFieldsModified => '変更された項目はありません。';

  @override
  String brwUpdatedTracksFailed(int updated, int failed) {
    return '$updated曲を更新しました（$failed曲失敗）';
  }

  @override
  String brwUpdatedTagsOnTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲のタグを更新しました',
      one: '1曲のタグを更新しました',
    );
    return '$_temp0';
  }

  @override
  String brwEditAlbumTagsNamed(String name) {
    return 'アルバムのタグを編集 — $name';
  }

  @override
  String get brwEditAlbumTags => 'アルバムのタグを編集';

  @override
  String get brwOnlyModifiedFieldsWritten => '変更された項目のみがこのアルバム内の全曲に書き込まれます';

  @override
  String get brwTrackArtistsBatchOverride => 'トラックアーティスト（任意の一括上書き）';

  @override
  String get brwLeaveBlankKeepTrackArtists => '空欄にすると曲ごとのアーティストを維持します';

  @override
  String get brwArtistNameEmpty => 'アーティスト名は空にできません。';

  @override
  String get brwSelectAtLeastOneTagField => '更新するタグ項目を1つ以上選択してください。';

  @override
  String brwRenamedArtistAcrossTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲でアーティスト名を変更しました',
      one: '1曲でアーティスト名を変更しました',
    );
    return '$_temp0';
  }

  @override
  String brwEditArtistTagsNamed(String name) {
    return 'アーティストのタグを編集 — $name';
  }

  @override
  String get brwEditArtistTags => 'アーティストのタグを編集';

  @override
  String get brwUpdateTrackArtists => 'トラックアーティストを更新';

  @override
  String get brwUpdateAlbumArtists => 'アルバムアーティストを更新';

  @override
  String get brwCoArtistsPreserved => '「;」区切りのアーティストタグに含まれる共演アーティストは保持されます。';

  @override
  String brwCreatedSmartPlaylist(String name) {
    return 'スマートプレイリスト「$name」を作成しました';
  }

  @override
  String brwUpdatedSmartPlaylist(String name) {
    return 'スマートプレイリスト「$name」を更新しました';
  }

  @override
  String brwFailedSaveSmartPlaylist(String error) {
    return 'スマートプレイリストの保存に失敗しました: $error';
  }

  @override
  String brwEnterValidNumberFor(String field) {
    return '「$field」に有効な数値を入力してください。';
  }

  @override
  String brwEnterValueFor(String field) {
    return '「$field」の値を入力してください。';
  }

  @override
  String get brwPleaseEnterPlaylistName => 'プレイリスト名を入力してください。';

  @override
  String get brwSortRandom => 'ランダム';

  @override
  String get brwSortTitleAz => 'タイトル (A-Z)';

  @override
  String get brwSortArtistAz => 'アーティスト (A-Z)';

  @override
  String get brwSortYearNewest => '年（新しい順）';

  @override
  String get brwSortYearOldest => '年（古い順）';

  @override
  String get brwSortBpmSlowest => 'BPM（遅い順）';

  @override
  String get brwSortBpmFastest => 'BPM（速い順）';

  @override
  String get brwSortEnergyHighest => 'エネルギー（高い順）';

  @override
  String get brwSortDurationShortest => '再生時間（短い順）';

  @override
  String get brwSortDurationLongest => '再生時間（長い順）';

  @override
  String get brwOpContains => '次を含む';

  @override
  String get brwOpNotContains => '次を含まない';

  @override
  String get brwOpIs => '次と一致';

  @override
  String get brwOpIsNot => '次と一致しない';

  @override
  String get brwOpStartsWith => '次で始まる';

  @override
  String get brwOpEndsWith => '次で終わる';

  @override
  String get brwTemplateUnplayedFavorites => '未再生のお気に入り';

  @override
  String get brwTemplateRecentlyAdded => '最近追加した曲';

  @override
  String get brwTemplateLosslessOnly => 'ロスレスのみ';

  @override
  String get brwTemplateHighEnergy => 'ハイエネルギー';

  @override
  String get brwTemplateForgottenGems => '眠っている名曲';

  @override
  String brwHintExample(String example) {
    return '例: $example';
  }

  @override
  String get brwHintExplicitClean => 'explicit / clean';

  @override
  String get brwHintPlaylistId => 'プレイリスト ID';

  @override
  String get brwHintSmartPlaylistName => '例: 深夜のお気に入り';

  @override
  String get brwRuleFieldRating => '評価（1〜5）';

  @override
  String get brwRuleFieldStarred => 'お気に入り';

  @override
  String get brwRuleFieldNeverPlayed => '未再生';

  @override
  String get brwRuleFieldAddedWithinDays => '追加日（日数以内）';

  @override
  String get brwRuleFieldPlayedWithinDays => '最終再生（日数以内）';

  @override
  String get brwRuleFieldEnergy => 'エネルギー（0〜1）';

  @override
  String get brwRuleFieldBrightness => '明るさ（0〜1）';

  @override
  String get brwRuleFieldDuration => '再生時間（秒）';

  @override
  String get brwRuleFieldMood => 'ムード';

  @override
  String get brwRuleFieldRecordLabel => 'レーベル';

  @override
  String get brwRuleFieldAudioFormat => 'オーディオ形式';

  @override
  String get brwRuleFieldBitrate => 'ビットレート (kbps)';

  @override
  String get brwRuleFieldSampleRate => 'サンプルレート (Hz)';

  @override
  String get brwRuleFieldBitDepth => 'ビット深度';

  @override
  String get brwRuleFieldLossless => 'ロスレス';

  @override
  String get brwRuleFieldHasLyrics => '歌詞あり';

  @override
  String get brwRuleFieldExplicitStatus => '露骨な表現ステータス';

  @override
  String get brwRuleFieldInPlaylist => 'プレイリストに含まれる';

  @override
  String get brwRuleFieldNotInPlaylist => 'プレイリストに含まれない';

  @override
  String get brwRuleFieldLibraryId => 'ライブラリ ID';

  @override
  String get brwNewSmartPlaylist => '新規スマートプレイリスト';

  @override
  String get brwEditSmartPlaylist => 'スマートプレイリストを編集';

  @override
  String get brwNameLabel => '名前';

  @override
  String get brwPreviewingMatchingTracks => '一致する曲をプレビュー中…';

  @override
  String brwLivePreviewMatchingTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ライブプレビュー: $count曲が一致',
      one: 'ライブプレビュー: 1曲が一致',
    );
    return '$_temp0';
  }

  @override
  String get brwPreviewUnavailable => 'プレビューを利用できません';

  @override
  String get brwMatch => '条件';

  @override
  String get brwNestedGroupMatch => 'ネストグループ — 条件';

  @override
  String get brwRemoveGroup => 'グループを削除';

  @override
  String get brwPlaylistLabel => 'プレイリスト';

  @override
  String get brwRemoveRule => 'ルールを削除';

  @override
  String brwSyncedDownloadsQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ダウンロードを同期しました — 新規 $count曲をキューに追加',
      one: 'ダウンロードを同期しました — 新規 1曲をキューに追加',
    );
    return '$_temp0';
  }

  @override
  String get brwAllDownloadsUpToDate => 'ダウンロード済みのアルバム・プレイリストはすべて最新です。';

  @override
  String brwSyncedCollectionQueued(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$title」を同期しました — 新規 $count曲をキューに追加',
      one: '「$title」を同期しました — 新規 1曲をキューに追加',
    );
    return '$_temp0';
  }

  @override
  String brwCollectionUpToDate(String title) {
    return '「$title」はすでに最新です。';
  }

  @override
  String brwRedownloadingCollection(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$title」の $count曲を現在の音質で再ダウンロードしています。',
      one: '「$title」の 1曲を現在の音質で再ダウンロードしています。',
    );
    return '$_temp0';
  }

  @override
  String brwNoTracksToRedownload(String title) {
    return '「$title」で再ダウンロード可能な曲はありません。';
  }

  @override
  String brwRedownloadingTrack(String title) {
    return '「$title」を現在の音質で再ダウンロードしています。';
  }

  @override
  String brwUnableToRedownloadTrack(String title) {
    return '「$title」を再ダウンロードできません。';
  }

  @override
  String get brwOfflineModeOn => 'オフラインモード: オン';

  @override
  String get brwSyncing => '同期中…';

  @override
  String get brwSyncNow => '今すぐ同期';

  @override
  String get brwOfflineDownloadsNativeOnly =>
      'オフラインダウンロードはデスクトップ・モバイルのネイティブアプリで利用できます。';

  @override
  String brwCachedOfflineLyrics(int count) {
    return '$count曲のオフライン歌詞をキャッシュしました。';
  }

  @override
  String get brwNoNewOfflineLyrics => 'オフライン曲に新しく取得できる歌詞はありませんでした。';

  @override
  String get brwDownloadsFilterHint =>
      'タイトル、アーティスト、アルバム、形式（例: flac、opus）で絞り込み…';

  @override
  String get brwClearSearch => '検索をクリア';

  @override
  String brwActiveAndQueuedCount(int count) {
    return '進行中・待機中 ($count)';
  }

  @override
  String get brwNoMatchingActiveDownloads => '一致する進行中のダウンロードはありません。';

  @override
  String get brwNoActiveDownloads => '進行中または待機中のダウンロードはありません。';

  @override
  String brwFailedDownloadsCount(int count) {
    return '失敗したダウンロード ($count)';
  }

  @override
  String get brwNoMatchingFailedDownloads => '一致する失敗したダウンロードはありません。';

  @override
  String get brwNoFailedDownloads => '失敗したダウンロードはありません。';

  @override
  String get brwNoMatchingDownloadedAlbums => '一致するダウンロード済みアルバムはありません。';

  @override
  String get brwNoDownloadedAlbums => 'ダウンロード済みのアルバムはまだありません。';

  @override
  String get brwNoMatchingDownloadedPlaylists => '一致するダウンロード済みプレイリストはありません。';

  @override
  String get brwNoDownloadedPlaylists => 'ダウンロード済みのプレイリストはまだありません。';

  @override
  String get brwNoMatchingDownloadedTracks => '一致するダウンロード済み曲はありません。';

  @override
  String brwQueueAndTransfersCount(int count) {
    return 'キューと転送 ($count)';
  }

  @override
  String brwNoDownloadedItemsMatch(String query) {
    return '「$query」に一致するダウンロード済み項目はありません。';
  }

  @override
  String get brwRemoveDownloadedPlaylistTitle => 'ダウンロード済みプレイリストを削除しますか？';

  @override
  String get brwRemoveDownloadedAlbumTitle => 'ダウンロード済みアルバムを削除しますか？';

  @override
  String brwRemoveOfflineDownloadsBody(String title) {
    return 'この端末から「$title」のオフラインダウンロードを削除しますか？';
  }

  @override
  String get brwClearAllDownloadsTitle => 'すべてのダウンロードを削除しますか？';

  @override
  String get brwClearAllDownloadsBody =>
      'この端末からすべてのダウンロード済み音声、オフラインカバー、キャッシュ済み歌詞を削除します。';

  @override
  String brwStorageUsedOfflineTracksPaused(String size, int count) {
    return '$size 使用中 · オフライン $count曲 · 一時停止中';
  }

  @override
  String brwStorageUsedOfflineTracks(String size, int count) {
    return '$size 使用中 · オフライン $count曲';
  }

  @override
  String get brwCapUnlimited => '上限: 無制限';

  @override
  String brwCapLabel(String size) {
    return '上限: $size';
  }

  @override
  String get brwCachingLyrics => '歌詞をキャッシュ中…';

  @override
  String brwCacheLyricsCount(int count) {
    return '歌詞をキャッシュ ($count)';
  }

  @override
  String get brwPaused => '一時停止中';

  @override
  String get brwDownloadFailed => 'ダウンロード失敗';

  @override
  String brwOfflineProgressSize(int done, int total, String size) {
    return '$done/$total オフライン · $size';
  }

  @override
  String get brwMoreActions => 'その他の操作';

  @override
  String get brwSyncCollection => 'コレクションを同期';

  @override
  String get brwRedownloadAtCurrentQuality => '現在の音質で再ダウンロード';

  @override
  String get brwRemoveDownload => 'ダウンロードを削除';

  @override
  String brwTrackAlreadyInPlaylist(String name) {
    return 'この曲はすでに「$name」に含まれています。';
  }

  @override
  String brwAllTracksAlreadyInPlaylist(int count, String name) {
    return '全 $count曲はすでに「$name」に含まれています。';
  }

  @override
  String brwSomeTracksAlreadyInPlaylist(
    int duplicateCount,
    int totalCount,
    String name,
  ) {
    return '$totalCount曲中 $duplicateCount曲はすでに「$name」に含まれています。';
  }

  @override
  String get brwSkipDuplicates => '重複をスキップ';

  @override
  String brwRemovedDuplicateTracks(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$name」から重複する $count曲を削除しました',
      one: '「$name」から重複する 1曲を削除しました',
    );
    return '$_temp0';
  }

  @override
  String brwFailedRemoveDuplicates(String error) {
    return '重複の削除に失敗しました: $error';
  }

  @override
  String get brwNeedAtLeastTwoTracksToSort => '並び替えるには 2 曲以上必要です';

  @override
  String brwSortedPlaylistBy(String name, String field, String order) {
    return '「$name」を$field（$order）で並び替えました';
  }

  @override
  String get brwOrderAscendingHint => 'A–Z / 小→大';

  @override
  String get brwOrderDescendingHint => 'Z–A / 大→小';

  @override
  String brwFailedSortPlaylist(String error) {
    return 'プレイリストの並び替えに失敗しました: $error';
  }

  @override
  String get brwSortFieldRating => '評価';

  @override
  String get brwSortAndSaveOrderTitle => '並び替えて順序を保存';

  @override
  String get brwSortAndSave => '並び替えて保存';

  @override
  String get brwClone => '複製';

  @override
  String brwPlaylistCopyName(String name) {
    return '$name（コピー）';
  }

  @override
  String brwCopiesTrackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲をコピー',
      one: '1曲をコピー',
    );
    return '$_temp0';
  }

  @override
  String brwClonedPlaylistAs(String name) {
    return 'プレイリストを「$name」として複製しました';
  }

  @override
  String brwFailedClonePlaylist(String error) {
    return 'プレイリストの複製に失敗しました: $error';
  }

  @override
  String brwAddsTrackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲を追加',
      one: '1曲を追加',
    );
    return '$_temp0';
  }

  @override
  String brwCreatedPlaylist(String name) {
    return 'プレイリスト「$name」を作成しました';
  }

  @override
  String brwFailedCreatePlaylist(String error) {
    return 'プレイリストの作成に失敗しました: $error';
  }

  @override
  String brwFailedLoadPlaylists(String error) {
    return 'プレイリストの読み込みに失敗しました: $error';
  }

  @override
  String brwAddedItemToPlaylist(String item, String playlist) {
    return '「$item」を $playlist に追加しました';
  }

  @override
  String brwFailedAddToPlaylist(String error) {
    return 'プレイリストへの追加に失敗しました: $error';
  }

  @override
  String get brwNewPlaylistEllipsis => '新規プレイリスト…';

  @override
  String brwFailedUpdatePlaylist(String error) {
    return 'プレイリストの更新に失敗しました: $error';
  }

  @override
  String get brwVisibleToOtherUsers => 'このサーバーの他のユーザーにも表示されます';

  @override
  String get brwOnlyVisibleToYou => '自分にのみ表示されます';

  @override
  String brwDeletePlaylistFromServer(String name) {
    return 'サーバーから「$name」を削除しますか？';
  }

  @override
  String brwFailedDeletePlaylist(String error) {
    return 'プレイリストの削除に失敗しました: $error';
  }

  @override
  String brwAddedTracksToPlaylist(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$name」に $count曲を追加しました',
      one: '「$name」に 1曲を追加しました',
    );
    return '$_temp0';
  }

  @override
  String brwFailedAddTracks(String error) {
    return '曲の追加に失敗しました: $error';
  }

  @override
  String brwAddTracksToPlaylist(String name) {
    return '$name に曲を追加';
  }

  @override
  String get brwSearchSongsToAddHint => '追加する曲を検索…';

  @override
  String get brwTypeToSearchTracks => 'キーワードを入力してライブラリから曲を検索';

  @override
  String brwNoTracksFoundForQuery(String query) {
    return '「$query」に一致する曲は見つかりませんでした';
  }

  @override
  String get brwSelectTracksToAdd => '追加する曲を選択';

  @override
  String brwSelectedCount(int count) {
    return '$count件選択中';
  }

  @override
  String get brwM3u8PlaylistsFileType => 'M3U8 プレイリスト';

  @override
  String brwExportedFileToPath(String filename, String path) {
    return '「$filename」を $path にエクスポートしました';
  }

  @override
  String brwCopiedM3u8ToClipboard(String name) {
    return '「$name」の M3U8 出力をクリップボードにコピーしました';
  }

  @override
  String brwFailedExportM3u8(String error) {
    return 'M3U8 のエクスポートに失敗しました: $error';
  }

  @override
  String get brwImportedPlaylistDefault => 'インポートしたプレイリスト';

  @override
  String brwImportedPlaylistMatchedUnmatched(
    String name,
    int matched,
    int total,
    int unmatched,
  ) {
    return '「$name」をインポートしました: $matched/$total曲一致（$unmatched曲不一致）';
  }

  @override
  String brwImportedPlaylistMatched(String name, int matched, int total) {
    return '「$name」をインポートしました: $matched/$total曲一致';
  }

  @override
  String brwFailedImportM3u8(String error) {
    return 'M3U8 のインポートに失敗しました: $error';
  }

  @override
  String get brwM3uPlaylistsFileType => 'M3U / M3U8 プレイリスト';

  @override
  String brwCouldNotReadFile(String error) {
    return 'ファイルを読み込めませんでした: $error';
  }

  @override
  String get brwChooseM3u8OrPaste => 'M3U8 ファイルを選択するか、プレイリスト内容を貼り付けてください。';

  @override
  String get brwImportM3u8Title => 'M3U8 プレイリストをインポート';

  @override
  String brwImportM3u8IntoTitle(String name) {
    return '「$name」に M3U8 をインポート';
  }

  @override
  String get brwChooseM3u8File => '.m3u8 / .m3u ファイルを選択…';

  @override
  String get brwPlaylistNameOptionalInFile => 'プレイリスト名（ファイル内に記載があれば任意）';

  @override
  String get brwM3u8ContentLabel => 'M3U8 / M3U の内容';

  @override
  String get brwCloseCommandPalette => 'コマンドパレットを閉じる';

  @override
  String get brwCloseKeyboardShortcuts => 'キーボードショートカットを閉じる';

  @override
  String brwSearchFailed(String error) {
    return '検索に失敗しました: $error';
  }

  @override
  String get brwPalettePauseSub => '再生中の曲を一時停止';

  @override
  String get brwPaletteResumeSub => '再生を再開';

  @override
  String get brwPaletteTogglePlaybackSub => '再生 / 一時停止を切り替え';

  @override
  String get brwPaletteNextTrackSub => 'キューの次の曲へスキップ';

  @override
  String get brwPalettePrevTrackSub => '前の曲へ戻る';

  @override
  String get brwPaletteShuffleOnSub => '現在シャッフルはオンです';

  @override
  String get brwPaletteShuffleOffSub => 'キューをシャッフル';

  @override
  String brwPaletteCurrentValue(String value) {
    return '現在: $value';
  }

  @override
  String brwPaletteActiveValue(String value) {
    return '有効: $value';
  }

  @override
  String get brwPaletteSleepTimer30m => 'スリープタイマー（30分）';

  @override
  String get brwPaletteSleepTimer30mSub => '30分後にフェードアウトして再生を一時停止';

  @override
  String get brwPaletteSleepAndSpeed => 'スリープタイマーと再生速度';

  @override
  String brwPaletteSpeedAndSleepSub(String speed, String sleep) {
    return '速度: $speed · スリープ: $sleep';
  }

  @override
  String get brwPaletteEqSub => 'パラメトリック・グラフィック EQ プリセットを開く';

  @override
  String get brwPaletteListeningSessions => 'リスニングセッション';

  @override
  String get brwPaletteListeningSessionsSub => '共有リスニングセッションを主催または参加';

  @override
  String get brwPaletteSonicPath => 'アコースティックブリッジを作成（Sonic パス）';

  @override
  String get brwPaletteSonicPathSub => '2曲の間を滑らかにつなぐ音響遷移を生成';

  @override
  String get brwPaletteGoHomeSub => 'ホームフィードへ移動';

  @override
  String get brwPaletteGoLibrarySub => 'アルバム、曲、ジャンル、フォルダ、アーティストを閲覧';

  @override
  String get brwPaletteGoPlaylistsSub => 'プレイリストの表示と管理';

  @override
  String get brwPaletteGoDownloadsSub => 'オフライン曲とキャッシュ済みアルバム';

  @override
  String get brwPaletteDisableOfflineMode => 'オフラインモードを無効化';

  @override
  String get brwPaletteEnableOfflineMode => 'オフラインモードを有効化';

  @override
  String get brwPaletteDisableOfflineSub => 'サーバー同期、オンライン閲覧、スクロブル送信を再開';

  @override
  String get brwPaletteEnableOfflineSub => 'ローカルダウンロードとキャッシュのみ使用し、スクロブルを待機';

  @override
  String get brwPaletteOpenLocalAudio => 'ローカル音声ファイルを開く…';

  @override
  String get brwPaletteOpenLocalAudioSub =>
      'ディスク上の MP3、FLAC、Opus、M4A ファイルを直接再生';

  @override
  String get brwAudioFilesType => '音声ファイル';

  @override
  String get brwPaletteStatsSub => 'トップアーティスト、アルバム、曲、再生統計を表示';

  @override
  String get brwPalettePlayHistory => '再生履歴';

  @override
  String get brwPalettePlayHistorySub => '最近スクロブルした曲の時系列ログ';

  @override
  String get brwPaletteRescanLocalLibrary => 'ローカルライブラリを再スキャン';

  @override
  String get brwPaletteRescanLocalLibrarySub => 'ローカル音楽フォルダから新規・更新ファイルをスキャン';

  @override
  String get brwPaletteLocalMusicFolders => 'ローカル音楽フォルダ';

  @override
  String get brwPaletteLocalMusicFoldersSub => '設定でローカルフォルダと M3U プレイリストを管理';

  @override
  String get brwPaletteLiveServerActivity => 'サーバーのライブアクティビティ';

  @override
  String get brwPaletteLiveServerActivitySub => 'サーバー上でリスナーが現在再生中の曲を確認';

  @override
  String get brwPaletteBookmarksSub => '保存した再生位置から曲を再開';

  @override
  String get brwPaletteSaveBookmark => 'ブックマークを保存…';

  @override
  String brwPaletteSaveBookmarkSub(String title) {
    return '「$title」の現在の再生位置をブックマーク';
  }

  @override
  String get brwPaletteRadioSub => 'サーバーのライブインターネットラジオ局を再生';

  @override
  String get brwPalettePodcastsSub => '購読中のポッドキャストチャンネルとエピソードを閲覧';

  @override
  String get brwPaletteOnzokuManagerSub => 'API キー、共有、招待、フェデレーションを管理';

  @override
  String get brwPaletteServerAdmin => 'サーバー管理';

  @override
  String get brwPaletteServerAdminSub => 'ユーザー、ライブラリ、タガー、Sonic、トランスコード、ログ';

  @override
  String get brwPalettePlayerLayoutEditor => 'プレーヤーレイアウトエディタ';

  @override
  String get brwPalettePlayerLayoutEditorSub => 'モジュラーな再生中レイアウトとプリセットをカスタマイズ';

  @override
  String get brwPaletteGoSettingsSub => '外観、再生、イコライザー、デスクトップ設定';

  @override
  String get brwPaletteToggleLightDark => 'ライト / ダークテーマを切り替え';

  @override
  String brwPaletteThemePrefix(String name) {
    return 'テーマ: $name';
  }

  @override
  String get brwPaletteActiveTheme => '適用中のテーマ';

  @override
  String get brwPaletteSwitchColorTheme => 'カラーテーマを切り替え';

  @override
  String brwPaletteLayoutPrefix(String name) {
    return 'レイアウト: $name';
  }

  @override
  String get brwPaletteActiveLayout => '適用中のレイアウト';

  @override
  String get brwPaletteSwitchNowPlayingLayout => '再生中レイアウトを切り替え';

  @override
  String get brwPaletteOpenQueue => 'キューを開く';

  @override
  String get brwPaletteOpenQueueSub => 'ドッキングされた再生キューパネルを表示';

  @override
  String get brwPaletteToggleLyrics => '歌詞を切り替え';

  @override
  String get brwPaletteHideLyricsSub => 'ドッキングされた歌詞パネルを隠す';

  @override
  String get brwPaletteOpenLyricsSub => '右パネルでライブ歌詞を開く';

  @override
  String get brwPaletteShortcutsSub => 'Kikite デスクトップのショートカット一覧を表示';

  @override
  String get brwPaletteSearchHint => 'コマンドを入力、または曲・アルバム・アーティストを検索…';

  @override
  String get brwCloseEsc => '閉じる (Esc)';

  @override
  String brwNoMatchingActionsFor(String query) {
    return '「$query」に一致するアクションはありません';
  }

  @override
  String get brwSectionQuickActions => 'クイックアクション';

  @override
  String get brwSectionTracks => '曲';

  @override
  String get brwMoreOptions => 'その他のオプション';

  @override
  String get brwPlayAlbum => 'アルバムを再生';

  @override
  String get brwPlayTopSongs => '人気の曲を再生';

  @override
  String get brwAddTopSongsToQueue => '人気の曲をキューに追加';

  @override
  String get brwStartArtistRadio => 'アーティストラジオを開始';

  @override
  String brwNoMatchesFor(String query) {
    return '「$query」に一致する結果はありません';
  }

  @override
  String brwViewAllResultsFor(String query) {
    return '「$query」のすべての結果を表示';
  }

  @override
  String get brwShortcutSeek5s => 'シーク -5秒 / +5秒';

  @override
  String get brwShortcutSeek10s => 'シーク -10秒 / +10秒';

  @override
  String get brwShortcutPrevNextTrack => '前の曲 / 次の曲';

  @override
  String get brwShortcutVolume5 => '音量 +5% / -5%';

  @override
  String get brwShortcutMuteUnmute => 'ミュート / ミュート解除';

  @override
  String get brwShortcutToggleShuffle => 'シャッフルを切り替え';

  @override
  String get brwShortcutCycleRepeat => 'リピートモードを切り替え';

  @override
  String get brwShortcutStarTrack => '現在の曲をお気に入り登録 / 解除';

  @override
  String get brwShortcutToggleLyrics => '歌詞を切り替え';

  @override
  String get brwShortcutTrackInfo => '曲の情報とクレジット';

  @override
  String get brwShortcutOpenPalette => 'コマンドパレットを開く';

  @override
  String get brwShortcutFocusSearch => '検索 / 絞り込みにフォーカス';

  @override
  String get brwShortcutGoToSearch => '検索画面へ移動';

  @override
  String get brwShortcutToggleQueueLyrics => 'キューと歌詞パネルを切り替え';

  @override
  String get brwShortcutToggleExpandedPlayer => '拡大 / フルスクリーンプレーヤーを切り替え';

  @override
  String get brwShortcutNavBackForward => '戻る / 進む';

  @override
  String get brwShortcutCloseOverlay => 'オーバーレイを閉じる / プレーヤーを縮小';

  @override
  String get brwShortcutShowShortcuts => 'キーボードショートカットを表示';

  @override
  String get brwCustomize => 'カスタマイズ';

  @override
  String get brwSectionPlayback => '再生';

  @override
  String get brwSectionNavigationView => 'ナビゲーションと表示';

  @override
  String brwFailedListAlbums(String error) {
    return 'アルバム一覧の取得に失敗しました: $error';
  }

  @override
  String brwErrorPrefix(String error) {
    return 'エラー: $error';
  }

  @override
  String brwFailedReadDroppedFiles(String error) {
    return 'ドロップされたファイルの読み込みに失敗しました: $error';
  }

  @override
  String get brwNoSupportedDroppedFiles =>
      '対応する音声ファイル、アーカイブ、カバーアート、または .lrc ファイルが見つかりませんでした。';

  @override
  String get brwAudioArchivesCompanionType => '音声・アーカイブ・関連ファイル';

  @override
  String get brwFilePickerUnavailable => 'このシステムではファイル選択ダイアログを利用できません。';

  @override
  String brwFailedReadFolder(String name, String error) {
    return 'フォルダ「$name」を読み込めませんでした: $error';
  }

  @override
  String brwNoSupportedFilesInFolder(String name) {
    return '「$name」内に対応する音声、カバーアート、または .lrc ファイルが見つかりませんでした。';
  }

  @override
  String get brwMusicLibraryDefault => '音楽ライブラリ';

  @override
  String get brwServerLibraryDefault => 'サーバーライブラリ';

  @override
  String get brwFileDoesNotExist => 'ファイルが存在しません';

  @override
  String get brwCannotReadFileStream => 'ファイルストリームを読み込めません';

  @override
  String get brwCancelled => 'キャンセル済み';

  @override
  String brwUploadCancelledSummary(int done, int total) {
    return 'アップロードをキャンセルしました（$total件中 $done件完了）';
  }

  @override
  String brwUploadFailedSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'アップロードに失敗しました（$count件失敗）',
      one: 'アップロードに失敗しました（1件失敗）',
    );
    return '$_temp0';
  }

  @override
  String brwUploadBeetsSummaryWithFailed(int count, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲をアップロードしました — Beets 自動タグ付けキューに追加済み（$failed件失敗）',
      one: '1曲をアップロードしました — Beets 自動タグ付けキューに追加済み（$failed件失敗）',
    );
    return '$_temp0';
  }

  @override
  String brwUploadBeetsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲をアップロードしました — Beets 自動タグ付けキューに追加済み',
      one: '1曲をアップロードしました — Beets 自動タグ付けキューに追加済み',
    );
    return '$_temp0';
  }

  @override
  String brwUploadSuccessSummaryWithFailed(int count, String dest, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$dest に $count曲をアップロードしました — ライブラリ更新済み（$failed件失敗）',
      one: '$dest に 1曲をアップロードしました — ライブラリ更新済み（$failed件失敗）',
    );
    return '$_temp0';
  }

  @override
  String brwUploadSuccessSummary(int count, String dest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$dest に $count曲をアップロードしました — ライブラリ更新済み',
      one: '$dest に 1曲をアップロードしました — ライブラリ更新済み',
    );
    return '$_temp0';
  }

  @override
  String brwUploadSkippedSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件のファイルをスキップしました',
      one: '1件のファイルをスキップしました',
    );
    return '$_temp0';
  }

  @override
  String get brwUploadFinished => 'アップロード完了';

  @override
  String get brwUploadAndManageMusic => '音楽のアップロードと管理';

  @override
  String get brwManageUploads => 'アップロードを管理';

  @override
  String get brwMyUploadLibrary => '自分のアップロードライブラリ';

  @override
  String get brwUploadEmptyHint =>
      '音声トラック、アーカイブ（.zip、.tar.gz、.tar.bz2）、カバーアート、または .lrc 歌詞を追加してください。';

  @override
  String brwFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countファイル',
      one: '1ファイル',
    );
    return '$_temp0';
  }

  @override
  String get brwCancelling => 'キャンセル中…';

  @override
  String brwUploadingProgress(int done, int total) {
    return 'アップロード中 $done/$total…';
  }

  @override
  String get brwUploadAction => 'アップロード';

  @override
  String get brwStatusPending => '待機中';

  @override
  String get brwStatusIngesting => '取り込み中…';

  @override
  String get brwStatusUploading => 'アップロード中';

  @override
  String get brwStatusQueuedForBeets => 'Beets 待機中';

  @override
  String get brwStatusSkipped => 'スキップ済み';

  @override
  String brwRemoveItemTooltip(String name) {
    return '$name を削除';
  }

  @override
  String brwCouldNotLoadUploadLib(String error) {
    return 'アップロードライブラリを読み込めませんでした: $error';
  }

  @override
  String get brwNoPersonalUploadLib =>
      '個人アップロードライブラリはまだ作成されていません — 曲をアップロードすると作成されます。';

  @override
  String get brwPublicToAll => '全員に公開';

  @override
  String brwUploadLibStats(int songs, int access, int total) {
    return '$songs曲 · $access/$total ユーザー';
  }

  @override
  String brwForceScanStarted(String name) {
    return '$name の強制スキャンを開始しました';
  }

  @override
  String brwLibNowPrivate(String name) {
    return '$name を非公開にしました';
  }

  @override
  String brwLibNowPublic(String name) {
    return '$name を全ユーザーに公開しました';
  }

  @override
  String get brwMakePrivate => '非公開にする';

  @override
  String get brwMakePublicToAll => '全員に公開する';

  @override
  String get brwAdminUploadLibrariesHeading => '全ユーザーのアップロードライブラリ（管理者）';

  @override
  String brwCouldNotLoadAdminUploadLibs(String error) {
    return '管理者用アップロードライブラリを読み込めませんでした: $error';
  }

  @override
  String get brwNoPerUserUploadLibs => 'ユーザー別のアップロードライブラリは見つかりませんでした。';

  @override
  String brwAdminLibStats(int songs, int albums, String path) {
    return '$songs曲 · $albumsアルバム · $path';
  }

  @override
  String brwScanStartedFor(String name) {
    return '$name のスキャンを開始しました';
  }

  @override
  String brwLibSharedWithAll(String name) {
    return '$name を全ユーザーと共有しました';
  }

  @override
  String brwLibSetToPrivate(String name) {
    return '$name を非公開に設定しました';
  }

  @override
  String brwRemovedLibraryEntry(String name) {
    return 'ライブラリ項目 $name を削除しました';
  }

  @override
  String brwAlbumsInLibrary(String name) {
    return '$name 内のアルバム';
  }

  @override
  String get brwDefaultLibraryName => 'ライブラリ';

  @override
  String get brwNoAlbumsIndexedYet => 'このライブラリにはまだインデックス済みのアルバムがありません。';

  @override
  String brwShareLogInvalidUrl(String title) {
    return 'FAIL $title: 無効なストリーム URL';
  }

  @override
  String brwShareLogDownloadHttp(String title, int code) {
    return 'FAIL $title: ダウンロード HTTP $code';
  }

  @override
  String brwShareLogUploaded(String filename) {
    return 'OK $filename をアップロードしました';
  }

  @override
  String brwShareLogOk(String item) {
    return 'OK $item';
  }

  @override
  String brwShareLogSkipReason(String name, String reason) {
    return 'SKIP $name: $reason';
  }

  @override
  String brwShareLogFailReason(String title, String error) {
    return 'FAIL $title: $error';
  }

  @override
  String get brwShareLogCancelled => 'SKIP インポートをキャンセルしました';

  @override
  String get brwSharedPlaylistDefault => '共有プレイリスト';

  @override
  String brwShareLogSavedPlaylist(String name, int count) {
    return 'OK プレイリスト「$name」を保存しました（$count曲）';
  }

  @override
  String brwShareLogPlaylistFailed(String name, String error) {
    return 'FAIL プレイリスト「$name」: $error';
  }

  @override
  String brwImportedTracksToServer(int count, String server) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count曲を $server にインポートしました',
      one: '1曲を $server にインポートしました',
    );
    return '$_temp0';
  }

  @override
  String get brwDefaultServerName => 'サーバー';

  @override
  String get brwSharedItemsDefault => '共有アイテム';

  @override
  String brwUploadToServer(String server) {
    return '$server にアップロード';
  }

  @override
  String brwTransferTracksToLibrary(int count, String share, String server) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$share」の $count曲を $server のライブラリへ転送します。',
      one: '「$share」の 1曲を $server のライブラリへ転送します。',
    );
    return '$_temp0';
  }

  @override
  String brwCreatePlaylistAfterUpload(String name) {
    return 'アップロード後にプレイリスト「$name」を作成';
  }

  @override
  String brwImportingProgress(int current, int total) {
    return 'インポート中 $current / $total…';
  }

  @override
  String get brwUploadAgain => 'もう一度アップロード';

  @override
  String get brwStartUpload => 'アップロード開始';

  @override
  String get plrBalanceCenter => '中央';

  @override
  String plrBalanceLeft(int percent) {
    return '左 $percent%';
  }

  @override
  String plrBalanceRight(int percent) {
    return '右 $percent%';
  }

  @override
  String plrEqActivePreset(String preset) {
    return '有効 · $preset';
  }

  @override
  String plrEqActivePresetWithPreamp(String preset, String preamp) {
    return '有効 · $preset · プリアンプ $preamp';
  }

  @override
  String get plrEqOffSummary => 'オフ · 10 バンド EQ とプリアンプ';

  @override
  String plrEqDeletePresetTooltip(String name) {
    return 'プリセット「$name」を削除';
  }

  @override
  String get plrEqSkipSilenceSubtitleActive => '-45 dB 未満の長い無音区間をカットします';

  @override
  String get plrEqSkipSilenceSubtitleInactive => '再生中の無音区間を自動でスキップします';

  @override
  String get plrEqPresetNameHint => '例: スタジオヘッドホン';

  @override
  String get plrChannelsMono => 'モノラル (1 ch)';

  @override
  String get plrChannelsStereo => 'ステレオ (2 ch)';

  @override
  String plrChannelsMultichannel(int count) {
    return 'マルチチャンネル ($count ch)';
  }

  @override
  String get plrCreditContributor => '関係者';

  @override
  String plrCopiedValue(String label) {
    return '$labelをコピーしました';
  }

  @override
  String plrCopyValueTooltip(String label) {
    return '$labelをコピー';
  }

  @override
  String plrBitDepth(int bits) {
    return '$bits-bit';
  }

  @override
  String plrTrackNumber(int number) {
    return 'トラック $number';
  }

  @override
  String plrDiscNumber(int number) {
    return 'ディスク $number';
  }

  @override
  String get plrRemoveFavorite => 'お気に入りから削除';

  @override
  String get plrFavoriteTrack => 'お気に入りに追加';

  @override
  String plrReplayGainWithPeak(String gain, String peak) {
    return '$gain dB · ピーク $peak';
  }

  @override
  String get plrFilePathLower => 'ファイルパス';

  @override
  String get plrTrackInfoWorks => '作品';

  @override
  String get plrTrackInfoMovements => '楽章';

  @override
  String get plrTrackInfoGroupings => 'グルーピング';

  @override
  String get plrTrackInfoMusicBrainzId => 'MusicBrainz ID';

  @override
  String get plrSonicConnectToSearch => '曲を検索するにはサーバーに接続してください。';

  @override
  String get plrSonicPickTwoDifferent => 'アコースティックブリッジを作成するには異なる 2 曲を選択してください。';

  @override
  String get plrSonicNoActiveServer => '接続中のアクティブなサーバーがありません。';

  @override
  String get plrSonicNoBridgeFound =>
      'アコースティックブリッジが見つかりませんでした。両方の曲で Sonic 解析が完了しているか確認してください。';

  @override
  String plrSonicAddedBridgeToQueue(int count) {
    return 'ブリッジの $count曲をキューに追加しました。';
  }

  @override
  String plrSonicBridgeDefaultName(String startTitle, String endTitle) {
    return 'ブリッジ: $startTitle → $endTitle';
  }

  @override
  String get plrSonicSaveBridgeTitle => 'アコースティックブリッジをプレイリストとして保存';

  @override
  String plrSonicSavedPlaylist(String name, int count) {
    return '「$name」を保存しました（$count曲）。';
  }

  @override
  String plrSonicFailedSavePlaylist(String error) {
    return 'プレイリストの保存に失敗しました: $error';
  }

  @override
  String get plrSonicPathTitle => 'アコースティックブリッジ（Sonic パス）';

  @override
  String get plrSonicPathDescription => '音響類似性埋め込みを使い、2曲の間を滑らかにつなぐ選曲を生成します。';

  @override
  String get plrSonicStartTrack => '開始曲';

  @override
  String get plrSonicDestinationTrack => '到達曲';

  @override
  String get plrSonicSearchStartTrack => '開始曲を検索';

  @override
  String get plrSonicSearchDestinationTrack => '到達曲を検索';

  @override
  String get plrSonicSearchHint => 'タイトル、アーティスト、アルバム…';

  @override
  String get plrClearSearch => '検索をクリア';

  @override
  String get plrSonicBridgeLength => 'ブリッジの長さ:';

  @override
  String get plrSonicBuilding => '生成中…';

  @override
  String get plrSonicBuildBridge => 'ブリッジを生成';

  @override
  String plrSonicPreviewCount(int count) {
    return 'プレビュー（$count曲）';
  }

  @override
  String get plrSavingEllipsis => '保存中…';

  @override
  String get plrSonicSavePlaylist => 'プレイリストを保存';

  @override
  String get plrSonicAddToQueue => 'キューに追加';

  @override
  String get plrSonicPlayBridge => 'ブリッジを再生';

  @override
  String get plrSonicSelectUsingSearch => '下の検索から選択してください';

  @override
  String get plrSonicPicking => '選択中';

  @override
  String get plrSonicChange => '変更';

  @override
  String plrClearedUpNext(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '次に再生から $count曲をクリアしました',
      one: '次に再生から 1曲をクリアしました',
    );
    return '$_temp0';
  }

  @override
  String get plrRemoveFromQueue => 'キューから削除';

  @override
  String get plrQueueActions => 'キューの操作';

  @override
  String get plrNoMatchingTracksInQueue => 'キューに一致する曲がありません';

  @override
  String get plrQueueIsEmpty => 'キューは空です';

  @override
  String get plrCastTitle => 'デバイスにキャスト';

  @override
  String get plrCastConnecting => '接続中…';

  @override
  String get plrCastConnectedRelay => '接続済み · ローカルリレー稼働中';

  @override
  String get plrCastStopCasting => 'キャストを停止';

  @override
  String get plrCastMobileOnlyNotice =>
      'Chromecast キャストには Android または iOS アプリが必要です。';

  @override
  String get plrCastSearching => 'Wi-Fi 上の Chromecast デバイスを検索しています…';

  @override
  String get plrCastNoDevicesFound => 'Chromecast デバイスが見つかりませんでした。';

  @override
  String get plrCastAirplayMacSubtitle =>
      'macOS のシステムオーディオ出力を切り替えます（出力設定「自動」が必要）';

  @override
  String get plrCastAirplayIosSubtitle => 'AirPlay スピーカーや Apple TV にストリーミング';

  @override
  String get plrLrclibTitleArtistRequired => '公開するには曲タイトルとアーティストが必要です。';

  @override
  String get plrLrclibEmptyLyrics => '公開する内容がありません: 歌詞が空です。';

  @override
  String get plrLrclibPublished => 'LRCLIB に公開しました。';

  @override
  String get plrLrclibEndpointChallenge => 'チャレンジ要求';

  @override
  String get plrLrclibEndpointPublish => '公開';

  @override
  String get plrLrclibChallengeNotJson => 'LRCLIB チャレンジ応答が JSON ではありませんでした。';

  @override
  String get plrLrclibChallengeMissingFields =>
      'LRCLIB チャレンジ応答に prefix/target がありません。';

  @override
  String plrLrclibRequestFailed(String endpoint, int statusCode) {
    return 'LRCLIB $endpointに失敗しました（$statusCode）';
  }

  @override
  String plrLrclibRequestFailedDetail(
    String endpoint,
    int statusCode,
    String detail,
  ) {
    return 'LRCLIB $endpointに失敗しました（$statusCode）: $detail';
  }

  @override
  String get plrPublishToLrclib => 'LRCLIB に公開';

  @override
  String get plrPublishToLrclibSubtitle => 'プルーフオブワークのチャレンジを解いてから歌詞を送信します。';

  @override
  String get plrLrclibChallengeInvalidTarget => 'LRCLIB チャレンジのターゲット長が無効です。';

  @override
  String get plrLyricsRefetchedFromServer => 'サーバーから歌詞を再取得しました。';

  @override
  String plrRefetchFailed(String error) {
    return '再取得に失敗しました: $error';
  }

  @override
  String get plrLyricsEditorServerRequired =>
      '同期歌詞エディタには Onzoku サーバーまたはローカルフォルダモードが必要です。';

  @override
  String get plrRefetching => '再取得中…';

  @override
  String get plrRefetchLyrics => '歌詞を再取得';

  @override
  String get plrLyricLineCopied => '歌詞の行をコピーしました';

  @override
  String get plrLyricQuoteCopied => '歌詞の引用をコピーしました';

  @override
  String get plrNoLyricsShort => '歌詞なし';

  @override
  String get plrLyricsEmptySourcesHint =>
      'ローカルタグ・歌詞プロバイダーのどちらからもテキストが取得できませんでした。';

  @override
  String get plrNoLyricsLines => '歌詞の行がありません';

  @override
  String get plrEmptyLyricsPayload => 'サーバーから空の歌詞データが返されました。';

  @override
  String get plrLyricsModeWordSynced => '単語同期';

  @override
  String get plrLyricsModeLineSynced => '行同期';

  @override
  String get plrLyricsModeUnsynced => '非同期';

  @override
  String get plrHideTranslations => '翻訳を隠す';

  @override
  String get plrShowTranslations => '翻訳を表示';

  @override
  String get plrCopyLyrics => '歌詞をコピー';

  @override
  String get plrLyricsCopiedToClipboard => '歌詞をクリップボードにコピーしました';

  @override
  String plrProvidedBySource(String source) {
    return '提供元: $source';
  }

  @override
  String get plrTapAgainToRefetch => 'もう一度タップして再取得';

  @override
  String get plrRefetchShort => '再取得';

  @override
  String get plrEditSyncedLyrics => '同期歌詞を編集';

  @override
  String get plrLocalLyricsFile => 'ローカル歌詞ファイル';

  @override
  String get plrEmbeddedTags => '埋め込みタグ';

  @override
  String get plrLyricsEditorModeRaw => 'プレーン / 生テキスト';

  @override
  String get plrLyricsEditorModeLineSync => '行同期';

  @override
  String get plrLyricsEditorModeWordSync => '単語同期';

  @override
  String get plrNoActiveServerConnected => '接続中のアクティブなサーバーがありません。';

  @override
  String get plrLocalLyricsWebUnsupported =>
      'ローカルフォルダの歌詞編集は Web 版ではサポートされていません。';

  @override
  String get plrLocalTrackNotFound => 'ライブラリにローカル曲が見つかりません。';

  @override
  String plrCouldNotLoadLocalLyrics(String error) {
    return 'ローカル歌詞を読み込めませんでした: $error';
  }

  @override
  String plrCouldNotLoadRawLyrics(String error) {
    return '生テキスト歌詞を読み込めませんでした: $error';
  }

  @override
  String plrShiftedAllTimestamps(String offset) {
    return 'すべてのタイムスタンプを ${offset}ms シフトしました';
  }

  @override
  String get plrEnterValidOffsetMs =>
      '有効な整数オフセットをミリ秒で入力してください（例: +250 または -300）。';

  @override
  String get plrTimestampsStripped => 'タイムスタンプを削除しました。';

  @override
  String get plrEditTimestamp => 'タイムスタンプを編集';

  @override
  String get plrTimestampHintClear => '01:23.45（空欄でクリア）';

  @override
  String get plrInvalidTimestampFormat =>
      '無効なタイムスタンプです。mm:ss.xx 形式で入力してください（例: 01:23.45）。';

  @override
  String get plrPlaybackControlsListenOnly => '視聴のみセッションでは再生コントロールが無効です。';

  @override
  String get plrCannotReplaceSessionQueue =>
      'このセッションではキューを置き換えられません。ソロで再生するにはセッションを退出してください。';

  @override
  String get plrActiveListeningSession => 'アクティブなリスニングセッション';

  @override
  String plrSessionReplaceRemotePrompt(String device) {
    return 'この曲はアクティブなセッションキューに含まれていません。ここで再生すると $device のキューが置き換わります。';
  }

  @override
  String get plrTheRemoteDevice => 'リモートデバイス';

  @override
  String plrSessionReplaceGroupPrompt(int count) {
    return 'この曲はアクティブなリスニングセッション（$count台）のキューに含まれていません。共有キューを置き換えますか？それともセッションを退出してソロで同期しますか？';
  }

  @override
  String get plrLeaveAndPlaySolo => '退出してソロ再生';

  @override
  String get plrReplaceSessionQueue => 'セッションキューを置換';

  @override
  String plrCouldNotStartTrack(String error) {
    return '曲を再生開始できませんでした: $error';
  }

  @override
  String get plrLyricsFiles => '歌詞ファイル';

  @override
  String get plrImportFileTooLarge => 'ファイルが大きすぎてインポートできません（最大 5 MB）。';

  @override
  String plrImportFailed(String error) {
    return 'インポートに失敗しました: $error';
  }

  @override
  String get plrDroppedFileTooLarge => 'ドロップされたファイルが大きすぎます（最大 5 MB）。';

  @override
  String plrCouldNotReadDroppedFile(String error) {
    return 'ドロップされたファイルを読み込めませんでした: $error';
  }

  @override
  String plrNoLyricLinesInFile(String fileName) {
    return '$fileName に歌詞の行が見つかりませんでした。';
  }

  @override
  String get plrGenericFile => 'ファイル';

  @override
  String plrLyricsImported(int count, String format) {
    return '$count行（$format）をインポートしました。「保存」をクリックして適用してください。';
  }

  @override
  String plrLyricsImportedWordSynced(int count, String format) {
    return '$count行（$format・単語同期）をインポートしました。「保存」をクリックして適用してください。';
  }

  @override
  String plrLyricsImportedFrom(int count, String fileName, String format) {
    return '$fileName から $count行（$format）をインポートしました。「保存」をクリックして適用してください。';
  }

  @override
  String plrLyricsImportedFromWordSynced(
    int count,
    String fileName,
    String format,
  ) {
    return '$fileName から $count行（$format・単語同期）をインポートしました。「保存」をクリックして適用してください。';
  }

  @override
  String get plrNoWordSyncedLyricsToExport => 'エクスポートできる単語同期歌詞がありません。';

  @override
  String get plrNoLyricsToExport => 'エクスポートできる歌詞がありません。';

  @override
  String get plrLyricsYamlLabel => 'Lyrics YAML';

  @override
  String get plrLrcLyricsLabel => 'LRC 歌詞';

  @override
  String plrExportedFileToPath(String filename, String path) {
    return '「$filename」を $path にエクスポートしました';
  }

  @override
  String plrCopiedFileContents(String filename) {
    return '「$filename」の内容をクリップボードにコピーしました。';
  }

  @override
  String plrExportFailed(String error) {
    return 'エクスポートに失敗しました: $error';
  }

  @override
  String get plrNoLyricsToCopy => 'コピーする歌詞がありません。';

  @override
  String get plrCopiedTaggedLrc => 'タグ付き .lrc 歌詞をクリップボードにコピーしました。';

  @override
  String get plrCopiedPlainLyrics => 'プレーン歌詞をクリップボードにコピーしました。';

  @override
  String plrPublisherComplete(String label) {
    return '$labelが完了しました。';
  }

  @override
  String plrPublisherFailed(String label, String error) {
    return '$labelに失敗しました: $error';
  }

  @override
  String get plrMissingLocalAudioPath => 'ローカル音声ファイルのパスが見つかりません。';

  @override
  String plrSavedLyricsToFile(String fileName) {
    return '歌詞を $fileName に保存しました';
  }

  @override
  String get plrSavedWordSyncedLyrics => '単語同期歌詞を保存しました。';

  @override
  String get plrSavedLyrics => '歌詞を保存しました。';

  @override
  String plrSaveFailed(String error) {
    return '保存に失敗しました: $error';
  }

  @override
  String get plrRefetchedLyricsFromProviders => 'プロバイダーから歌詞を再取得しました。';

  @override
  String get plrRevertedUnsavedChanges => '未保存の変更を元に戻しました。';

  @override
  String get plrSourceEmpty => '空';

  @override
  String get plrSavedLyricsFile => '保存済み歌詞ファイル';

  @override
  String get plrLyricsEditorTitle => '同期歌詞エディタ';

  @override
  String get plrReadOnlyLocalLyrics =>
      '読み取り専用モード: このローカルファイルの場所にはサイドカー歌詞を書き込めません。';

  @override
  String get plrReadOnlyServerLyrics =>
      '読み取り専用モード: この曲またはアカウントではサーバーにサイドカー歌詞を書き込めません。';

  @override
  String get plrReadOnlyBadge => '読み取り専用';

  @override
  String plrControllingDevice(String device) {
    return '$device を操作中';
  }

  @override
  String get plrImportLyricsFile => '歌詞ファイルをインポート';

  @override
  String get plrExportCopyLyrics => '歌詞をエクスポート / コピー';

  @override
  String get plrExportLrcFile => '.lrc ファイルをエクスポート';

  @override
  String get plrExportLyricsYaml => '.lyricsfile.yaml をエクスポート';

  @override
  String get plrCopyTaggedLrc => 'タグ付き .lrc をコピー';

  @override
  String get plrCopyPlainLyrics => 'プレーン歌詞をコピー';

  @override
  String get plrExportAction => 'エクスポート';

  @override
  String get plrRevertChanges => '変更を元に戻す';

  @override
  String get plrRevertAction => '元に戻す';

  @override
  String get plrSavingDots => '保存中…';

  @override
  String get plrDropLyricsToImport => '歌詞ファイルをドロップしてインポート';

  @override
  String get plrSupportedLyricsFormats =>
      '.lrc、.elrc、.ttml、.srt、.vtt、.ass、.ssa、.lyricsfile.yaml、.txt に対応';

  @override
  String get plrSessionBannerListenOnly =>
      '視聴のみセッション: 再生操作はホストが管理しています。ローカルでシーク・同期するにはセッションを退出してください。';

  @override
  String plrSessionBannerRemoteControl(String device) {
    return '$device をリモート操作中: シークや再生操作は共有セッションに反映されます。';
  }

  @override
  String get plrAnotherDevice => '別のデバイス';

  @override
  String plrSessionBannerMultiDevice(int count) {
    return 'リスニングセッション中（$count台）: シークは全リスナーに反映され、速度は 1.0× に固定されます。';
  }

  @override
  String get plrSessionBannerConnected => 'リスニングセッションに接続中です。';

  @override
  String get plrPlayHere => 'ここで再生';

  @override
  String get plrLeaveSessionSyncSolo => 'セッションを退出（ソロで同期）';

  @override
  String get plrUnknownError => '不明なエラー';

  @override
  String get plrTrackNotLoadedInPlayer => 'この曲は現在プレーヤーに読み込まれていません。';

  @override
  String get plrPlayThisTrack => 'この曲を再生';

  @override
  String get plrSpeedLockedLeaveSession =>
      '複数デバイスセッション中は 1.0× に固定されます。速度を落とすにはセッションを退出してください。';

  @override
  String plrPlaybackSpeedRate(String rate) {
    return '再生速度 $rate×';
  }

  @override
  String get plrShiftAll => '一括シフト:';

  @override
  String get plrApplyShift => 'シフトを適用';

  @override
  String get plrStripTimestamps => 'タイムスタンプを削除';

  @override
  String get plrStampCurrentTimeAndNext => '現在時刻を記録して次へ (Space)';

  @override
  String get plrAddLine => '行を追加';

  @override
  String get plrLineSyncShortcutsHint =>
      'Space/Enter: 記録 · ↑/↓: 選択 · Shift+Space: 再生';

  @override
  String get plrStampWordAndNext => '単語を記録して次へ (Space)';

  @override
  String get plrClearWordTimestamp => '単語のタイムスタンプをクリア';

  @override
  String get plrWordSyncShortcutsHint => 'Space/Enter: 単語を記録 · ←/→/↑/↓: 移動';

  @override
  String get plrRawLyricsPlaceholder =>
      'プレーン歌詞または .lrc タイムスタンプをここに貼り付け…\n[00:12.34] 歌詞の1行目';

  @override
  String get plrNoLyricsLinesYet => '歌詞の行がまだありません';

  @override
  String get plrNoLyricsLinesEmptyHint =>
      'プレーン / 生テキストモードで歌詞を貼り付けるか、歌詞ファイル（.lrc、.ttml、.srt、.vtt、.ass）をドロップするか、下から行を追加してください。';

  @override
  String get plrAddFirstLine => '最初の行を追加';

  @override
  String get plrImportFile => 'ファイルをインポート';

  @override
  String get plrPlayFromHere => 'ここから再生';

  @override
  String get plrDisabledInListenOnly => '視聴のみセッションでは無効';

  @override
  String get plrEmptyLinePlaceholder => '（空行）';

  @override
  String get plrEditText => 'テキストを編集';

  @override
  String get plrClearTimestamp => 'タイムスタンプをクリア';

  @override
  String get plrInsertLineBelow => '下に行を挿入';

  @override
  String get plrDeleteLine => '行を削除';

  @override
  String get plrWordSyncEmptyHint => '先にプレーン / 生テキストまたは行同期モードで歌詞を追加してください。';

  @override
  String get plrPlayLine => 'この行を再生';

  @override
  String get plrQualityLocalBadge => 'ローカル';

  @override
  String get plrQualityOriginalBadge => 'オリジナル';

  @override
  String get plrStreamingQuality => 'ストリーミング音質';

  @override
  String get plrMobileDataAdaptive => 'モバイルデータ（適応）';

  @override
  String get plrWifiAdaptive => 'Wi-Fi（適応）';

  @override
  String plrTranscodingFormat(String format) {
    return 'トランスコード · $format';
  }

  @override
  String plrTranscodingFormatBitrate(String format, int bitrate) {
    return 'トランスコード · $format · $bitrate kbps';
  }

  @override
  String plrDirectStreamFormat(String format) {
    return 'ダイレクトストリーム · $format';
  }

  @override
  String plrDirectStreamFormatBitrate(String format, int bitrate) {
    return 'ダイレクトストリーム · $format · $bitrate kbps';
  }

  @override
  String plrSourceFormat(String format) {
    return 'ソース: $format';
  }

  @override
  String plrSourceFormatBitrate(String format, int bitrate) {
    return 'ソース: $format · $bitrate kbps';
  }

  @override
  String plrEditingMobileQuality(String profile) {
    return 'モバイルデータ音質（$profile）を編集中 · 次の曲から適用';
  }

  @override
  String plrEditingWifiQuality(String profile) {
    return 'Wi-Fi 音質（$profile）を編集中 · 次の曲から適用';
  }

  @override
  String get plrQualityAppliesNextTrack => '音質の変更は次の曲からシームレスに適用されます';

  @override
  String get plrReadyToPlay => '再生準備完了';

  @override
  String plrRetryingStream(int attempt) {
    return 'ストリーム再試行中 ($attempt/3)…';
  }

  @override
  String get plrPickAnyMusic => 'アルバム、アーティスト、または曲を選択';

  @override
  String get plrHideQueuePanelShortcut => 'キューパネルを隠す (Q)';

  @override
  String get plrShowQueuePanelShortcut => 'キューパネルを表示 (Q)';

  @override
  String get plrPlayQueueShortcut => '再生キュー (Q)';

  @override
  String get plrCloseQueue => 'キューを閉じる';

  @override
  String plrCouldNotUpdateFavorite(String error) {
    return 'お気に入りを更新できませんでした: $error';
  }

  @override
  String get plrPlaybackPosition => '再生位置';

  @override
  String get plrTapAnyTrackToPlay => '任意の曲をタップして再生';

  @override
  String get plrReleaseToStopClearQueue => '離して停止・キューをクリア';

  @override
  String get plrSwipeDownToStop => '下にスワイプして停止';

  @override
  String get plrDismiss => '閉じる';

  @override
  String get plrRemoveStar => 'お気に入り解除';

  @override
  String get plrStar => 'お気に入り';

  @override
  String plrRateWithStars(int rating) {
    return '評価（$rating★）…';
  }

  @override
  String get plrRateEllipsis => '評価…';

  @override
  String get plrRemoveDownload => 'ダウンロードを削除';

  @override
  String get plrSaveBookmarkEllipsis => 'ブックマークを保存…';

  @override
  String get plrBuildAcousticBridgeEllipsis => 'アコースティックブリッジを作成…';

  @override
  String get plrDownloadAlbum => 'アルバムをダウンロード';

  @override
  String get plrDownloadPlaylist => 'プレイリストをダウンロード';

  @override
  String get plrRenameEditEllipsis => '名前変更 / 編集…';

  @override
  String get plrExportM3u8Ellipsis => 'M3U8 をエクスポート…';

  @override
  String get plrGoToPlaylist => 'プレイリストへ移動';

  @override
  String get plrSmartPlaylistNotFound => 'サーバー上にスマートプレイリストが見つかりませんでした。';

  @override
  String plrFailedLoadSmartPlaylist(String error) {
    return 'スマートプレイリストを読み込めませんでした: $error';
  }

  @override
  String get plrDeleteSmartPlaylistTitle => 'スマートプレイリストを削除しますか？';

  @override
  String plrDeleteSmartPlaylistBody(String name) {
    return '「$name」を削除しますか？スマートプレイリストの定義のみが削除され、音声ファイルは削除されません。';
  }

  @override
  String plrDeletedPlaylist(String name) {
    return '「$name」を削除しました';
  }

  @override
  String plrFailedDeleteSmartPlaylist(String error) {
    return 'スマートプレイリストを削除できませんでした: $error';
  }

  @override
  String plrArtistReleaseCount(int count) {
    return '$count作品';
  }

  @override
  String get plrPlayTopSongs => '人気の曲を再生';

  @override
  String get plrShuffleTopSongs => '人気の曲をシャッフル';

  @override
  String get plrAddTopSongsToQueue => '人気の曲をキューに追加';

  @override
  String get plrStartArtistRadio => 'アーティストラジオを開始';

  @override
  String get plrDownloadArtist => 'アーティストをダウンロード';

  @override
  String plrArtistDownloadQueued(int count, String artist) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$artist」の $count曲をオフラインダウンロードに追加しました',
      one: '「$artist」の 1曲をオフラインダウンロードに追加しました',
    );
    return '$_temp0';
  }

  @override
  String plrArtistNoDownloadableTracks(String artist) {
    return '「$artist」のダウンロード可能な曲は見つかりませんでした';
  }

  @override
  String get plrPlayNow => '今すぐ再生';

  @override
  String get plrMoveToNext => '次に再生へ移動';

  @override
  String get plrDismissError => 'エラーを閉じる';

  @override
  String plrCastingToDevice(String device) {
    return 'キャスト中 · $device';
  }

  @override
  String plrBackToLayout(String layout) {
    return '$layout に戻る';
  }

  @override
  String plrClearAbLoop(String start, String end) {
    return 'A↔B ループを解除（$start–$end）';
  }

  @override
  String plrSetLoopPointB(String start) {
    return 'ループ地点 B を設定（A: $start）';
  }

  @override
  String get plrSetLoopPointA => 'A-B ループ地点 A を設定';

  @override
  String plrSpeedAndSleepTimerValue(String speed) {
    return '再生速度（${speed}x）とスリープタイマー';
  }

  @override
  String get plrSpeedAndSleepTimer => '再生速度とスリープタイマー';

  @override
  String get plrExitFullscreen => 'フルスクリーンを終了';

  @override
  String get plrFullscreen => 'フルスクリーン';

  @override
  String get plrPlayerOptions => 'プレーヤーオプション';

  @override
  String get plrBackToPlayer => 'プレーヤーへ戻る';

  @override
  String get plrLyricsTimingAndOptions => '歌詞のタイミングとオプション';

  @override
  String get plrHideRightPanel => '右パネルを隠す';

  @override
  String get plrShowRightPanel => '右パネルを表示';

  @override
  String get plrExitFullscreenShortcut => 'フルスクリーンを終了 (F)';

  @override
  String get plrFullscreenShortcut => 'フルスクリーン (F)';

  @override
  String get plrOutput => '出力';

  @override
  String get plrMoreTrackOptions => '曲のその他のオプション';

  @override
  String plrRetryingAttempt(int attempt) {
    return '再試行中 ($attempt/3)…';
  }

  @override
  String get plrQueueSavedToServer => 'キューをサーバーに保存しました';

  @override
  String plrFailedSaveQueue(String error) {
    return 'キューの保存に失敗しました: $error';
  }

  @override
  String get plrLoadedQueueFromServer => 'サーバーからキューを読み込みました';

  @override
  String get plrServerQueueEmpty => 'サーバーのキューは空です';

  @override
  String plrFailedLoadQueue(String error) {
    return 'キューの読み込みに失敗しました: $error';
  }

  @override
  String plrQueueDateName(String date) {
    return 'キュー · $date';
  }

  @override
  String get plrShuffledQueue => 'キューをシャッフルしました';

  @override
  String get plrPlayQueue => '再生キュー';

  @override
  String get plrInstantMixAdded => 'インスタントミックスを追加しました';

  @override
  String get plrCloseFilter => '絞り込みを閉じる';

  @override
  String get plrFilterQueue => 'キューを絞り込み';

  @override
  String get plrShowAllQueueTracks => 'キューの全曲を表示';

  @override
  String get plrDownloadedOnly => 'ダウンロード済みのみ';

  @override
  String get plrAutoExtendQueueOn => 'キュー自動延長: オン';

  @override
  String get plrAutoExtendQueueOff => 'キュー自動延長: オフ';

  @override
  String get plrSaveQueueAsPlaylist => 'キューをプレイリストとして保存';

  @override
  String get plrSaveQueueToServer => 'キューをサーバーに保存';

  @override
  String get plrGetQueueFromServer => 'サーバーからキューを取得';

  @override
  String get plrClearUpNext => '次に再生をクリア';

  @override
  String get plrFilterQueueHint => 'タイトル、アーティスト、アルバムでキューを絞り込み…';

  @override
  String get plrBuildingMix => 'ミックスを作成中…';

  @override
  String get plrNoDownloadedTracksInQueue => 'キューにダウンロード済みの曲はありません';

  @override
  String get plrNoMatchingDownloadedTracksInQueue => 'キューに一致するダウンロード済みの曲はありません';

  @override
  String plrCountInQueue(int count) {
    return 'キュー内 $count曲';
  }

  @override
  String get plrUpNextTitle => '次に再生';

  @override
  String plrUpNextTrack(String title) {
    return '次に再生 · $title';
  }

  @override
  String plrAbLoopActiveTooltip(String range) {
    return 'A-B ループ有効（$range） · タップして解除';
  }

  @override
  String plrAbLoopPointASetTooltip(String time) {
    return '地点 A を $time に設定済み · タップで B を設定、長押しで解除';
  }

  @override
  String get plrAbLoopIdleTooltip => 'A-B ループ · タップして地点 A を設定';

  @override
  String get plrSpeedLockedSession => '複数デバイスセッション中は 1.0× に固定';

  @override
  String plrPlaybackSpeedValue(String speed) {
    return '再生速度（$speed）';
  }

  @override
  String get plrSleepTimerAndSpeed => 'スリープタイマーと再生速度';

  @override
  String get plrPlaybackSpeedHeading => '再生速度';

  @override
  String plrMinutesShort(int minutes) {
    return '$minutes分';
  }

  @override
  String get plrEndOfTrack => '曲の終了時';

  @override
  String get setAClearSearch => '検索をクリア';

  @override
  String get setAStatusUnavailable => '利用不可';

  @override
  String get setAStatusInstalling => 'インストール中…';

  @override
  String get setAStatusNotInstalled => '未インストール';

  @override
  String get setAStatusDisabled => '無効';

  @override
  String get setAStatusReady => '準備完了';

  @override
  String get setALibraryScope => '対象ライブラリ';

  @override
  String get setAAllMyLibraries => 'すべてのマイライブラリ';

  @override
  String setALibraryNumber(int id) {
    return 'ライブラリ $id';
  }

  @override
  String get setAMoveUp => '上へ移動';

  @override
  String get setAMoveDown => '下へ移動';

  @override
  String get setAGapless => 'ギャップレス';

  @override
  String setAStorageUsed(String size) {
    return '$size 使用中';
  }

  @override
  String get setASearchTaggingQueueTitle => 'タグ付けキュー';

  @override
  String get setASearchTaggingQueueSubtitle =>
      '保留中の Beets インポートやライブラリ一致候補を確認・適用';

  @override
  String get setASearchEditTagsTitle => '曲 / アルバム / アーティストのタグを編集';

  @override
  String get setASearchEditTagsSubtitle => '既存のライブラリ項目を検索してメタデータタグを直接編集';

  @override
  String get setASearchBeetsAutoTaggerTitle => 'Beets 自動タガー';

  @override
  String get setASearchBeetsAutoTaggerSubtitle =>
      '既存の曲・アルバム・アーティストを Beets 照合キューに追加';

  @override
  String get setASearchLyricsSourcesTitle => '歌詞ソースとプロバイダー順位';

  @override
  String get setASearchLyricsSourcesSubtitle =>
      'Onzoku 歌詞プロバイダー、検索トレース、同期エディタを設定';

  @override
  String get setASearchSonicAnalysisTitle => 'Sonic 音響解析とライブラリ統計';

  @override
  String get setASearchSonicAnalysisSubtitle => '音響解析を実行し、BPM・エネルギー・明るさ・ムードを確認';

  @override
  String get setASearchIntegrationsTitle => 'ListenBrainz と MusicBrainz';

  @override
  String get setASearchIntegrationsSubtitle =>
      'スクロブル、フィードバック同期、MusicBrainz メタデータ補完';

  @override
  String get setASearchServerDiscordTitle => 'サーバー側 Discord プレゼンス';

  @override
  String get setASearchServerDiscordSubtitle => 'Onzoku から直接 Discord へ再生状況を配信';

  @override
  String get setASearchPlayerLayoutsTitle => 'プレーヤーレイアウトとプリセット';

  @override
  String get setASearchPlayerLayoutsSubtitle =>
      'プリセット、サブレイアウト、アスペクト比、配色、Base64 共有';

  @override
  String get setASearchStreamingQualityTitle => 'ストリーミング音質';

  @override
  String get setASearchStreamingQualitySubtitle => 'ビットレート、トランスコード形式、ロスレス再生';

  @override
  String get setASearchCrossfadeSubtitle => '連続する曲の間を滑らかにフェード';

  @override
  String get setASearchEqualizerSubtitle => '周波数帯域と EQ プリセットを調整';

  @override
  String get setASearchDeviceNameSubtitle => 'リスニングセッションで他の端末に表示される名前';

  @override
  String get setASearchNetworkAdaptiveSubtitle => 'モバイルデータ用に別のストリーミング音質を使用';

  @override
  String get setASearchSleepTimerSubtitle => '指定時間後または曲の終了時に再生を自動一時停止';

  @override
  String get setASearchWifiOnlySubtitle => 'モバイルデータ通信中はオフラインダウンロードを保留';

  @override
  String get setASearchOfflineStorageSubtitle => 'ダウンロード済みの曲とキャッシュ容量を管理';

  @override
  String get setASearchDownloadsFolderSubtitle => 'オフラインダウンロード曲の保存先フォルダを選択';

  @override
  String get setASearchExtensionsSubtitle => 'プロトコル機能とクライアントごとの機能トグル';

  @override
  String get setASearchLyricsConformanceSubtitle => '再生中の曲の構造化歌詞とキューオフセットを検証';

  @override
  String setASearchAppVersionInfo(String version) {
    return 'v$version · アプリバージョン情報';
  }

  @override
  String get setASearchAppUpdatesSubtitle =>
      'アップデートの確認・ダウンロード・インストール（Android では Shizuku 対応）';

  @override
  String setANoSettingsMatch(String query) {
    return '「$query」に一致する設定はありません。';
  }

  @override
  String get setAOnzokuRailSubtitle => 'タグ編集、Sonic、アップロード、拡張機能';

  @override
  String get setASearchResultsTitle => '検索結果';

  @override
  String setASearchResultsDesc(String query) {
    return '「$query」に一致する設定';
  }

  @override
  String get setAOnzokuHubSubtitle => 'タグ編集、アップロード、Sonic、歌詞、外部連携';

  @override
  String get setABackToSettings => '設定に戻る';

  @override
  String get setAPlayerLayoutsTitle => 'プレーヤーレイアウト';

  @override
  String setAIntEnrichedProgress(int enriched, int total) {
    return '$enriched/$total 補完済み';
  }

  @override
  String setAIntEnrichedProgressRunning(int enriched, int total) {
    return '$enriched/$total 補完済み（実行中）';
  }

  @override
  String setAIntLinkedAs(String username) {
    return '連携済み（$username）';
  }

  @override
  String get setAIntLinked => '連携済み';

  @override
  String get setAIntNotLinked => '未連携';

  @override
  String get setAIntAccountStatus => 'アカウント状態';

  @override
  String get setAIntRefreshTooltip => '外部連携を更新';

  @override
  String get setAIntFeedbackSync => 'フィードバック同期';

  @override
  String setAIntSyncingCount(int count) {
    return '同期中 ($count)';
  }

  @override
  String setAIntSyncedDate(String date) {
    return '同期済み $date';
  }

  @override
  String get setAIntIdle => '待機中';

  @override
  String get setAIntLbSyncStarted => 'ListenBrainz 同期を開始しました。';

  @override
  String get setAIntSyncNow => '今すぐ同期';

  @override
  String get setAIntLbUnlinked => 'ListenBrainz の連携を解除しました。';

  @override
  String get setAIntUnlink => '連携解除';

  @override
  String get setAIntLbUserTokenLabel => 'ListenBrainz ユーザートークン';

  @override
  String get setAIntLbLinked => 'ListenBrainz を連携しました。';

  @override
  String get setAIntTokenRequired => 'トークンは必須です。';

  @override
  String get setAIntLink => '連携';

  @override
  String get setAIntMbEnrichmentHeading => 'MusicBrainz メタデータ補完';

  @override
  String get setAIntArtistMetadata => 'アーティストメタデータ';

  @override
  String get setAIntAlbumMetadata => 'アルバムメタデータ';

  @override
  String get setAIntMbArtistStarted => 'MusicBrainz アーティスト補完を開始しました。';

  @override
  String get setAIntRunArtistEnrichment => 'アーティスト補完を実行';

  @override
  String get setAIntMbAlbumStarted => 'MusicBrainz アルバム補完を開始しました。';

  @override
  String get setAIntRunAlbumEnrichment => 'アルバム補完を実行';

  @override
  String get setASonicReanalysisStarted => 'Sonic 再解析を開始しました。';

  @override
  String get setASonicAnalysisStarted => 'Sonic 解析を開始しました。';

  @override
  String get setASonicStatusAnalyzing => '解析中…';

  @override
  String get setASonicHeading => 'Sonic 音響解析';

  @override
  String get setASonicAnalyzerStatus => 'アナライザーの状態';

  @override
  String get setASonicRefreshTooltip => 'Sonic の状態を更新';

  @override
  String setASonicTracksAnalyzed(String analyzed, String total) {
    return '$analyzed / $total 曲を解析済み';
  }

  @override
  String get setASonicAnalyzeNew => '新規曲を解析';

  @override
  String get setASonicReanalyze => '再解析';

  @override
  String get setASonicNotInstalledHint =>
      'このサーバーには Sonic アナライザーがまだインストールされていません。サーバー管理者にインストールを依頼してください。';

  @override
  String get setASonicStatsHeading => 'ライブラリ解析統計';

  @override
  String get setASonicNoStatsHint =>
      'この範囲には解析済みの曲がまだありません。「新規曲を解析」を実行してテンポ、エネルギー、明るさ、ムードを抽出してください。';

  @override
  String get setASonicAdminTitle => 'Sonic ワーカーとインストールを設定';

  @override
  String get setASonicAdminSubtitle =>
      'サーバー管理画面で Sonic アナライザーのインストール、並列ワーカー、自動解析を管理';

  @override
  String setASonicBpmValue(int bpm) {
    return '$bpm BPM';
  }

  @override
  String setASonicBpmRange(int min, int max) {
    return '範囲 $min–$max BPM';
  }

  @override
  String get setASonicMetricAnalyzedTracks => '解析済み曲数';

  @override
  String get setASonicMetricLibraryCoverage => 'ライブラリ解析率';

  @override
  String get setASonicMetricAvgBpm => '平均 BPM';

  @override
  String get setASonicMetricAvgEnergy => '平均エネルギー';

  @override
  String get setASonicMetricScale => '0–100% スケール';

  @override
  String get setASonicMetricAvgBrightness => '平均明るさ';

  @override
  String get setASonicMetricSpectralCentroid => 'スペクトル重心';

  @override
  String get setASonicMoodDistribution => 'ムード分布';

  @override
  String get setALyricsProviderEmbedded => '埋め込みタグと .lrc';

  @override
  String get setALyricsByModelEnabled => 'lrc.red のモデル生成 (byModel) 歌詞を有効にしました。';

  @override
  String get setALyricsByModelDisabled =>
      'lrc.red のモデル生成 (byModel) 歌詞を無効にしました。';

  @override
  String get setALyricsProvidersReset => '歌詞プロバイダーの順序をデフォルトにリセットしました。';

  @override
  String get setALyricsTraceMissingTrackId => 'トラック ID を入力するか、検索から選択してください。';

  @override
  String setALyricsRefetched(String trackId) {
    return 'トラック $trackId の歌詞を再取得しました。';
  }

  @override
  String setALyricsRefetchFailed(String error) {
    return '再取得に失敗しました: $error';
  }

  @override
  String get setALyricsSourcesHeading => '歌詞ソースと優先順位';

  @override
  String get setALyricsAllowByModelTitle => 'lrc.red のモデル生成 (byModel) 歌詞を許可';

  @override
  String get setALyricsAllowByModelSubtitle =>
      'コミュニティ同期歌詞がない場合、lrc.red の AI / モデル同期による代替歌詞を許可します';

  @override
  String get setALyricsPriorityTitle => 'プロバイダー優先順位と同期レベル';

  @override
  String get setALyricsPrioritySubtitle =>
      '行をドラッグまたは並び替えて、アカウント用のプロバイダーと同期レベルの優先度を設定します。';

  @override
  String get setALyricsRefreshTooltip => '歌詞ソースを更新';

  @override
  String get setALyricsResetDefault => 'デフォルトに戻す';

  @override
  String get setALyricsOrderSaved => '歌詞プロバイダーの順序を保存しました。';

  @override
  String get setALyricsSaveOrderDirty => '順序を保存 *';

  @override
  String get setALyricsSaveOrder => '順序を保存';

  @override
  String get setALyricsNoProviders => '利用可能な歌詞プロバイダーデータがありません。';

  @override
  String get setALyricsTraceHeading => '曲の歌詞トレースとエディタ';

  @override
  String get setALyricsTraceTitle => '歌詞解決トレース';

  @override
  String get setALyricsTraceSubtitle =>
      'ライブトレースはディスクキャッシュをバイパスし、すべてのプロバイダーを確認します。任意の曲の同期エディタを開いたりサイドカー歌詞を再取得できます。';

  @override
  String get setALyricsTrackIdLabel => 'トラック ID';

  @override
  String get setALyricsTrackIdHint => 'トラック ID を貼り付けるか下から選択';

  @override
  String get setALyricsTracing => 'トレース中…';

  @override
  String get setALyricsTraceResolution => '解決をトレース';

  @override
  String get setALyricsEnhancedWordSync => '拡張（単語同期）';

  @override
  String get setALyricsProviderOnly => 'プロバイダーのみ（保存済みをスキップ）';

  @override
  String get setALyricsFindTrack => '曲を検索';

  @override
  String get setALyricsSearchArtistOrTitle => 'アーティストまたはタイトルを検索';

  @override
  String get setALyricsTraceAction => 'トレース';

  @override
  String get setALyricsOpenEditor => 'エディタを開く';

  @override
  String get setALyricsRefetchTooltip => '歌詞を再取得';

  @override
  String get setALyricsWinnerNone => 'なし';

  @override
  String get setALyricsWinnerSavedFile => '保存済み歌詞ファイル';

  @override
  String get setALyricsWinnerEmbedded => '埋め込みタグ';

  @override
  String setALyricsTraceWinner(String winner) {
    return '採用ソース: $winner';
  }

  @override
  String setALyricsTimingSynced(String timing) {
    return '· $timing同期';
  }

  @override
  String get setALyricsDiskCache => '· ディスクキャッシュ';

  @override
  String get setALyricsSourcePage => 'ソースページ';

  @override
  String get setALyricsRefetching => '再取得中…';

  @override
  String get setALyricsRefetch => '再取得';

  @override
  String get setALyricsNoRungs => '記録されたステップはありません。';

  @override
  String get setALyricsOutcomeChecked => '確認済み';

  @override
  String get setALyricsOutcomeSkipped => 'スキップ';

  @override
  String get setALyricsTierWord => '単語';

  @override
  String get setALyricsTierLine => '行';

  @override
  String get setALyricsTierUnsynced => '非同期';

  @override
  String get setATagOAuthCredentialsSaved =>
      'MetaBrainz OAuth アプリの認証情報を保存しました。';

  @override
  String setATagMbSignedInAs(String username) {
    return '$username として MusicBrainz にサインインしました。';
  }

  @override
  String get setATagMbLoggedOut => 'MusicBrainz からログアウトしました。';

  @override
  String get setATagMbLogoutErrorTitle => 'MusicBrainz ログアウトエラー';

  @override
  String setATagMbLogoutErrorBody(String error) {
    return 'MetaBrainz 上のアクセス権を取り消せませんでした: $error\n\nローカルに保存された認証情報をこのまま削除しますか？';
  }

  @override
  String get setATagRemoveLocally => 'ローカルのみ削除';

  @override
  String get setATagAppliedSuccess => 'タグを適用しました';

  @override
  String setATagRemovedFinishedItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '完了済みの $count件をキューから削除しました',
      one: '完了済みの 1件をキューから削除しました',
    );
    return '$_temp0';
  }

  @override
  String get setATagInvalidPort => '1024〜65535 の有効なポート番号を入力してください。';

  @override
  String setATagPortInUse(int port, int suggestedPort) {
    return 'ポート $port はすでに使用中です（Picard が起動中ですか？）— $suggestedPort など別のポートを試してください。';
  }

  @override
  String setATagListenerStartError(int port, String error) {
    return '127.0.0.1:$port でリスナーを開始できませんでした: $error';
  }

  @override
  String setATagAttachedReviewLabel(String source, String label) {
    return '$source「$label」— タグ差分を確認して「適用」をクリックしてください';
  }

  @override
  String setATagAttachedReviewCandidate(String source) {
    return '$source 候補 — タグ差分を確認して「適用」をクリックしてください';
  }

  @override
  String get setATagSourceReceivedFromMb => 'MusicBrainz から受信:';

  @override
  String get setATagSourceAttached => '関連付け済み';

  @override
  String setATagMbReceivedNoTargetSummary(String kind, String id) {
    return '$kind $id を受信しました（レビュー可能なキュー項目なし）';
  }

  @override
  String setATagMbReceivedNoTargetSnack(String kind, String id) {
    return 'MusicBrainz $kind（$id）を受信しましたが、キューにレビュー可能な項目がありません。';
  }

  @override
  String setATagMbLoadingIntoTarget(String kind, String id, String target) {
    return '$kind $id を「$target」に読み込み中…';
  }

  @override
  String setATagMbAttachedQuotedToTarget(String label, String target) {
    return '「$label」を「$target」に関連付けました';
  }

  @override
  String setATagMbAttachedIdToTarget(String id, String target) {
    return '$id を「$target」に関連付けました';
  }

  @override
  String setATagMbFailedLoad(String id, String error) {
    return '$id の読み込みに失敗しました: $error';
  }

  @override
  String get setATagMbRecordingEditor => 'MusicBrainz レコーディングエディタ';

  @override
  String get setATagMbReleaseEditor => 'MusicBrainz リリースエディタ';

  @override
  String setATagOpenedEditorWithListener(String editor, String title) {
    return '「$title」の $editor を開きました（送信後に [Tagger] をクリックするとすぐに取り込まれます）';
  }

  @override
  String setATagOpenedEditor(String editor, String title) {
    return '「$title」の $editor を開きました';
  }

  @override
  String setATagCouldNotOpenEditor(String editor) {
    return '$editor を開けませんでした。';
  }

  @override
  String get setATagCouldNotOpenMbSearch => 'ブラウザで MusicBrainz 検索を開けませんでした。';

  @override
  String setATagSplitAndReidentified(int count) {
    return '$count件の個別項目に分割して再識別しました';
  }

  @override
  String setATagReidentified(String title) {
    return '「$title」を再識別しました';
  }

  @override
  String setATagQueuedForBeets(int count, String label) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$label」（$count件）を Beets 自動タグ付けキューに追加しました',
      one: '「$label」（1件）を Beets 自動タグ付けキューに追加しました',
    );
    return '$_temp0';
  }

  @override
  String setATagAutoTagFailed(String error) {
    return '自動タグ付けに失敗しました: $error';
  }

  @override
  String get setATagStatusChecking => '確認中…';

  @override
  String setATagFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countファイル',
      one: '1ファイル',
    );
    return '$_temp0';
  }

  @override
  String get setATagTaggerTarget => 'タガー対象';

  @override
  String get setATagSetAsTarget => '対象に設定';

  @override
  String get setATagQueueStatusPendingReview => 'レビュー待ち';

  @override
  String get setATagQueueStatusNeedsReview => '要レビュー';

  @override
  String get setATagQueueStatusApplied => '適用済み';

  @override
  String get setATagQueueStatusSkipped => 'スキップ';

  @override
  String get setATagQueueStatusError => 'エラー';

  @override
  String get setATagQueueStatusPending => '待機中';

  @override
  String get setATagQueueStatusIdentifying => '識別中';

  @override
  String get setATagNoAutoMatchesHint =>
      '自動一致する候補が見つかりませんでした。「検索 / MBID…」で MusicBrainz リリースを検索するか、「タグを編集」で手動編集してください。';

  @override
  String get setATagRemoveFromQueueTooltip => 'キューから削除（ディスク上の音声ファイルは保持）';

  @override
  String get setATagSearchMbidButton => '検索 / MBID…';

  @override
  String get setATagAddToMbTooltip =>
      'この項目のメタデータを自動入力した MusicBrainz リリースエディタを開きます（Picard 同様の POST 経由）';

  @override
  String get setATagAddToMbButton => 'MusicBrainz に追加…';

  @override
  String get setATagAddRecordingTooltip =>
      'この曲を自動入力した MusicBrainz スタンドアロンレコーディングエディタを開きます（Picard 同様）';

  @override
  String get setATagAddRecordingButton => 'レコーディングを追加…';

  @override
  String get setATagBrowseMbTooltip =>
      '緑色の [Tagger] ボタンを有効にして musicbrainz.org で検索します';

  @override
  String get setATagBrowseMbButton => 'MB で検索';

  @override
  String get setATagEditTagsButton => 'タグを編集';

  @override
  String get setATagReidentifyButton => '再識別';

  @override
  String get setATagSplitToSinglesButton => '個別曲に分割';

  @override
  String get setATagSkipButton => 'スキップ';

  @override
  String get setATagMatchCandidate => '一致候補';

  @override
  String setATagMatchCandidatesCount(int count) {
    return '一致候補 ($count)';
  }

  @override
  String get setATagFieldAlbumArtist => 'アルバムアーティスト';

  @override
  String get setATagFieldMbTrackId => 'MB トラック ID';

  @override
  String get setATagFieldMbReleaseId => 'MB リリース ID';

  @override
  String get setATagFieldMbRecordingId => 'MB レコーディング ID';

  @override
  String setATagMatchPercent(int percent) {
    return '一致度 $percent%';
  }

  @override
  String setATagChangesSummary(
    int changes,
    int tracksChanged,
    int totalTracks,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      changes,
      locale: localeName,
      other: '$changes件の変更（$tracksChanged/$totalTracks）',
      one: '1件の変更（$tracksChanged/$totalTracks）',
    );
    return '$_temp0';
  }

  @override
  String get setATagNoTagChanges => 'タグの変更なし';

  @override
  String setATagHideTrackChanges(int count) {
    return '曲の変更を隠す ($count)';
  }

  @override
  String setATagShowTrackChanges(int count) {
    return '曲の変更を表示 ($count)';
  }

  @override
  String get setATagChangesOnly => '変更のみ';

  @override
  String get setATagShowAllTags => 'すべてのタグを表示';

  @override
  String setATagTrackUnchangedPct(int percent) {
    return '変更なし · $percent%';
  }

  @override
  String setATagTrackChangedTagsPct(int count, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countタグ · $percent%',
      one: '1タグ · $percent%',
    );
    return '$_temp0';
  }

  @override
  String get setATagDiffEmpty => '（空）';

  @override
  String get setATagDiffClear => '（クリア）';

  @override
  String get setATagAllTagsMatch => '既存のタグはすべてこのリリースと一致しています。';

  @override
  String get setATagAutoTagButton => '自動タグ付け';

  @override
  String get setATagSearchEmptyHint =>
      '曲・アルバム・アーティストを検索してタグを編集するか Beets へ送信してください。';

  @override
  String setATagNoMatchingFilterFound(String filter, String query) {
    return '「$query」に一致する $filter は見つかりませんでした。';
  }

  @override
  String get setATagImportHeading => 'インポート時のタグ付けとアップロード';

  @override
  String get setATagUploadSubtitle => '音声ファイルやアーカイブを送信して取り込み・タグ付け';

  @override
  String get setATagBeetsQueueTitle => 'Beets タグ付けキュー';

  @override
  String setATagItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
      one: '1件',
    );
    return '$_temp0';
  }

  @override
  String get setATagClearFinishedTooltip =>
      '適用済み・スキップ・エラー項目をキューから削除（ディスク上のファイルは保持）';

  @override
  String get setATagClearFinishedButton => '完了済みをクリア';

  @override
  String get setATagRefreshQueueTooltip => 'タグ付けキューを更新';

  @override
  String get setATagBeetsNotInstalledHint =>
      'このサーバーには Beets がまだインストールされていません。下から手動でタグ編集するか、自動照合のために Beets をインストールしてください。';

  @override
  String get setATagOpenServerAdmin => 'サーバー管理を開く';

  @override
  String get setATagQueueEmpty => 'タグ付けキューに項目はありません。';

  @override
  String get setATagExistingLibraryHeading => '既存ライブラリのタグ編集';

  @override
  String get setATagLibrarySearchHint => '曲、アルバム、アーティストを検索…';

  @override
  String get setATagServerTaggerHeading => 'サーバータガー設定';

  @override
  String get setATagBeetsSetupTitle => 'Beets 設定とパステンプレート';

  @override
  String get setATagBeetsSetupSubtitle => 'Beets のインストール、自動タグ設定、パステンプレートを管理';

  @override
  String get setATagMbBrowserIntegrationTitle => 'MusicBrainz ブラウザ連携';

  @override
  String get setATagStarting => '開始中…';

  @override
  String setATagListeningPort(int port) {
    return '待機中 :$port';
  }

  @override
  String get setATagPortLabel => 'ポート';

  @override
  String setATagMbListenerActiveDesc(int port) {
    return '127.0.0.1:$port で待機中（Picard 互換 tport）。musicbrainz.org の緑色の [Tagger] ボタンをクリックするとリリースを直接取り込めます。';
  }

  @override
  String get setATagMbListenerInactiveDesc =>
      'このメニューを開いている間、musicbrainz.org の緑色の [Tagger] ボタンからリリースを直接受信するには有効にしてください（画面を閉じると自動停止します）。';

  @override
  String setATagMbTargetLabel(String title) {
    return '対象: $title';
  }

  @override
  String get setATagMbNoTarget => 'レビュー対象のキュー項目がありません';

  @override
  String get setATagOpenMusicBrainz => 'MusicBrainz を開く';

  @override
  String get setATagMbAccountTitle => 'MusicBrainz アカウント';

  @override
  String setATagMbLoggedInAs(String username) {
    return '$username としてログイン中';
  }

  @override
  String get setATagMbWaitingForBrowser => 'ブラウザを待機中…';

  @override
  String get setATagMbSignedOut => 'サインアウト済み';

  @override
  String get setATagLoggingOut => 'ログアウト中…';

  @override
  String get setATagLogOut => 'ログアウト';

  @override
  String get setATagMbOAuthConfigTooltip => 'MetaBrainz OAuth Client ID を設定';

  @override
  String get setATagAppIdButton => 'アプリ ID';

  @override
  String get setATagLogInButton => 'ログイン…';

  @override
  String get setATagMbOAuthAuthorizedDesc =>
      'MetaBrainz OAuth2 (PKCE) で認証済みです。トークンは Kikite の暗号化認証ストアに保存されています。';

  @override
  String get setATagMbOAuthSignedOutDesc =>
      'ブラウザ OAuth2（PKCE + ループバックリダイレクト、Picard 互換）で MusicBrainz アカウントにサインインします。';

  @override
  String get setATagMbOAuthRegisterHint =>
      'Redirect URI を http://127.0.0.1:8000/auth（予備として 8001〜8004）に設定して MetaBrainz にアプリを登録し、Client ID と Secret を下に貼り付けてください。';

  @override
  String get setATagMbOAuthClientIdLabel => 'MetaBrainz OAuth Client ID';

  @override
  String get setATagClientSecretLabel => 'Client Secret';

  @override
  String get setATagSaveAppIdButton => 'アプリ ID を保存';

  @override
  String get setATagRegisterOnMetaBrainz => 'MetaBrainz で登録';

  @override
  String setATagMatchNumber(int number) {
    return '候補 $number';
  }

  @override
  String get setATagModeSearchMb => 'MusicBrainz を検索';

  @override
  String get setATagModeMbidUrl => 'MusicBrainz ID / URL';

  @override
  String get setATagKindRelease => 'リリース';

  @override
  String get setATagKindRecording => 'レコーディング';

  @override
  String get setATagInvalidMbidError =>
      '有効な MusicBrainz UUID または musicbrainz.org のリリース / レコーディング URL を入力してください。';

  @override
  String get setATagSelectButton => '選択';

  @override
  String get setATagArtistHint => '例: Daft Punk';

  @override
  String get setATagAlbumHint => '例: Discovery';

  @override
  String get setATagTitleHint => '曲タイトル（任意）';

  @override
  String get setATagFreeformQueryLabel => '自由検索クエリ';

  @override
  String get setATagFreeformQueryHint => '任意の MusicBrainz クエリまたは規格品番';

  @override
  String get setATagMbidHelperInvalid =>
      '有効な UUID、または https://musicbrainz.org/release/... や /recording/... の URL を入力してください';

  @override
  String setATagMbidDetectedRelease(String id) {
    return 'リリース MBID を検出: $id';
  }

  @override
  String setATagMbidDetectedRecording(String id) {
    return 'レコーディング MBID を検出: $id';
  }

  @override
  String setATagMbidValidAs(String id, String kind) {
    return '有効な MBID（$id）— $kindとして検索します';
  }

  @override
  String get setATagMbidInputLabel => 'MusicBrainz リリース / レコーディング ID または URL';

  @override
  String get setATagMbidInputHint =>
      'https://musicbrainz.org/release/<uuid> または UUID のみ';

  @override
  String get setATagPreviewButton => 'プレビュー';

  @override
  String get setATagLookupAttachButton => '検索して関連付け';

  @override
  String get setATagSearchDialogTitle => 'MusicBrainz / MBID を検索';

  @override
  String get setATagNoMbMatchesFound =>
      'MusicBrainz で一致する候補が見つかりませんでした。検索語を調整するか、MBID / URL を貼り付けてください。';

  @override
  String get setATagSearchModePrompt =>
      'アーティスト、アルバム、タイトル、または自由検索クエリを入力し、Enter を押すか「検索」をクリックしてください。';

  @override
  String get setATagMbidModePrompt =>
      'MusicBrainz のリリースまたはレコーディングの URL / UUID を貼り付け、「プレビュー」または「検索して関連付け」をクリックしてください。';

  @override
  String setATagResultsCount(int count) {
    return '結果 ($count)';
  }

  @override
  String setATagOpenInBrowserPort(int port) {
    return 'ブラウザで開く（Tagger :$port）';
  }

  @override
  String get setATagOpenInBrowser => 'ブラウザで開く';

  @override
  String setATagTrackNumber(int number) {
    return 'トラック $number';
  }

  @override
  String get setATagEditManuallyTitle => 'タグを手動編集';

  @override
  String setATagTrackOfTotal(int current, int total) {
    return 'トラック（$current / $total）';
  }

  @override
  String get setATagCopyAlbumTooltip =>
      'アーティスト、アルバム、アルバムアーティスト、年、ジャンル、ディスク、リリース ID を全曲にコピー';

  @override
  String get setATagCopyAlbumButton => 'アルバム情報を全曲にコピー';

  @override
  String get setATagApplyTagsButton => 'タグを適用';

  @override
  String get setBActiveBadge => '有効';

  @override
  String get setBScanning => 'スキャン中…';

  @override
  String get setBRescan => '再スキャン';

  @override
  String get setBDiscordDisplayAppName => 'アプリ名';

  @override
  String get setBDiscordDisplaySongTitle => '曲タイトル';

  @override
  String get setBDiscordDisplayArtistName => 'アーティスト名';

  @override
  String get setBDiscordActivityListening => '再生中';

  @override
  String get setBDiscordActivityPlaying => 'プレイ中';

  @override
  String get setBDiscordActivityWatching => '視聴中';

  @override
  String get setBDiscordActivityCompeting => '参戦中';

  @override
  String get setBDiscordCoverArtServerLocal =>
      '公開サーバーのアートワークを優先し、ローカル / LAN サーバーでは MusicBrainz + CAA へフォールバックします。';

  @override
  String get setBDiscordCoverArtServerRemote =>
      '公開サーバーのアートワークを優先し、取得できない場合は MusicBrainz + CAA へフォールバックします。';

  @override
  String get setBDiscordCoverArtMusicBrainz =>
      'MusicBrainz + Cover Art Archive を優先し、取得できない場合は公開サーバーのアートワークを使用します。';

  @override
  String get setBDiscordCoverArtNone =>
      'Discord 上のカバーアートを無効にし、デフォルトの Kikite アイコンを表示します。';

  @override
  String get setBDiscordImagePriorityServer => '公開サーバーカバー';

  @override
  String get setBDiscordImagePriorityMbz => 'MBZ + CAA';

  @override
  String setBUpdateUpToDate(String version) {
    return '最新です (v$version)';
  }

  @override
  String setBDiscordDefaultClientId(String clientId) {
    return 'デフォルト: $clientId';
  }

  @override
  String get setBApplicationClientId => 'アプリケーション Client ID';

  @override
  String setBShortcutPressKeyCombo(String action) {
    return '「$action」に割り当てるキーの組み合わせを押してください（Esc でキャンセル）…';
  }

  @override
  String get setBShortcutUnsupportedKey =>
      '未対応のキーです — 英字、数字、矢印キー、または Space を試してください。';

  @override
  String setBShortcutBoundConflict(
    String action,
    String combo,
    String conflict,
  ) {
    return '「$action」に $combo を割り当てました（「$conflict」と重複）。';
  }

  @override
  String setBShortcutBound(String action, String combo) {
    return '「$action」に $combo を割り当てました。';
  }

  @override
  String get setBShortcutsRestoredDefaults => 'すべてのショートカットをデフォルトに戻しました。';

  @override
  String get setBResetAll => 'すべてリセット';

  @override
  String get setBShortcutsHelpHint =>
      'ショートカットバッジをクリックして変更できます。入力中に Esc を押すとキャンセルします。';

  @override
  String setBShortcutResetOne(String action) {
    return '「$action」をデフォルトに戻しました。';
  }

  @override
  String get setBCancelCapture => '入力をキャンセル';

  @override
  String get setBPressKey => 'キーを押してください…';

  @override
  String get setBShortcutSpaceOrK => 'Space / K';

  @override
  String setBShortcutsCustomizedSubtitle(int count) {
    return '$count件カスタマイズ済み · グローバルショートカットを表示・変更';
  }

  @override
  String get setBShortcutsDefaultSubtitle =>
      'ショートカットを表示・変更（Space、H、Y、I、Ctrl/Cmd+F など）';

  @override
  String setBUpdateCurrentGitHub(String version) {
    return '現在 v$version · GitHub Releases';
  }

  @override
  String get setBUpdateCheckingGitHub => 'GitHub Releases を確認中…';

  @override
  String setBUpdateAvailableTag(String tag) {
    return 'アップデート利用可能: $tag';
  }

  @override
  String setBUpdateNoReleases(String version) {
    return '現在 v$version · GitHub リリースはまだ公開されていません';
  }

  @override
  String get setBUpdateCheckFailed => 'アップデートの確認に失敗しました';

  @override
  String get setBUpdateOpenRelease => 'リリースを開く';

  @override
  String get setBUpdateCheck => '確認';

  @override
  String setBUpdateReadyFile(String filename) {
    return '準備完了: $filename';
  }

  @override
  String get setBUpdateOpenDownload => 'ダウンロードを開く';

  @override
  String get setBUpdateShowInFolder => 'フォルダで表示';

  @override
  String setBScanningProgress(int processed, int total) {
    return 'スキャン中… $processed / $total';
  }

  @override
  String get setBScanningLocalFolders => 'ローカルフォルダをスキャン中…';

  @override
  String get setBSwitchAddServer => 'サーバーを切り替え / 追加';

  @override
  String get setBAddOnzokuOrSubsonic => 'Onzoku または OpenSubsonic サーバーを追加';

  @override
  String get setBScanStatusUnavailable => 'スキャン状況を取得できません';

  @override
  String setBScanningTracksIndexed(int count) {
    return 'スキャン中… $count曲をインデックス済み';
  }

  @override
  String setBServerScanSummaryWithDate(
    String tracks,
    String folders,
    String date,
  ) {
    return '$tracks · $folders · 前回 $date';
  }

  @override
  String setBScanFailed(String error) {
    return 'スキャンに失敗しました: $error';
  }

  @override
  String get setBStartScan => 'スキャンを開始';

  @override
  String setBSignedInAs(String username) {
    return '$username としてサインイン中';
  }

  @override
  String setBClearActiveSessionFor(String serverName) {
    return '$serverName のアクティブセッションをクリア';
  }

  @override
  String get setBSignOutConfirmTitle => 'サインアウトしますか？';

  @override
  String setBSignOutConfirmBody(String serverName) {
    return '$serverName を削除し、この端末のアクティブセッションをクリアしますか？';
  }

  @override
  String get setBNoActiveServerConnection => '接続中のアクティブなサーバーがありません。';

  @override
  String setBCouldNotLoadAccount(String error) {
    return 'アカウントを読み込めませんでした: $error';
  }

  @override
  String get setBUsernameEmptyError => 'ユーザー名は空にできません。';

  @override
  String get setBPasswordsDoNotMatch => 'パスワードが一致しません。';

  @override
  String get setBAccountUpdated => 'アカウントを更新しました。';

  @override
  String setBFailedUpdateAccount(String error) {
    return 'アカウントの更新に失敗しました: $error';
  }

  @override
  String get setBEnterNewPasswordError => '新しいパスワードを入力してください。';

  @override
  String get setBUsernameUnavailableError => 'このサーバーではユーザー名を利用できません。';

  @override
  String get setBPasswordUpdated => 'パスワードを更新しました。';

  @override
  String setBFailedUpdatePassword(String error) {
    return 'パスワードの更新に失敗しました: $error';
  }

  @override
  String get setBManageAccount => 'アカウントを管理';

  @override
  String get setBChangePassword => 'パスワードを変更';

  @override
  String get setBEmailOptional => 'メールアドレス（任意）';

  @override
  String get setBNewPasswordLeaveBlank => '新しいパスワード（空欄で変更なし）';

  @override
  String get setBNewPassword => '新しいパスワード';

  @override
  String get setBConfirmPassword => 'パスワードの確認';

  @override
  String get setBKeyLabelRequired => 'キーのラベルは必須です。';

  @override
  String get setBPersonalApiKeys => '個人用 API キー';

  @override
  String get setBCopyApiKeyOnce => '今すぐ API キーをコピーしてください（表示は1回限りです）:';

  @override
  String get setBApiKeyLabel => 'ラベル';

  @override
  String get setBApiKeyHintExample => 'Kikite Mobile';

  @override
  String get setBApiKeyNoExpiry => '無期限';

  @override
  String get setBApiKeyExpiry30Days => '30日';

  @override
  String get setBApiKeyExpiry90Days => '90日';

  @override
  String get setBApiKeyExpiry1Year => '1年';

  @override
  String get setBGenerate => '生成';

  @override
  String get setBNoApiKeysYet => 'API キーはまだありません。';

  @override
  String setBApiKeyCreatedDate(String date) {
    return '作成日 $date';
  }

  @override
  String setBApiKeyExpiresDate(String date) {
    return '有効期限 $date';
  }

  @override
  String get setBApiKeyNoExpiryLower => '無期限';

  @override
  String get setBRevoke => '失効';

  @override
  String get setBPairCodeLengthError => '6文字のペアリングコードを入力してください。';

  @override
  String get setBDevicePairedSuccess => 'デバイスをペアリングしました。';

  @override
  String get setBPairDeviceDescription =>
      'TV や別の端末に表示されている 6文字のコードを入力してアカウントにサインインさせます。';

  @override
  String get setBPairingCodeLabel => 'ペアリングコード';

  @override
  String get setBPairDeviceButton => 'デバイスをペアリング';

  @override
  String get setBDiscordStatusConnecting => '接続中…';

  @override
  String get setBDiscordStatusIdle => '待機中 — 再生を待っています';

  @override
  String get setBDiscordStatusTokenRejected => 'トークンが拒否されました';

  @override
  String get setBDiscordStatusConnectionError => '接続エラー';

  @override
  String get setBDiscordStatusDisabled => '無効';

  @override
  String get setBDiscordCheckingStatus => '状態を確認中…';

  @override
  String get setBDiscordTokenSaved => 'トークン保存済み（暗号化）';

  @override
  String get setBDiscordReconnectQr => 'Discord QR で再接続';

  @override
  String get setBDiscordSignInQr => 'Discord QR でサインイン';

  @override
  String get setBDiscordTokenHintReplace => 'または新しい Discord トークンを貼り付けて置き換え';

  @override
  String get setBDiscordTokenHintManual => 'または Discord ユーザートークンを手動で貼り付け';

  @override
  String get setBDiscordShowToken => 'トークンを表示';

  @override
  String get setBDiscordHideToken => 'トークンを隠す';

  @override
  String get setBPaste => '貼り付け';

  @override
  String get setBDiscordHowToGetToken => 'トークンの取得方法';

  @override
  String get setBDiscordTokenHelpSteps =>
      '1. Web ブラウザで Discord を開き、DevTools（F12 → Console）を開きます。\n2. 確認が表示されたら「allow pasting」と入力して Enter を押します。\n3. 下のスニペットをコピーして実行し、上の「貼り付け」と「保存」をタップします。';

  @override
  String get setBDiscordCopiedSnippet => 'DevTools スニペットをコピーしました';

  @override
  String get setBDiscordCopySnippet => 'DevTools スニペットをコピー';

  @override
  String get setBDiscordServerExplanation =>
      'Onzoku サーバーが維持する Discord Gateway 接続を使って、どの端末（Web・モバイル・デスクトップ）からでも Discord プロフィールを更新します。トークンは暗号化して保存されます。';

  @override
  String get setBDiscordListenAlongHint =>
      '一緒に聴く Rich Presence（参加人数と参加ボタン）は、一緒に聴くシート内でセッションごとに切り替えられます（デフォルトはオフ）。';

  @override
  String get setBDiscordQrStarting => 'Discord QR ログインを開始しています…';

  @override
  String setBDiscordQrConnectedAs(String username) {
    return '$username として接続しました！';
  }

  @override
  String get setBDiscordQrConnected => 'Discord に接続しました！';

  @override
  String setBDiscordQrConfirmAs(String username) {
    return 'Discord アプリで $username としてのログインを承認してください…';
  }

  @override
  String get setBDiscordQrConfirm => 'Discord アプリでログインを承認してください…';

  @override
  String get setBDiscordQrExpired => 'QR コードの有効期限が切れました。新しいコードを生成して再試行してください。';

  @override
  String get setBDiscordQrFailed => 'Discord QR ログインに失敗しました。';

  @override
  String get setBDiscordQrScanPrompt => 'Discord モバイルアプリで読み取ってください';

  @override
  String get setBDiscordQrInstructions =>
      'スマホで Discord を開く → 設定 → QR コードをスキャン。';

  @override
  String get setBTryAgain => '再試行';

  @override
  String get setBDismissLayoutPreview => 'レイアウトプレビューを閉じる';

  @override
  String setBRestoredDefaultLayouts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'デフォルトレイアウトを $count件復元しました',
      one: 'デフォルトレイアウトを 1件復元しました',
    );
    return '$_temp0';
  }

  @override
  String get setBAllDefaultLayoutsPresent => 'すべてのデフォルトレイアウトがすでに存在します';

  @override
  String setBDuplicatedAs(String name) {
    return '「$name」として複製しました';
  }

  @override
  String setBDeletedPreset(String name) {
    return '「$name」を削除しました';
  }

  @override
  String setBLayoutsSectionSubtitle(String ratio, String label) {
    return 'レイアウトをタップして適用するか、$ratio（$label）向けに編集します。';
  }

  @override
  String get setBNoLayoutsEmpty =>
      'レイアウトがまだありません。新しく作成するか、プリインストール済みのデフォルトを復元してください。';

  @override
  String get setBNewSubLayoutButton => '新規サブレイアウト';

  @override
  String get setBNoSubLayoutsEmpty =>
      'サブレイアウトがまだありません。名前の先頭に「_」を付けるとレイアウトボタン用の補助ビューを作成できます。';

  @override
  String get setBVisualizerPerLayoutHint =>
      'ビジュアライザーのスタイル、バンド数、カラーモード、物理挙動はレイアウトごとにカスタマイズできます — レイアウトエディタで任意のレイアウトを開き、ビジュアライザータイルを選択してください。';

  @override
  String setBAspectRatioCurrentTooltip(String ratio, String label) {
    return '$ratio $label（現在）';
  }

  @override
  String get setBLayoutNew => '新規';

  @override
  String get setBImportExport => 'インポート / エクスポート';

  @override
  String get setBRestoreDefaults => 'デフォルトを復元';

  @override
  String setBLayoutTileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countタイル',
      one: '1タイル',
    );
    return '$_temp0';
  }

  @override
  String get setBRename => '名前を変更';

  @override
  String get setBDuplicate => '複製';

  @override
  String get setBExportShare => 'エクスポート / 共有';

  @override
  String get setBNewSubLayoutTitle => '新規サブレイアウト';

  @override
  String get setBNewLayoutTitle => '新規レイアウト';

  @override
  String get setBLayoutHintLyricsView => '歌詞ビュー';

  @override
  String get setBLayoutHintMyStudio => 'マイスタジオ';

  @override
  String get setBSubLayoutToggleTitle => 'サブレイアウト (_)';

  @override
  String get setBStartFrom => '作成元';

  @override
  String get setBLayoutStartBlank => '空白';

  @override
  String get setBLayoutStartCopyCurrent => '現在のレイアウトをコピー';

  @override
  String get setBRenameLayoutTitle => 'レイアウト名を変更';

  @override
  String get setBRenameSubLayoutSubtitle => 'レイアウトボタン用のサブレイアウトとしてまとめる';

  @override
  String setBPreviewName(String name) {
    return 'プレビュー · $name';
  }

  @override
  String get setBUseLayout => 'このレイアウトを使用';

  @override
  String get setBNeverScanned => '未スキャン';

  @override
  String get setBScannedJustNow => 'たった今スキャン済み';

  @override
  String setBScannedMinutesAgo(int minutes) {
    return '$minutes分前にスキャン済み';
  }

  @override
  String setBScannedHoursAgo(int hours) {
    return '$hours時間前にスキャン済み';
  }

  @override
  String setBScannedDaysAgo(int days) {
    return '$days日前にスキャン済み';
  }

  @override
  String setBScannedOnDate(String date) {
    return '$date にスキャン済み';
  }

  @override
  String setBAddedFolderScanning(String name) {
    return '「$name」を追加しました — スキャン中…';
  }

  @override
  String setBCouldNotAddFolder(String error) {
    return 'フォルダを追加できませんでした: $error';
  }

  @override
  String get setBAddedIosDocumentsScanning =>
      'Kikite Documents フォルダを追加しました — スキャン中…';

  @override
  String setBCouldNotAddIosDocuments(String error) {
    return 'Documents フォルダを追加できませんでした: $error';
  }

  @override
  String get setBDropFoldersHint => 'フォルダをドロップしてローカル音楽に追加できます。';

  @override
  String setBAddedFoldersCountScanning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countフォルダを追加しました — スキャン中…',
      one: '1フォルダを追加しました — スキャン中…',
    );
    return '$_temp0';
  }

  @override
  String get setBM3uPlaylistsFileType => 'M3U プレイリスト';

  @override
  String setBImportedM3uPlaylist(String name, String tracks) {
    return '「$name」をインポートしました（$tracks）';
  }

  @override
  String setBFailedImportM3u(String error) {
    return 'M3U プレイリストのインポートに失敗しました: $error';
  }

  @override
  String get setBRemoveLocalFolderTitle => 'ローカルフォルダを削除しますか？';

  @override
  String setBRemoveLocalFolderBody(String name) {
    return '「$name」を Kikite のローカルライブラリインデックスから削除しますか？\n\nディスク上の音声ファイルは削除されません。';
  }

  @override
  String setBRemovedFolderFromLocal(String name) {
    return 'ローカル音楽から「$name」を削除しました';
  }

  @override
  String setBLocalFoldersEnabledSummary(String tracks, String folders) {
    return '$tracks · $folders 有効';
  }

  @override
  String setBLocalFoldersEnabledTotalSummary(
    String tracks,
    String folders,
    int total,
  ) {
    return '$tracks · $folders 有効（全 $total件）';
  }

  @override
  String get setBSwitchedToLocalMusic => 'ローカル音楽に切り替えました';

  @override
  String get setBSwitchToLocalMusic => 'ローカル音楽に切り替え';

  @override
  String setBScanningFolderNamed(String folder) {
    return '「$folder」をスキャン中…';
  }

  @override
  String get setBDiscoveringAudioFiles => '音声ファイルを検索中…';

  @override
  String get setBFullRescan => '完全再スキャン';

  @override
  String get setBDropMusicFoldersActive => '音楽フォルダをドロップして追加・スキャン';

  @override
  String get setBDragDropMusicFolders => 'ここに音楽フォルダをドラッグ＆ドロップして追加';

  @override
  String get setBIosFilesAppFolderTitle => 'iOS ファイルアプリフォルダ';

  @override
  String get setBIosFilesAppFolderBody =>
      'Apple の「ファイル」アプリで「この iPhone / iPad 内 → Kikite」に音楽をコピーまたは移動し、下から Kikite の Documents フォルダを追加してください。';

  @override
  String get setBAddIosDocumentsFolder => 'Kikite Documents フォルダを追加';

  @override
  String get setBNoLocalFoldersDescription =>
      'FLAC、MP3、Opus、M4A、WAV ファイルを含むフォルダを1つ以上追加してオフラインで閲覧・再生できます。';

  @override
  String setBFormatBitrateKbps(String format, int bitrate) {
    return '$format · $bitrate kbps';
  }

  @override
  String setBFormatLossless(String format) {
    return '$format · ロスレス';
  }

  @override
  String get setBStreamingQualityWifi => 'ストリーミング音質（Wi-Fi）';

  @override
  String get setBStreamingQuality => 'ストリーミング音質';

  @override
  String setBQualityAppliesNextTrack(String subtitle) {
    return '$subtitle。変更は次の曲から適用されます。';
  }

  @override
  String get setBReplayGainTrack => 'トラック';

  @override
  String get setBReplayGainPreAmpHint => 'クリッピング防止ピークリミッター前の目標音量を調整します。';

  @override
  String setBSecondsShort(int seconds) {
    return '$seconds秒';
  }

  @override
  String get setBCrossfadeHint => '有効にすると連続する曲の間を滑らかにフェードします。';

  @override
  String setBAdaptiveQualitySubtitle(String quality) {
    return '次の曲からモバイルデータ専用の音質（$quality）を使用';
  }

  @override
  String setBMobileQualityAutoApplied(String subtitle) {
    return '$subtitle。端末がモバイルデータに切り替わると自動適用されます。';
  }

  @override
  String get setBNetworkOffline => '検出されたネットワーク: オフライン（インターネット接続なし）';

  @override
  String setBNetworkMobileData(String quality) {
    return '検出されたネットワーク: モバイルデータ（適用中の個別設定: $quality）';
  }

  @override
  String setBNetworkWifiEthernet(String quality) {
    return '検出されたネットワーク: Wi-Fi / 有線 LAN（$quality を使用中）';
  }

  @override
  String get setBSleepTimerPauseEndOfTrack => '曲の終了時に一時停止';

  @override
  String setBSleepTimerMinutesRemaining(int minutes) {
    return '残り $minutes分';
  }

  @override
  String get setBBatteryUnrestricted => '制限なし — バックグラウンド終了から保護されています';

  @override
  String get setBBatteryOptimized => '最適化中 — タップして Android によるバックグラウンド再生停止を防止';

  @override
  String get setBDeviceNameHelper => 'リスニングセッションで他の端末に表示されます';

  @override
  String get setBUnlimited => '無制限';

  @override
  String setBFormatBitrateServer(String format, int bitrate) {
    return '$format · $bitrate kbps（サーバー）';
  }

  @override
  String setBFormatLosslessServer(String format) {
    return '$format · ロスレス（サーバー）';
  }

  @override
  String setBDownloadFormatAppliesNew(String subtitle) {
    return '$subtitle。新しいダウンロードに適用されます。';
  }

  @override
  String setBStorageUsed(String size) {
    return '$size 使用中';
  }

  @override
  String get setBOfflineModeActiveSubtitle =>
      '有効 — ネットワーク更新を停止し、スクロブルはオフライン待機中';

  @override
  String get setBOfflineModeInactiveSubtitle =>
      'バックグラウンドのサーバー通信なしでローカルダウンロードとキャッシュを使用';

  @override
  String get setBWifiOnlyWaitingSubtitle => 'ダウンロードを再開するため Wi-Fi 接続を待機しています';

  @override
  String get setBWifiOnlyDefaultSubtitle => 'モバイルデータ通信中はオフラインダウンロードを保留します';

  @override
  String setBStorageUsedTracks(String size, int count) {
    return '$size 使用中 · $count曲';
  }

  @override
  String setBCouldNotChooseFolder(String error) {
    return 'フォルダを選択できませんでした: $error';
  }

  @override
  String get setBDefaultAppFolder => 'アプリのデフォルトフォルダ';

  @override
  String get setBOpening => '開いています…';

  @override
  String get setBChooseFolder => 'フォルダを選択…';

  @override
  String get setBDownloadsFolderCustomHint =>
      '新しいダウンロードはここに保存されます。既存のダウンロードは現在の場所に残ります。';

  @override
  String get setBDownloadsFolderDefaultHint =>
      '新しくダウンロードしたオフライン曲を保存するカスタムフォルダを選択します。';

  @override
  String get setBCoverArtCacheCleared => 'カバーアートキャッシュを削除しました。';

  @override
  String get setBAudioStreamCacheCleared => 'オーディオストリームキャッシュを削除しました。';

  @override
  String get setBMetadataLyricsCacheCleared => 'メタデータと歌詞のキャッシュを削除しました。';

  @override
  String get setBCalculating => '計算中…';

  @override
  String setBAudioCacheStats(String size, String tracks) {
    return '$size 使用中 · $tracks';
  }

  @override
  String setBMetadataCacheStats(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件 · $size',
      one: '1件 · $size',
    );
    return '$_temp0';
  }

  @override
  String get setBClearing => '削除中…';

  @override
  String get setBLyricsConformanceNoTrackSummary =>
      '再生中の曲がありません。曲を再生して歌詞準拠性をチェックしてください。';

  @override
  String get setBLyricsConformanceNoTrackSnack => '歌詞準拠性をチェックするには曲を再生してください。';

  @override
  String setBLyricsConformanceNotFound(String title) {
    return '「$title」の構造化歌詞が見つかりませんでした。';
  }

  @override
  String setBLyricsConformancePassSummary(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'PASS · 「$title」（$count件）',
      one: 'PASS · 「$title」（1件）',
    );
    return '$_temp0';
  }

  @override
  String setBLyricsConformanceIssuesSummary(
    int issues,
    int total,
    String title,
  ) {
    return '問題あり ($issues/$total) · 「$title」';
  }

  @override
  String get setBLyricsConformanceDialogTitle => '歌詞準拠性チェック';

  @override
  String get setBLyricsConformancePreferred => '優先';

  @override
  String setBLyricsConformanceRowPass(String meta) {
    return 'PASS · $meta';
  }

  @override
  String setBLyricsConformanceRowFail(String meta) {
    return 'FAIL · $meta';
  }

  @override
  String get setBLyricsConformanceNoChecks => '該当するエージェントまたは単語キューの検証項目はありません。';

  @override
  String setBLyricsConformanceCheckFailed(String error) {
    return 'チェックに失敗しました: $error';
  }

  @override
  String setBLyricsConformanceCheckFailedSnack(String error) {
    return '歌詞準拠性チェックに失敗しました: $error';
  }

  @override
  String setBExtNotSupported(String desc, String serverName) {
    return '$desc · $serverName 非対応';
  }

  @override
  String setBExtRequiresVersion(
    String desc,
    int minVersion,
    String serverName,
    String versions,
  ) {
    return '$desc · v$minVersion+ が必要（$serverName は v$versions）';
  }

  @override
  String setBExtSupported(String desc, String serverName) {
    return '$desc · $serverName 対応';
  }

  @override
  String setBExtSupportedVersion(
    String desc,
    String serverName,
    String versions,
  ) {
    return '$desc · $serverName 対応 (v$versions)';
  }

  @override
  String get setBExtFormPostDesc => '対応サーバーでは API 呼び出しをフォーム POST で送信';

  @override
  String get setBExtSongLyricsDesc => '曲 ID で同期歌詞を取得';

  @override
  String get setBExtSongLyricsV2Desc => '拡張された単語タイミングとエージェントロールを使用';

  @override
  String get setBExtSonicSimilarityDesc => '対応サーバーではミックスに音響類似性を使用';

  @override
  String get setBExtIndexBasedQueueDesc => '重複曲に対応したインデックスで再生キューを同期';

  @override
  String get setBExtPlaybackReportDesc => 'リアルタイムの再生状態をサーバーに報告';

  @override
  String get setBExtTranscodeOffsetDesc => '曲の途中からのハンドオフやサーバー側トランスコードシークを許可';

  @override
  String get setBCheckLyricsConformanceSubtitle => '再生中の曲の構造化歌詞とキューオフセットを検証';

  @override
  String setBCopiedUrlToClipboard(String url) {
    return '$url をクリップボードにコピーしました';
  }

  @override
  String setBDownloadingUpdatePercent(int percent) {
    return 'アップデートをダウンロード中（$percent%）…';
  }

  @override
  String get setBDownloadingUpdate => 'アップデートをダウンロード中…';

  @override
  String get setBCheckingForUpdates => 'アップデートを確認中…';

  @override
  String setBUpdateCurrentVersion(String version) {
    return '現在 v$version';
  }

  @override
  String setBUpdateAvailableVersion(String version) {
    return 'アップデート利用可能: v$version';
  }

  @override
  String get setBShizukuTimeout =>
      '権限ダイアログが表示されませんでした — Shizuku → 認可済みアプリ から Kikite を許可してください。';

  @override
  String get setBShizukuPreviouslyDenied =>
      'Shizuku の権限が以前拒否されました — Shizuku → 認可済みアプリ から Kikite を許可してください。';

  @override
  String get setBShizukuDenied =>
      '権限が拒否されました — Shizuku → 認可済みアプリ から Kikite を許可してください。';

  @override
  String get setBShizukuNotRunning => 'Shizuku が実行されていません。';

  @override
  String setBShizukuRequestErrorDetail(String error) {
    return '権限を要求できませんでした（$error）— Shizuku → 認可済みアプリ から Kikite を許可してください。';
  }

  @override
  String get setBShizukuRequestError =>
      '権限を要求できませんでした — Shizuku → 認可済みアプリ から Kikite を許可してください。';

  @override
  String get setBShizukuCouldNotOpen =>
      'Shizuku アプリを開けませんでした。アプリドロワーから手動で開いてください。';

  @override
  String get setBShizukuChecking => 'Shizuku の状態を確認中…';

  @override
  String get setBShizukuAuthorized => 'Shizuku 認可済み — アプリ内サイレント更新が利用可能';

  @override
  String get setBShizukuDetected => 'Shizuku を検出 — 認可するとアプリ内サイレント更新が使えます';

  @override
  String get setBShizukuStandardInstaller =>
      '標準 Android インストーラーを使用（Shizuku 未実行）';

  @override
  String get setBOpenShizuku => 'Shizuku を開く';

  @override
  String get setBRequesting => '要求中…';

  @override
  String get setBAuthorizeShizuku => 'Shizuku を認可';

  @override
  String setBThemeActiveSource(String subtitle, String source) {
    return '$subtitle · 適用中: $source';
  }

  @override
  String get setBAmbienceCoverBlur => 'カバーぼかし';

  @override
  String get wsBucketPortrait => '縦向き';

  @override
  String get wsBucketLandscape => '横向き';

  @override
  String get wsCategoryMedia => 'メディア';

  @override
  String get wsCategoryInfo => '情報';

  @override
  String get wsCategoryControls => 'コントロール';

  @override
  String get wsCategoryActions => 'アクション';

  @override
  String get wsCategoryPanels => 'パネル';

  @override
  String get wsModuleArtwork => 'アルバムアートワーク';

  @override
  String get wsModuleTransport => '再生中とトランスポート';

  @override
  String get wsModuleSyncedLyrics => '同期歌詞';

  @override
  String get wsModuleVisualizer => 'オーディオビジュアライザー';

  @override
  String get wsModuleEqualizer => '10 バンドイコライザー';

  @override
  String get wsModuleAudioSpecs => 'オーディオ仕様とコーデック';

  @override
  String get wsModuleSessions => 'リスニングセッションと出力';

  @override
  String get wsModuleLibrary => 'ライブラリと検索ブラウザ';

  @override
  String get wsModuleLayoutButton => 'レイアウトボタン';

  @override
  String get wsModuleTrackInfo => '曲情報';

  @override
  String get wsModuleSeekbar => 'シークバー';

  @override
  String get wsModulePlaybackButtons => '再生ボタン';

  @override
  String get wsModuleVolumeSlider => '音量スライダー';

  @override
  String get wsModuleActionBar => 'アクションバー';

  @override
  String get wsModuleActionButton => '単体ボタン';

  @override
  String get wsModuleUpNextStrip => '次に再生ストリップ';

  @override
  String get wsModuleSignalPath => 'オーディオ信号経路';

  @override
  String get wsModuleStarRating => '星評価';

  @override
  String get wsModuleQuickActions => 'クイックアクションチップ';

  @override
  String get wsModuleAlbumTracklist => 'アルバム曲一覧';

  @override
  String get wsModuleAmbientClock => 'アンビエント時計';

  @override
  String get wsModuleSpacer => 'スペーサー / 背景';

  @override
  String get wsActionDismiss => 'プレーヤーを閉じる';

  @override
  String get wsActionRepeat => 'リピート';

  @override
  String get wsActionSkipBack15 => '15秒戻る';

  @override
  String get wsActionSkipForward15 => '15秒進む';

  @override
  String get wsActionFavorite => 'お気に入り';

  @override
  String get wsActionMoreOptions => 'その他のオプション';

  @override
  String get wsActionDevices => 'デバイスとセッション';

  @override
  String get wsActionSpeed => '再生速度';

  @override
  String get wsActionSleepTimer => 'スリープタイマー';

  @override
  String get wsActionQuality => 'ストリーミング音質';

  @override
  String get wsActionAddToPlaylist => 'プレイリストに追加';

  @override
  String get wsActionSwitchLayout => 'レイアウトを切り替え';

  @override
  String get wsActionBackLayout => '前のレイアウトへ戻る';

  @override
  String get wsActionEditLayout => 'レイアウトを編集';

  @override
  String get wsPresetStudio => 'スタジオ';

  @override
  String get wsPresetStreamline => 'ストリームライン';

  @override
  String get wsPresetPocket => 'ポケット';

  @override
  String get wsPresetDeck => 'デッキ';

  @override
  String get wsPresetLyricsFocus => '歌詞フォーカス';

  @override
  String get wsPresetAudioEngineer => 'オーディオエンジニア';

  @override
  String get wsPresetMinimal => 'ミニマル';

  @override
  String get wsPresetCustom => 'カスタム';

  @override
  String get wsPresetImmersive => 'イマーシブ';

  @override
  String get wsPresetDockedSpecs => 'ドック + 仕様';

  @override
  String get wsSavedLayout => '保存済みレイアウト';

  @override
  String wsLayoutDescSavedNamed(String name) {
    return '保存済みカスタムプレーヤーレイアウト「$name」。';
  }

  @override
  String get wsLayoutDescSavedGeneric => '保存済みカスタムモジュラープレーヤーレイアウト。';

  @override
  String get wsLayoutDescImmersive => '中央の大きなアートワークとゆとりある没入型再生コントロール。';

  @override
  String get wsLayoutDescDockedSpecs =>
      'コンパクトなアートワークにインラインオーディオ仕様とドックコントロールを組み合わせたレイアウト。';

  @override
  String get wsLayoutDescStreamline =>
      '大きなカバーアート、クイック歌詞ボタン、ドックコントロールを備えた親しみやすいストリーミング風レイアウト。';

  @override
  String get wsLayoutDescPocket =>
      '大胆なカバーアート、鮮明なタイポグラフィ、クイックレイアウトボタンを備えたモバイル向けレイアウト。';

  @override
  String get wsLayoutDescDeck =>
      'ライブラリサイドバー、オーバーレイアートワーク、スペクトラムビジュアライザー、キューを備えたデスクトップ向けオーディオデッキ。';

  @override
  String get wsLayoutDescStudio => 'カバー、キュー、歌詞、仕様、ビジュアライザーを並べたマルチペインスタジオグリッド。';

  @override
  String get wsLayoutDescLyricsFocus => 'コンパクトな操作部とアートワークを添えた歌詞重視のモジュラーレイアウト。';

  @override
  String get wsLayoutDescAudioEngineer => 'ビジュアライザー、イコライザー、オーディオ仕様を前面中央に配置。';

  @override
  String get wsLayoutDescMinimal => '余分なパネルを省いたシンプルなアートワークと再生コントロール。';

  @override
  String get wsLayoutDescCustom => 'レイアウトエディタで作成したカスタムモジュラープレーヤーレイアウト。';

  @override
  String get wsStyleAmbientBlur => 'アンビエントぼかし';

  @override
  String get wsStyleCoverBlur => 'カバーぼかし';

  @override
  String get wsStyleAmbientGradient => 'アンビエントグラデーション';

  @override
  String get wsStyleCoverDominant => 'カバーメイン色';

  @override
  String get wsStyleCoverSecondary => 'カバーサブ色';

  @override
  String get wsStyleStaticColor => '固定色';

  @override
  String get wsStyleCoverTinted => 'カバー着色';

  @override
  String get wsStyleTransparent => '透過';

  @override
  String get wsStyleAutoContrast => '自動コントラスト';

  @override
  String get wsStyleStandard => '標準';

  @override
  String get wsStyleHidden => '非表示';

  @override
  String get wsStyleAlways => '常に表示';

  @override
  String get wsStyleCustomColor => 'カスタムカラー';

  @override
  String get wsStyleCoverAccent => 'カバーアクセント';

  @override
  String get wsHeaderNowPlaying => '再生中';

  @override
  String get wsHeaderPlayingFromAlbum => 'アルバムから再生中';

  @override
  String get wsRemoveFavorite => 'お気に入りから削除';

  @override
  String get wsFavoriteTrack => 'お気に入りに追加';

  @override
  String get wsMoreTrackOptions => '曲のその他のオプション';

  @override
  String wsCouldNotUpdateFavorite(String error) {
    return 'お気に入りを更新できませんでした: $error';
  }

  @override
  String get wsActionShortPrev => '前へ';

  @override
  String get wsActionShortRepeat1 => '1曲リピート';

  @override
  String get wsActionShortSkipBack15 => '-15秒';

  @override
  String get wsActionShortSkipForward15 => '+15秒';

  @override
  String get wsActionShortLike => 'お気に入り';

  @override
  String get wsActionShortMore => 'その他';

  @override
  String get wsActionShortUpNext => '次に再生';

  @override
  String get wsActionShortDevices => 'デバイス';

  @override
  String get wsActionShortSleep => 'スリープ';

  @override
  String get wsActionShortQuality => '音質';

  @override
  String get wsActionShortEq => 'EQ';

  @override
  String get wsActionShortPlaylist => 'プレイリスト';

  @override
  String get wsActionShortLayout => 'レイアウト';

  @override
  String get wsSpeedLockedBySession => '共有セッション中は再生速度が 1.0× に固定されます。';

  @override
  String wsBackSteps(int steps) {
    return '$stepsつ戻る';
  }

  @override
  String wsQueueWithCount(int count) {
    return 'キュー ($count)';
  }

  @override
  String get wsQuickChipLiked => 'お気に入り済み';

  @override
  String get wsSpeed => '速度';

  @override
  String get wsEndOfQueue => 'キューの末尾';

  @override
  String get wsUpNextUpper => '次に再生';

  @override
  String get wsSkipToNextTrack => '次の曲へスキップ';

  @override
  String get wsSignalSource => 'ソース';

  @override
  String get wsSignalEq10Band => '10 バンド EQ';

  @override
  String get wsSignalOutput => '出力';

  @override
  String get wsSignalPathLossless => '信号経路 · ロスレス';

  @override
  String get wsSignalPath => '信号経路';

  @override
  String wsCouldNotUpdateRating(String error) {
    return '評価を更新できませんでした: $error';
  }

  @override
  String get wsClearRating => '評価をクリア';

  @override
  String wsRateOfFive(int stars) {
    return '5段階中 $stars に評価';
  }

  @override
  String get wsNoAlbumPlaying => '再生中のアルバムはありません';

  @override
  String get wsAlbumTracksUpper => 'アルバムの曲';

  @override
  String get wsWeekdayMon => '月';

  @override
  String get wsWeekdayTue => '火';

  @override
  String get wsWeekdayWed => '水';

  @override
  String get wsWeekdayThu => '木';

  @override
  String get wsWeekdayFri => '金';

  @override
  String get wsWeekdaySat => '土';

  @override
  String get wsWeekdaySun => '日';

  @override
  String get wsMonthJan => '1月';

  @override
  String get wsMonthFeb => '2月';

  @override
  String get wsMonthMar => '3月';

  @override
  String get wsMonthApr => '4月';

  @override
  String get wsMonthMay => '5月';

  @override
  String get wsMonthJun => '6月';

  @override
  String get wsMonthJul => '7月';

  @override
  String get wsMonthAug => '8月';

  @override
  String get wsMonthSep => '9月';

  @override
  String get wsMonthOct => '10月';

  @override
  String get wsMonthNov => '11月';

  @override
  String get wsMonthDec => '12月';

  @override
  String get wsClockAm => '午前';

  @override
  String get wsClockPm => '午後';

  @override
  String wsClockDateFormat(String weekday, String month, int day) {
    return '$month$day日（$weekday）';
  }

  @override
  String get wsTileTab => 'タイル';

  @override
  String get wsCanvasTab => 'キャンバス';

  @override
  String get wsHidePanel => 'パネルを隠す';

  @override
  String get wsNoTileSelected => 'タイル未選択';

  @override
  String get wsNoTileSelectedHint =>
      'キャンバス上のタイルをタップして、サイズ・背景・モジュールオプションを調整できます。';

  @override
  String get wsAddModule => 'モジュールを追加';

  @override
  String get wsAddModuleTitle => 'モジュールを追加';

  @override
  String wsPasteTileNamed(String label) {
    return '$label を貼り付け';
  }

  @override
  String get wsPaletteMediaVisuals => 'メディアとビジュアル';

  @override
  String get wsPaletteTrackInfoSpecs => '曲情報と仕様';

  @override
  String get wsPalettePlaybackControls => '再生コントロール';

  @override
  String get wsPaletteActionsButtons => 'アクションとボタン';

  @override
  String wsModuleSizeSpec(
    int defaultCols,
    int defaultRows,
    int minCols,
    int minRows,
  ) {
    return '既定 $defaultCols×$defaultRows · 最小 $minCols×$minRows';
  }

  @override
  String wsTileCoordsSummary(int colSpan, int rowSpan, int col, int row) {
    return '$colSpan×$rowSpan（位置 $col, $row）';
  }

  @override
  String get wsPositionAndSize => '位置とサイズ';

  @override
  String get wsDimWidthShort => '幅';

  @override
  String get wsDimHeightShort => '高さ';

  @override
  String get wsDimColShort => '列';

  @override
  String get wsDimRowShort => '行';

  @override
  String get wsLayerAndFraming => 'レイヤーと枠';

  @override
  String get wsLayerLabel => 'レイヤー';

  @override
  String wsZIndexValue(int zIndex) {
    return 'z: $zIndex';
  }

  @override
  String get wsSendToBack => '最背面へ送る';

  @override
  String get wsBackward => '背面へ';

  @override
  String get wsBringToFront => '最前面へ移動';

  @override
  String get wsFullBleed => 'フルブリード（端まで表示）';

  @override
  String get wsFullBleedSubtitle => '外周のキャンバス余白とタイル間隔を無視します';

  @override
  String get wsTileOpacity => 'タイルの不透明度';

  @override
  String get wsCornerRadius => '角丸の半径';

  @override
  String wsPxValue(String value) {
    return '$value px';
  }

  @override
  String wsPxCompact(int value) {
    return '${value}px';
  }

  @override
  String get wsHexColorHint => '16進カラー (#RRGGBB)';

  @override
  String get wsShowBorder => '枠線を表示';

  @override
  String get wsColorsSection => 'カラー';

  @override
  String get wsColorForegroundText => '前景 / テキスト';

  @override
  String get wsColorAccent => 'アクセント';

  @override
  String get wsColorIcon => 'アイコン';

  @override
  String get wsColorBorder => '枠線';

  @override
  String get wsAutoHexHint => '自動 (#RRGGBB)';

  @override
  String get wsDisplaySection => '表示';

  @override
  String get wsNearEndOnly => '曲の終了間際のみ表示';

  @override
  String get wsNearEndOnlySubtitle => '再生中の曲がもうすぐ終わるときにフェードインします';

  @override
  String get wsShowInLast => '残り時間で表示';

  @override
  String wsSecondsShort(int seconds) {
    return '$seconds秒';
  }

  @override
  String get wsShowHeader => 'ヘッダーを表示';

  @override
  String get wsCompactControls => 'コンパクトコントロール';

  @override
  String get wsCompactRows => 'コンパクト行';

  @override
  String get wsRowLayout => '行レイアウト';

  @override
  String get wsRowLayoutExpanded => '標準';

  @override
  String get wsRowLayoutCompact => 'コンパクト';

  @override
  String get wsCollapsibleSidePanel => '折りたたみ可能なサイドパネル';

  @override
  String get wsCollapsibleSidePanelSubtitle =>
      'プレーヤーヘッダーからこのパネルを非表示にし、残りのタイルを中央寄せできるようにします';

  @override
  String get wsArtworkSection => 'アートワーク';

  @override
  String get wsArtworkCoverTitle => 'カバー + タイトル';

  @override
  String get wsArtworkTitleOverlay => 'タイトル重ね合わせ';

  @override
  String get wsArtworkCoverOnly => 'カバーのみ';

  @override
  String get wsArtworkTitleOnly => 'タイトルのみ';

  @override
  String get wsArtworkFit => 'アートワークの合わせ方';

  @override
  String get wsArtworkFitContain => '全体を表示';

  @override
  String get wsArtworkFitFill => 'タイルに合わせる';

  @override
  String get wsArtworkShape => 'アートワークの形状';

  @override
  String get wsShapeRounded => '角丸';

  @override
  String get wsShapeSquare => '四角';

  @override
  String get wsShapeCircle => '円形';

  @override
  String get wsShapeVinyl => 'レコード盤';

  @override
  String get wsEdgeFadeTitle => 'エッジフェード';

  @override
  String get wsEdgeFadeBottom => '下端';

  @override
  String get wsEdgeFadeRadial => '放射状';

  @override
  String get wsElevatedShadow => '立体シャドウ';

  @override
  String get wsElevatedShadowSubtitle => 'カバーアートの背面に柔らかい影を表示します';

  @override
  String get wsAlignment => '配置';

  @override
  String get wsAlignLeft => '左寄せ';

  @override
  String get wsAlignCenter => '中央';

  @override
  String get wsAlignRight => '右寄せ';

  @override
  String get wsTextScale => '文字スケール';

  @override
  String get wsShowArtist => 'アーティストを表示';

  @override
  String get wsShowAlbum => 'アルバムを表示';

  @override
  String get wsCombineArtistAlbum => 'アーティストとアルバムを統合';

  @override
  String get wsCombineArtistAlbumSubtitle => '中黒で区切って1行に表示します';

  @override
  String get wsAccentArtistName => 'アーティスト名にアクセント色を使用';

  @override
  String get wsShowTrailingActions => '末尾アクションを表示';

  @override
  String get wsShowTrailingActionsSubtitle => 'タイトルの横にお気に入りとメニューボタンを表示';

  @override
  String get wsHeaderSubtitle => 'ヘッダーサブタイトル';

  @override
  String get wsFromAlbum => 'アルバム名から';

  @override
  String get wsCustomSubtitleHint => 'カスタムサブタイトル（任意）';

  @override
  String get wsCustomSubtitleExample => '例: 再生中';

  @override
  String get wsStyleLabel => 'スタイル';

  @override
  String get wsSeekbarSlider => 'スライダー';

  @override
  String get wsSeekbarThickPill => '太いピル';

  @override
  String get wsSeekbarWaveform => '波形';

  @override
  String get wsSeekbarMinimalLine => 'ミニマルライン';

  @override
  String get wsTimestampPosition => 'タイムスタンプ位置';

  @override
  String get wsPosBelow => '下';

  @override
  String get wsPosInline => 'インライン';

  @override
  String get wsPosAbove => '上';

  @override
  String get wsShowRemainingTime => '残り時間を表示';

  @override
  String get wsShowRemainingTimeSubtitle => '総再生時間の代わりにカウントダウン (-mm:ss) を表示します';

  @override
  String get wsButtonSet => 'ボタンセット';

  @override
  String get wsButtonSetPlayOnly => '再生のみ';

  @override
  String get wsButtonSetTransport3 => '前へ / 再生 / 次へ';

  @override
  String get wsButtonSetFull5 => 'フル 5ボタン';

  @override
  String get wsButtonSetSkip15 => '15秒スキップ';

  @override
  String get wsPlayButtonStyle => '再生ボタンスタイル';

  @override
  String get wsBtnStyleFilledCircle => '塗りつぶし円';

  @override
  String get wsBtnStyleWhiteCircle => '白円';

  @override
  String get wsBtnStyleSquircle => '角丸四角';

  @override
  String get wsBtnStylePlainIcon => 'アイコンのみ';

  @override
  String get wsBtnStyleOutlined => '枠線';

  @override
  String get wsSpacing => '間隔';

  @override
  String get wsSpacingSpread => '均等配置';

  @override
  String get wsSpacingClustered => '中央寄せ';

  @override
  String get wsButtonScale => 'ボタンスケール';

  @override
  String get wsOrientation => '向き';

  @override
  String get wsHorizontal => '水平';

  @override
  String get wsVertical => '垂直';

  @override
  String get wsShowVolumeIcons => '音量アイコンを表示';

  @override
  String get wsTransportOverrides => 'トランスポート個別設定';

  @override
  String get wsShowSeekbar => 'シークバーを表示';

  @override
  String get wsShowVolume => '音量を表示';

  @override
  String get wsShowShuffleRepeat => 'シャッフル / リピートを表示';

  @override
  String get wsActionBarIcons => 'アイコン';

  @override
  String get wsActionBarIconLabel => 'アイコン + ラベル';

  @override
  String get wsActionBarPills => 'ピル';

  @override
  String get wsActionBarSegmented => 'セグメント';

  @override
  String get wsDirection => '方向';

  @override
  String get wsPrimaryLayout => 'メイン';

  @override
  String get wsSelectLayout => 'レイアウトを選択';

  @override
  String get wsActionItems => 'アクション項目';

  @override
  String get wsConfigureAction => 'アクションを設定';

  @override
  String get wsMoveUp => '上へ移動';

  @override
  String get wsMoveDown => '下へ移動';

  @override
  String get wsRemoveAction => 'アクションを削除';

  @override
  String get wsTargetLayout => '遷移先レイアウト';

  @override
  String get wsGoBackPreviousLayout => '戻る（前のレイアウト）';

  @override
  String get wsSubBadge => 'SUB';

  @override
  String get wsBackStepsLabel => '戻る段数';

  @override
  String get wsBackStepsTitle => '戻る段数';

  @override
  String get wsLabelOptional => 'ラベル（任意）';

  @override
  String get wsItemColor => '項目の色';

  @override
  String get wsClosePicker => 'ピッカーを閉じる';

  @override
  String get wsAddAction => 'アクションを追加';

  @override
  String get wsActionLabel => 'アクション';

  @override
  String get wsButtonStyleLabel => 'ボタンスタイル';

  @override
  String get wsButtonStyleTitle => 'ボタンスタイル';

  @override
  String get wsBtnStyleIconOnly => 'アイコンのみ';

  @override
  String get wsBtnStylePill => 'ピル';

  @override
  String get wsBtnStyleTextTab => 'テキストタブ';

  @override
  String get wsBtnStyleFab => 'FAB';

  @override
  String get wsCustomIcon => 'カスタムアイコン';

  @override
  String get wsButtonLabelOptional => 'ボタンラベル（任意）';

  @override
  String get wsAudioSpecsSection => 'オーディオ仕様';

  @override
  String get wsDisplayStyle => '表示スタイル';

  @override
  String get wsSpecsInlineLine => 'インライン1行';

  @override
  String get wsSpecsBadgePill => 'バッジピル';

  @override
  String get wsSpecsTable => 'テーブル';

  @override
  String get wsSpacerEmpty => '空白';

  @override
  String get wsSpacerHorizontalDivider => '水平区切り線';

  @override
  String get wsSpacerVerticalDivider => '垂直区切り線';

  @override
  String get wsSpacerGlassCard => 'ガラスカード';

  @override
  String get wsClock24Hour => '24時間表記';

  @override
  String get wsClockShowDate => '日付を表示';

  @override
  String get wsLyricsScrolling => 'スクロール';

  @override
  String get wsLyricsSpotlight => 'スポットライト';

  @override
  String get wsLyricsCaption => '字幕';

  @override
  String get wsTextSize => '文字サイズ';

  @override
  String get wsKaraokeWordHighlight => 'カラオケ単語ハイライト';

  @override
  String get wsKaraokeWordHighlightSubtitle => '再生に合わせて現在の単語を滑らかに強調します';

  @override
  String get wsEdgeFadeLabel => '上下フェード';

  @override
  String get wsEdgeFadeSubtitle => '上下端の歌詞行を柔らかくフェードさせます';

  @override
  String get wsLyricsOnlyMode => '歌詞のみモード';

  @override
  String get wsHideProviderToolbar => 'プロバイダーツールバーを隠す';

  @override
  String get wsHideBgInFullscreen => 'フルスクリーン時に背景を隠す';

  @override
  String get wsHideBgInFullscreenSubtitle => 'フルスクリーン時にプレーヤー背景の上へ直接歌詞を重ねます';

  @override
  String get wsLyricsTabBackground => '歌詞タブの背景';

  @override
  String get wsLyricsBgInherit => '継承';

  @override
  String get wsLyricsBgFrostedBlur => 'すりガラスぼかし';

  @override
  String get wsLyricsBgPanel => 'パネル';

  @override
  String get wsLyricsTabHexHint => '歌詞タブの16進カラー (#RRGGBB)';

  @override
  String get wsOnTap => 'タップ時';

  @override
  String get wsSeekLine => '該当行へシーク';

  @override
  String get wsOpenFullLyrics => 'フル歌詞を開く';

  @override
  String get wsFullLyricsLayoutTarget => 'フル歌詞の遷移先レイアウト';

  @override
  String get wsAutoDefaultLyrics => '自動（既定 _Lyrics）';

  @override
  String get wsAutoHideNoLyrics => '歌詞がない場合は自動非表示';

  @override
  String get wsFullscreen => 'フルスクリーン';

  @override
  String get wsVisualizerSection => 'ビジュアライザー';

  @override
  String get wsVisBars => 'バー';

  @override
  String get wsVisArea => 'エリア';

  @override
  String get wsVisLed => 'LED';

  @override
  String get wsVisMirrored => 'ミラー';

  @override
  String get wsVisLine => 'ライン';

  @override
  String get wsVisRadial => '放射状';

  @override
  String get wsColorMode => 'カラーモード';

  @override
  String get wsColorModeAmbience => 'アンビエンス';

  @override
  String get wsColorModeSpectrum => 'スペクトラム';

  @override
  String get wsColorModeHeat => 'ヒート';

  @override
  String get wsVisBands => 'バンド数';

  @override
  String get wsVisSensitivity => '感度';

  @override
  String get wsVisSmoothing => 'スムージング';

  @override
  String get wsVisBarGap => 'バー間隔';

  @override
  String get wsVisPeakHold => 'ピークホールド';

  @override
  String get wsVisReflection => '反射';

  @override
  String get wsButtonAction => 'ボタンアクション';

  @override
  String get wsGoBack => '戻る';

  @override
  String wsOnlyMatchingAspectHint(String aspect) {
    return '$aspect に一致するレイアウトのみリンクできます。';
  }

  @override
  String get wsButtonIcon => 'ボタンアイコン';

  @override
  String get wsStackGroup => 'スタックグループ';

  @override
  String get wsStackGroupSubtitle => 'ライブ表示時にタイルをレスポンシブな縦横フレックススタックへまとめます';

  @override
  String get wsGroupA => 'グループ A';

  @override
  String get wsGroupB => 'グループ B';

  @override
  String get wsGroupC => 'グループ C';

  @override
  String get wsStackGap => 'スタック間隔';

  @override
  String get wsExpandWhenSidePanelHides => 'サイドパネル非表示時に拡大';

  @override
  String get wsExpandWhenSidePanelHidesSubtitle =>
      '折りたたみサイドパネルが非表示のときにキャンバス全体へ広げます';

  @override
  String get wsVisibilitySection => '表示設定';

  @override
  String get wsAutoHideInactivity => '無操作時に自動で隠す';

  @override
  String get wsHideAfter => '非表示までの時間';

  @override
  String get wsCopyTileTooltip => 'タイルをコピー (Ctrl+C)';

  @override
  String get wsCutTileTooltip => 'タイルを切り取り (Ctrl+X)';

  @override
  String get wsCut => '切り取り';

  @override
  String wsPasteTileWithShortcut(String label) {
    return '「$label」を貼り付け (Ctrl+V)';
  }

  @override
  String get wsPasteTileTooltip => 'タイルを貼り付け (Ctrl+V)';

  @override
  String get wsPaste => '貼り付け';

  @override
  String wsPasteStyleFromTooltip(String label) {
    return '「$label」のスタイルを貼り付け (Ctrl+Shift+V)';
  }

  @override
  String get wsPasteStyleEmptyTooltip =>
      'スタイルを貼り付けるには先にタイルをコピーしてください (Ctrl+Shift+V)';

  @override
  String wsPasteStyleNamed(String label) {
    return 'スタイルを貼り付け ($label)';
  }

  @override
  String get wsPasteStyle => 'スタイルを貼り付け';

  @override
  String get wsDuplicate => '複製';

  @override
  String get wsTileRemoved => 'タイルを削除しました';

  @override
  String get wsCanvasAndTheme => 'キャンバスとテーマ';

  @override
  String get wsBackgroundSection => '背景';

  @override
  String get wsBlurStrength => 'ぼかしの強さ';

  @override
  String get wsScrimIntensity => 'スクリム / 濃さ';

  @override
  String get wsCanvasAndGrid => 'キャンバスとグリッド';

  @override
  String wsBucketDefaultGrid(String bucket, String aspect, String grid) {
    return '$bucketの既定: $aspect（$grid グリッド）';
  }

  @override
  String get wsAllowOverlappingTiles => 'タイルの重なりを許可';

  @override
  String get wsAllowOverlappingTilesSubtitle => 'Z オーダーとフルブリードを使ってタイルを自由に重ねます';

  @override
  String get wsSnapGridDensity => 'スナップグリッド密度';

  @override
  String get wsCanvasPadding => 'キャンバス余白';

  @override
  String get wsTileGap => 'タイル間隔';

  @override
  String get wsSurfacesAndPanels => 'サーフェスとパネル';

  @override
  String get wsAccentAndButtons => 'アクセントとボタン';

  @override
  String get wsTextAndIcons => 'テキストとアイコン';

  @override
  String get wsPlayerChrome => 'プレーヤー外枠';

  @override
  String get wsHeaderStyle => 'ヘッダースタイル';

  @override
  String get wsBottomQueueBar => '下部キューバー';

  @override
  String get wsPulloutDrawerStyling => '引き出しドロワーとバーのスタイル';

  @override
  String get wsDrawerBackground => 'ドロワー背景';

  @override
  String get wsDrawerTextColor => 'ドロワー文字色';

  @override
  String get wsDrawerAccentColor => 'ドロワーアクセント色';

  @override
  String get wsDrawerOpacity => 'ドロワー不透明度';

  @override
  String get wsDrawerCornerRadius => 'ドロワー角丸半径';

  @override
  String get wsTriShow => '表示';

  @override
  String get wsTriHide => '非表示';

  @override
  String get wsNoRoomToAddModule => 'このグリッドにはモジュールを追加する空きスペースがありません。';

  @override
  String get wsNoRoomToDuplicateTile => 'このグリッドにはタイルを複製する空きスペースがありません。';

  @override
  String wsCopiedTile(String label) {
    return '「$label」をコピーしました';
  }

  @override
  String wsCutTile(String label) {
    return '「$label」を切り取りました';
  }

  @override
  String get wsNoRoomToPasteTile => 'このグリッドにはタイルを貼り付ける空きスペースがありません。';

  @override
  String wsPastedTile(String label) {
    return '「$label」を貼り付けました';
  }

  @override
  String wsPastedStyleOnto(String label) {
    return '「$label」にスタイルを貼り付けました';
  }

  @override
  String get wsShortcutsTitle => 'レイアウトエディタのショートカット';

  @override
  String get wsShortcutsClipboardEditing => 'クリップボードと編集';

  @override
  String get wsShortcutCopyTile => '選択中のタイルをコピー';

  @override
  String get wsShortcutCutTile => '選択中のタイルを切り取り';

  @override
  String get wsShortcutPasteTile => 'タイルを貼り付け（レイアウト間対応）';

  @override
  String get wsShortcutPasteStyle => '選択中のタイルにスタイルを貼り付け';

  @override
  String get wsShortcutDuplicateTile => '選択中のタイルを複製';

  @override
  String get wsShortcutDeleteTile => '選択中のタイルを削除';

  @override
  String get wsShortcutsPositionSizeLayers => '位置・サイズ・レイヤー';

  @override
  String get wsShortcutNudgeTile => '選択中のタイルを微移動';

  @override
  String get wsShortcutResizeTile => '選択中のタイルをリサイズ';

  @override
  String get wsShortcutLayerStep => '前面へ移動 / 背面へ移動';

  @override
  String get wsShortcutLayerExtreme => '最前面へ移動 / 最背面へ移動';

  @override
  String get wsShortcutCycleTile => '選択タイルを切り替え';

  @override
  String get wsShortcutsEditorHistory => 'エディタと履歴';

  @override
  String get wsShortcutRedo => 'やり直し';

  @override
  String get wsShortcutSaveLayout => 'レイアウトを保存';

  @override
  String get wsShortcutTogglePreview => 'ライブプレビューを切り替え';

  @override
  String get wsShortcutExitPreview => 'プレビュー終了 / タイル選択解除';

  @override
  String get wsShortcutKeyArrowKeys => '矢印キー';

  @override
  String get wsShortcutKeyShiftArrows => 'Shift + 矢印キー';

  @override
  String get wsShortcutKeyDeleteBackspace => 'Delete / Backspace';

  @override
  String wsSavedName(String name) {
    return '「$name」を保存しました';
  }

  @override
  String get wsMyLayout => 'マイレイアウト';

  @override
  String wsNameCopy(String name) {
    return '$name のコピー';
  }

  @override
  String get wsUnsavedChangesTitle => '未保存の変更';

  @override
  String wsUnsavedChangesBody(String name) {
    return '閉じる前に「$name」への変更を保存しますか？';
  }

  @override
  String get wsDiscard => '破棄';

  @override
  String get wsExitPreview => 'プレビューを終了';

  @override
  String get wsEmptyPlayerLayout => '空のプレーヤーレイアウト';

  @override
  String get wsAddModules => 'モジュールを追加';

  @override
  String get wsInspect => 'インスペクト';

  @override
  String get wsSwitchEditedLayout => '編集中のレイアウトを切り替え';

  @override
  String get wsUndoTooltip => '元に戻す (Ctrl+Z)';

  @override
  String get wsRedoTooltip => 'やり直し (Ctrl+Shift+Z)';

  @override
  String get wsPreview => 'プレビュー';

  @override
  String get wsLivePreview => 'ライブプレビュー';

  @override
  String get wsMoreOptionsLower => 'その他のオプション';

  @override
  String get wsSaveAsEllipsis => '名前を付けて保存…';

  @override
  String get wsExportImport => 'エクスポート / インポート';

  @override
  String get wsShowInspectorPanel => 'インスペクターパネルを表示';

  @override
  String get wsSwitchScreenBucket => '画面サイズ区分を切り替え';

  @override
  String wsPasteTileQuoted(String label) {
    return '「$label」を貼り付け';
  }

  @override
  String get wsInspectTile => 'タイルをインスペクト';

  @override
  String get wsSpectrumUpper => 'スペクトラム';

  @override
  String get wsIdleUpper => '待機中';

  @override
  String get wsStandbyUpper => 'スタンバイ';

  @override
  String get wsEq10BandUpper => '10 バンド EQ';

  @override
  String wsRgPill(String mode) {
    return 'RG: $mode';
  }

  @override
  String get wsSpecCodecFormat => 'コーデック / 形式';

  @override
  String get wsSpecSourceBitrate => 'ソースビットレート';

  @override
  String get wsSpecStreamOutput => 'ストリーム出力';

  @override
  String get wsSpecQualityPreset => '音質プリセット';

  @override
  String get wsSpecRgPreAmp => 'RG プリアンプ';

  @override
  String get wsAudioSpecsUpper => 'オーディオ仕様';

  @override
  String wsCastingToDevice(String device) {
    return '$device にキャスト中';
  }

  @override
  String get wsChromecast => 'Chromecast';

  @override
  String wsControllingDevice(String device) {
    return '$device を操作中';
  }

  @override
  String get wsDeviceFallback => 'デバイス';

  @override
  String wsSessionActiveDevices(int count) {
    return 'セッション有効（$count台）';
  }

  @override
  String get wsLocalOutputSolo => 'ローカル出力 · ソロ再生';

  @override
  String get wsOutputs => '出力';

  @override
  String get wsSessionsOutputsUpper => 'セッションと出力';

  @override
  String wsJoinCodeLabel(String code) {
    return '参加コード: $code';
  }

  @override
  String get wsManageSessions => 'セッションを管理';

  @override
  String get wsSearchLibraryHint => 'ライブラリを検索…';

  @override
  String get wsTracksTab => '曲';

  @override
  String get wsLibraryUnavailable => 'ライブラリを利用できません';

  @override
  String get wsNoAlbums => 'アルバムがありません';

  @override
  String get wsOpenAlbum => 'アルバムを開く';

  @override
  String get wsNoArtists => 'アーティストがいません';

  @override
  String get wsNoStarredTracks => 'お気に入りの曲はありません';

  @override
  String get wsNoMatchingTracks => '一致する曲がありません';

  @override
  String get wsSaveLayoutPresetTitle => 'レイアウトプリセットを保存';

  @override
  String get wsSaveLayoutPresetDesc =>
      'すべての画面サイズ向けに現在のレイアウトを保存し、いつでも切り替えたりエクスポートできるようにします。';

  @override
  String get wsPresetNameLabel => 'プリセット名';

  @override
  String get wsPresetNameHint => '例: デスク歌詞、コンパクトスタジオ';

  @override
  String get wsEnterPresetName => 'プリセット名を入力してください。';

  @override
  String get wsCustomLayout => 'カスタムレイアウト';

  @override
  String get wsInvalidLayoutCode =>
      '無効なレイアウトコードです — 有効な Base64 または JSON レイアウトを貼り付けてください。';

  @override
  String get wsExportImportLayoutTitle => 'レイアウトのエクスポート / インポート';

  @override
  String get wsExportTab => 'エクスポート';

  @override
  String wsSubLayoutCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count サブレイアウト',
      one: '+1 サブレイアウト',
    );
    return '$_temp0';
  }

  @override
  String get wsPasteLayoutCodePrompt =>
      'Kikite の Base64 または JSON レイアウトコードを下に貼り付けてください。';

  @override
  String get wsClipboardEmpty => 'クリップボードが空です。';

  @override
  String wsBundledSubLayoutCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count 同梱サブレイアウト',
      one: '+1 同梱サブレイアウト',
    );
    return '$_temp0';
  }

  @override
  String get wsLayoutBase64Copied => 'レイアウトの Base64 をクリップボードにコピーしました';

  @override
  String get wsCopyBase64 => 'Base64 をコピー';

  @override
  String wsImportedName(String name) {
    return '「$name」をインポートしました';
  }

  @override
  String get wsFailedToImportLayout => 'レイアウトのインポートに失敗しました。コードを確認して再試行してください。';

  @override
  String get wsConfirmImport => 'インポートを確定';

  @override
  String get wsEnterLayoutName => 'レイアウト名を入力してください。';

  @override
  String get wsSaveLayoutAsTitle => 'レイアウトに名前を付けて保存';

  @override
  String get wsSaveLayoutAsDesc => '元のレイアウトを変更せずに、この下書きから新しい保存済みレイアウトを作成します。';

  @override
  String get wsSubLayoutHintExample => '例: _歌詞ドロワー';

  @override
  String get wsLayoutHintExample => '例: デスクスタジオ';

  @override
  String get wsSubLayoutToggle => 'サブレイアウト (_)';

  @override
  String get wsSubLayoutToggleSubtitle =>
      '名前の先頭に「_」を付けてレイアウトボタン用の補助レイアウトとしてまとめます';

  @override
  String get wsSaveAsButton => '名前を付けて保存';

  @override
  String get finMixForYou => 'あなたにおすすめ';

  @override
  String get finMixFresh => 'フレッシュ';

  @override
  String get finMixRewind => 'リワインド';

  @override
  String get finMixDeepCuts => '隠れた名曲';

  @override
  String get finMixChillFocus => 'チル / 集中';

  @override
  String get finMixPlaysFavorites => '再生履歴とお気に入り';

  @override
  String get finMixColdStart => 'おまかせミックス';

  @override
  String get finMixNewlyAddedPicks => '最近追加されたピックアップ';

  @override
  String get finMixMoodGenreBlend => 'ムード＆ジャンルブレンド';

  @override
  String get finThemeDark => 'ダーク';

  @override
  String get finThemeLight => 'ライト';

  @override
  String get finThemeAmoled => 'AMOLED';

  @override
  String get finThemeMidnight => 'ミッドナイト';

  @override
  String get finThemeNordic => 'ノルディック';

  @override
  String get finThemeEspresso => 'エスプレッソ';

  @override
  String get finThemeSakura => 'サクラ';

  @override
  String get finThemeForest => 'フォレスト';

  @override
  String get finThemeMaterialYou => 'Material You';

  @override
  String get finThemeMaterialYouAmoled => 'Material You AMOLED';

  @override
  String get finThemeMaterialYouSubtitle =>
      'システムの Material You / matugen / OS アクセントカラーに自動追従します';

  @override
  String get finThemeMaterialYouAmoledSubtitle =>
      '完全な黒の AMOLED サーフェスとライブ Material You / matugen / OS アクセントカラー';

  @override
  String get finAccentTeal => 'ティール';

  @override
  String get finAccentGreen => 'グリーン';

  @override
  String get finAccentBlue => 'ブルー';

  @override
  String get finAccentPurple => 'パープル';

  @override
  String get finAccentOrange => 'オレンジ';

  @override
  String get finAccentPink => 'ピンク';

  @override
  String finPlaybackCouldNotPlayNamed(String name, String error) {
    return '「$name」を再生できませんでした: $error';
  }

  @override
  String finPlaybackCouldNotPlayAlbum(String error) {
    return 'アルバムを再生できませんでした: $error';
  }

  @override
  String finPlaybackCouldNotPlayPlaylist(String error) {
    return 'プレイリストを再生できませんでした: $error';
  }

  @override
  String get coreAShortcutSeekBack5s => '5秒戻る';

  @override
  String get coreAShortcutSeekForward5s => '5秒進む';

  @override
  String get coreAShortcutSeekBack10s => '10秒戻る';

  @override
  String get coreAShortcutSeekForward10s => '10秒進む';

  @override
  String get coreAShortcutVolumeUp => '音量 +5%';

  @override
  String get coreAShortcutVolumeDown => '音量 -5%';

  @override
  String get coreAShortcutToggleQueuePanel => 'キューパネルを切り替え';

  @override
  String get coreAShortcutToggleExpandedPlayer => '拡大 / フルスクリーンプレーヤーを切り替え';

  @override
  String get coreAShortcutCommandCenter => 'コマンドセンター / 検索';

  @override
  String get coreAShortcutStepBackPlayerView => 'プレーヤー表示を戻る';

  @override
  String get coreAUpdateDownloadAndRestart => 'ダウンロードして再起動';

  @override
  String get coreAUpdateDownloadAndInstall => 'ダウンロードしてインストール';

  @override
  String get coreAUpdateDownloadAndOpenDmg => 'DMG をダウンロードして開く';

  @override
  String get coreAUpdateViewRelease => 'リリースを表示';

  @override
  String get coreAUpdateReload => '再読み込み';

  @override
  String get coreATrayNotPlaying => '再生停止中';

  @override
  String get coreATrayAddToFavorites => 'お気に入りに追加';

  @override
  String get coreATrayRemoveFromFavorites => 'お気に入りから削除';

  @override
  String get coreATrayShowKikite => 'Kikite を表示';

  @override
  String get coreATrayHideKikite => 'Kikite を非表示';

  @override
  String get coreATrayQuit => '終了';

  @override
  String get coreATrayTooltipDefault => 'Kikite 音楽プレーヤー';

  @override
  String get coreBSessionLinuxDesktop => 'Linux デスクトップ';

  @override
  String get coreBSessionWeb => 'Web';

  @override
  String get coreBSessionErrUnsupportedOrOffline =>
      'サーバーがセッションに対応していないか、オフラインです。';

  @override
  String get coreBSessionErrCodeRequired => '6文字のセッションコードを入力してください。';

  @override
  String get coreBSessionErrDeviceOffline => '端末がオフラインです。';

  @override
  String get coreBSessionErrInvalidServerUrl => '有効なサーバー URL を入力してください。';

  @override
  String get coreBSessionErrInvalidGuestToken =>
      'サーバーから有効なゲストセッショントークンが返されませんでした。';

  @override
  String get coreBSessionErrNotFound => 'セッションが見つかりません。';

  @override
  String get coreBSessionErrNoControlPermission => 'このセッションを操作する権限がありません。';

  @override
  String get coreBSessionErrPrivateOrUnavailable => 'このセッションは非公開または参加できません。';

  @override
  String get coreBEqPresetFlat => 'フラット';

  @override
  String get coreBEqPresetBassBoost => '低音ブースト';

  @override
  String get coreBEqPresetVocal => 'ボーカル';

  @override
  String get coreBEqPresetElectronic => 'エレクトロニック';

  @override
  String get coreBEqPresetRock => 'ロック';

  @override
  String get coreBEqPresetAcoustic => 'アコースティック';

  @override
  String get coreBEqPresetLateNight => 'レイトナイト';

  @override
  String get coreBSmartRuleAllTracks => 'すべての曲';

  @override
  String get coreBSmartRuleAnd => 'AND';

  @override
  String get coreBSmartRuleOr => 'OR';

  @override
  String get coreBSmartFieldPlays => '再生回数';

  @override
  String get coreBSmartFieldNeverPlayed => '未再生';

  @override
  String get coreBSmartFieldAddedWithinDays => '追加日（日数以内）';

  @override
  String get coreBSmartFieldPlayedWithinDays => '最終再生（日数以内）';

  @override
  String get coreBSmartFieldSampleRate => 'サンプルレート';

  @override
  String get coreBSmartFieldBitDepth => 'ビット深度';

  @override
  String get coreBSmartFieldHasLyrics => '歌詞あり';

  @override
  String get coreBSmartFieldExplicit => '露骨な表現';

  @override
  String get coreBSmartFieldInPlaylist => 'プレイリストに含まれる';

  @override
  String get coreBSmartFieldNotInPlaylist => 'プレイリストに含まれない';

  @override
  String get coreBSmartFieldLibrary => 'ライブラリ';

  @override
  String get coreBSmartOpNotContains => '含まない';

  @override
  String get coreBMbOAuthReceivedTitle => 'MusicBrainz ログインを受け取りました';

  @override
  String get coreBMbOAuthFailedTitle => 'MusicBrainz ログインを完了できませんでした';

  @override
  String get coreBMbOAuthReceivedDetail => 'このブラウザタブを閉じて Kikite に戻ることができます。';

  @override
  String get coreBMbOAuthFailedDetail => 'Kikite に戻って、もう一度ログインしてください。';

  @override
  String get coreBMbOAuthMissingStateOrCode => 'OAuth の state または認可コードがありません。';

  @override
  String get coreBMbOAuthErrConfigureClientId =>
      '先に MetaBrainz OAuth Client ID を設定してください。';

  @override
  String get coreBMbOAuthErrNoClientId =>
      'MetaBrainz OAuth Client ID が設定されていません。metabrainz.org で Installed アプリケーションを登録し、その Client ID を入力してください。';

  @override
  String get coreBMbOAuthErrLoopbackListener =>
      'MusicBrainz ログインのリダイレクトを受け取るローカルループバックリスナーを起動できませんでした。';

  @override
  String get coreBMbOAuthErrOpenBrowser =>
      'ブラウザで MusicBrainz ログインページを開けませんでした。';

  @override
  String get coreBMbOAuthErrStateMismatch =>
      'MusicBrainz ログインの状態検証に失敗しました。もう一度お試しください。';

  @override
  String coreBMbOAuthErrRejected(String reason) {
    return 'MusicBrainz ログインが拒否されました: $reason';
  }

  @override
  String get coreBMbOAuthErrNoCode => 'MusicBrainz から認可コードが返されませんでした。';

  @override
  String get coreBMbOAuthErrTimedOut =>
      'ブラウザでの承認待ち中に MusicBrainz ログインがタイムアウトしました。';

  @override
  String get coreBMbOAuthErrCancelled => 'MusicBrainz ログインがキャンセルされました。';

  @override
  String get coreBMbOAuthErrTokenExchangeFailed => 'トークンの交換に失敗しました';

  @override
  String get coreBMbOAuthErrUnexpectedTokenResp =>
      'MetaBrainz トークンエンドポイントから予期しない応答が返されました。';

  @override
  String get coreBMbOAuthErrMissingTokens =>
      'MetaBrainz のトークン応答にアクセストークンまたはリフレッシュトークンが含まれていません。';

  @override
  String get coreBMbOAuthErrMissingAccessToken => 'MusicBrainz アクセストークンがありません。';

  @override
  String get coreBMbOAuthErrFetchProfileFailed =>
      'MusicBrainz アカウントプロフィールの取得に失敗しました';

  @override
  String get coreBMbOAuthErrUnexpectedUserinfoResp =>
      'MetaBrainz ユーザー情報エンドポイントから予期しない応答が返されました。';

  @override
  String get coreBMbOAuthErrMissingUsername =>
      'MetaBrainz のユーザー情報応答にユーザー名が含まれていませんでした。';

  @override
  String get coreBMbOAuthErrRevokeFailed => 'MusicBrainz トークンを取り消せませんでした';

  @override
  String coreBMbOAuthErrHttpStatus(String message, int statusCode) {
    return '$message (HTTP $statusCode)';
  }

  @override
  String get coreCAutoForYou => 'あなたにおすすめ';

  @override
  String get coreCAutoQuickPicks => 'クイックピック';

  @override
  String get coreCAutoStarredTracks => 'お気に入りの曲';

  @override
  String get coreCAutoYourFavoriteSongs => 'お気に入り登録した曲';

  @override
  String get coreCAutoShuffleAll => 'すべてシャッフル';

  @override
  String get coreCAutoShuffleDownloads => 'ダウンロードをシャッフル';

  @override
  String get coreCAutoDownloadedAlbums => 'ダウンロード済みアルバム';

  @override
  String get coreCUnknownAlbum => '不明なアルバム';

  @override
  String get coreCCarPlayNoOfflineTracksYet => 'オフライン曲はまだありません';

  @override
  String coreCCarPlayDownloadedTracksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ダウンロード済み $count曲',
      one: 'ダウンロード済み 1曲',
    );
    return '$_temp0';
  }

  @override
  String coreCCarPlayTracksAvailableOffline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'オフライン再生可能 $count曲',
      one: 'オフライン再生可能 1曲',
    );
    return '$_temp0';
  }

  @override
  String get coreCCarPlayDailyOnzokuPicks => '毎日の Onzoku ピック';

  @override
  String get coreCCarPlayInstantPersonalMix => 'インスタントパーソナルミックス';

  @override
  String get coreCCarPlayInstantLibraryRadio => 'インスタントライブラリラジオ';

  @override
  String coreCCarPlayTracksReadyOffline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'オフライン再生準備完了 $count曲',
      one: 'オフライン再生準備完了 1曲',
    );
    return '$_temp0';
  }

  @override
  String get coreCCarPlayQuickActions => 'クイックアクション';

  @override
  String get coreCCarPlayForYouEmptySubtitle =>
      'サーバーに接続するか、音楽をダウンロードしてオフラインで再生してください。';

  @override
  String get coreCCarPlayNoAlbums => 'アルバムがありません';

  @override
  String get coreCCarPlayNoAlbumsSubtitle => 'アルバムはここに表示されます。';

  @override
  String get coreCCarPlayNoArtists => 'アーティストがいません';

  @override
  String get coreCCarPlayNoArtistsSubtitle => 'アーティストはここに表示されます。';

  @override
  String get coreCCarPlayNoPlaylists => 'プレイリストがありません';

  @override
  String get coreCCarPlayNoPlaylistsSubtitle => 'プレイリストはここに表示されます。';

  @override
  String get coreCCarPlayArtistNoAlbumsSubtitle => 'このアーティストのアルバムは見つかりませんでした。';

  @override
  String get coreCCarPlayNoTracks => '曲がありません';

  @override
  String get coreCCarPlayNoTracksSubtitle => '再生できる曲がありません。';

  @override
  String get coreCAutoShuffleDownloadsSubtitle => 'ダウンロード済みの音楽をランダムに再生';

  @override
  String get coreCAutoQuickPicksSubtitle => '毎日のミックスとおすすめ';

  @override
  String get coreCAutoShuffleAllSubtitle => 'ライブラリからランダムに曲を再生';

  @override
  String get coreCAutoAvailableOffline => 'オフライン再生可能';

  @override
  String get coreCAutoShuffleAlbum => 'アルバムをシャッフル';

  @override
  String get coreCAutoShufflePlaylist => 'プレイリストをシャッフル';

  @override
  String get coreCMobileUnfavorite => 'お気に入り解除';

  @override
  String get coreCMobileStartMix => 'ミックスを開始';

  @override
  String get coreCMobileNotificationChannelName => 'Kikite 再生コントロール';

  @override
  String get coreCMobileNotificationChannelDesc => 'メディア再生コントロールとロック画面コントロール';

  @override
  String get coreCErrServerUrlEmpty => 'サーバー URL が空です';

  @override
  String coreCErrInvalidServerUrl(String url) {
    return '無効なサーバー URL: $url';
  }

  @override
  String get coreCErrShareNotFound => '共有が見つかりません';

  @override
  String get coreCErrRequestTimedOut => 'リクエストがタイムアウトしました';

  @override
  String get coreCErrRequestTimedOutAfter30s => 'リクエストが30秒でタイムアウトしました';

  @override
  String coreCErrServerUnreachable(String error) {
    return 'サーバーに接続できません: $error';
  }

  @override
  String coreCErrNetworkError(String error) {
    return 'ネットワークエラー: $error';
  }

  @override
  String coreCErrHttpFromServer(int statusCode) {
    return 'サーバーから HTTP $statusCode が返されました';
  }

  @override
  String coreCErrHttpAuthFailed(int statusCode) {
    return 'HTTP $statusCode 認証に失敗しました';
  }

  @override
  String coreCErrInvalidServerResponse(String error) {
    return '無効なサーバー応答: $error';
  }

  @override
  String get coreCErrMissingSubsonicEnvelope =>
      'subsonic-response エンベロープがありません';

  @override
  String get coreCErrUnknownOpenSubsonic => '不明な OpenSubsonic エラー';

  @override
  String get coreCErrAlbumNotFound => 'アルバムが見つかりません';

  @override
  String get coreCErrArtistNotFound => 'アーティストが見つかりません';

  @override
  String get coreCErrPlaylistNotFound => 'プレイリストが見つかりません';

  @override
  String get coreCErrSongNotFound => '曲が見つかりません';

  @override
  String get coreCErrShareCreationEmpty => '共有の作成で空の応答が返されました';

  @override
  String get coreCErrUploadTimedOut => 'アップロードがタイムアウトしました';

  @override
  String coreCErrUploadNetworkError(String error) {
    return 'アップロードのネットワークエラー: $error';
  }

  @override
  String coreCErrUploadError(String error) {
    return 'アップロードエラー: $error';
  }

  @override
  String get coreCErrServerNoUpload => 'サーバーは upload.view に対応していません';

  @override
  String coreCErrUploadAuthFailed(int statusCode) {
    return 'アップロードの認証に失敗しました (HTTP $statusCode)';
  }

  @override
  String get coreCErrUploadTooLarge => 'アップロードが拒否されました: ファイルが大きすぎます (HTTP 413)';

  @override
  String coreCErrUploadFailedHttpFromServer(int statusCode) {
    return 'アップロードに失敗しました: サーバーから HTTP $statusCode';
  }

  @override
  String coreCErrUploadFailedHttp(int statusCode) {
    return 'アップロードに失敗しました (HTTP $statusCode)';
  }

  @override
  String coreCErrInvalidUploadResponse(String error) {
    return '無効なアップロード応答: $error';
  }

  @override
  String get coreCErrUploadFailed => 'アップロードに失敗しました';

  @override
  String get coreCErrUploadBatchFinalizeTimedOut => 'アップロードバッチの確定処理がタイムアウトしました';

  @override
  String coreCErrUploadBatchFinalizeNetworkError(String error) {
    return 'アップロードバッチ確定のネットワークエラー: $error';
  }

  @override
  String coreCErrUploadBatchFinalizeError(String error) {
    return 'アップロードバッチの確定エラー: $error';
  }

  @override
  String coreCErrUploadBatchFinalizeFailedHttp(int statusCode) {
    return 'アップロードバッチの確定に失敗しました (HTTP $statusCode)';
  }

  @override
  String coreCErrInvalidUploadBatchFinalizeResponse(String error) {
    return '無効なアップロードバッチ確定応答: $error';
  }

  @override
  String get coreCErrUploadBatchFinalizeFailed => 'アップロードバッチの確定に失敗しました';

  @override
  String get coreCErrNoKeyReturned => 'キーが返されませんでした';

  @override
  String get coreCLabelLogDownload => 'ログのダウンロード';

  @override
  String get coreCLabelPlaylistExport => 'プレイリストのエクスポート';

  @override
  String coreCErrLabeledTimedOut(String label) {
    return '$labelがタイムアウトしました';
  }

  @override
  String coreCErrLabeledNetworkError(String label, String error) {
    return '$labelのネットワークエラー: $error';
  }

  @override
  String coreCErrLabeledError(String label, String error) {
    return '$labelのエラー: $error';
  }

  @override
  String coreCErrLabeledFailedHttp(String label, int statusCode) {
    return '$labelに失敗しました (HTTP $statusCode)';
  }

  @override
  String coreCErrLabeledAuthFailed(String label, int statusCode) {
    return '$labelの認証に失敗しました (HTTP $statusCode)';
  }

  @override
  String coreCErrLocalEndpointUnsupported(String endpoint) {
    return 'ローカルフォルダモードではエンドポイント「$endpoint」に対応していません';
  }

  @override
  String get coreCLocalUntitledPlaylist => '無題のプレイリスト';

  @override
  String coreCErrLocalReadPlaylistFile(String path, String error) {
    return 'プレイリストファイル「$path」を読み込めません: $error';
  }

  @override
  String get explicitBadgeLabel => '露骨な表現あり';

  @override
  String get tagEditorExplicitStatus => '露骨な表現 (Explicit)';

  @override
  String get tagEditorExplicitUnset => '未設定';

  @override
  String get tagEditorExplicitExplicit => 'Explicit';

  @override
  String get tagEditorExplicitClean => 'クリーン';

  @override
  String get setATagExplicitHeading => 'Explicit 楽曲タガー';

  @override
  String get setATagExplicitDescription =>
      'Deezer と iTunes を使って Explicit / クリーン楽曲を自動判定し、Onzoku のデータベースを更新します。必要に応じて EXPLICIT / ITUNESADVISORY タグを音声ファイルにも書き込みます。';

  @override
  String get setATagExplicitStarted => 'Explicit 楽曲タガーを開始しました。';

  @override
  String get setATagExplicitCancelled => 'Explicit 楽曲タガーをキャンセルしました。';

  @override
  String setATagExplicitStatExplicit(int count) {
    return '$count 件 Explicit';
  }

  @override
  String setATagExplicitStatClean(int count) {
    return '$count 件 クリーン';
  }

  @override
  String setATagExplicitStatUntagged(int count) {
    return '$count 件 未タグ';
  }

  @override
  String setATagExplicitProgressRunning(int processed, int total) {
    return '$processed / $total 曲をスキャン中…';
  }

  @override
  String setATagExplicitProgressDone(int processed, int total) {
    return '$processed / $total 曲を処理済み';
  }

  @override
  String setATagExplicitRunSummary(int explicit, int clean, int notFound) {
    return 'Explicit $explicit · クリーン $clean · 未一致 $notFound';
  }

  @override
  String get setATagExplicitWriteTagsTitle => '音声ファイルにタグを書き込む';

  @override
  String get setATagExplicitWriteTagsSubtitle =>
      'ディスク上の音声ファイルに EXPLICIT と ITUNESADVISORY タグを埋め込みます';

  @override
  String get setATagExplicitForceTitle => 'タグ済みの曲を再判定する';

  @override
  String get setATagExplicitForceSubtitle =>
      'すでに Explicit またはクリーンが設定されている曲も再チェックします';

  @override
  String get setATagExplicitRunButton => 'Explicit タガーを実行';

  @override
  String get setATagExplicitStopButton => '停止';
}
