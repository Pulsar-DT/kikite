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
}
