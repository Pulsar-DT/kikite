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
      'mpv の audio-exclusive でハードウェア排他アクセスを要求します';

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
}
