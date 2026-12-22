// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'Kikite';

  @override
  String get commonCancel => '취소';

  @override
  String get commonSave => '저장';

  @override
  String get commonDelete => '삭제';

  @override
  String get commonClose => '닫기';

  @override
  String get commonOk => 'OK';

  @override
  String get commonDone => '완료';

  @override
  String get commonRetry => '다시 시도';

  @override
  String get commonConfirm => '확인';

  @override
  String get commonEdit => '편집';

  @override
  String get commonCreate => '만들기';

  @override
  String get commonAdd => '추가';

  @override
  String get commonRemove => '제거';

  @override
  String get commonReset => '초기화';

  @override
  String get commonSearch => '검색';

  @override
  String get commonRefresh => '새로고침';

  @override
  String get commonPlay => '재생';

  @override
  String get commonPause => '일시정지';

  @override
  String get commonShuffle => '셔플';

  @override
  String get commonQueue => '대기열';

  @override
  String get commonNext => '다음';

  @override
  String get commonPrevious => '이전';

  @override
  String get commonBack => '뒤로';

  @override
  String get commonContinue => '계속';

  @override
  String get commonClear => '지우기';

  @override
  String get commonCopy => '복사';

  @override
  String get commonCopied => '복사됨';

  @override
  String get commonShare => '공유';

  @override
  String get commonDownload => '다운로드';

  @override
  String get commonDownloaded => '다운로드됨';

  @override
  String get commonDownloading => '다운로드 중';

  @override
  String get commonApply => '적용';

  @override
  String get commonAuto => '자동';

  @override
  String get commonNone => '없음';

  @override
  String get commonAll => '전체';

  @override
  String get commonUnknown => '알 수 없음';

  @override
  String get commonLoading => '불러오는 중…';

  @override
  String get commonError => '오류';

  @override
  String get commonOffline => '오프라인';

  @override
  String get commonOnline => '온라인';

  @override
  String get commonSeeAll => '모두 보기';

  @override
  String get commonPlayAll => '모두 재생';

  @override
  String get commonShuffleAll => '전체 셔플';

  @override
  String get commonSignOut => '로그아웃';

  @override
  String get commonConnect => '연결';

  @override
  String get commonDisconnect => '연결 해제';

  @override
  String get navHome => '홈';

  @override
  String get navSearch => '검색';

  @override
  String get navLibrary => '라이브러리';

  @override
  String get navDownloads => '다운로드';

  @override
  String get navStats => '통계';

  @override
  String get navListeningStats => '청취 통계';

  @override
  String get navSettings => '설정';

  @override
  String get navOnzoku => 'Onzoku';

  @override
  String get navLocalLibrary => '로컬 라이브러리';

  @override
  String get navPlaylists => '플레이리스트';

  @override
  String get navAlbums => '앨범';

  @override
  String get navArtists => '아티스트';

  @override
  String get navGenres => '장르';

  @override
  String get navFavorites => '즐겨찾기';

  @override
  String get navSongs => '곡';

  @override
  String get navRadio => '라디오';

  @override
  String get navQueue => '대기열';

  @override
  String get navLyrics => '가사';

  @override
  String get navNowPlaying => '재생 중';

  @override
  String get navBack => '뒤로';

  @override
  String get navForward => '앞으로';

  @override
  String get navCollapseSidebar => '사이드바 접기';

  @override
  String get navExpandSidebar => '사이드바 펼치기';

  @override
  String get navToggleRightPanel => '대기열 및 가사 패널 전환';

  @override
  String get navSearchPlaceholder => '곡, 앨범, 아티스트 검색…';

  @override
  String get navListenAlong => '함께 듣기';

  @override
  String get navWorkspaces => '워크스페이스';

  @override
  String get navLocalFoldersMode => '로컬 폴더';

  @override
  String get homeGoodMorning => '좋은 아침입니다';

  @override
  String get homeGoodAfternoon => '좋은 오후입니다';

  @override
  String get homeGoodEvening => '좋은 저녁입니다';

  @override
  String get homeQuickPicks => '빠른 선곡';

  @override
  String get homeRecentlyPlayed => '최근 재생';

  @override
  String get homeRecentlyAdded => '최근 추가됨';

  @override
  String get homeMostPlayed => '자주 재생한 곡';

  @override
  String get homeFavoriteTracks => '즐겨찾는 곡';

  @override
  String get homeRandomAlbums => '앨범 둘러보기';

  @override
  String get homePinnedPlaylists => '플레이리스트';

  @override
  String get homeEmptyTitle => '라이브러리가 준비되었습니다';

  @override
  String get homeEmptySubtitle => '음악을 재생하면 맞춤 홈 피드가 채워집니다.';

  @override
  String get homeLocalEmptyTitle => '로컬 음악을 아직 찾지 못했습니다';

  @override
  String get homeLocalEmptySubtitle =>
      '설정에서 음악 폴더를 추가하면 오프라인으로 곡을 탐색하고 재생할 수 있습니다.';

  @override
  String get searchHint => '곡, 앨범, 아티스트, 플레이리스트 검색…';

  @override
  String get searchTracks => '곡';

  @override
  String get searchAlbums => '앨범';

  @override
  String get searchArtists => '아티스트';

  @override
  String get searchPlaylists => '플레이리스트';

  @override
  String get searchNoResults => '일치하는 결과 없음';

  @override
  String searchNoResultsFor(String query) {
    return '\"$query\"에 대한 검색 결과가 없습니다';
  }

  @override
  String get searchRecent => '최근 검색';

  @override
  String get searchClearHistory => '기록 지우기';

  @override
  String get searchFilterAll => '전체';

  @override
  String get searchFilterDownloaded => '다운로드됨';

  @override
  String get libraryTitle => '라이브러리';

  @override
  String get librarySongs => '곡';

  @override
  String get libraryAlbums => '앨범';

  @override
  String get libraryArtists => '아티스트';

  @override
  String get libraryPlaylists => '플레이리스트';

  @override
  String get libraryGenres => '장르';

  @override
  String get libraryFolders => '폴더';

  @override
  String get libraryStarred => '즐겨찾기';

  @override
  String get librarySortBy => '정렬 기준';

  @override
  String get librarySortTitle => '제목';

  @override
  String get librarySortArtist => '아티스트';

  @override
  String get librarySortAlbum => '앨범';

  @override
  String get librarySortYear => '연도';

  @override
  String get librarySortRecent => '최근 추가순';

  @override
  String get librarySortMostPlayed => '재생 횟수순';

  @override
  String get libraryViewGrid => '그리드 보기';

  @override
  String get libraryViewTable => '표 보기';

  @override
  String get libraryEmpty => '아직 항목이 없습니다';

  @override
  String trackCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count곡',
      zero: '0곡',
    );
    return '$_temp0';
  }

  @override
  String albumCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '앨범 $count개',
      zero: '앨범 0개',
    );
    return '$_temp0';
  }

  @override
  String folderCountLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '폴더 $count개',
      zero: '폴더 0개',
    );
    return '$_temp0';
  }

  @override
  String get actionPlayNext => '다음에 재생';

  @override
  String get actionAddToQueue => '대기열에 추가';

  @override
  String get actionAddToPlaylist => '플레이리스트에 추가';

  @override
  String get actionRemoveFromPlaylist => '플레이리스트에서 제거';

  @override
  String get actionGoToAlbum => '앨범으로 이동';

  @override
  String get actionGoToArtist => '아티스트로 이동';

  @override
  String get actionStartRadio => '라디오 시작';

  @override
  String get actionInstantMix => '즉시 믹스';

  @override
  String get actionSongInfo => '트랙 정보';

  @override
  String get actionEditTags => '태그 편집';

  @override
  String get actionStarTrack => '즐겨찾기에 추가';

  @override
  String get actionUnstarTrack => '즐겨찾기에서 제거';

  @override
  String get actionCreatePlaylist => '새 플레이리스트';

  @override
  String get actionRenamePlaylist => '플레이리스트 이름 변경';

  @override
  String get actionDeletePlaylist => '플레이리스트 삭제';

  @override
  String get playlistNameHint => '플레이리스트 이름';

  @override
  String get downloadsTitle => '다운로드';

  @override
  String get downloadsActive => '진행 중';

  @override
  String get downloadsCompleted => '완료됨';

  @override
  String get downloadsQueued => '대기 중';

  @override
  String get downloadsFailed => '실패함';

  @override
  String get downloadsClearAll => '모두 지우기';

  @override
  String get downloadsPauseAll => '모두 일시정지';

  @override
  String get downloadsResumeAll => '모두 재개';

  @override
  String get downloadsEmptyTitle => '다운로드한 트랙이 없습니다';

  @override
  String get downloadsEmptySubtitle => '앨범, 플레이리스트 또는 곡을 다운로드하여 오프라인으로 감상하세요.';

  @override
  String get downloadsOfflineMode => '오프라인 모드';

  @override
  String get downloadsOfflineModeSubtitle => '이 기기에 캐시된 트랙만 표시하고 재생합니다';

  @override
  String get downloadsWifiOnly => 'Wi-Fi 연결 시에만 다운로드';

  @override
  String get downloadsAutoSync => '다운로드 자동 동기화';

  @override
  String get playerNothingPlaying => '재생 중인 곡 없음';

  @override
  String get playerUpNext => '다음 재생';

  @override
  String get playerQueueEmpty => '대기열이 비어 있습니다';

  @override
  String get playerClearQueue => '대기열 비우기';

  @override
  String get playerSaveAsPlaylist => '플레이리스트로 저장';

  @override
  String get playerRepeatOff => '반복 끄기';

  @override
  String get playerRepeatAll => '전체 반복';

  @override
  String get playerRepeatOne => '한 곡 반복';

  @override
  String get playerShuffleOn => '셔플 켜짐';

  @override
  String get playerShuffleOff => '셔플 꺼짐';

  @override
  String get playerLyrics => '가사';

  @override
  String get playerNoLyrics => '가사가 없습니다';

  @override
  String get playerSyncedLyrics => '동기화 가사';

  @override
  String get playerPlainLyrics => '일반 가사';

  @override
  String get playerSearchLyrics => '가사 검색';

  @override
  String get playerAudioSpecs => '오디오 사양';

  @override
  String get playerSleepTimer => '취침 타이머';

  @override
  String get playerEqualizer => '이퀄라이저';

  @override
  String get playerVolume => '볼륨';

  @override
  String get playerMute => '음소거';

  @override
  String get playerUnmute => '음소거 해제';

  @override
  String get playerExpand => '플레이어 펼치기';

  @override
  String get playerCollapse => '플레이어 접기';

  @override
  String get playerCast => '캐스트';

  @override
  String get playerLayouts => '플레이어 레이아웃';

  @override
  String get playerVisualizer => '오디오 비주얼라이저';

  @override
  String get onboardingWelcome => 'Kikite에 오신 것을 환영합니다';

  @override
  String get onboardingSubtitle =>
      'Onzoku 또는 OpenSubsonic 음악 서버에 연결하거나 로컬 폴더에서 바로 음악을 감상하세요.';

  @override
  String get onboardingConnectServer => '서버에 연결';

  @override
  String get onboardingLocalFolders => '로컬 폴더에서 감상';

  @override
  String get onboardingLocalFoldersSubtitle =>
      '서버 불필요 — 이 기기의 로컬 오디오 파일을 바로 스캔합니다';

  @override
  String get onboardingServerUrl => '서버 URL';

  @override
  String get onboardingUsername => '사용자 이름';

  @override
  String get onboardingPassword => '비밀번호';

  @override
  String get onboardingSignIn => '로그인';

  @override
  String get onboardingTestConnection => '연결 테스트';

  @override
  String get onboardingAddFolder => '음악 폴더 추가';

  @override
  String get onboardingRescanFolders => '폴더 다시 스캔';

  @override
  String get settingsTitle => '설정';

  @override
  String get settingsCategoryServer => '서버 및 계정';

  @override
  String get settingsCategoryLocalLibrary => '로컬 라이브러리';

  @override
  String get settingsCategoryAppearance => '화면 및 테마';

  @override
  String get settingsCategoryPlayerLayouts => '플레이어 및 레이아웃';

  @override
  String get settingsCategoryPlayback => '재생 및 오디오';

  @override
  String get settingsCategoryDownloads => '다운로드 및 캐시';

  @override
  String get settingsCategoryDiscord => 'Discord Rich Presence';

  @override
  String get settingsCategoryAdvanced => '고급';

  @override
  String get settingsCategoryAbout => '정보';

  @override
  String get settingsNoServerConnected => '연결된 서버 없음';

  @override
  String get settingsLocalFoldersBadge => '로컬 폴더';

  @override
  String get settingsNoFoldersAdded => '추가된 폴더 없음';

  @override
  String get settingsConnected => '연결됨';

  @override
  String get settingsRichPresence => 'Rich Presence';

  @override
  String get settingsAdvancedDesktopSubtitle => '확장 기능, 단축키 및 로그';

  @override
  String get settingsAdvancedMobileSubtitle => '확장 기능, 로그 및 진단';

  @override
  String get settingsLanguage => '언어';

  @override
  String get settingsLanguageSubtitle => 'Kikite의 표시 언어를 선택하거나 OS 언어를 따릅니다';

  @override
  String get languageSystem => '시스템 기본값';

  @override
  String get settingsFollowSystemTheme => '시스템 라이트/다크 따르기';

  @override
  String get settingsFollowSystemThemeSubtitle =>
      'OS 화면 모드가 변경될 때 선택한 라이트 및 다크 테마로 자동 전환합니다';

  @override
  String get settingsTheme => '테마';

  @override
  String get settingsThemeSubtitle => 'Kikite 전체의 기본 표면 색상 팔레트를 선택합니다';

  @override
  String get settingsLightModeTheme => '라이트 모드 테마';

  @override
  String get settingsLightModeThemeSubtitle => '시스템이 라이트 모드일 때 사용합니다';

  @override
  String get settingsDarkModeTheme => '다크 모드 테마';

  @override
  String get settingsDarkModeThemeSubtitle => '시스템이 다크 모드일 때 사용합니다';

  @override
  String get settingsAccentColor => '강조 색상';

  @override
  String get settingsAccentColorFallbackSubtitle =>
      'OS가 동적 강조 색상을 제공하지 않을 때 사용하는 기본 시드 색상';

  @override
  String get settingsAccentColorSubtitle => '활성 컨트롤, 표시기 및 포커스 상태의 강조 색상';

  @override
  String get settingsBackgroundAmbience => '배경 분위기';

  @override
  String get settingsBackgroundAmbienceSubtitle =>
      '상세 화면 및 플레이어 뒤에 적용되는 아트워크 기반 배경 스타일';

  @override
  String get settingsTvMode => 'TV / 대화면 모드';

  @override
  String get settingsTvModeSubtitle => 'TV 및 대형 화면을 위한 D-pad 린백 인터페이스';

  @override
  String get settingsCustomTitleBar => '사용자 지정 제목 표시줄 (프레임리스)';

  @override
  String get settingsCustomTitleBarSubtitle =>
      'OS 창 테두리를 숨기고 상단 표시줄로 창 이동, 최소화, 최대화 및 닫기를 수행합니다.';

  @override
  String get settingsCustomTitleBarRestart =>
      '새 제목 표시줄 스타일을 적용하려면 Kikite를 다시 시작하세요.';

  @override
  String get settingsTransparentWindow => '투명 창';

  @override
  String get settingsTransparentWindowSubtitle =>
      '데스크톱에서 창 배경을 반투명하게 표시합니다 (모든 테마 및 컴포지터 블러와 호환)';

  @override
  String get settingsWindowOpacity => '창 불투명도';

  @override
  String settingsWindowOpacitySubtitle(int percent) {
    return '창 투명도 활성화 시 표면 불투명도 ($percent%)';
  }

  @override
  String get settingsMinimizeToTray => '시스템 트레이로 최소화';

  @override
  String get settingsMinimizeToTraySubtitle =>
      '창을 닫아도 Kikite가 시스템 트레이에서 계속 실행되도록 유지합니다';

  @override
  String get settingsTopSearchBar => '데스크톱 상단 검색바';

  @override
  String get settingsTopSearchBarSubtitle => '데스크톱 상단에 플로팅 검색바를 표시합니다';

  @override
  String get settingsDynamicAppIcon => '동적 앱 아이콘';

  @override
  String get settingsDynamicAppIconSubtitle =>
      '런처 아이콘을 강조 색상에 맞춥니다 (변경 시 런처가 잠시 새로고침됨)';

  @override
  String get tvNowPlaying => '재생 중';

  @override
  String get tvLibrary => '라이브러리';

  @override
  String get tvSearch => '검색';

  @override
  String get tvSettings => '설정';

  @override
  String get tvExitTvMode => 'TV 모드 종료';

  @override
  String get tvPressOkToPlay => 'OK를 눌러 재생';
}
