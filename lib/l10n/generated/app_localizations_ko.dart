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

  @override
  String get settingsSearchHint => '설정 검색…';

  @override
  String get settingsCategoryServerDesc => '연결된 서버, 계정, 라이브러리 스캔 및 공유를 관리합니다.';

  @override
  String get settingsCategoryLocalLibraryDesc =>
      '이 기기의 로컬 음악 폴더, 스캔 및 M3U 플레이리스트를 관리합니다.';

  @override
  String get settingsCategoryAppearanceDesc =>
      '테마, 강조 색상 팔레트, 배경 분위기 및 창 스타일을 설정합니다.';

  @override
  String get settingsCategoryPlayerLayoutsDesc =>
      '프리셋, 하위 레이아웃, 화면 비율, 색상, 공유 및 플레이어 표시 옵션.';

  @override
  String get settingsCategoryPlaybackDesc =>
      '스트리밍 음질, ReplayGain, 크로스페이드, 이퀄라이저, 출력 장치 및 취침 타이머.';

  @override
  String get settingsCategoryDownloadsDesc =>
      '다운로드 위치, 저장 용량 제한, Wi-Fi 규칙 및 오프라인 트랙 관리.';

  @override
  String get settingsCategoryDiscordDesc => '데스크톱 로컬 IPC Rich Presence.';

  @override
  String get settingsCategoryAdvancedDesc =>
      'OpenSubsonic 프로토콜 확장, 키보드 단축키, 진단 로그 및 가사 규격 검사.';

  @override
  String get settingsCategoryAboutDesc => '앱 버전, 자동 업데이트 및 프로젝트 링크.';

  @override
  String get settingsManageLocalFolders => '로컬 음악 폴더 관리';

  @override
  String get settingsManageLocalFoldersSubtitle =>
      '이 기기에서 폴더를 추가, 활성화, 다시 스캔하거나 제거합니다';

  @override
  String get settingsConnectRemoteServer => '원격 서버 연결';

  @override
  String get settingsConnectRemoteServerSubtitle =>
      '서버를 전환하거나 Onzoku / OpenSubsonic 서버를 추가합니다';

  @override
  String get settingsAccount => '계정';

  @override
  String get settingsAccountSubtitle => '사용자 이름, 이메일 및 비밀번호를 관리합니다';

  @override
  String get settingsLibraryScanStatus => '라이브러리 스캔 상태';

  @override
  String get settingsLibraryScanStatusSubtitle =>
      '인덱싱된 트랙을 확인하고 라이브러리 스캔을 실행합니다';

  @override
  String get settingsUploadMusic => '음악 업로드';

  @override
  String get settingsUploadMusicSubtitle => '오디오 파일이나 압축 파일을 서버로 전송합니다';

  @override
  String get settingsManageShares => '공유 관리';

  @override
  String get settingsManageSharesSubtitle => '공유된 미디어 링크를 확인, 복사 또는 해제합니다';

  @override
  String get settingsApiKeys => 'API 키';

  @override
  String get settingsApiKeysSubtitle => '계정의 개인 API 키를 생성하고 폐기합니다';

  @override
  String get settingsPairTvDevice => 'TV / 기기 페어링';

  @override
  String get settingsPairTvDeviceSubtitle => '다른 화면에 표시된 6자리 페어링 코드를 승인합니다';

  @override
  String get settingsOpenInKikiteApp => 'Kikite 앱에서 열기';

  @override
  String get settingsOpenInKikiteAppSubtitle => '네이티브 앱에서 이 서버에 로그인합니다';

  @override
  String get settingsServerAdmin => '서버 관리';

  @override
  String get settingsServerAdminSubtitle => '개요, 스캔, 사용자, 키, 음향 분석, 트랜스코드 및 로그';

  @override
  String get settingsSignOutSubtitle => '서버를 제거하고 현재 세션을 지웁니다';

  @override
  String get settingsOnzokuManager => 'Onzoku 관리자';

  @override
  String get settingsOnzokuManagerSubtitle =>
      '전용 Onzoku 태그 편집, 업로드, 음향 및 서버 도구로 전환합니다';

  @override
  String get settingsConnectedServer => '연결된 서버';

  @override
  String get settingsLocalFoldersActiveSubtitle =>
      '로컬 폴더 사용 중 — 원격 서버로 전환하거나 연결하세요';

  @override
  String get settingsSwitchServersSubtitle => '서버 연결을 전환, 추가 또는 편집합니다';

  @override
  String get settingsMusicFolders => '음악 폴더';

  @override
  String get settingsRescanFolder => '폴더 다시 스캔';

  @override
  String get settingsRemoveFolder => '폴더 제거';

  @override
  String get settingsLocalFoldersManageTitle => '로컬 음악 폴더';

  @override
  String get settingsLocalFoldersManageSubtitle =>
      '오프라인 로컬 재생을 위한 기기 내 폴더를 관리합니다';

  @override
  String get settingsAddFolderSubtitle =>
      '이 기기의 폴더를 선택하거나 끌어다 놓아 오디오 파일을 인덱싱합니다';

  @override
  String get settingsRescanLocalLibrary => '로컬 라이브러리 다시 스캔';

  @override
  String get settingsRescanLocalLibrarySubtitle =>
      '설정된 로컬 폴더에서 새로 추가되거나 변경된 트랙을 스캔합니다';

  @override
  String get settingsImportM3u => 'M3U 플레이리스트 가져오기';

  @override
  String get settingsImportM3uSubtitle => '.m3u 또는 .m3u8 플레이리스트를 로컬 음악으로 가져옵니다';

  @override
  String get settingsLayoutsTitle => '레이아웃';

  @override
  String get settingsSubLayoutsTitle => '하위 레이아웃 (_)';

  @override
  String get settingsSubLayoutsSubtitle => '다른 레이아웃 내부의 레이아웃 버튼으로 전환됩니다';

  @override
  String get settingsPlayerDisplayOptions => '플레이어 표시 옵션';

  @override
  String get settingsDefaultSidePanelTab => '기본 측면 패널 탭';

  @override
  String get settingsDefaultSidePanelTabSubtitle =>
      '확장 플레이어의 측면 패널을 열 때 처음 표시할 탭';

  @override
  String get settingsShowInlineAudioSpecs => '인라인 오디오 사양 표시';

  @override
  String get settingsShowInlineAudioSpecsSubtitle =>
      '플레이어에 코덱, 샘플레이트, 비트 심도 및 비트레이트 배지를 표시합니다';

  @override
  String get settingsShowPersistentBottomBar => '하단 고정 바 표시';

  @override
  String get settingsShowPersistentBottomBarSubtitle =>
      '하단에 고정된 재생 컨트롤과 탐색 바를 항상 표시합니다';

  @override
  String get settingsShowSidePanel => '측면 패널 표시 (대기열 / 가사)';

  @override
  String get settingsShowSidePanelSubtitle => '넓은 화면에서 아트워크 옆에 측면 패널을 엽니다';

  @override
  String get settingsShowAmbientVisualizer => '앰비언트 비주얼라이저 표시';

  @override
  String get settingsShowAmbientVisualizerSubtitle =>
      '확장 플레이어 뒤에 오디오에 반응하는 은은한 배경 효과를 표시합니다';

  @override
  String get settingsPreviewLayout => '레이아웃 미리보기';

  @override
  String get settingsEditLayout => '레이아웃 편집';

  @override
  String get settingsLayoutOptions => '레이아웃 옵션';

  @override
  String get settingsLayoutName => '레이아웃 이름';

  @override
  String get settingsPreviousPreset => '이전 프리셋';

  @override
  String get settingsNextPreset => '다음 프리셋';

  @override
  String get settingsClosePreview => '미리보기 닫기';

  @override
  String get settingsReplayGain => 'ReplayGain';

  @override
  String get settingsReplayGainSubtitle =>
      '트랙 또는 앨범 게인 태그를 사용하여 재생 음량을 균일하게 맞춥니다';

  @override
  String get settingsGaplessPlayback => '끊김 없는 재생';

  @override
  String get settingsGaplessPlaybackSubtitle => '연속된 트랙 사이를 공백 없이 매끄럽게 전환합니다';

  @override
  String get settingsAutoExtendQueue => '대기열 자동 확장';

  @override
  String get settingsAutoExtendQueueSubtitle =>
      '남은 곡이 2곡 미만이면 비슷한 트랙을 자동으로 추가합니다';

  @override
  String get settingsPrioritizeServerQueue => '서버 대기열 우선';

  @override
  String get settingsPrioritizeServerQueueSubtitle =>
      '앱 실행 시나 일시정지 상태로 복귀할 때 로컬 대기열보다 서버 재생 대기열을 우선합니다';

  @override
  String get settingsSwipeDownMiniPlayer => '미니 플레이어를 아래로 스와이프하여 중지';

  @override
  String get settingsSwipeDownMiniPlayerSubtitle =>
      '하단 미니 플레이어를 아래로 밀어 재생을 중지하고 대기열을 비웁니다';

  @override
  String get settingsDeviceName => '기기 이름';

  @override
  String get settingsNetworkAdaptiveQuality => '네트워크 적응형 음질';

  @override
  String get settingsKeepScreenOn => '재생 중 화면 켜짐 유지';

  @override
  String get settingsKeepScreenOnSubtitle => '오디오 재생 중 화면이 자동으로 꺼지지 않도록 합니다';

  @override
  String get settingsPreventSleep => '재생 중 절전 방지';

  @override
  String get settingsPreventSleepSubtitle => '재생 중 시스템이 절전 모드로 전환되지 않도록 합니다';

  @override
  String get settingsDisableBatteryOptimization => '배터리 최적화 사용 안 함';

  @override
  String get settingsAudioOutputDevice => '오디오 출력 장치';

  @override
  String get settingsAudioOutputDeviceSubtitle => '재생 소리를 출력할 오디오 장치를 선택합니다.';

  @override
  String get settingsDownloadFormat => '다운로드 형식';

  @override
  String get settingsOfflineStorageLimit => '오프라인 저장 용량 제한';

  @override
  String get settingsOfflineStorageLimitSubtitle =>
      '제한을 초과하면 가장 오래전에 재생한 오프라인 트랙부터 자동으로 정리됩니다.';

  @override
  String get settingsAutoSyncCollections => '다운로드한 컬렉션 자동 동기화';

  @override
  String get settingsAutoSyncCollectionsSubtitle =>
      'Wi-Fi 연결 시 다운로드한 플레이리스트와 앨범에 추가된 새 트랙을 자동으로 가져옵니다';

  @override
  String get settingsAutoDownloadStarred => '즐겨찾는 트랙 자동 다운로드';

  @override
  String get settingsAutoDownloadStarredSubtitle =>
      '즐겨찾기에 추가한 트랙을 오프라인 재생용으로 자동 저장합니다';

  @override
  String get settingsOfflineStorageAndDownloads => '오프라인 저장소 및 다운로드';

  @override
  String get settingsCacheAndStorage => '캐시 및 저장소';

  @override
  String get settingsAudioStreamCache => '오디오 스트림 캐시';

  @override
  String get settingsAudioStreamCacheSubtitle =>
      '즉시 재생할 수 있도록 다음 트랙을 디스크에 미리 캐시합니다. 제한을 초과하면 가장 오래 사용하지 않은 트랙부터 제거됩니다.';

  @override
  String get settingsCoverArtCache => '커버 아트 캐시';

  @override
  String get settingsCoverArtCacheSubtitle =>
      '디스크에 캐시된 앨범 및 아티스트 아트워크입니다. 제한을 초과하면 가장 오래 사용하지 않은 이미지부터 제거됩니다.';

  @override
  String get settingsDesktopRichPresenceHeading =>
      '데스크톱 Rich Presence (로컬 IPC)';

  @override
  String get settingsDiscordRpcSubtitle =>
      '로컬 IPC를 통해 현재 재생 중인 트랙을 Discord 클라이언트에 표시합니다';

  @override
  String get settingsShowWhenPaused => '일시정지 시에도 표시';

  @override
  String get settingsShowWhenPausedSubtitle => '재생이 일시정지되어도 활동 상태를 유지합니다';

  @override
  String get settingsShowTimestamps => '타임스탬프 표시';

  @override
  String get settingsShowTimestampsSubtitle =>
      'Discord에 경과/남은 시간 진행 표시줄을 표시합니다';

  @override
  String get settingsDiscordStatusDisplay => 'Discord 상태 표시';

  @override
  String get settingsDiscordStatusDisplaySubtitle => '기본 상태 줄에 표시할 항목을 선택합니다';

  @override
  String get settingsActivityType => '활동 유형';

  @override
  String get settingsActivityTypeSubtitle => 'Discord 프로필에서 Kikite 옆에 표시될 동사';

  @override
  String get settingsCoverArtSource => '커버 아트 소스';

  @override
  String get settingsDiscordClientId => 'Discord Client ID';

  @override
  String get settingsDiscordAppClientId => 'Discord 애플리케이션 / Client ID';

  @override
  String get settingsServerDiscordHeading => '서버 측 Discord Presence (모든 기기)';

  @override
  String get settingsEnableServerDiscord => '서버 측 Discord Presence 활성화';

  @override
  String get settingsEnableServerDiscordSubtitle =>
      'Onzoku를 통해 웹, 모바일 및 데스크톱에서 Discord 상태를 업데이트합니다';

  @override
  String get settingsStatusDisplayText => '상태 표시 텍스트';

  @override
  String get settingsOpenSubsonicExtensions => 'OpenSubsonic 확장 기능';

  @override
  String get settingsExtFormPost => 'POST 요청 사용 (formPost)';

  @override
  String get settingsExtSongLyrics => '구조화 가사 (songLyrics)';

  @override
  String get settingsExtSongLyricsV2 => '단어 동기화 가사 (songLyrics v2)';

  @override
  String get settingsExtSonicSimilarity => '음향 유사도 (sonicSimilarity)';

  @override
  String get settingsExtIndexBasedQueue => '인덱스 기반 대기열 (indexBasedQueue)';

  @override
  String get settingsExtPlaybackReport => '재생 보고 (playbackReport)';

  @override
  String get settingsExtTranscodeOffset => '트랜스코드 시간 오프셋 (transcodeOffset)';

  @override
  String get settingsToolsAndDiagnostics => '도구 및 진단';

  @override
  String get settingsKeyboardShortcuts => '키보드 단축키';

  @override
  String get settingsKeyboardShortcutsSubtitle =>
      'Space/K 재생·일시정지, 화살표 탐색 및 볼륨, Shift+화살표 트랙 이동';

  @override
  String get settingsAppLogs => '앱 로그';

  @override
  String get settingsAppLogsSubtitle => '클라이언트 로그를 확인, 필터링 및 내보냅니다';

  @override
  String get settingsCheckLyricsConformance => '가사 규격 호환성 확인';

  @override
  String get settingsDesktopHeading => '데스크톱';

  @override
  String get settingsResetToDefault => '기본값으로 재설정';

  @override
  String get settingsCheckUpdatesAuto => '자동 업데이트 확인';

  @override
  String get settingsCheckUpdatesAutoSubtitle =>
      '백그라운드에서 주기적으로 GitHub Releases를 확인합니다';

  @override
  String get settingsLinksHeading => '링크';

  @override
  String get settingsGitHubRepo => 'GitHub 저장소';

  @override
  String get settingsReleases => '릴리스';

  @override
  String get settingsReleasesSubtitle => '빌드 다운로드 및 릴리스 노트 보기';

  @override
  String get settingsReportIssue => '문제 신고';

  @override
  String get settingsReportIssueSubtitle => 'GitHub에서 버그 리포트 또는 기능 요청 제출';

  @override
  String get settingsReCheckShizuku => 'Shizuku 상태 다시 확인';

  @override
  String get ambienceOff => '끄기';

  @override
  String get ambienceSolid => '단색';

  @override
  String get ambienceGradient => '그라데이션';

  @override
  String get ambienceBlur => '흐림';

  @override
  String get tvModeAuto => '자동';

  @override
  String get tvModeOn => '켜기';

  @override
  String get tvModeOff => '끄기';

  @override
  String get detailAddTracks => '트랙 추가';

  @override
  String get detailClearFilter => '필터 지우기';

  @override
  String get detailClonePlaylist => '플레이리스트 복제…';

  @override
  String get detailFilterPlaylist => '플레이리스트 필터링…';

  @override
  String get detailFilterTracks => '트랙 필터링…';

  @override
  String get detailMoreOptions => '더 많은 옵션…';

  @override
  String get detailPlaylistTools => '플레이리스트 도구';

  @override
  String get detailRemoveDuplicates => '중복 제거';

  @override
  String get detailSavePlaylist => '플레이리스트 저장';

  @override
  String get detailSimilarArtists => '비슷한 아티스트';

  @override
  String get detailSinglesAndEps => '싱글 및 EP';

  @override
  String get detailSortAndSaveOrder => '정렬 및 순서 저장…';

  @override
  String get detailPlaylistEmpty => '이 플레이리스트에는 아직 트랙이 없습니다.';

  @override
  String get detailTopSongs => '인기 곡';

  @override
  String get detailTrackOptions => '트랙 옵션';

  @override
  String get detailUndo => '실행 취소';

  @override
  String get lyricsAddOrEdit => '가사 추가 / 편집';

  @override
  String get lyricsBilingual => '이중 언어';

  @override
  String get lyricsCopyLine => '줄 복사';

  @override
  String get lyricsCopyQuote => '공유용 인용문 복사';

  @override
  String get lyricsLoadError => '가사를 불러올 수 없습니다';

  @override
  String get lyricsFollow => '따라가기';

  @override
  String get lyricsInstrumental => '연주곡';

  @override
  String get lyricsOptions => '가사 옵션';

  @override
  String get lyricsTrack => '가사 트랙';

  @override
  String get lyricsNoneFound => '가사를 찾을 수 없습니다';

  @override
  String get lyricsNoTrackPlaying => '재생 중인 트랙 없음';

  @override
  String get lyricsOpenSyncedEditor => '동기화 가사 편집기 열기';

  @override
  String get lyricsInstrumentalNotice => '소스에 이 녹음이 연주곡으로 표시되어 있습니다.';

  @override
  String get lyricsStartPlayingHint => '트랙을 재생하면 동기화 가사를 불러옵니다.';

  @override
  String get lyricsTapToReset => '탭하여 초기화';

  @override
  String get lyricsTimingOffset => '타이밍 오프셋 (트랙별 저장)';

  @override
  String get trackInfoTitle => '트랙 정보 및 크레딧';

  @override
  String get trackInfoAudioSpecs => '오디오 사양';

  @override
  String get trackInfoFormat => '형식';

  @override
  String get trackInfoBitrate => '비트레이트';

  @override
  String get trackInfoResolution => '해상도';

  @override
  String get trackInfoChannels => '채널';

  @override
  String get trackInfoDuration => '재생 시간';

  @override
  String get trackInfoFileSize => '파일 크기';

  @override
  String get trackInfoFilePath => '파일 경로';

  @override
  String get trackInfoMetadata => '메타데이터';

  @override
  String get trackInfoTrackDisc => '트랙 / 디스크';

  @override
  String get trackInfoYear => '연도';

  @override
  String get trackInfoBpm => 'BPM';

  @override
  String get trackInfoGenres => '장르';

  @override
  String get trackInfoMoods => '분위기';

  @override
  String get trackInfoPlayCount => '재생 횟수';

  @override
  String get trackInfoLastPlayed => '마지막 재생';

  @override
  String get trackInfoAverageRating => '평균 평점';

  @override
  String get trackInfoReplayGainTrack => 'ReplayGain (트랙)';

  @override
  String get trackInfoReplayGainAlbum => 'ReplayGain (앨범)';

  @override
  String get trackInfoCredits => '크레딧 및 라이너 노트';

  @override
  String get trackInfoComposer => '작곡가';

  @override
  String get trackInfoComment => '설명';

  @override
  String get trackInfoNoDetails => '세부 정보 없음';

  @override
  String get eqTitle => '이퀄라이저 및 오디오 DSP';

  @override
  String get eq10Band => '10밴드 이퀄라이저';

  @override
  String get eqAudiophileDsp => '오디오파일 DSP';

  @override
  String get eqPreset => '프리셋';

  @override
  String get eqSavePreset => '프리셋 저장…';

  @override
  String get eqSavePresetTitle => 'EQ 프리셋 저장';

  @override
  String get eqSavePresetSubtitle => '현재 10밴드 EQ 커브와 프리앰프를 저장합니다';

  @override
  String get eqPreamp => '프리앰프';

  @override
  String get eqExclusiveMode => '독점 / 비트퍼펙트 오디오 모드';

  @override
  String get eqExclusiveModeSubtitle =>
      '비트퍼펙트 출력을 위해 소프트웨어 EQ, DSP, ReplayGain, 크로스페이드, 재생 속도 및 비주얼라이저를 우회합니다';

  @override
  String get eqExclusiveModeBypassNotice =>
      '비트퍼펙트 출력 활성: 소프트웨어 EQ, DSP 필터, ReplayGain, 크로스페이드, 재생 속도 및 비주얼라이저가 우회됩니다. 앱 볼륨을 100%로 유지하고 DAC에서 볼륨을 조절하세요.';

  @override
  String get eqExclusiveModeLinuxHint =>
      'Linux: PipeWire가 기본 샘플레이트의 무손실 PCM을 그대로 수신합니다. 직접 하드웨어 독점 잠금을 사용하려면 설정 → 재생 → 오디오 출력 장치에서 ALSA 장치를 선택하세요.';

  @override
  String get eqMonoDownmix => '모노 다운믹스';

  @override
  String get eqMonoDownmixSubtitle => '좌우 채널을 동일하게 합쳐 모노로 출력합니다';

  @override
  String get eqStereoBalance => '좌/우 스테레오 밸런스';

  @override
  String get eqPitchShift => '피치 시프트';

  @override
  String get eqSkipSilence => '무음 구간 건너뛰기';

  @override
  String get sessionTitle => '함께 듣기 세션';

  @override
  String get sessionRefresh => '세션 새로고침';

  @override
  String get sessionListenHere => '이 기기에서 듣기';

  @override
  String get sessionListenHereSubtitle => '이 기기에서도 동기화된 오디오를 함께 재생합니다';

  @override
  String get sessionShareTitle => '세션 공유 (함께 듣기)';

  @override
  String get sessionShareSubtitle => '이 서버의 다른 사용자가 코드로 참여할 수 있도록 허용합니다';

  @override
  String get sessionShowInDiscord => 'Discord RPC에 표시';

  @override
  String get sessionGuestAccess => '게스트 접근';

  @override
  String get sessionJoinCode => '참여 코드';

  @override
  String get sessionJoin => '참여';

  @override
  String get sessionLeave => '나가기';

  @override
  String get sessionLeaveFull => '세션 나가기';

  @override
  String get sessionJoinRemoteGuest => '게스트로 원격 함께 듣기 참여';

  @override
  String get sessionJoinAsGuestTitle => '게스트로 함께 듣기 참여';

  @override
  String get sessionJoinAsGuestAction => '게스트로 참여';

  @override
  String get sessionDisplayName => '표시 이름';

  @override
  String get sessionGuestNotice => '임시 게스트 세션 — 서버 계정이 저장되지 않습니다.';

  @override
  String get sessionControl => '제어 권한';

  @override
  String get sessionListenOnly => '청취 전용';

  @override
  String get sessionFullQueue => '전체 대기열 제어';

  @override
  String get playlistEdit => '플레이리스트 편집';

  @override
  String get playlistClone => '플레이리스트 복제';

  @override
  String get playlistDeleteConfirm => '플레이리스트를 삭제할까요?';

  @override
  String get playlistDescription => '설명';

  @override
  String get playlistDescriptionOptional => '설명 (선택 사항)';

  @override
  String get playlistPublic => '공개 플레이리스트';

  @override
  String get playlistImport => '가져오기';

  @override
  String get playlistDuplicateTracks => '중복 트랙';

  @override
  String get playlistAddAnyway => '그래도 추가';

  @override
  String get playlistInPlaylist => '플레이리스트에 있음';

  @override
  String get playlistAscending => '오름차순';

  @override
  String get playlistDescending => '내림차순';

  @override
  String get playlistAppendTracks => '트랙 추가';

  @override
  String get playlistReplaceTracks => '트랙 교체';

  @override
  String get playlistNoDuplicates => '중복된 트랙이 없습니다';

  @override
  String get smartPlaylistTemplates => '템플릿:';

  @override
  String get smartPlaylistAddRule => '규칙 추가';

  @override
  String get smartPlaylistAddGroup => '규칙 그룹 추가';

  @override
  String get smartPlaylistAllAnd => '모두 일치 (AND)';

  @override
  String get smartPlaylistAnyOr => '하나라도 일치 (OR)';

  @override
  String get smartPlaylistField => '필드';

  @override
  String get smartPlaylistOperator => '연산자';

  @override
  String get smartPlaylistValue => '값';

  @override
  String get smartPlaylistMaxItems => '최대 항목 수';

  @override
  String get smartPlaylistYes => '예';

  @override
  String get smartPlaylistNo => '아니요';

  @override
  String get sharesTitle => '공유';

  @override
  String get sharesCreateLink => '공유 링크 만들기';

  @override
  String get sharesEditShare => '공유 편집';

  @override
  String get sharesDeleteShare => '공유 삭제';

  @override
  String get sharesDeleteConfirm => '공유를 삭제할까요?';

  @override
  String get sharesCopyUrl => 'URL 복사';

  @override
  String get sharesShowQr => 'QR 코드 표시';

  @override
  String get sharesExpires => '만료';

  @override
  String get sharesNever => '만료 안 함';

  @override
  String get sharesIn24Hours => '24시간 후';

  @override
  String get sharesIn7Days => '7일 후';

  @override
  String get sharesIn30Days => '30일 후';

  @override
  String get sharesPasswordOptional => '비밀번호 (선택 사항)';

  @override
  String get sharesLeaveBlankOpen => '공개 링크로 만들려면 비워 두세요';

  @override
  String get sharesRemovePassword => '비밀번호 보호 해제';

  @override
  String get sharesUpdated => '공유가 업데이트되었습니다';

  @override
  String get sleepTimerEndOfTrack => '현재 트랙 종료 시';

  @override
  String get sleepTimerTurnOff => '타이머 끄기';

  @override
  String get paletteGoHome => '홈으로 이동';

  @override
  String get paletteGoLibrary => '라이브러리로 이동';

  @override
  String get paletteGoPlaylists => '플레이리스트로 이동';

  @override
  String get paletteGoDownloads => '다운로드로 이동';

  @override
  String get paletteGoSettings => '설정으로 이동';

  @override
  String get palettePlayPause => '재생 / 일시정지';

  @override
  String get paletteNextTrack => '다음 트랙';

  @override
  String get palettePreviousTrack => '이전 트랙';

  @override
  String get paletteToggleShuffle => '셔플 전환';

  @override
  String get paletteCycleRepeat => '반복 모드 전환';

  @override
  String get paletteCancelSleepTimer => '취침 타이머 취소';

  @override
  String get paletteCycleTheme => '색상 테마 전환';

  @override
  String get paletteCycleLayout => '플레이어 레이아웃 전환';

  @override
  String get paletteBookmarks => '북마크';

  @override
  String get paletteKeyboardShortcuts => '키보드 단축키';

  @override
  String get podcastsTitle => '팟캐스트';

  @override
  String get podcastsSubtitle => '구독을 관리하고 에피소드를 다운로드하여 청취하세요';

  @override
  String get podcastsSubscribe => '구독';

  @override
  String get podcastsSubscribeTitle => '팟캐스트 구독';

  @override
  String get podcastsRssFeedUrl => 'RSS 피드 URL';

  @override
  String get podcastsNoSubscriptions => '구독 중인 팟캐스트 없음';

  @override
  String get podcastsNoEpisodes => '이 채널에 아직 이용 가능한 에피소드가 없습니다.';

  @override
  String get podcastsNoRecentEpisodes => '최근 팟캐스트 에피소드 없음';

  @override
  String get podcastsPlayEpisode => '에피소드 재생';

  @override
  String get podcastsDownloadEpisode => '서버에 에피소드 다운로드';

  @override
  String get podcastsDeleteChannel => '채널 삭제';

  @override
  String get podcastsDeleteEpisode => '에피소드 삭제';

  @override
  String get podcastsUnsubscribe => '채널 구독 취소';

  @override
  String get podcastsRefreshAll => '서버의 모든 팟캐스트 새로고침';

  @override
  String get radioTitle => '인터넷 라디오';

  @override
  String get radioSubtitle => '서버에 설정된 실시간 인터넷 라디오 방송국을 스트리밍합니다';

  @override
  String get radioAddStation => '방송국 추가';

  @override
  String get radioEditStation => '방송국 편집';

  @override
  String get radioDeleteStation => '라디오 방송국 삭제';

  @override
  String get radioNoStations => '인터넷 라디오 방송국 없음';

  @override
  String get radioNoStationsHint => '스트림 URL을 추가하여 실시간 라디오 청취를 시작하세요.';

  @override
  String get radioStationName => '방송국 이름';

  @override
  String get radioStreamUrl => '스트림 URL';

  @override
  String get radioHomepageUrl => '홈페이지 URL (선택 사항)';

  @override
  String get radioPlayStation => '방송국 재생';

  @override
  String get radioRefreshStations => '방송국 새로고침';

  @override
  String get radioLiveBadge => '라이브';

  @override
  String get tagEditorOpenTagging => '태그 편집 열기';

  @override
  String get tagEditorArtists => '아티스트';

  @override
  String get tagEditorAlbumArtists => '앨범 아티스트';

  @override
  String get tagEditorAlbumTitle => '앨범 제목';

  @override
  String get tagEditorGenre => '장르';

  @override
  String get tagEditorTrack => '트랙';

  @override
  String get tagEditorTrackTotal => '전체 트랙 수';

  @override
  String get tagEditorDisc => '디스크';

  @override
  String get tagEditorDiscTotal => '전체 디스크 수';

  @override
  String get tagEditorLabel => '레이블';

  @override
  String get tagEditorAutoTagBeets => 'Beets로 자동 태그';

  @override
  String get tagEditorAutoTagAlbumBeets => 'Beets로 앨범 자동 태그';

  @override
  String get tagEditorAutoTagArtistBeets => 'Beets로 아티스트 자동 태그';

  @override
  String get tagEditorNewArtistName => '새 아티스트 이름';

  @override
  String get uploadFilesTitle => '파일 업로드';

  @override
  String get uploadAddFiles => '파일 추가';

  @override
  String get uploadAddFolder => '폴더 추가';

  @override
  String get uploadBrowse => '찾아보기';

  @override
  String get uploadDestination => '업로드 대상';

  @override
  String get uploadDestinationFolder => '대상 폴더';

  @override
  String get uploadServerDefault => '서버 기본값';

  @override
  String get uploadYourLibrary => '내 업로드 라이브러리';

  @override
  String get uploadPrivate => '비공개';

  @override
  String get uploadVisibleToAll => '모두에게 공개';

  @override
  String get uploadDropHint => '업로드할 오디오 파일 또는 폴더를 끌어다 놓으세요';

  @override
  String get uploadNoFilesQueued => '대기 중인 파일이 아직 없습니다';

  @override
  String get uploadScan => '스캔';

  @override
  String get authServers => '서버';

  @override
  String get authAddServer => '서버 추가';

  @override
  String get authEditServer => '서버 편집';

  @override
  String get settingsReplayGainPreAmp => 'ReplayGain 프리앰프';

  @override
  String get settingsCrossfade => '크로스페이드';

  @override
  String get settingsMobileDataQuality => '모바일 데이터 음질';

  @override
  String get settingsDownloadsFolder => '다운로드 폴더';

  @override
  String get settingsMetadataLyricsCache => '메타데이터 및 가사 캐시';

  @override
  String get settingsAppUpdates => '앱 업데이트';

  @override
  String get settingsCheckForUpdates => '업데이트 확인';

  @override
  String get admTabOverview => '개요';

  @override
  String get admTabUsers => '사용자';

  @override
  String get admTabKeys => '키';

  @override
  String get admTabTagger => '태거';

  @override
  String get admTabSonic => '음향 분석';

  @override
  String get admTabTranscode => '트랜스코드';

  @override
  String get admTabLogs => '로그';

  @override
  String get admNoActiveServerConnected => '연결된 활성 서버가 없습니다.';

  @override
  String get admNoActiveOnzokuServer => '연결된 활성 Onzoku 서버가 없습니다.';

  @override
  String get admExitAdmin => '관리자 종료';

  @override
  String get admTitle => 'Onzoku 관리';

  @override
  String get admHeaderAdminBadge => '관리자';

  @override
  String get admLiveScanStatus => '실시간 스캔 상태';

  @override
  String get admManageScans => '스캔 관리';

  @override
  String get admScanningInProgress => '스캔 진행 중';

  @override
  String get admScanPaused => '스캔 일시정지됨';

  @override
  String get admIdle => '유휴';

  @override
  String get admLastCompletedScan => '마지막 완료된 스캔';

  @override
  String get admServerInfo => '서버 정보';

  @override
  String get admVersion => '버전';

  @override
  String get admCommit => '커밋';

  @override
  String get admBuilt => '빌드 일시';

  @override
  String get admUptime => '가동 시간';

  @override
  String get admStorageTranscodeRuntime => '저장소 및 트랜스코드 런타임';

  @override
  String get admDatabaseEngine => '데이터베이스 엔진';

  @override
  String get admSearchIndexFts => '검색 인덱스 (FTS)';

  @override
  String admFtsHealthy(int rows, int total) {
    return '정상 ($rows/$total)';
  }

  @override
  String admFtsDrift(int rows, int total) {
    return '불일치 ($rows/$total)';
  }

  @override
  String admNotFoundWithPath(String path) {
    return '찾을 수 없음 ($path)';
  }

  @override
  String get admLibraryTotals => '라이브러리 합계';

  @override
  String get admLibraries => '라이브러리';

  @override
  String get admTracks => '트랙';

  @override
  String get admMediaSize => '미디어 크기';

  @override
  String get admTotalDuration => '총 재생 시간';

  @override
  String get admScannerAndLibraries => '스캐너 및 라이브러리';

  @override
  String get admAddLibrary => '라이브러리 추가';

  @override
  String get admTriggerScan => '스캔 실행';

  @override
  String get admNoLibrariesRegistered => '등록된 라이브러리가 없습니다.';

  @override
  String admRemoveLibraryConfirmTitle(String name) {
    return '\"$name\"을(를) 제거할까요?';
  }

  @override
  String admRemoveLibraryConfirmBody(String path) {
    return 'Onzoku에서 $path 등록을 해제합니다. 디스크의 오디오 파일은 유지됩니다.';
  }

  @override
  String get admScanStateScanning => '스캔 중';

  @override
  String admLibraryStatsSummary(
    int songs,
    int albums,
    int artists,
    String size,
  ) {
    return '트랙 $songs개 · 앨범 $albums개 · 아티스트 $artists명 · $size';
  }

  @override
  String get admForceRescan => '강제 다시 스캔';

  @override
  String get admAddMusicLibraryTitle => '음악 라이브러리 추가';

  @override
  String get admServerDirectoryPath => '서버 디렉터리 경로';

  @override
  String get admRoleAdmin => '관리자';

  @override
  String get admRoleStream => '스트리밍';

  @override
  String get admRoleUpload => '업로드';

  @override
  String get admRoleJukebox => '주크박스';

  @override
  String get admRoleChat => '채팅';

  @override
  String get admRoleCoverArt => '커버 아트';

  @override
  String get admPasswordRequiredToCreateUser => '사용자를 생성하려면 비밀번호가 필요합니다.';

  @override
  String admCopiedToClipboard(String label) {
    return '$label이(가) 클립보드에 복사되었습니다.';
  }

  @override
  String admCopyLabel(String label) {
    return '$label 복사';
  }

  @override
  String get admPasswordResetLinkReady => '비밀번호 재설정 링크 준비 완료';

  @override
  String get admInviteLinkReady => '초대 링크 준비 완료';

  @override
  String admResetLinkDescription(String username) {
    return '$username님이 새 비밀번호를 설정할 수 있도록 이 일회용 링크를 공유하세요.';
  }

  @override
  String admInviteLinkDescription(String username) {
    return '$username님이 직접 비밀번호를 설정하고 로그인할 수 있도록 이 일회용 링크를 공유하세요.';
  }

  @override
  String get admWebSetupUrl => '웹 설정 URL';

  @override
  String get admKikiteAppLink => 'Kikite 앱 링크';

  @override
  String get admSingleUseLinkExpires => '일회용 링크 · 72시간 후 만료됩니다.';

  @override
  String admDeleteUserConfirmTitle(String username) {
    return '\"$username\"을(를) 삭제할까요?';
  }

  @override
  String get admDeleteUserConfirmBody => '이 계정과 서버의 세션/플레이리스트를 제거합니다.';

  @override
  String admUsersCountTitle(int count) {
    return '사용자 ($count)';
  }

  @override
  String get admAddUser => '사용자 추가';

  @override
  String get admNoUsersReturned => '반환된 사용자가 없습니다.';

  @override
  String get admUserBadgeAdmin => '관리자';

  @override
  String get admUserBadgeUser => '사용자';

  @override
  String admMaxBitrateShort(int bitrate) {
    return '최대 ${bitrate}k';
  }

  @override
  String admLastSeenDate(String date) {
    return '마지막 접속 $date';
  }

  @override
  String get admEditUser => '사용자 편집';

  @override
  String get admDeleteUser => '사용자 삭제';

  @override
  String get admCreateUser => '사용자 생성';

  @override
  String admEditUsername(String username) {
    return '$username 편집';
  }

  @override
  String get admSendInviteLink => '일회용 초대 링크 보내기';

  @override
  String get admSendInviteLinkSubtitle =>
      '사용자가 직접 비밀번호를 설정합니다 (수동으로 비밀번호를 설정하려면 체크 해제)';

  @override
  String get admNewPasswordHint => '새 비밀번호 (유지하려면 비워 두세요)';

  @override
  String get admGeneratePasswordResetLink => '비밀번호 재설정 링크 생성';

  @override
  String get admEmailOptional => '이메일 (선택 사항)';

  @override
  String get admMaxBitrateKbpsHint => '최대 비트레이트 kbps (0 = 무제한)';

  @override
  String get admPermissionsHeader => '권한';

  @override
  String get admLibrariesHeader => '라이브러리';

  @override
  String get admCreateAndGenerateLink => '생성 및 링크 만들기';

  @override
  String get admKeyLabelRequired => '키 이름이 필요합니다.';

  @override
  String get admCopyApiKeyNow => '지금 API 키를 복사하세요 (한 번만 표시됩니다):';

  @override
  String get admCreateApiKey => 'API 키 생성';

  @override
  String get admApiKeyLabelHint => 'Kikite 웹';

  @override
  String get admCurrentUser => '현재 사용자';

  @override
  String get admNeverExpires => '만료 안 함';

  @override
  String get admExpiry30Days => '30일';

  @override
  String get admExpiry90Days => '90일';

  @override
  String get admExpiry1Year => '1년';

  @override
  String get admGenerateKey => '키 생성';

  @override
  String admActiveKeysCountTitle(int count) {
    return '활성 키 ($count)';
  }

  @override
  String get admNoApiKeysCreated => '생성된 API 키가 없습니다.';

  @override
  String admKeyCreatedDate(String date) {
    return '생성일 $date';
  }

  @override
  String admKeyExpiresDate(String date) {
    return '만료일 $date';
  }

  @override
  String get admKeyNoExpiry => '만료 없음';

  @override
  String get admRevoke => '폐기';

  @override
  String get admClearTranscodeCacheConfirmTitle => '트랜스코드 캐시를 지울까요?';

  @override
  String admClearTranscodeCacheConfirmBodyWithStats(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '서버에서 캐시된 트랜스코드 파일 $count개($size)를 제거합니다.',
      one: '서버에서 캐시된 트랜스코드 파일 1개($size)를 제거합니다.',
    );
    return '$_temp0';
  }

  @override
  String get admClearTranscodeCacheConfirmBodyDefault =>
      '서버에서 캐시된 트랜스코드 오디오 파일을 모두 제거합니다.';

  @override
  String get admClearCache => '캐시 지우기';

  @override
  String admClearedTranscodeCacheSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '캐시된 트랜스코드 파일 $count개를 지웠습니다.',
      one: '캐시된 트랜스코드 파일 1개를 지웠습니다.',
    );
    return '$_temp0';
  }

  @override
  String admFailedToClearCache(String error) {
    return '캐시 지우기 실패: $error';
  }

  @override
  String admTranscodeProfilesCountTitle(int count) {
    return '트랜스코드 프로필 ($count)';
  }

  @override
  String get admNewProfile => '새 프로필';

  @override
  String get admNoProfilesReturned => '반환된 프로필이 없습니다.';

  @override
  String admTranscodeProfileBitrateTitle(String format, int bitrate) {
    return '$format · $bitrate kbps';
  }

  @override
  String admTranscodeProfileLosslessTitle(String format) {
    return '$format · 무손실 / 복사';
  }

  @override
  String admProfileBuiltIn(String id) {
    return '$id · 기본 제공';
  }

  @override
  String admProfileCustom(String id) {
    return '$id · 사용자 지정';
  }

  @override
  String get admDeleteProfile => '프로필 삭제';

  @override
  String admUserClientOverridesCountTitle(int count) {
    return '사용자 및 클라이언트 재정의 ($count)';
  }

  @override
  String get admAddOverride => '재정의 추가';

  @override
  String get admNoOverridesConfigured =>
      '사용자별 또는 클라이언트별 트랜스코드 재정의가 설정되지 않았습니다.';

  @override
  String get admAllClients => '모든 클라이언트';

  @override
  String admTranscodeOverrideFormatBitrate(String format, int bitrate) {
    return '$format @ $bitrate kbps';
  }

  @override
  String get admTranscodeCacheFfmpegStatus => '트랜스코드 캐시 및 FFmpeg 상태';

  @override
  String get admRefreshTranscodeStats => '트랜스코드 통계 새로고침';

  @override
  String get admClearTranscodeCache => '트랜스코드 캐시 지우기';

  @override
  String admTranscodeStatsUnavailable(String error) {
    return '트랜스코드 통계를 사용할 수 없음: $error';
  }

  @override
  String get admNoTranscodeCacheData => '반환된 트랜스코드 캐시 데이터가 없습니다.';

  @override
  String get admAvailable => '사용 가능';

  @override
  String get admUnavailable => '사용 불가';

  @override
  String get admFfmpegPath => 'FFmpeg 경로';

  @override
  String get admCachedFiles => '캐시된 파일';

  @override
  String get admCacheDiskUsage => '캐시 디스크 사용량';

  @override
  String get admMaxConcurrentJobs => '최대 동시 작업 수';

  @override
  String get admCacheDirectory => '캐시 디렉터리';

  @override
  String get admCreateTranscodeProfile => '트랜스코드 프로필 생성';

  @override
  String get admBitrateKbpsCopyHint => '비트레이트 kbps (0 = 복사 / 무손실)';

  @override
  String get admSetUserClientOverride => '사용자/클라이언트 재정의 설정';

  @override
  String get admClientNameBlankHint => '클라이언트 이름 (비워 두면 모든 클라이언트)';

  @override
  String get admClientNameExampleHint => 'Kikite 모바일';

  @override
  String get admBitrateKbpsLabel => '비트레이트 kbps';

  @override
  String get admSaveOverride => '재정의 저장';

  @override
  String get admSettingsAppliedLive => '설정이 즉시 적용되었습니다.';

  @override
  String get admSavedAndAppliedLive => '저장되었으며 즉시 적용되었습니다.';

  @override
  String get admChangesApplyLiveNotice => '변경 사항은 Onzoku를 재시작하지 않고 즉시 적용됩니다.';

  @override
  String get admSaveChanges => '변경 사항 저장';

  @override
  String get admPublicAccess => '외부 접근';

  @override
  String get admPublicUrl => '공개 URL';

  @override
  String get admPublicUrlSubtitle =>
      '로컬 IP로 연결한 경우에도 Discord 커버 아트, 함께 듣기 링크, 공개 공유 및 초대에 사용됩니다.';

  @override
  String get admFederation => '연합';

  @override
  String get admEnableFederation => '연합 활성화';

  @override
  String get admEnableFederationSubtitle =>
      '연합 청취 세션과 서버 간 트랙 스트리밍을 허용합니다. 서버 기능을 자동으로 새로고침합니다.';

  @override
  String get admFederationEnabledLive => '연합이 즉시 활성화되었습니다.';

  @override
  String get admFederationDisabledLive => '연합이 즉시 비활성화되었습니다.';

  @override
  String get admAllowPrivateLanPeers => '사설 / LAN 피어 허용';

  @override
  String get admAllowPrivateLanPeersSubtitle =>
      'RFC1918, 루프백 및 로컬 네트워크 주소로의 연합 요청을 허용합니다';

  @override
  String get admPrivatePeerPolicyUpdatedLive => '사설 피어 정책이 즉시 업데이트되었습니다.';

  @override
  String get admFederationCacheSizeMb => '연합 캐시 크기 (MB)';

  @override
  String get admFederationCacheSizeSubtitle =>
      '프록시된 원격 트랙 및 커버 아트용 디스크 캐시 한도 (10–10240 MB)';

  @override
  String get admLibraryScannerAndWatcher => '라이브러리 스캐너 및 감시자';

  @override
  String get admWatchLibraryFolders => '라이브러리 폴더 감시';

  @override
  String get admWatchLibraryFoldersSubtitle =>
      '디스크에서 추가, 수정 또는 제거된 오디오 파일을 자동으로 감지합니다';

  @override
  String get admFolderWatcherEnabledLive => '폴더 감시가 즉시 활성화되었습니다.';

  @override
  String get admFolderWatcherDisabledLive => '폴더 감시가 즉시 비활성화되었습니다.';

  @override
  String get admWatchDebounceSeconds => '감시 디바운스 (초)';

  @override
  String get admWatchDebounceSubtitle =>
      '파일 시스템 이벤트가 안정된 후 증분 스캔을 시작할 때까지의 대기 시간 (1–300초)';

  @override
  String get admPeriodicScanInterval => '주기적 스캔 간격';

  @override
  String get admPeriodicScanIntervalSubtitle =>
      '30m, 6h, 24h 같은 Go 기간 문자열 (비워 두거나 0이면 비활성화)';

  @override
  String get admPeriodicScanIntervalHint => '예: 6h';

  @override
  String get admComputeReplayGain => '스캔 중 ReplayGain 계산';

  @override
  String get admComputeReplayGainSubtitle =>
      'ReplayGain 메타데이터가 없는 트랙의 음량 태그를 자동으로 계산합니다';

  @override
  String get admReplayGainSettingAppliedLive => 'ReplayGain 스캔 설정이 즉시 적용되었습니다.';

  @override
  String get admUploadsAndDiagnostics => '업로드 및 진단';

  @override
  String get admUploadFolder => '업로드 폴더';

  @override
  String get admUploadFolderSubtitle => '업로드된 오디오 파일과 압축 파일이 저장되는 서버 디렉터리 경로';

  @override
  String get admLogLevel => '로그 수준';

  @override
  String get admLogLevelSubtitle => '서버 로그 및 실시간 로그 탭의 런타임 상세 수준';

  @override
  String get admLogLevelDebug => '디버그';

  @override
  String get admLogLevelInfo => '정보';

  @override
  String get admLogLevelWarn => '경고';

  @override
  String admLogLevelSetTo(String level) {
    return '로그 수준이 $level(으)로 설정되었습니다.';
  }

  @override
  String get admUninstallSonicTitle => 'Sonic 분석기를 제거할까요?';

  @override
  String get admUninstallSonicBody =>
      '서버에서 관리하는 Sonic 분석기 가상 환경을 제거합니다. 음악 라이브러리 파일은 건드리지 않습니다.';

  @override
  String get admUninstall => '제거';

  @override
  String get admSonicUninstalled => 'Sonic 분석기가 제거되었습니다.';

  @override
  String admParallelWorkersUpdated(int count) {
    return '병렬 작업자 수가 $count(으)로 업데이트되었습니다.';
  }

  @override
  String get admInstallingEllipsis => '설치 중…';

  @override
  String get admAnalyzingEllipsis => '분석 중…';

  @override
  String get admInstalled => '설치됨';

  @override
  String get admNotInstalled => '설치되지 않음';

  @override
  String get admSonicAnalyzer => 'Sonic 분석기';

  @override
  String get admSonicAnalyzerSubtitle =>
      '라이브러리 전체에서 템포, 에너지, 밝기, 분위기 및 음향 지문을 추출합니다.';

  @override
  String get admRefreshStatus => '상태 새로고침';

  @override
  String get admStatusAndActions => '상태 및 작업';

  @override
  String get admStatus => '상태';

  @override
  String get admMissing => '누락됨';

  @override
  String admTracksAnalyzedProgress(String analyzed, String total) {
    return '$analyzed / $total 트랙 분석됨';
  }

  @override
  String get admInstallingSonicVenv => '서버 가상 환경에 Sonic 분석기를 설치하는 중…';

  @override
  String admMissingServerDepsSonic(int count, String deps) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '서버 종속성이 누락되었습니다: $deps. Sonic 분석기를 사용하려면 서버에 설치하세요.',
      one: '서버 종속성이 누락되었습니다: $deps. Sonic 분석기를 사용하려면 서버에 설치하세요.',
    );
    return '$_temp0';
  }

  @override
  String get admSonicInstallStarted => 'Sonic 분석기 설치를 시작했습니다.';

  @override
  String get admInstallSonicAnalyzer => 'Sonic 분석기 설치';

  @override
  String get admSonicAnalysisStopped => 'Sonic 분석이 중지되었습니다.';

  @override
  String get admStop => '중지';

  @override
  String get admSonicAnalysisStarted => 'Sonic 분석을 시작했습니다.';

  @override
  String get admAnalyzeNew => '새 트랙 분석';

  @override
  String get admFullSonicReanalysisStarted => '전체 Sonic 재분석을 시작했습니다.';

  @override
  String get admReanalyzeAll => '모두 다시 분석';

  @override
  String get admConfiguration => '구성';

  @override
  String get admAutoAnalyzeAfterScan => '스캔 후 자동 분석';

  @override
  String get admAutoAnalyzeAfterScanSubtitle =>
      '라이브러리 스캔이 완료되면 새 트랙의 음향 특성을 자동으로 추출합니다.';

  @override
  String get admAutoAnalyzeEnabled => '스캔 후 자동 분석이 활성화되었습니다.';

  @override
  String get admAutoAnalyzeDisabled => '스캔 후 자동 분석이 비활성화되었습니다.';

  @override
  String get admParallelWorkers => '병렬 작업자';

  @override
  String get admParallelWorkersSubtitle => '라이브러리 분석 시 동시에 실행되는 분석기 프로세스 수입니다.';

  @override
  String admWorkersOfCores(int max, int active) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: '$max코어 중 $active개',
      one: '1코어 중 $active개',
    );
    return '$_temp0';
  }

  @override
  String get admDecreaseWorkers => '작업자 수 줄이기';

  @override
  String get admIncreaseWorkers => '작업자 수 늘리기';

  @override
  String get admPerLibrarySonicStatsTitle => '라이브러리별 Sonic 통계 및 분석';

  @override
  String admSonicStatsSummaryWithProgress(
    String analyzed,
    String total,
    int percent,
  ) {
    return '$analyzed / $total 트랙 분석됨 ($percent%). 상세한 BPM, 에너지, 분위기 분포 및 라이브러리별 분석은 Onzoku 관리자 → 음향 분석에서 확인할 수 있습니다.';
  }

  @override
  String get admSonicStatsSummaryDefault =>
      '상세한 BPM, 에너지, 분위기 분포 및 라이브러리별 분석은 Onzoku 관리자 → 음향 분석에서 확인할 수 있습니다.';

  @override
  String get admOpenSonic => '음향 분석 열기';

  @override
  String get admInstallLog => '설치 로그';

  @override
  String get admUninstallBeetsTitle => 'Beets 태거를 제거할까요?';

  @override
  String get admUninstallBeetsBody =>
      '서버에서 관리하는 Beets 가상 환경을 제거합니다. 음악 라이브러리 파일은 건드리지 않습니다.';

  @override
  String get admTaggerSettingsSaved => '태거 설정이 저장되었습니다';

  @override
  String get admBeetsBackend => 'Beets 백엔드';

  @override
  String get admRefreshTagger => '태거 새로고침';

  @override
  String get admPython3Ready => 'Python 3 준비됨';

  @override
  String get admPython3Missing => 'Python 3 없음';

  @override
  String get admFpcalcReady => 'fpcalc 준비됨';

  @override
  String get admFpcalcMissing => 'fpcalc 없음';

  @override
  String get admInstallingBeetsEllipsis => 'Beets 설치 중…';

  @override
  String admBeetsVersion(String version) {
    return 'Beets $version';
  }

  @override
  String get admBeetsInstalled => 'Beets 설치됨';

  @override
  String get admBeetsNotInstalled => 'Beets 설치되지 않음';

  @override
  String get admInstallingBeetsVenv => '서버 가상 환경에 Beets를 설치하는 중…';

  @override
  String get admWorkingEllipsis => '작업 중…';

  @override
  String get admUninstallBeets => 'Beets 제거';

  @override
  String get admInstallBeets => 'Beets 설치';

  @override
  String get admTaggerSettings => '태거 설정';

  @override
  String get admAutoTagUploads => '업로드 자동 태그';

  @override
  String get admAutoTagUploadsSubtitle => '새로 업로드된 트랙을 Beets로 자동 식별합니다';

  @override
  String get admAlwaysReview => '항상 검토';

  @override
  String get admAlwaysReviewSubtitle => '태그를 기록하기 전에 모든 일치 항목을 검토 대기열에 보관합니다';

  @override
  String get admOrganizeFiles => '파일 정리';

  @override
  String get admOrganizeFilesSubtitle => '적용 시 경로 템플릿을 사용하여 파일 이름을 바꾸고 이동합니다';

  @override
  String get admFetchCoverArt => '커버 아트 가져오기';

  @override
  String get admFetchCoverArtSubtitle => '가능한 경우 앨범 아트워크를 다운로드하여 포함합니다';

  @override
  String get admAcoustIdFingerprinting => 'AcoustID 지문 인식';

  @override
  String get admAcoustIdFingerprintingSubtitle =>
      '태그가 없는 오디오에 fpcalc 음향 지문을 사용합니다';

  @override
  String get admPathTemplate => '경로 템플릿';

  @override
  String get admPreview => '미리보기';

  @override
  String get admLibraryTaggingReviewQueue => '라이브러리 태깅 및 검토 대기열';

  @override
  String get admLibraryTaggingReviewQueueBody =>
      'Onzoku 관리자 → 태깅에서 대기 중인 Beets 일치 항목을 검토하고 곡, 앨범 또는 아티스트 태그를 편집하세요.';

  @override
  String get admDownloadedOnzokuLog => 'onzoku.log 다운로드됨';

  @override
  String admSavedLogsToPath(String path) {
    return '$path에 로그를 저장했습니다';
  }

  @override
  String admLogDownloadFailed(String error) {
    return '로그 다운로드 실패: $error';
  }

  @override
  String get admFilterTextHint => '텍스트 필터링…';

  @override
  String get admRefreshLogs => '로그 새로고침';

  @override
  String get admNoMatchingLogEntries => '일치하는 로그 항목이 없습니다.';

  @override
  String admLogRingBufferFooter(int capacity, int showing) {
    return '링 버퍼 용량: $capacity줄 · $showing개 표시 중';
  }

  @override
  String get admMgrUploadLabel => '업로드 및 수집';

  @override
  String get admMgrUploadSubtitle => '오디오 파일, 압축 파일 업로드 및 라이브러리로 가져오기';

  @override
  String get admMgrUploadDescription =>
      '음악 파일이나 압축 파일을 Onzoku 서버로 직접 업로드하고 라이브러리 또는 Beets 태깅 파이프라인으로 전달합니다.';

  @override
  String get admMgrTaggingLabel => '태깅 및 Beets';

  @override
  String get admMgrTaggingSubtitle => 'Beets 검토 대기열, 트랙별 차이 비교 및 라이브러리 태그 편집기';

  @override
  String get admMgrTaggingDescription =>
      '일치하는 Beets 후보를 트랙별 전체 태그 차이로 검토하고, 가져오기를 자동 태그하며, 곡·앨범·아티스트의 메타데이터를 편집합니다.';

  @override
  String get admMgrSonicLabel => '음향 분석';

  @override
  String get admMgrSonicSubtitle => '96차원 오디오 임베딩, 분위기/BPM 통계 및 라이브러리 분석';

  @override
  String get admMgrSonicDescription =>
      '라이브러리의 음향 분석 현황(분위기, BPM, 에너지, 밝기)을 확인하고 Sonic 유사도 분석을 실행합니다.';

  @override
  String get admMgrLyricsLabel => '가사 및 동기화';

  @override
  String get admMgrLyricsSubtitle => '공급자 우선순위, 트랙 조회 추적 및 동기화 가사 편집기';

  @override
  String get admMgrLyricsDescription =>
      'Onzoku 가사 공급자를 구성하고, 조회 추적을 확인하며, 단어/줄 동기화 가사를 편집합니다.';

  @override
  String get admMgrIntegrationsLabel => '연동';

  @override
  String get admMgrIntegrationsSubtitle =>
      'ListenBrainz 스크로블링 및 MusicBrainz 보강';

  @override
  String get admMgrIntegrationsDescription =>
      '서버 측 ListenBrainz 스크로블링, 피드백 동기화 및 MusicBrainz 메타데이터 보강을 관리합니다.';

  @override
  String get admMgrDiscordLabel => 'Discord Presence';

  @override
  String get admMgrDiscordSubtitle => '서버 측 Discord 게이트웨이 Rich Presence';

  @override
  String get admMgrDiscordDescription =>
      '데스크톱 앱을 열지 않고도 Onzoku의 재생 상태를 Discord로 직접 표시합니다.';

  @override
  String get admMgrApiKeysLabel => 'API 키';

  @override
  String get admMgrApiKeysSubtitle => '개인 Onzoku API 키 생성 및 폐기';

  @override
  String get admMgrApiKeysDescription =>
      'Kikite 클라이언트 로그인, 외부 연동 및 자동화용 개인 API 키를 관리합니다.';

  @override
  String get admNotConnectedToOnzoku => 'Onzoku 서버에 연결되지 않음';

  @override
  String get admNotConnectedToOnzokuSubtitle =>
      '태깅, 업로드, Sonic 분석 및 서버 도구에 접근하려면 Onzoku 서버에 연결하세요.';

  @override
  String get admReturnToKikite => 'Kikite로 돌아가기';

  @override
  String get admBackToKikite => 'Kikite로 돌아가기';

  @override
  String get admBackToPlayer => '플레이어로 돌아가기';

  @override
  String get admUploadMusicFilesOrArchives => '음악 파일 또는 압축 파일 업로드';

  @override
  String admTargetLibrary(String name) {
    return '대상 라이브러리: $name';
  }

  @override
  String get admUploadMusicSubtitle =>
      '오디오 파일, 폴더 또는 zip/tar 압축 파일을 Onzoku로 전송합니다';

  @override
  String get admUploadNotEnabled => '이 서버의 내 계정에는 업로드 권한이 활성화되어 있지 않습니다';

  @override
  String get admReviewBeetsTaggingQueue => 'Beets 태깅 대기열 검토';

  @override
  String get admReviewBeetsTaggingQueueSubtitle =>
      '들어온 업로드를 확인하고 트랙별 태그 차이를 비교한 뒤 일치 항목을 적용합니다';

  @override
  String get admManagePersonalApiKeys => '개인 API 키 관리';

  @override
  String get admManagePersonalApiKeysSubtitle =>
      'Kikite 클라이언트 로그인 및 연동용 API 키를 생성하고 폐기합니다';

  @override
  String get miscAcceptInvite => '초대 수락';

  @override
  String miscActiveListenAlongTargetCode(String code) {
    return '활성 함께 듣기 대상 (코드: $code)';
  }

  @override
  String miscActiveListenersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '활성 청취자 $count명',
      one: '활성 청취자 1명',
    );
    return '$_temp0';
  }

  @override
  String get miscActiveSessions => '활성 세션';

  @override
  String get miscAddHeader => '헤더 추가';

  @override
  String get miscAddToPlaylistTitle => '플레이리스트에 추가';

  @override
  String get miscAddToQueueTitle => '대기열에 추가';

  @override
  String miscAddedItemToFavorites(String name) {
    return '\"$name\"을(를) 즐겨찾기에 추가했습니다';
  }

  @override
  String get miscAdvancedNetworking => '고급 네트워킹';

  @override
  String get miscAdvancedNetworkingSubtitle => 'LAN 페일오버, 사용자 지정 헤더, 자체 서명 TLS';

  @override
  String get miscAllLibraries => '모든 라이브러리';

  @override
  String get miscAlwaysReadyTvTarget => '상시 대기 TV 대상 세션';

  @override
  String get miscAlwaysReadyTvTargetSubtitle =>
      '휴대폰에서 이 TV로 바로 넘겨 재생할 수 있도록 단독 함께 듣기 세션을 자동 표시합니다';

  @override
  String get miscApiToken => 'API 토큰';

  @override
  String get miscApiTokenHelp =>
      '권장합니다. 서버 설정에서 API 키를 생성하세요. 모든 엔드포인트에서 작동합니다.';

  @override
  String get miscApiTokenUpper => 'API 토큰';

  @override
  String get miscAppLogsTitle => '앱 로그';

  @override
  String get miscApproveTv => 'TV 승인';

  @override
  String get miscApproveTvPairing => 'TV 페어링 승인';

  @override
  String get miscApproving => '승인 중…';

  @override
  String get miscAudioUpper => '오디오';

  @override
  String get miscAuthenticationUpper => '인증';

  @override
  String get miscBookmarkNoteHint => '예: 멋진 기타 솔로, 3장 이어서 듣기…';

  @override
  String miscBookmarkSavedAt(String position) {
    return '$position 위치에 북마크를 저장했습니다';
  }

  @override
  String get miscBookmarksSubtitle => '트랙, 오디오북, 믹스를 중단한 지점부터 바로 이어서 감상하세요';

  @override
  String get miscBrowseDownloads => '다운로드 탐색';

  @override
  String get miscBrowseMusic => '음악 탐색';

  @override
  String miscBulkAddedToFavorites(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개를 즐겨찾기에 추가했습니다.',
      one: '트랙 1개를 즐겨찾기에 추가했습니다.',
    );
    return '$_temp0';
  }

  @override
  String miscBulkAddedToQueue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개를 대기열에 추가했습니다.',
      one: '트랙 1개를 대기열에 추가했습니다.',
    );
    return '$_temp0';
  }

  @override
  String miscBulkPlayingNext(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개를 다음에 재생합니다.',
      one: '트랙 1개를 다음에 재생합니다.',
    );
    return '$_temp0';
  }

  @override
  String miscBulkQueuedForDownload(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개를 다운로드 대기열에 추가했습니다.',
      one: '트랙 1개를 다운로드 대기열에 추가했습니다.',
    );
    return '$_temp0';
  }

  @override
  String miscBulkRemovedFromFavorites(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개를 즐겨찾기에서 제거했습니다.',
      one: '트랙 1개를 즐겨찾기에서 제거했습니다.',
    );
    return '$_temp0';
  }

  @override
  String get miscCastAndAirPlay => '캐스트 및 AirPlay';

  @override
  String get miscCastPlaybackSubtitle => '스피커 또는 TV로 재생 캐스트';

  @override
  String get miscCastToDevice => '기기로 캐스트';

  @override
  String get miscCastingActive => '캐스팅 활성';

  @override
  String miscCastingToDevice(String deviceName) {
    return '$deviceName(으)로 캐스팅 중';
  }

  @override
  String get miscClearLogsTooltip => '로그 지우기';

  @override
  String get miscClearSearch => '검색 지우기';

  @override
  String get miscClearSelection => '선택 해제';

  @override
  String get miscClearedRating => '평점이 초기화되었습니다';

  @override
  String get miscClosePanel => '패널 닫기';

  @override
  String get miscCodeExpiredUpper => '코드 만료됨';

  @override
  String get miscCompleteSetupAndSignIn => '설정 완료 및 로그인';

  @override
  String get miscConfirmPassword => '비밀번호 확인';

  @override
  String get miscConnectMusicServer => '음악 서버에 연결';

  @override
  String get miscConnectOnzokuServer => 'Onzoku 서버 연결';

  @override
  String get miscConnectServer => '서버 연결';

  @override
  String get miscConnectedTapToManage => '연결됨 · 탭하여 관리';

  @override
  String get miscConnectingEllipsis => '연결 중…';

  @override
  String miscConnectionFailed(String error) {
    return '연결 실패: $error';
  }

  @override
  String miscControllingDevice(String deviceName) {
    return '\"$deviceName\" 제어 중';
  }

  @override
  String miscControllingRemote(String deviceName) {
    return '$deviceName 제어 중';
  }

  @override
  String miscCopiedAllLogsCount(int count) {
    return '로그 $count건을 클립보드에 복사했습니다';
  }

  @override
  String miscCopiedFilteredLogsCount(int count, String level) {
    return '$level 로그 $count건을 클립보드에 복사했습니다';
  }

  @override
  String get miscCopiedLogEntry => '로그 항목을 클립보드에 복사했습니다';

  @override
  String miscCopiedShareUrl(String url) {
    return '공유 URL 복사됨: $url';
  }

  @override
  String get miscCopyAllLogsTooltip => '모든 로그 복사';

  @override
  String get miscCopyCode => '코드 복사';

  @override
  String get miscCopyEntry => '항목 복사';

  @override
  String miscCopyFilteredLogsTooltip(String level) {
    return '$level 로그 복사';
  }

  @override
  String get miscCopyLink => '링크 복사';

  @override
  String miscCouldNotAccessDocumentsFolder(String error) {
    return '문서 폴더에 접근할 수 없습니다: $error';
  }

  @override
  String miscCouldNotDeleteBookmark(String error) {
    return '북마크를 삭제할 수 없습니다: $error';
  }

  @override
  String miscCouldNotLoadAlbumTracks(String error) {
    return '앨범 트랙을 불러올 수 없습니다: $error';
  }

  @override
  String miscCouldNotLoadArtist(String error) {
    return '아티스트를 불러올 수 없습니다: $error';
  }

  @override
  String get miscCouldNotLoadFromServer => '서버에서 불러올 수 없습니다';

  @override
  String get miscCouldNotLoadHandoffTrack => '핸드오프 링크에서 트랙을 불러올 수 없습니다.';

  @override
  String miscCouldNotLoadHomeFeed(String error) {
    return '홈 피드를 불러올 수 없습니다: $error';
  }

  @override
  String miscCouldNotLoadLibrary(String error) {
    return '라이브러리를 불러올 수 없습니다: $error';
  }

  @override
  String miscCouldNotLoadPlaylist(String error) {
    return '플레이리스트를 불러올 수 없습니다: $error';
  }

  @override
  String miscCouldNotOpenFolderPicker(String error) {
    return '폴더 선택기를 열 수 없습니다: $error';
  }

  @override
  String miscCouldNotPlayTrack(String error) {
    return '트랙을 재생할 수 없습니다: $error';
  }

  @override
  String miscCouldNotSaveBookmark(String error) {
    return '북마크를 저장할 수 없습니다: $error';
  }

  @override
  String miscCouldNotStartTvPairing(String error) {
    return 'TV 페어링을 시작할 수 없습니다: $error';
  }

  @override
  String miscCouldNotUpdateFavorite(String error) {
    return '즐겨찾기를 업데이트할 수 없습니다: $error';
  }

  @override
  String miscCouldNotUpdateFavorites(String error) {
    return '즐겨찾기를 업데이트할 수 없습니다: $error';
  }

  @override
  String get miscCurrentSession => '현재 세션';

  @override
  String get miscCustomHttpHeadersHelp =>
      'CF-Access-Client-Id 및 CF-Access-Client-Secret 같은 선택적 프록시 인증 헤더입니다.';

  @override
  String get miscCustomHttpHeadersUpper => '사용자 지정 HTTP 헤더';

  @override
  String get miscDeleteBookmark => '북마크 삭제';

  @override
  String get miscDeviceFallback => '기기';

  @override
  String get miscDevices => '기기';

  @override
  String miscDiscNumberUpper(int disc) {
    return '디스크 $disc';
  }

  @override
  String get miscDiscography => '디스코그래피';

  @override
  String get miscDismiss => '닫기';

  @override
  String get miscDownloadFormatAac192 => 'AAC · 192 kbps';

  @override
  String get miscDownloadFormatAac192Subtitle => '192 kbps AAC (.m4a)';

  @override
  String get miscDownloadFormatAac256 => 'AAC · 256 kbps';

  @override
  String get miscDownloadFormatAac256Subtitle => '256 kbps AAC (.m4a)';

  @override
  String get miscDownloadFormatFlac => 'FLAC · 무손실';

  @override
  String get miscDownloadFormatFlacSubtitle => '무손실 FLAC 트랜스코드';

  @override
  String get miscDownloadFormatMp3Kbps128 => 'MP3 · 128 kbps';

  @override
  String get miscDownloadFormatMp3Kbps128Subtitle =>
      '더 작은 다운로드 크기를 위한 128 kbps MP3';

  @override
  String get miscDownloadFormatMp3Kbps192 => 'MP3 · 192 kbps';

  @override
  String get miscDownloadFormatMp3Kbps192Subtitle => '192 kbps MP3';

  @override
  String get miscDownloadFormatMp3Kbps320 => 'MP3 · 320 kbps';

  @override
  String get miscDownloadFormatMp3Kbps320Subtitle => '최대 호환성을 위한 320 kbps MP3';

  @override
  String get miscDownloadFormatOpus128 => 'OPUS · 128 kbps';

  @override
  String get miscDownloadFormatOpus128Subtitle =>
      '오프라인 저장 공간 절약을 위한 컴팩트 128 kbps Opus';

  @override
  String get miscDownloadFormatOpus192 => 'OPUS · 192 kbps';

  @override
  String get miscDownloadFormatOpus192Subtitle => '고효율 192 kbps Opus';

  @override
  String get miscDownloadFormatOpus256 => 'OPUS · 256 kbps';

  @override
  String get miscDownloadFormatOpus256Subtitle => '원음에 가까운 256 kbps Opus';

  @override
  String get miscDownloadFormatOriginal => '원본 (무손실 / 소스)';

  @override
  String get miscDownloadFormatOriginalSubtitle => '트랜스코드 없이 원본 소스 파일 그대로 저장';

  @override
  String get miscDownloadFormatSameAsStreaming => '스트리밍 음질과 동일';

  @override
  String get miscDownloadFormatSameAsStreamingSubtitle =>
      '현재 활성 스트리밍 음질 설정을 따릅니다';

  @override
  String get miscEditShareLower => '공유 편집';

  @override
  String get miscEmailOptional => '이메일 (선택 사항)';

  @override
  String get miscEnterCodeToApproveUpper => '승인하려면 이 코드를 입력하세요';

  @override
  String get miscEnterCredentialsSubtitle => '감상을 시작하려면 자격 증명을 입력하세요.';

  @override
  String get miscEnterNewPasswordToReplace => '교체할 새 비밀번호 입력';

  @override
  String get miscEnterOnzokuServerUrl => 'Onzoku 서버 URL을 입력하세요.';

  @override
  String get miscEnterSharePassword => '감상하려면 공유 비밀번호를 입력하세요.';

  @override
  String get miscEnterValidServerUrl =>
      '유효한 서버 URL을 입력하세요 (예: https://music.example.com)';

  @override
  String get miscExitMiniPlayer => '미니 플레이어 종료';

  @override
  String get miscExitTvModeSubtitle => '표준 Kikite 인터페이스로 돌아갑니다';

  @override
  String get miscExpired => '만료됨';

  @override
  String miscExpiresDate(String date) {
    return '$date 만료';
  }

  @override
  String miscExpiresIn(String countdown) {
    return '$countdown 후 만료';
  }

  @override
  String get miscExternalLinkApiKeyPrompt =>
      '외부 링크가 API 키를 사용하여 이 서버에 로그인하려고 합니다:';

  @override
  String miscFailedToConnectPairedKey(String error) {
    return '페어링된 키로 연결 실패: $error';
  }

  @override
  String miscFailedToDeleteShare(String error) {
    return '공유 삭제 실패: $error';
  }

  @override
  String miscFailedToSaveLogs(String error) {
    return '로그 저장 실패: $error';
  }

  @override
  String miscFailedToSetRating(String error) {
    return '평점 설정 실패: $error';
  }

  @override
  String miscFailedToShareLogs(String error) {
    return '로그 공유 실패: $error';
  }

  @override
  String miscFailedToUpdateShare(String error) {
    return '공유 업데이트 실패: $error';
  }

  @override
  String get miscFavoriteAlbums => '즐겨찾는 앨범';

  @override
  String get miscFavoriteArtists => '즐겨찾는 아티스트';

  @override
  String get miscFavoriteSongs => '즐겨찾는 곡';

  @override
  String get miscFieldRequired => '필수 항목';

  @override
  String get miscFilterByMusicLibrary => '음악 라이브러리별 필터링';

  @override
  String get miscFullPlayer => '전체 플레이어';

  @override
  String get miscGenerateCode => '코드 생성';

  @override
  String get miscGenerateNewCode => '새 코드 생성';

  @override
  String get miscGeneratingEllipsis => '생성 중...';

  @override
  String get miscGoOnline => '온라인으로 전환';

  @override
  String get miscGoToKikite => 'Kikite로 이동';

  @override
  String get miscGuestCouldNotJoin => '게스트 세션에 참여할 수 없습니다.';

  @override
  String get miscGuestDisplayNameHint => '세션에서 사용할 이름';

  @override
  String get miscGuestEnterJoinCode => '세션 참여 코드를 입력하세요.';

  @override
  String get miscGuestEnterServerUrl => 'Onzoku 서버 URL을 입력하세요.';

  @override
  String miscGuestHostLabel(String host) {
    return '게스트 · $host';
  }

  @override
  String miscGuestListenAlongCount(String countLabel) {
    return '게스트 함께 듣기 ($countLabel)';
  }

  @override
  String get miscGuestShareMode => '게스트 공유 모드';

  @override
  String get miscHeaderName => '헤더 이름';

  @override
  String get miscHidePassword => '비밀번호 숨기기';

  @override
  String get miscHideQr => 'QR 숨기기';

  @override
  String get miscHideQueueLyricsPanelShortcut => '대기열 및 가사 패널 숨기기 (Q)';

  @override
  String get miscHistoryUnavailableSubtitle =>
      '서버가 getScrobbles.view를 제공하지 않습니다. 스크로블 기록이 활성화된 서버에 연결하세요.';

  @override
  String get miscHistoryUnavailableTitle => '청취 기록을 사용할 수 없음';

  @override
  String get miscImplicitSessionHint =>
      '이 기기의 기본 세션 · 언제든 다른 기기에서 공유하거나 참여할 수 있습니다';

  @override
  String get miscIncorrectPasswordRetry => '비밀번호가 올바르지 않습니다. 다시 시도하세요.';

  @override
  String get miscInvalidPairingPayload => '서버가 잘못된 페어링 페이로드를 반환했습니다.';

  @override
  String get miscInvalidServerUrl => '잘못된 서버 URL';

  @override
  String miscInviteAssignedAccount(String username) {
    return '할당된 계정: $username';
  }

  @override
  String get miscInviteChecking => '초대 링크 확인 중…';

  @override
  String get miscInviteEnterNewPassword => '새 비밀번호를 입력하세요.';

  @override
  String get miscInviteInvalidDefault => '이 초대 링크는 유효하지 않거나 만료되었거나 이미 사용되었습니다.';

  @override
  String miscInviteLoadError(String error) {
    return '초대를 불러올 수 없습니다: $error';
  }

  @override
  String miscInvitePasswordResetFor(String username) {
    return '$username의 비밀번호 재설정';
  }

  @override
  String get miscInvitePasswordsMismatch => '비밀번호가 일치하지 않습니다.';

  @override
  String get miscInviteResetPasswordTitle => '비밀번호 재설정';

  @override
  String get miscInviteServerUrlMissing =>
      '이 초대 링크에 서버 URL이 없습니다. 계속하려면 아래에 Onzoku 서버 URL을 입력하세요.';

  @override
  String get miscInviteSetupAccountTitle => '계정 설정';

  @override
  String miscInviteSetupFailed(String error) {
    return '설정 완료 실패: $error';
  }

  @override
  String get miscInviteUnavailable => '초대 링크를 사용할 수 없음';

  @override
  String get miscInviteUsernameEmpty => '사용자 이름은 비워 둘 수 없습니다.';

  @override
  String get miscJoinCodeHelpFederated =>
      '연합 서버의 경우 CODE 또는 CODE@server.example.com 형식을 지원합니다.';

  @override
  String get miscJoinCodeHelpGuest =>
      '원격 Onzoku 함께 듣기에 임시 게스트로 참여하려면 CODE@server.example.com을 입력하세요.';

  @override
  String get miscJoinCodeHintFederated => 'K7M9P2 또는 K7M9P2@server.example.com';

  @override
  String get miscJoinListenAlongGuest => '게스트로 함께 듣기 참여';

  @override
  String get miscJoinWithCode => '코드로 참여';

  @override
  String miscKeepCurrentExpiryDate(String date) {
    return '현재 설정 유지 ($date)';
  }

  @override
  String get miscKeepCurrentExpiryNever => '현재 설정 유지 (만료 안 함)';

  @override
  String get miscKikiteDocuments => 'Kikite 문서';

  @override
  String get miscKikiteTv => 'Kikite TV';

  @override
  String miscKikiteUpdateAvailable(String version) {
    return 'Kikite v$version 업데이트를 사용할 수 있습니다';
  }

  @override
  String get miscLegacyUpAuth => '레거시 u/p 인증';

  @override
  String get miscLegacyUpAuthSubtitle => '토큰을 지원하지 않는 구형 Subsonic 서버 전용';

  @override
  String miscLibraryFolderFallback(String id) {
    return '라이브러리 $id';
  }

  @override
  String miscListenerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '청취자 $count명',
      one: '청취자 1명',
    );
    return '$_temp0';
  }

  @override
  String miscListeningCount(int count) {
    return '$count명 청취 중';
  }

  @override
  String get miscListeningHistorySubtitle => '최근 재생한 트랙을 시간순으로 표시합니다';

  @override
  String get miscListeningHistoryTitle => '청취 기록';

  @override
  String miscListeningTogetherCount(String countLabel) {
    return '함께 듣는 중 ($countLabel)';
  }

  @override
  String get miscLiveActivitySubtitle => '지금 이 서버에서 활동 중인 청취자';

  @override
  String get miscLiveActivityTitle => '실시간 서버 활동';

  @override
  String get miscLoadMore => '더 불러오기';

  @override
  String get miscLocalBadge => '로컬';

  @override
  String get miscLocalFoldersOnDevice => '이 기기의 로컬 폴더';

  @override
  String get miscLocalLanUrlHelp =>
      '로컬 네트워크에서 연결 가능할 때 자동으로 사용되며, 그렇지 않으면 기본 URL로 전환됩니다.';

  @override
  String get miscLocalLanUrlOptionalUpper => '로컬 LAN URL (선택 사항)';

  @override
  String get miscLogLevelAllLower => '전체';

  @override
  String get miscLogLevelErrorLower => '오류';

  @override
  String get miscLogLevelWarn => '경고';

  @override
  String get miscLogLevelWarnLower => '경고';

  @override
  String get miscLogsFileTypeLabel => '로그 / 텍스트 파일';

  @override
  String get miscLogsShareSubject => 'Kikite 앱 로그';

  @override
  String get miscLyricsEditor => '가사 편집기';

  @override
  String get miscManageLocalFolders => '로컬 폴더 관리';

  @override
  String get miscManualLogin => '수동 로그인';

  @override
  String get miscMaximize => '최대화';

  @override
  String get miscMiniPlayerAlwaysOnTop => '미니 플레이어 (항상 위)';

  @override
  String get miscMinimize => '최소화';

  @override
  String get miscMoreActions => '더 많은 작업';

  @override
  String get miscMoreOptions => '더 많은 옵션';

  @override
  String get miscMusicServerFallback => '음악 서버';

  @override
  String get miscNameUpper => '이름';

  @override
  String get miscNetworkMobileData => '모바일 데이터';

  @override
  String get miscNetworkWifiEthernet => 'Wi-Fi / 이더넷';

  @override
  String get miscNewPassword => '새 비밀번호';

  @override
  String get miscNewPasswordKeepBlank => '새 비밀번호 (유지하려면 비워 두세요)';

  @override
  String get miscNextTrackLower => '다음 트랙';

  @override
  String get miscNoActiveListenersSubtitle => '이 서버에서 누군가 음악을 재생하면 여기에 표시됩니다.';

  @override
  String get miscNoActiveListenersTitle => '현재 활동 중인 청취자가 없습니다';

  @override
  String get miscNoActiveServerConnected => '연결된 활성 서버가 없습니다.';

  @override
  String get miscNoActiveSessionsHint =>
      '아무 기기에서나 재생을 시작하면 실시간 청취 세션이 자동으로 생성됩니다. 또는 아래 코드로 세션에 참여하세요.';

  @override
  String get miscNoActiveShares =>
      '활성 공유가 아직 없습니다. 트랙, 앨범 또는 플레이리스트를 마우스 오른쪽 버튼으로 클릭하여 공유하세요.';

  @override
  String get miscNoAlbumsFound => '앨범을 찾을 수 없습니다';

  @override
  String get miscNoArtistsFound => '아티스트를 찾을 수 없습니다';

  @override
  String get miscNoBookmarksHint =>
      '현재 재생 위치를 저장하려면 재생 중 메뉴에서 \"북마크 저장…\"을 사용하세요.';

  @override
  String get miscNoBookmarksYet => '저장된 북마크가 아직 없습니다';

  @override
  String get miscNoFavoritesYet => '즐겨찾기가 아직 없습니다';

  @override
  String get miscNoFolderSelected => '선택된 폴더가 없습니다. 설정에서 언제든 폴더를 추가할 수 있습니다.';

  @override
  String get miscNoInternetOfflineBanner => '인터넷 연결 없음 — 오프라인 모드';

  @override
  String get miscNoListeningHistoryHint => '청취한 트랙이 타임스탬프와 함께 여기에 표시됩니다.';

  @override
  String get miscNoListeningHistoryYet => '청취 기록이 아직 없습니다';

  @override
  String get miscNoLogEntries => '로그 항목 없음';

  @override
  String miscNoMatchesForQuery(String query) {
    return '\"$query\"와(과) 일치하는 항목이 없습니다.';
  }

  @override
  String get miscNoPlaylistsFound => '플레이리스트를 찾을 수 없습니다';

  @override
  String get miscNoPlaylistsYet => '플레이리스트가 아직 없습니다';

  @override
  String get miscNoServersSavedPairAbove => '저장된 서버가 아직 없습니다. 위에서 서버를 페어링하세요.';

  @override
  String get miscNoteOptional => '메모 (선택 사항)';

  @override
  String get miscNothingPlayingTvSubtitle =>
      'TV에서 감상을 시작할 앨범, 플레이리스트 또는 곡을 선택하세요.';

  @override
  String get miscNothingPlayingYet => '아직 재생 중인 곡이 없습니다';

  @override
  String get miscOfflineModeActiveBanner => '오프라인 모드 활성 — 로컬 다운로드에서 재생 중';

  @override
  String get miscOledBurnInPixelShift => 'OLED 번인 방지 픽셀 시프트';

  @override
  String get miscOledBurnInPixelShiftSubtitle =>
      '화면 보호기 활성 시 재생 중 요소를 미세하게 이동합니다';

  @override
  String get miscOnlyContinueIfTrusted =>
      '본인이 직접 연 링크이며 이 서버를 신뢰하는 경우에만 계속하세요.';

  @override
  String get miscOnzokuServerUrl => 'Onzoku 서버 URL';

  @override
  String get miscOpenApp => '앱 열기';

  @override
  String get miscOpenInKikite => 'Kikite에서 열기';

  @override
  String get miscOpenLocalMode => '로컬 모드 열기';

  @override
  String get miscOtherActiveSessions => '기타 활성 세션';

  @override
  String miscPairApproveError(String error) {
    return '페어링 코드를 승인할 수 없습니다: $error';
  }

  @override
  String get miscPairApproveSignInFirst => '이 TV를 승인하려면 먼저 Onzoku 서버에 로그인하세요.';

  @override
  String get miscPairApproveSuccess => 'TV가 페어링되었습니다! 이제 TV로 돌아가셔도 됩니다.';

  @override
  String get miscPairNewServer => '새 서버 페어링';

  @override
  String get miscPairSwitchServer => '서버 페어링 / 전환';

  @override
  String get miscPairTv => 'TV 페어링';

  @override
  String get miscPairTvDeviceTitle => 'TV / 기기 페어링';

  @override
  String get miscPairTvNow => '지금 TV 페어링';

  @override
  String get miscPairTvPromptSubtitle => '간편한 QR 스캔 또는 6자리 코드로 이 TV를 페어링하세요.';

  @override
  String get miscPairTvSubtitle =>
      '휴대폰으로 QR 코드를 스캔하거나 브라우저에 코드를 입력하세요 — TV에서 입력할 필요가 없습니다.';

  @override
  String get miscPairTvWithOnzoku => 'Onzoku와 TV 페어링';

  @override
  String get miscPairingApprovedConnecting => '페어링이 승인되었습니다! TV 연결 중...';

  @override
  String get miscPairingMissingApiKey => '페어링은 승인되었지만 서버에서 API 키를 반환하지 않았습니다.';

  @override
  String get miscPasswordProtected => '비밀번호로 보호됨';

  @override
  String get miscPasteApiKey => 'API 키 붙여넣기';

  @override
  String get miscPlayAllTitle => '모두 재생';

  @override
  String get miscPlayInInstalledApp => '설치된 앱에서 재생';

  @override
  String get miscPlayNextTitle => '다음에 재생';

  @override
  String get miscPlayingAudio => '오디오 재생 중';

  @override
  String get miscPlaylist => '플레이리스트';

  @override
  String get miscPodcastChannelDeleted => '팟캐스트 채널이 삭제되었습니다';

  @override
  String get miscPodcastCollapseEpisodes => '에피소드 접기';

  @override
  String miscPodcastCouldNotDeleteChannel(String error) {
    return '채널을 삭제할 수 없습니다: $error';
  }

  @override
  String miscPodcastCouldNotDeleteEpisode(String error) {
    return '에피소드를 삭제할 수 없습니다: $error';
  }

  @override
  String miscPodcastDeleteChannelBody(String title) {
    return '\"$title\" 및 서버의 에피소드를 삭제할까요?';
  }

  @override
  String miscPodcastDownloadRequestFailed(String error) {
    return '다운로드 요청 실패: $error';
  }

  @override
  String miscPodcastDownloadRequested(String title) {
    return '\"$title\"의 서버 다운로드를 요청했습니다';
  }

  @override
  String miscPodcastEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '에피소드 $count개',
      one: '에피소드 1개',
    );
    return '$_temp0';
  }

  @override
  String miscPodcastEpisodeDeleted(String title) {
    return '에피소드 \"$title\"을(를) 삭제했습니다';
  }

  @override
  String get miscPodcastInvalidRssUrl => '유효한 http(s) RSS URL을 입력하세요';

  @override
  String get miscPodcastNoSubscriptionsHint =>
      'RSS 피드 URL을 구독하여 에피소드를 탐색하고 스트리밍하세요.';

  @override
  String miscPodcastRefreshFailed(String error) {
    return '새로고침 실패: $error';
  }

  @override
  String get miscPodcastRefreshRequested => '서버에 팟캐스트 새로고침을 요청했습니다';

  @override
  String get miscPodcastShowEpisodes => '에피소드 표시';

  @override
  String get miscPodcastStatusCompleted => '완료됨';

  @override
  String get miscPodcastStatusDownloading => '다운로드 중';

  @override
  String get miscPodcastStatusError => '오류';

  @override
  String get miscPodcastStatusSkipped => '건너뜀';

  @override
  String get miscPodcastSubscribeRssFeed => 'RSS 피드 구독';

  @override
  String get miscPodcastSubscribed => '팟캐스트 피드를 구독했습니다';

  @override
  String miscPodcastSubscriptionFailed(String error) {
    return '구독 실패: $error';
  }

  @override
  String get miscPodcastTabChannels => '채널';

  @override
  String get miscPodcastTabNewestEpisodes => '최신 에피소드';

  @override
  String get miscPopularTracks => '인기 트랙';

  @override
  String get miscPreviousTrackLower => '이전 트랙';

  @override
  String get miscProtectShareWithPassword => '비밀번호로 공유 보호';

  @override
  String get miscProtectedShare => '보호된 공유';

  @override
  String get miscQrShort => 'QR';

  @override
  String get miscQualityBalancedOpusLabel => '균형 · 192 OPUS';

  @override
  String get miscQualityBalancedOpusSubtitle => '192 kbps Opus — 대역폭 대비 높은 효율';

  @override
  String get miscQualityDataSaverMp3Label => '데이터 절약 · 192 MP3';

  @override
  String get miscQualityDataSaverMp3Subtitle => '느린 연결을 위한 192 kbps MP3';

  @override
  String get miscQualityHighMp3Label => '고음질 · 320 MP3';

  @override
  String get miscQualityHighMp3Subtitle => '폭넓은 호환성을 위한 320 kbps MP3 트랜스코드';

  @override
  String get miscQualityMaxLabel => '최대 (원본)';

  @override
  String get miscQualityMaxSubtitle => '원본 무손실 또는 소스 파일을 직접 스트리밍';

  @override
  String get miscQueueIsEmpty => '대기열이 비어 있습니다';

  @override
  String get miscQuickPick => '빠른 선곡';

  @override
  String get miscRadioAddStationTitle => '라디오 방송국 추가';

  @override
  String miscRadioAddedStation(String name) {
    return '\"$name\" 방송국을 추가했습니다';
  }

  @override
  String miscRadioCouldNotDeleteStation(String error) {
    return '방송국을 삭제할 수 없습니다: $error';
  }

  @override
  String miscRadioCouldNotSaveStation(String error) {
    return '방송국을 저장할 수 없습니다: $error';
  }

  @override
  String miscRadioDeleteConfirmBody(String name) {
    return '인터넷 라디오 방송국에서 \"$name\"을(를) 제거할까요?';
  }

  @override
  String get miscRadioDeleteStationTooltip => '방송국 삭제';

  @override
  String miscRadioDeletedStation(String name) {
    return '\"$name\"을(를) 삭제했습니다';
  }

  @override
  String get miscRadioEditStationTitle => '라디오 방송국 편집';

  @override
  String get miscRadioInvalidStreamUrl => '유효한 http(s) 스트림 URL을 입력하세요';

  @override
  String get miscRadioStationNameHint => '예: SomaFM Groove Salad';

  @override
  String miscRadioUpdatedStation(String name) {
    return '\"$name\" 방송국을 업데이트했습니다';
  }

  @override
  String miscRateItemTitle(String title) {
    return '\"$title\" 평가';
  }

  @override
  String miscRateOutOfFive(int star) {
    return '$star / 5점 평가';
  }

  @override
  String miscRatedOutOfFive(int rating) {
    return '$rating / 5점 평가됨';
  }

  @override
  String get miscRecentlyAddedTitle => '최근 추가됨';

  @override
  String get miscRecentlyPlayedTitle => '최근 재생';

  @override
  String get miscRefreshBookmarks => '북마크 새로고침';

  @override
  String get miscRefreshHistoryTooltip => '기록 새로고침';

  @override
  String get miscRefreshLibrary => '라이브러리 새로고침';

  @override
  String get miscRefreshLiveActivityTooltip => '실시간 활동 새로고침';

  @override
  String miscReleaseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '발매 $count개',
      one: '발매 1개',
    );
    return '$_temp0';
  }

  @override
  String get miscRemoteControl => '원격 제어';

  @override
  String miscRemoteDeviceCount(int count) {
    return '원격 $count대';
  }

  @override
  String get miscRemoveHeader => '헤더 제거';

  @override
  String miscRemoveLocalLibraryBody(String name) {
    return '저장된 라이브러리에서 \"$name\"을(를) 제거할까요? 디스크의 오디오 파일은 삭제되지 않습니다.';
  }

  @override
  String get miscRemoveLocalMusicConfirm => '로컬 음악을 제거할까요?';

  @override
  String get miscRemoveLocalMusicProfile => '로컬 음악 프로필 제거';

  @override
  String miscRemoveSavedServerBody(String name, String url) {
    return '저장된 서버에서 \"$name\" ($url)을(를) 제거할까요?';
  }

  @override
  String get miscRemoveServer => '서버 제거';

  @override
  String get miscRemoveServerConfirm => '서버를 제거할까요?';

  @override
  String miscRemovedBookmarkFor(String title) {
    return '\"$title\"의 북마크를 제거했습니다';
  }

  @override
  String miscRemovedItemFromFavorites(String name) {
    return '\"$name\"을(를) 즐겨찾기에서 제거했습니다';
  }

  @override
  String get miscRequestFailed => '요청 실패';

  @override
  String get miscRequestingPairingCode => '페어링 코드 요청 중...';

  @override
  String get miscResetPasswordAndSignIn => '비밀번호 재설정 및 로그인';

  @override
  String get miscRestore => '복원';

  @override
  String get miscRetryNow => '지금 다시 시도';

  @override
  String miscRevokeShareConfirm(String label) {
    return '\"$label\" 공유 링크를 해제할까요? 링크를 가진 사람은 더 이상 접근할 수 없게 됩니다.';
  }

  @override
  String get miscSaveAllLogsTooltip => '모든 로그 파일로 저장';

  @override
  String get miscSaveBookmarkTitle => '북마크 저장';

  @override
  String miscSaveFilteredLogsTooltip(String level) {
    return '$level 로그 파일로 저장';
  }

  @override
  String miscSavedLogsToPath(String path) {
    return '$path에 로그를 저장했습니다';
  }

  @override
  String miscSavedPlaylist(String name) {
    return '플레이리스트 \"$name\"을(를) 저장했습니다';
  }

  @override
  String get miscSavingEllipsis => '저장 중…';

  @override
  String miscScanWithKikiteJoin(String code) {
    return 'Kikite로 스캔하여 함께 듣기에 참여하세요 ($code)';
  }

  @override
  String get miscScanning => '스캔 중';

  @override
  String miscScanningCount(int count) {
    return '스캔 중 ($count)';
  }

  @override
  String get miscScanningFoldersEllipsis => '폴더 스캔 중…';

  @override
  String miscScanningProgress(int processed, int total) {
    return '스캔 중 ($processed/$total)';
  }

  @override
  String get miscScreensaverDelay => '화면 보호기 대기 시간';

  @override
  String get miscScreensaverDelaySubtitle =>
      '재생 중 화면에서 일정 시간 입력이 없으면 컨트롤을 서서히 숨깁니다';

  @override
  String miscSearchFailed(String error) {
    return '검색 실패: $error';
  }

  @override
  String get miscSelect => '선택';

  @override
  String get miscSelectAll => '모두 선택';

  @override
  String get miscSelectArtist => '아티스트 선택';

  @override
  String miscSelectedCount(int count) {
    return '$count개 선택됨';
  }

  @override
  String get miscServerNameHint => 'Onzoku 홈';

  @override
  String get miscServerUnreachableOfflineBanner => '서버에 연결할 수 없음 — 오프라인 모드';

  @override
  String get miscServerUrlAndCredsRequired => '서버 URL과 자격 증명이 필요합니다.';

  @override
  String miscSessionCouldNotJoinCode(String code) {
    return '세션 $code에 참여할 수 없습니다.';
  }

  @override
  String miscSessionJoinedCode(String code) {
    return '청취 세션 $code에 참여했습니다';
  }

  @override
  String get miscSessionLabel => '세션';

  @override
  String miscSetRatingTapAgain(int star) {
    return '평점 $star점 설정 (다시 탭하여 초기화)';
  }

  @override
  String get miscShareAllLogsTooltip => '모든 로그 공유';

  @override
  String get miscShareAndCopy => '공유 및 복사';

  @override
  String get miscShareDescriptionHint => '앨범 / 트랙 메모';

  @override
  String miscShareFailed(String error) {
    return '공유 실패: $error';
  }

  @override
  String miscShareFilteredLogsTooltip(String level) {
    return '$level 로그 공유';
  }

  @override
  String get miscShareLoadFailed => '이 공유를 불러올 수 없습니다.';

  @override
  String get miscShareNoPlayableTracks => '이 공유에 재생 가능한 트랙이 없습니다.';

  @override
  String get miscShareNoServerUrl => '이 공유 링크에 서버 URL이 포함되어 있지 않습니다.';

  @override
  String get miscSharePassword => '공유 비밀번호';

  @override
  String miscShareSummary(int items, int visits) {
    return '항목 $items개 · 방문 $visits회';
  }

  @override
  String miscShareSummaryWithExpiry(int items, int visits, String expiry) {
    return '항목 $items개 · 방문 $visits회 · 만료 $expiry';
  }

  @override
  String get miscShareUnavailable => '공유를 사용할 수 없음';

  @override
  String get miscSharedAlbum => '공유된 앨범';

  @override
  String miscSharedBy(String username) {
    return '$username님이 공유함';
  }

  @override
  String get miscSharedPlaylist => '공유된 플레이리스트';

  @override
  String get miscSharingEllipsis => '공유 중…';

  @override
  String get miscShowInDiscordRpcSubtitle =>
      '친구에게 Discord 프로필의 \"함께 듣기 참여\" 버튼이 표시됩니다 (본인 프로필에서는 숨겨짐, https:// 공개 URL 필요)';

  @override
  String get miscShowPassword => '비밀번호 표시';

  @override
  String get miscShowQueueLyricsPanelShortcut => '대기열 및 가사 패널 표시 (Q)';

  @override
  String miscSignInFailed(String error) {
    return '로그인 실패: $error';
  }

  @override
  String get miscSignInToPlayTrack => '이 트랙을 재생하려면 먼저 서버에 로그인하세요.';

  @override
  String miscSignInToServer(String serverName) {
    return '$serverName에 로그인';
  }

  @override
  String get miscSignInToServerGeneric => '서버에 로그인';

  @override
  String get miscSignInToViewPlaylists => '플레이리스트를 보려면 로그인하세요';

  @override
  String miscSignIntoServerQuestion(String serverName) {
    return '$serverName에 로그인할까요?';
  }

  @override
  String miscSignedIntoServer(String serverName) {
    return '$serverName에 로그인되었습니다';
  }

  @override
  String get miscSleepTimerActiveEndOfTrack => '활성: 현재 트랙 종료 시 일시정지';

  @override
  String miscSleepTimerMinutes(int minutes) {
    return '$minutes분';
  }

  @override
  String miscSleepTimerRemaining(String countdown) {
    return '남은 시간: $countdown';
  }

  @override
  String get miscSolo => '단독';

  @override
  String get miscStar => '즐겨찾기';

  @override
  String miscStarsOfFive(int rating) {
    return '5점 만점에 $rating점';
  }

  @override
  String get miscStatsActivitySubtitle => '이 서버에서 현재 재생 중인 항목';

  @override
  String get miscStatsEmptySubtitle =>
      '트랙을 재생한 후 다시 방문하면 인기 아티스트, 앨범, 트랙 및 장르를 확인할 수 있습니다.';

  @override
  String miscStatsEmptyTitle(String rangeLabel) {
    return '$rangeLabel 동안 청취 기록이 없습니다';
  }

  @override
  String get miscStatsHistorySubtitle => '최근 스크로블을 시간순으로 표시합니다';

  @override
  String get miscStatsHoursListened => '청취 시간';

  @override
  String miscStatsPlaysCount(int count) {
    return '$count회 재생';
  }

  @override
  String get miscStatsRange1yDesc => '최근 1년';

  @override
  String get miscStatsRange1yPill => '1년';

  @override
  String get miscStatsRange30dDesc => '최근 30일';

  @override
  String get miscStatsRange30dPill => '30일';

  @override
  String get miscStatsRange7dDesc => '최근 7일';

  @override
  String get miscStatsRange7dPill => '7일';

  @override
  String get miscStatsRange90dDesc => '최근 90일';

  @override
  String get miscStatsRange90dPill => '90일';

  @override
  String get miscStatsRangeAllDesc => '전체 기간';

  @override
  String get miscStatsRefreshTooltip => '통계 새로고침';

  @override
  String get miscStatsSaveTopTracksPlaylist => '인기 트랙을 플레이리스트로 저장';

  @override
  String get miscStatsSectionHistory => '기록';

  @override
  String get miscStatsSectionLiveActivity => '실시간 활동';

  @override
  String get miscStatsSectionOverview => '개요';

  @override
  String get miscStatsTopAlbums => '인기 앨범';

  @override
  String get miscStatsTopArtists => '인기 아티스트';

  @override
  String get miscStatsTopGenres => '인기 장르';

  @override
  String get miscStatsTopTracks => '인기 트랙';

  @override
  String get miscStatsTotalPlays => '총 재생 횟수';

  @override
  String get miscStatsUnavailableSubtitle =>
      '현재 Subsonic 서버가 /rest/onzoku/stats를 제공하지 않습니다. 청취 요약을 보려면 Onzoku 서버에 연결하세요.';

  @override
  String get miscStatsUnavailableTitle => '이 서버에서 청취 통계를 사용할 수 없음';

  @override
  String get miscStatsUniqueAlbums => '고유 앨범';

  @override
  String get miscStatsUniqueArtists => '고유 아티스트';

  @override
  String get miscStatusPaused => '일시정지됨';

  @override
  String get miscStatusPlaying => '재생 중';

  @override
  String get miscStreamToAirPlaySubtitle => 'AirPlay 스피커 및 Apple TV로 스트리밍';

  @override
  String get miscSwitch => '전환';

  @override
  String get miscSwitchServer => '서버 전환';

  @override
  String get miscThisDevice => '이 기기';

  @override
  String miscTimeHoursAgo(int hours) {
    return '$hours시간 전';
  }

  @override
  String miscTimeHoursMinutesAgo(int hours, int minutes) {
    return '$hours시간 $minutes분 전';
  }

  @override
  String get miscTimeJustNow => '방금 전';

  @override
  String miscTimeMinutesAgo(int minutes) {
    return '$minutes분 전';
  }

  @override
  String miscTimeYesterdayAt(String time) {
    return '어제 $time';
  }

  @override
  String get miscToggleShuffleLower => '셔플 전환';

  @override
  String get miscTokenAuthHelp =>
      '아래에서 레거시 u/p를 활성화하지 않으면 OpenSubsonic 솔트 토큰 인증(MD5)을 사용합니다.';

  @override
  String miscTracksCountRaw(int count) {
    return '트랙 $count개';
  }

  @override
  String miscTracksWillBeAdded(int count) {
    return '트랙 $count개가 추가됩니다.';
  }

  @override
  String miscTranscodeProfileLabelBitrate(String format, int bitRate) {
    return '$format · $bitRate kbps';
  }

  @override
  String miscTranscodeProfileLabelLossless(String format) {
    return '$format · 무손실';
  }

  @override
  String miscTranscodeProfileSubtitleBitrate(int bitRate, String format) {
    return '서버 트랜스코드 프로필 ($bitRate kbps $format)';
  }

  @override
  String miscTranscodeProfileSubtitleLossless(String format) {
    return '서버 트랜스코드 프로필 ($format)';
  }

  @override
  String get miscTrustSelfSignedTls => '자체 서명 TLS 인증서 신뢰';

  @override
  String get miscTrustSelfSignedTlsSubtitle =>
      '보안 참고: 이 서버에 설정된 호스트 이름에 대해서만 CA 검증을 우회합니다. 신뢰할 수 있는 자체 호스팅 서버에서만 활성화하세요.';

  @override
  String get miscTvSearchEmptyPrompt => '라이브러리를 검색하려면 위에 검색어를 입력하세요.';

  @override
  String get miscTvSearchHint => '곡, 앨범 또는 아티스트 검색...';

  @override
  String get miscTvSettings => 'TV 설정';

  @override
  String get miscUnknownArtist => '알 수 없는 아티스트';

  @override
  String get miscUnknownTrack => '알 수 없는 트랙';

  @override
  String get miscUnlock => '잠금 해제';

  @override
  String get miscUnrated => '평점 없음';

  @override
  String get miscUnstar => '즐겨찾기 해제';

  @override
  String miscUpNextCount(int count) {
    return '다음 재생 ($count)';
  }

  @override
  String get miscUpdate => '업데이트';

  @override
  String get miscUpdateCredentials => '자격 증명 업데이트';

  @override
  String miscUploadToServer(String serverName) {
    return '$serverName에 업로드';
  }

  @override
  String get miscUrlUpper => 'URL';

  @override
  String get miscUseKikiteDocumentsFolder => 'Kikite 문서 폴더 사용';

  @override
  String get miscUsernameAndPassword => '사용자 이름 및 비밀번호';

  @override
  String get miscUsernameHintLower => '사용자 이름';

  @override
  String miscUsernameRequiredForAuthMode(String authMode) {
    return '$authMode에는 사용자 이름이 필요합니다.';
  }

  @override
  String get miscVisualizer => '비주얼라이저';

  @override
  String get miscWindowTooNarrowForPanel => '창이 너무 좁아 대기열 및 가사 패널을 도킹할 수 없습니다.';

  @override
  String brwFailedToLoadAlbum(String error) {
    return '앨범을 불러오지 못했습니다: $error';
  }

  @override
  String get brwShowAllResults => '모든 결과 보기';

  @override
  String get brwLoadMore => '더 불러오기';

  @override
  String get brwLoadMoreSongs => '곡 더 불러오기';

  @override
  String get brwSearchYourLibrary => '라이브러리 검색';

  @override
  String get brwScanningLocalFolders => '로컬 음악 폴더 스캔 중…';

  @override
  String get brwStatsCardSubtitle => '인기 아티스트, 앨범, 트랙 및 장르';

  @override
  String get brwFeaturedPick => '추천 선곡';

  @override
  String get brwPlayInstantMix => '즉시 믹스 재생';

  @override
  String get brwShuffleInstantMix => '즉시 믹스 셔플';

  @override
  String get brwJumpBackIn => '다시 듣기';

  @override
  String brwRefreshSection(String title) {
    return '$title 새로고침';
  }

  @override
  String get brwScrollLeft => '왼쪽으로 스크롤';

  @override
  String get brwScrollRight => '오른쪽으로 스크롤';

  @override
  String brwNoTracksAvailableForMix(String title) {
    return '$title에 사용할 수 있는 트랙이 없습니다';
  }

  @override
  String brwCouldNotStartMix(String title) {
    return '$title을(를) 시작할 수 없습니다';
  }

  @override
  String get brwMixFavoritesTitle => '즐겨찾기 믹스';

  @override
  String brwStarredTracksCount(int count) {
    return '즐겨찾는 트랙 $count개';
  }

  @override
  String get brwMixFavoritesSub => '좋아하는 트랙';

  @override
  String get brwMixOnRepeatTitle => '반복 재생 중';

  @override
  String get brwMixOnRepeatSub => '가장 자주 듣는 로테이션';

  @override
  String get brwMixForgottenTitle => '잊혀진 즐겨찾기';

  @override
  String get brwMixForgottenSub => '오랜만에 꺼내 듣는 명곡';

  @override
  String get brwMixNewUnplayedTitle => '새로운 미재생 곡';

  @override
  String get brwMixNewUnplayedSub => '새로 추가된 트랙';

  @override
  String get brwMixesTitle => '믹스';

  @override
  String get brwQuickMix => '빠른 믹스';

  @override
  String brwPlayItemTooltip(String title) {
    return '$title 재생';
  }

  @override
  String get brwNoActiveServerConnected => '연결된 활성 서버가 없습니다.';

  @override
  String get brwInvalidStartYear => '유효한 시작 연도를 입력하세요.';

  @override
  String get brwInvalidEndYear => '유효한 종료 연도를 입력하세요.';

  @override
  String get brwStartYearBeforeEndYear => '시작 연도는 종료 연도보다 이전이어야 합니다.';

  @override
  String get brwNoTracksMatchedFilters => '해당 필터와 일치하는 트랙이 없습니다.';

  @override
  String brwFailedBuildMix(String error) {
    return '믹스 생성 실패: $error';
  }

  @override
  String get brwQuickMixBuilder => '빠른 믹스 빌더';

  @override
  String get brwGenreOptional => '장르 (선택 사항)';

  @override
  String get brwAnyGenreHint => '모든 장르 (예: 록, 재즈, 일렉트로닉)';

  @override
  String get brwClearGenre => '장르 지우기';

  @override
  String get brwYearRangeOptional => '연도 범위 (선택 사항)';

  @override
  String get brwFromYear => '시작 연도';

  @override
  String get brwToYear => '종료 연도';

  @override
  String get brwFavoritesOnly => '즐겨찾기만';

  @override
  String get brwFavoritesOnlySub => '즐겨찾는 트랙 중에서만 필터링';

  @override
  String get brwTrackCountLabel => '트랙 수';

  @override
  String get brwBuildingMix => '믹스 생성 중…';

  @override
  String get brwPlayMix => '믹스 재생';

  @override
  String get brwCouldNotLoadAlbums => '앨범을 불러올 수 없습니다';

  @override
  String get brwNoAlbumsFound => '앨범을 찾을 수 없습니다.';

  @override
  String get brwRetryLoadingAlbums => '앨범 불러오기 다시 시도';

  @override
  String get brwLoadMoreAlbums => '앨범 더 불러오기';

  @override
  String brwNoTracksFoundForGenre(String genre) {
    return '\"$genre\" 장르의 트랙을 찾을 수 없습니다.';
  }

  @override
  String brwCouldNotPlayGenre(String error) {
    return '장르를 재생할 수 없습니다: $error';
  }

  @override
  String get brwAllGenres => '모든 장르';

  @override
  String brwAlbumsCountPlus(int count) {
    return '앨범 $count+개';
  }

  @override
  String brwNoAlbumsTaggedWithGenre(String genre) {
    return '\"$genre\" 태그가 지정된 앨범이 없습니다.';
  }

  @override
  String get brwNoGenresFound => '장르를 찾을 수 없습니다';

  @override
  String brwGenresCount(int count) {
    return '장르 $count개';
  }

  @override
  String brwFilteredGenresCount(int filtered, int total) {
    return '장르 $total개 중 $filtered개';
  }

  @override
  String get brwFilterGenresHint => '장르 필터링…';

  @override
  String brwNoGenresMatch(String query) {
    return '\"$query\"와(과) 일치하는 장르가 없습니다';
  }

  @override
  String get brwDecadeBefore1960 => '1960년 이전';

  @override
  String brwDecadeLabel(int year) {
    return '$year년대';
  }

  @override
  String get brwNewest => '최신순';

  @override
  String get brwOldest => '오래된순';

  @override
  String brwAlbumsInDecade(String count, String decade) {
    return '$decade 앨범 $count개';
  }

  @override
  String brwNoAlbumsFromDecade(String decade) {
    return '$decade 앨범이 없습니다.';
  }

  @override
  String get brwAllLibraries => '모든 라이브러리';

  @override
  String brwLibraryWithId(String id) {
    return '라이브러리 $id';
  }

  @override
  String get brwUpOneFolder => '상위 폴더로 이동';

  @override
  String get brwRootFolder => '루트';

  @override
  String brwPlayWithCount(int count) {
    return '재생 ($count)';
  }

  @override
  String get brwFilterFolderHint => '폴더 필터링…';

  @override
  String get brwFolderEmpty => '이 폴더는 비어 있습니다.';

  @override
  String brwNoItemsMatch(String query) {
    return '\"$query\"와(과) 일치하는 항목이 없습니다.';
  }

  @override
  String get brwTracksTab => '트랙';

  @override
  String get brwDecadesTab => '연대별';

  @override
  String get brwSortNameAz => '이름 (A–Z)';

  @override
  String get brwSortNameZa => '이름 (Z–A)';

  @override
  String get brwSortHighestRated => '평점 높은순';

  @override
  String get brwSortArtistAzDash => '아티스트 (A–Z)';

  @override
  String get brwSortMostReleases => '발매 수 많은순';

  @override
  String get brwSortTitleAzDash => '제목 (A–Z)';

  @override
  String get brwSortTitleZaDash => '제목 (Z–A)';

  @override
  String get brwSortAlbumAzDash => '앨범 (A–Z)';

  @override
  String get brwSortMostTracks => '트랙 수 많은순';

  @override
  String brwScanningTracksProgress(int count) {
    return '스캔 중 (트랙 $count개)…';
  }

  @override
  String get brwScanLibrary => '라이브러리 스캔';

  @override
  String get brwLibraryScanStarted => '라이브러리 스캔을 시작했습니다';

  @override
  String brwScanFailed(String error) {
    return '스캔 실패: $error';
  }

  @override
  String get brwHistory => '기록';

  @override
  String get brwFilterEllipsis => '필터…';

  @override
  String get brwLoadingAlbums => '앨범 불러오는 중…';

  @override
  String brwFilteredAlbumsCount(int filtered, int total) {
    return '앨범 $total개 중 $filtered개';
  }

  @override
  String brwAlbumsCountPlain(int count) {
    return '앨범 $count개';
  }

  @override
  String get brwFilterAlbumsHint => '앨범 필터링…';

  @override
  String brwNoAlbumsMatch(String query) {
    return '\"$query\"와(과) 일치하는 앨범이 없습니다';
  }

  @override
  String get brwNoAlbums => '앨범 없음';

  @override
  String get brwNoArtists => '아티스트 없음';

  @override
  String brwFilteredArtistsCount(int filtered, int total) {
    return '아티스트 $total명 중 $filtered명';
  }

  @override
  String brwArtistsCount(int count) {
    return '아티스트 $count명';
  }

  @override
  String get brwFilterArtistsHint => '아티스트 필터링…';

  @override
  String brwNoArtistsMatch(String query) {
    return '\"$query\"와(과) 일치하는 아티스트가 없습니다';
  }

  @override
  String brwReleasesCount(int count) {
    return '발매 $count개';
  }

  @override
  String get brwLoadingTracks => '트랙 불러오는 중…';

  @override
  String brwFilteredTracksCount(int filtered, int total) {
    return '트랙 $total개 중 $filtered개';
  }

  @override
  String brwFilteredTracksCountPlus(int filtered, int total) {
    return '트랙 $total+개 중 $filtered개';
  }

  @override
  String brwTracksCountPlain(int count) {
    return '트랙 $count개';
  }

  @override
  String brwTracksCountPlus(int count) {
    return '트랙 $count+개';
  }

  @override
  String get brwCouldNotLoadLibraryTracks => '라이브러리 트랙을 불러올 수 없습니다';

  @override
  String brwNoTracksMatch(String query) {
    return '\"$query\"와(과) 일치하는 트랙이 없습니다';
  }

  @override
  String get brwNoTracksInLibrary => '라이브러리에서 트랙을 찾을 수 없습니다.';

  @override
  String get brwLoadMoreTracks => '트랙 더 불러오기';

  @override
  String get brwRetryLoadingTracks => '트랙 불러오기 다시 시도';

  @override
  String get brwNoFavoritesYet => '즐겨찾기가 아직 없습니다';

  @override
  String get brwFilterFavoritesHint => '즐겨찾기 필터링…';

  @override
  String brwNoFavoritesMatch(String query) {
    return '\"$query\"와(과) 일치하는 즐겨찾기가 없습니다';
  }

  @override
  String get brwStarredArtists => '즐겨찾는 아티스트';

  @override
  String get brwStarredAlbums => '즐겨찾는 앨범';

  @override
  String get brwStarredSongs => '즐겨찾는 곡';

  @override
  String get brwM3uPlaylistsFileTypeSimple => 'M3U 플레이리스트';

  @override
  String brwImportedLocalM3u(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$name\" 가져옴 (트랙 $count개)',
      one: '\"$name\" 가져옴 (트랙 1개)',
    );
    return '$_temp0';
  }

  @override
  String brwFailedImportM3u(String error) {
    return 'M3U 가져오기 실패: $error';
  }

  @override
  String brwFilteredPlaylistsCount(int filtered, int total) {
    return '플레이리스트 $total개 중 $filtered개';
  }

  @override
  String brwPlaylistsCount(int count) {
    return '플레이리스트 $count개';
  }

  @override
  String get brwFilterPlaylistsHint => '플레이리스트 필터링…';

  @override
  String get brwImportM3u => 'M3U 가져오기';

  @override
  String get brwImportM3u8 => 'M3U8 가져오기';

  @override
  String get brwNewSmartPlaylistLower => '새 스마트 플레이리스트';

  @override
  String brwNoPlaylistsMatch(String query) {
    return '\"$query\"와(과) 일치하는 플레이리스트가 없습니다';
  }

  @override
  String get brwNoPlaylistsYet => '플레이리스트가 아직 없습니다';

  @override
  String get brwCreatePlaylist => '플레이리스트 만들기';

  @override
  String get brwSmartPlaylistTooltip => '스마트 플레이리스트';

  @override
  String get brwPlaylistActions => '플레이리스트 작업';

  @override
  String get brwTableHeaderTime => '시간';

  @override
  String get brwAlbumOptions => '앨범 옵션';

  @override
  String get brwTableHeaderOwner => '소유자';

  @override
  String brwDiscTitle(int disc, String title) {
    return '디스크 $disc — $title';
  }

  @override
  String brwDiscNumber(int disc) {
    return '디스크 $disc';
  }

  @override
  String brwFilteredOfTotal(int filtered, int total) {
    return '$total 중 $filtered';
  }

  @override
  String get brwDownloadForOffline => '오프라인용으로 다운로드';

  @override
  String get brwExportM3u8 => 'M3U8 내보내기';

  @override
  String brwQueuedArtistTracksOffline(int count, String artist) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$artist\"의 트랙 $count개를 오프라인 다운로드 대기열에 추가했습니다',
      one: '\"$artist\"의 트랙 1개를 오프라인 다운로드 대기열에 추가했습니다',
    );
    return '$_temp0';
  }

  @override
  String brwNoDownloadableTracksForArtist(String artist) {
    return '\"$artist\"의 다운로드 가능한 트랙을 찾을 수 없습니다';
  }

  @override
  String brwReleaseCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '발매 $count개',
      one: '발매 1개',
    );
    return '$_temp0';
  }

  @override
  String brwTopSongsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '인기 곡 $count곡',
      one: '인기 곡 1곡',
    );
    return '$_temp0';
  }

  @override
  String get brwShowLess => '간략히 보기';

  @override
  String brwShowAllCount(int count) {
    return '모두 보기 ($count)';
  }

  @override
  String brwRemovedTracksFromPlaylist(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '플레이리스트에서 트랙 $count개를 제거했습니다',
      one: '플레이리스트에서 트랙 1개를 제거했습니다',
    );
    return '$_temp0';
  }

  @override
  String brwFailedRemoveTracks(String error) {
    return '트랙 제거 실패: $error';
  }

  @override
  String brwFailedRestoreTrack(String title, String error) {
    return '\"$title\" 복원 실패: $error';
  }

  @override
  String brwRemovedTrackFromPlaylist(String title) {
    return '플레이리스트에서 \"$title\"을(를) 제거했습니다';
  }

  @override
  String brwFailedRemoveTrack(String title, String error) {
    return '\"$title\" 제거 실패: $error';
  }

  @override
  String brwFailedReorderPlaylist(String error) {
    return '플레이리스트 순서 변경 실패: $error';
  }

  @override
  String brwByOwner(String owner) {
    return '$owner 작성';
  }

  @override
  String get brwPublicLabel => '공개';

  @override
  String get brwSmartBadge => '스마트';

  @override
  String brwQuickPickNotAvailable(String id) {
    return '빠른 선곡 \"$id\"을(를) 사용할 수 없습니다.';
  }

  @override
  String get brwQuickPickInstantMixBadge => '빠른 선곡 · 즉시 믹스';

  @override
  String brwBeetsQueuedSnackBar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '항목 $count개를 Beets 태깅 대기열에 추가했습니다 — Onzoku 관리자 → 태깅에서 검토하세요',
      one: '항목 1개를 Beets 태깅 대기열에 추가했습니다 — Onzoku 관리자 → 태깅에서 검토하세요',
    );
    return '$_temp0';
  }

  @override
  String get brwNoActiveServerConnection => '연결된 활성 서버가 없습니다.';

  @override
  String get brwTagEditorInvalidNumbers => '연도, 트랙 및 디스크 값은 정수여야 합니다.';

  @override
  String get brwUpdatedSongTags => '곡 태그를 업데이트했습니다';

  @override
  String get brwEditSongTags => '곡 태그 편집';

  @override
  String get brwSeparateArtistsHint => '여러 아티스트는 ; 로 구분하세요';

  @override
  String get brwYearMustBeWholeNumber => '연도는 정수여야 합니다.';

  @override
  String get brwNoFieldsModified => '수정된 필드가 없습니다.';

  @override
  String brwUpdatedTracksFailed(int updated, int failed) {
    return '트랙 $updated개 업데이트됨 ($failed개 실패)';
  }

  @override
  String brwUpdatedTagsOnTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개의 태그를 업데이트했습니다',
      one: '트랙 1개의 태그를 업데이트했습니다',
    );
    return '$_temp0';
  }

  @override
  String brwEditAlbumTagsNamed(String name) {
    return '앨범 태그 편집 — $name';
  }

  @override
  String get brwEditAlbumTags => '앨범 태그 편집';

  @override
  String get brwOnlyModifiedFieldsWritten => '수정된 필드만 이 앨범의 모든 트랙에 기록됩니다';

  @override
  String get brwTrackArtistsBatchOverride => '트랙 아티스트 (선택적 일괄 덮어쓰기)';

  @override
  String get brwLeaveBlankKeepTrackArtists => '트랙별 아티스트를 유지하려면 비워 두세요';

  @override
  String get brwArtistNameEmpty => '아티스트 이름은 비워 둘 수 없습니다.';

  @override
  String get brwSelectAtLeastOneTagField => '업데이트할 태그 필드를 하나 이상 선택하세요.';

  @override
  String brwRenamedArtistAcrossTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개에서 아티스트 이름을 변경했습니다',
      one: '트랙 1개에서 아티스트 이름을 변경했습니다',
    );
    return '$_temp0';
  }

  @override
  String brwEditArtistTagsNamed(String name) {
    return '아티스트 태그 편집 — $name';
  }

  @override
  String get brwEditArtistTags => '아티스트 태그 편집';

  @override
  String get brwUpdateTrackArtists => '트랙 아티스트 업데이트';

  @override
  String get brwUpdateAlbumArtists => '앨범 아티스트 업데이트';

  @override
  String get brwCoArtistsPreserved => '; 로 구분된 공동 아티스트 태그는 유지됩니다.';

  @override
  String brwCreatedSmartPlaylist(String name) {
    return '스마트 플레이리스트 \"$name\"을(를) 만들었습니다';
  }

  @override
  String brwUpdatedSmartPlaylist(String name) {
    return '스마트 플레이리스트 \"$name\"을(를) 업데이트했습니다';
  }

  @override
  String brwFailedSaveSmartPlaylist(String error) {
    return '스마트 플레이리스트 저장 실패: $error';
  }

  @override
  String brwEnterValidNumberFor(String field) {
    return '\"$field\"에 유효한 숫자를 입력하세요.';
  }

  @override
  String brwEnterValueFor(String field) {
    return '\"$field\"의 값을 입력하세요.';
  }

  @override
  String get brwPleaseEnterPlaylistName => '플레이리스트 이름을 입력하세요.';

  @override
  String get brwSortRandom => '무작위';

  @override
  String get brwSortTitleAz => '제목 (A-Z)';

  @override
  String get brwSortArtistAz => '아티스트 (A-Z)';

  @override
  String get brwSortYearNewest => '연도 (최신순)';

  @override
  String get brwSortYearOldest => '연도 (오래된순)';

  @override
  String get brwSortBpmSlowest => 'BPM (느린순)';

  @override
  String get brwSortBpmFastest => 'BPM (빠른순)';

  @override
  String get brwSortEnergyHighest => '에너지 (높은순)';

  @override
  String get brwSortDurationShortest => '재생 시간 (짧은순)';

  @override
  String get brwSortDurationLongest => '재생 시간 (긴순)';

  @override
  String get brwOpContains => '포함';

  @override
  String get brwOpNotContains => '포함하지 않음';

  @override
  String get brwOpIs => '일치';

  @override
  String get brwOpIsNot => '일치하지 않음';

  @override
  String get brwOpStartsWith => '다음으로 시작';

  @override
  String get brwOpEndsWith => '다음으로 끝남';

  @override
  String get brwTemplateUnplayedFavorites => '미재생 즐겨찾기';

  @override
  String get brwTemplateRecentlyAdded => '최근 추가됨';

  @override
  String get brwTemplateLosslessOnly => '무손실 전용';

  @override
  String get brwTemplateHighEnergy => '높은 에너지';

  @override
  String get brwTemplateForgottenGems => '잊혀진 명곡';

  @override
  String brwHintExample(String example) {
    return '예: $example';
  }

  @override
  String get brwHintExplicitClean => 'explicit / clean';

  @override
  String get brwHintPlaylistId => '플레이리스트 ID';

  @override
  String get brwHintSmartPlaylistName => '예: 심야 즐겨찾기';

  @override
  String get brwRuleFieldRating => '평점 (1–5)';

  @override
  String get brwRuleFieldStarred => '즐겨찾기';

  @override
  String get brwRuleFieldNeverPlayed => '재생한 적 없음';

  @override
  String get brwRuleFieldAddedWithinDays => '최근 추가 기간 (일)';

  @override
  String get brwRuleFieldPlayedWithinDays => '최근 재생 기간 (일)';

  @override
  String get brwRuleFieldEnergy => '에너지 (0–1)';

  @override
  String get brwRuleFieldBrightness => '밝기 (0–1)';

  @override
  String get brwRuleFieldDuration => '재생 시간 (초)';

  @override
  String get brwRuleFieldMood => '분위기';

  @override
  String get brwRuleFieldRecordLabel => '레코드 레이블';

  @override
  String get brwRuleFieldAudioFormat => '오디오 형식';

  @override
  String get brwRuleFieldBitrate => '비트레이트 (kbps)';

  @override
  String get brwRuleFieldSampleRate => '샘플레이트 (Hz)';

  @override
  String get brwRuleFieldBitDepth => '비트 심도';

  @override
  String get brwRuleFieldLossless => '무손실';

  @override
  String get brwRuleFieldHasLyrics => '가사 있음';

  @override
  String get brwRuleFieldExplicitStatus => '유해 콘텐츠 여부';

  @override
  String get brwRuleFieldInPlaylist => '플레이리스트에 포함';

  @override
  String get brwRuleFieldNotInPlaylist => '플레이리스트에 미포함';

  @override
  String get brwRuleFieldLibraryId => '라이브러리 ID';

  @override
  String get brwNewSmartPlaylist => '새 스마트 플레이리스트';

  @override
  String get brwEditSmartPlaylist => '스마트 플레이리스트 편집';

  @override
  String get brwNameLabel => '이름';

  @override
  String get brwPreviewingMatchingTracks => '일치하는 트랙 미리보는 중…';

  @override
  String brwLivePreviewMatchingTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '실시간 미리보기: 일치하는 트랙 $count개',
      one: '실시간 미리보기: 일치하는 트랙 1개',
    );
    return '$_temp0';
  }

  @override
  String get brwPreviewUnavailable => '미리보기를 사용할 수 없음';

  @override
  String get brwMatch => '일치 조건';

  @override
  String get brwNestedGroupMatch => '중첩 그룹 — 일치 조건';

  @override
  String get brwRemoveGroup => '그룹 제거';

  @override
  String get brwPlaylistLabel => '플레이리스트';

  @override
  String get brwRemoveRule => '규칙 제거';

  @override
  String brwSyncedDownloadsQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '다운로드 동기화 완료 — 새 트랙 $count개를 대기열에 추가했습니다.',
      one: '다운로드 동기화 완료 — 새 트랙 1개를 대기열에 추가했습니다.',
    );
    return '$_temp0';
  }

  @override
  String get brwAllDownloadsUpToDate => '다운로드한 모든 앨범과 플레이리스트가 최신 상태입니다.';

  @override
  String brwSyncedCollectionQueued(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$title\" 동기화 완료 — 새 트랙 $count개를 대기열에 추가했습니다.',
      one: '\"$title\" 동기화 완료 — 새 트랙 1개를 대기열에 추가했습니다.',
    );
    return '$_temp0';
  }

  @override
  String brwCollectionUpToDate(String title) {
    return '\"$title\"은(는) 이미 최신 상태입니다.';
  }

  @override
  String brwRedownloadingCollection(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$title\"의 트랙 $count개를 현재 음질로 다시 다운로드하는 중입니다.',
      one: '\"$title\"의 트랙 1개를 현재 음질로 다시 다운로드하는 중입니다.',
    );
    return '$_temp0';
  }

  @override
  String brwNoTracksToRedownload(String title) {
    return '\"$title\"에서 다시 다운로드할 수 있는 트랙이 없습니다.';
  }

  @override
  String brwRedownloadingTrack(String title) {
    return '\"$title\"을(를) 현재 음질로 다시 다운로드하는 중입니다.';
  }

  @override
  String brwUnableToRedownloadTrack(String title) {
    return '\"$title\"을(를) 다시 다운로드할 수 없습니다.';
  }

  @override
  String get brwOfflineModeOn => '오프라인 모드: 켜짐';

  @override
  String get brwSyncing => '동기화 중…';

  @override
  String get brwSyncNow => '지금 동기화';

  @override
  String get brwOfflineDownloadsNativeOnly =>
      '오프라인 파일 다운로드는 네이티브 데스크톱 및 모바일 앱에서 사용할 수 있습니다.';

  @override
  String brwCachedOfflineLyrics(int count) {
    return '트랙 $count개의 오프라인 가사를 캐시했습니다.';
  }

  @override
  String get brwNoNewOfflineLyrics => '오프라인 트랙에 새로 가져올 가사가 없습니다.';

  @override
  String get brwDownloadsFilterHint =>
      '제목, 아티스트, 앨범 또는 형식으로 필터링 (예: flac, opus)…';

  @override
  String get brwClearSearch => '검색 지우기';

  @override
  String brwActiveAndQueuedCount(int count) {
    return '진행 중 및 대기 ($count)';
  }

  @override
  String get brwNoMatchingActiveDownloads => '일치하는 진행 중인 다운로드가 없습니다.';

  @override
  String get brwNoActiveDownloads => '진행 중이거나 대기 중인 다운로드가 없습니다.';

  @override
  String brwFailedDownloadsCount(int count) {
    return '실패한 다운로드 ($count)';
  }

  @override
  String get brwNoMatchingFailedDownloads => '일치하는 실패한 다운로드가 없습니다.';

  @override
  String get brwNoFailedDownloads => '실패한 다운로드가 없습니다.';

  @override
  String get brwNoMatchingDownloadedAlbums => '일치하는 다운로드한 앨범이 없습니다.';

  @override
  String get brwNoDownloadedAlbums => '다운로드한 앨범이 아직 없습니다.';

  @override
  String get brwNoMatchingDownloadedPlaylists => '일치하는 다운로드한 플레이리스트가 없습니다.';

  @override
  String get brwNoDownloadedPlaylists => '다운로드한 플레이리스트가 아직 없습니다.';

  @override
  String get brwNoMatchingDownloadedTracks => '일치하는 다운로드한 트랙이 없습니다.';

  @override
  String brwQueueAndTransfersCount(int count) {
    return '대기열 및 전송 ($count)';
  }

  @override
  String brwNoDownloadedItemsMatch(String query) {
    return '\"$query\"와(과) 일치하는 다운로드 항목이 없습니다.';
  }

  @override
  String get brwRemoveDownloadedPlaylistTitle => '다운로드한 플레이리스트를 제거할까요?';

  @override
  String get brwRemoveDownloadedAlbumTitle => '다운로드한 앨범을 제거할까요?';

  @override
  String brwRemoveOfflineDownloadsBody(String title) {
    return '이 기기에서 \"$title\"의 오프라인 다운로드를 제거할까요?';
  }

  @override
  String get brwClearAllDownloadsTitle => '모든 다운로드를 지울까요?';

  @override
  String get brwClearAllDownloadsBody =>
      '이 기기에서 다운로드한 모든 오디오, 오프라인 커버 및 캐시된 가사를 제거합니다.';

  @override
  String brwStorageUsedOfflineTracksPaused(String size, int count) {
    return '$size 사용 중 · 오프라인 트랙 $count개 · 일시정지됨';
  }

  @override
  String brwStorageUsedOfflineTracks(String size, int count) {
    return '$size 사용 중 · 오프라인 트랙 $count개';
  }

  @override
  String get brwCapUnlimited => '한도: 무제한';

  @override
  String brwCapLabel(String size) {
    return '한도: $size';
  }

  @override
  String get brwCachingLyrics => '가사 캐시 중…';

  @override
  String brwCacheLyricsCount(int count) {
    return '가사 캐시 ($count)';
  }

  @override
  String get brwPaused => '일시정지됨';

  @override
  String get brwDownloadFailed => '다운로드 실패';

  @override
  String brwOfflineProgressSize(int done, int total, String size) {
    return '$done/$total 오프라인 · $size';
  }

  @override
  String get brwMoreActions => '더 많은 작업';

  @override
  String get brwSyncCollection => '컬렉션 동기화';

  @override
  String get brwRedownloadAtCurrentQuality => '현재 음질로 다시 다운로드';

  @override
  String get brwRemoveDownload => '다운로드 제거';

  @override
  String brwTrackAlreadyInPlaylist(String name) {
    return '이 트랙은 이미 \"$name\"에 있습니다.';
  }

  @override
  String brwAllTracksAlreadyInPlaylist(int count, String name) {
    return '트랙 $count개가 모두 이미 \"$name\"에 있습니다.';
  }

  @override
  String brwSomeTracksAlreadyInPlaylist(
    int duplicateCount,
    int totalCount,
    String name,
  ) {
    return '트랙 $totalCount개 중 $duplicateCount개가 이미 \"$name\"에 있습니다.';
  }

  @override
  String get brwSkipDuplicates => '중복 건너뛰기';

  @override
  String brwRemovedDuplicateTracks(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$name\"에서 중복 트랙 $count개를 제거했습니다',
      one: '\"$name\"에서 중복 트랙 1개를 제거했습니다',
    );
    return '$_temp0';
  }

  @override
  String brwFailedRemoveDuplicates(String error) {
    return '중복 제거 실패: $error';
  }

  @override
  String get brwNeedAtLeastTwoTracksToSort => '정렬하려면 트랙이 최소 2개 필요합니다';

  @override
  String brwSortedPlaylistBy(String name, String field, String order) {
    return '\"$name\"을(를) $field($order) 기준으로 정렬했습니다';
  }

  @override
  String get brwOrderAscendingHint => 'A–Z / 낮음–높음';

  @override
  String get brwOrderDescendingHint => 'Z–A / 높음–낮음';

  @override
  String brwFailedSortPlaylist(String error) {
    return '플레이리스트 정렬 실패: $error';
  }

  @override
  String get brwSortFieldRating => '평점';

  @override
  String get brwSortAndSaveOrderTitle => '정렬 및 순서 저장';

  @override
  String get brwSortAndSave => '정렬 및 저장';

  @override
  String get brwClone => '복제';

  @override
  String brwPlaylistCopyName(String name) {
    return '$name (사본)';
  }

  @override
  String brwCopiesTrackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개 복사',
      one: '트랙 1개 복사',
    );
    return '$_temp0';
  }

  @override
  String brwClonedPlaylistAs(String name) {
    return '플레이리스트를 \"$name\"(으)로 복제했습니다';
  }

  @override
  String brwFailedClonePlaylist(String error) {
    return '플레이리스트 복제 실패: $error';
  }

  @override
  String brwAddsTrackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개 추가',
      one: '트랙 1개 추가',
    );
    return '$_temp0';
  }

  @override
  String brwCreatedPlaylist(String name) {
    return '플레이리스트 \"$name\"을(를) 만들었습니다';
  }

  @override
  String brwFailedCreatePlaylist(String error) {
    return '플레이리스트 만들기 실패: $error';
  }

  @override
  String brwFailedLoadPlaylists(String error) {
    return '플레이리스트 불러오기 실패: $error';
  }

  @override
  String brwAddedItemToPlaylist(String item, String playlist) {
    return '\"$item\"을(를) $playlist에 추가했습니다';
  }

  @override
  String brwFailedAddToPlaylist(String error) {
    return '플레이리스트 추가 실패: $error';
  }

  @override
  String get brwNewPlaylistEllipsis => '새 플레이리스트…';

  @override
  String brwFailedUpdatePlaylist(String error) {
    return '플레이리스트 업데이트 실패: $error';
  }

  @override
  String get brwVisibleToOtherUsers => '이 서버의 다른 사용자에게 공개';

  @override
  String get brwOnlyVisibleToYou => '나에게만 표시';

  @override
  String brwDeletePlaylistFromServer(String name) {
    return '서버에서 \"$name\"을(를) 삭제할까요?';
  }

  @override
  String brwFailedDeletePlaylist(String error) {
    return '플레이리스트 삭제 실패: $error';
  }

  @override
  String brwAddedTracksToPlaylist(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$name\"에 트랙 $count개를 추가했습니다',
      one: '\"$name\"에 트랙 1개를 추가했습니다',
    );
    return '$_temp0';
  }

  @override
  String brwFailedAddTracks(String error) {
    return '트랙 추가 실패: $error';
  }

  @override
  String brwAddTracksToPlaylist(String name) {
    return '$name에 트랙 추가';
  }

  @override
  String get brwSearchSongsToAddHint => '추가할 곡 검색…';

  @override
  String get brwTypeToSearchTracks => '라이브러리에서 트랙을 검색하려면 입력하세요';

  @override
  String brwNoTracksFoundForQuery(String query) {
    return '\"$query\"에 해당하는 트랙을 찾을 수 없습니다';
  }

  @override
  String get brwSelectTracksToAdd => '추가할 트랙 선택';

  @override
  String brwSelectedCount(int count) {
    return '$count개 선택됨';
  }

  @override
  String get brwM3u8PlaylistsFileType => 'M3U8 플레이리스트';

  @override
  String brwExportedFileToPath(String filename, String path) {
    return '\"$filename\"을(를) $path에 내보냈습니다';
  }

  @override
  String brwCopiedM3u8ToClipboard(String name) {
    return '\"$name\"의 M3U8 내보내기 내용을 클립보드에 복사했습니다';
  }

  @override
  String brwFailedExportM3u8(String error) {
    return 'M3U8 내보내기 실패: $error';
  }

  @override
  String get brwImportedPlaylistDefault => '가져온 플레이리스트';

  @override
  String brwImportedPlaylistMatchedUnmatched(
    String name,
    int matched,
    int total,
    int unmatched,
  ) {
    return '\"$name\" 가져옴: $total개 중 $matched개 트랙 일치 ($unmatched개 미일치)';
  }

  @override
  String brwImportedPlaylistMatched(String name, int matched, int total) {
    return '\"$name\" 가져옴: $total개 중 $matched개 트랙 일치';
  }

  @override
  String brwFailedImportM3u8(String error) {
    return 'M3U8 가져오기 실패: $error';
  }

  @override
  String get brwM3uPlaylistsFileType => 'M3U / M3U8 플레이리스트';

  @override
  String brwCouldNotReadFile(String error) {
    return '파일을 읽을 수 없습니다: $error';
  }

  @override
  String get brwChooseM3u8OrPaste => 'M3U8 파일을 선택하거나 플레이리스트 항목을 붙여넣으세요.';

  @override
  String get brwImportM3u8Title => 'M3U8 플레이리스트 가져오기';

  @override
  String brwImportM3u8IntoTitle(String name) {
    return '\"$name\"으로 M3U8 가져오기';
  }

  @override
  String get brwChooseM3u8File => '.m3u8 / .m3u 파일 선택…';

  @override
  String get brwPlaylistNameOptionalInFile => '플레이리스트 이름 (파일에 지정된 경우 선택 사항)';

  @override
  String get brwM3u8ContentLabel => 'M3U8 / M3U 내용';

  @override
  String get brwCloseCommandPalette => '명령 팔레트 닫기';

  @override
  String get brwCloseKeyboardShortcuts => '키보드 단축키 닫기';

  @override
  String brwSearchFailed(String error) {
    return '검색 실패: $error';
  }

  @override
  String get brwPalettePauseSub => '현재 재생 일시정지';

  @override
  String get brwPaletteResumeSub => '재생 재개';

  @override
  String get brwPaletteTogglePlaybackSub => '재생 전환';

  @override
  String get brwPaletteNextTrackSub => '대기열의 다음 트랙으로 건너뛰기';

  @override
  String get brwPalettePrevTrackSub => '이전 트랙으로 돌아가기';

  @override
  String get brwPaletteShuffleOnSub => '현재 셔플이 켜져 있습니다';

  @override
  String get brwPaletteShuffleOffSub => '대기열 셔플';

  @override
  String brwPaletteCurrentValue(String value) {
    return '현재: $value';
  }

  @override
  String brwPaletteActiveValue(String value) {
    return '활성: $value';
  }

  @override
  String get brwPaletteSleepTimer30m => '취침 타이머 (30분)';

  @override
  String get brwPaletteSleepTimer30mSub => '30분 후 페이드 아웃하고 재생을 일시정지합니다';

  @override
  String get brwPaletteSleepAndSpeed => '취침 타이머 및 재생 속도';

  @override
  String brwPaletteSpeedAndSleepSub(String speed, String sleep) {
    return '속도: $speed · 취침: $sleep';
  }

  @override
  String get brwPaletteEqSub => '파라메트릭 및 그래픽 EQ 프리셋 열기';

  @override
  String get brwPaletteListeningSessions => '청취 세션';

  @override
  String get brwPaletteListeningSessionsSub => '공유 청취 세션 호스팅 또는 참여';

  @override
  String get brwPaletteSonicPath => '음향 브리지 만들기 (Sonic 경로)';

  @override
  String get brwPaletteSonicPathSub => '두 트랙 사이의 매끄러운 음향 전환 찾기';

  @override
  String get brwPaletteGoHomeSub => '홈 피드로 이동';

  @override
  String get brwPaletteGoLibrarySub => '앨범, 트랙, 장르, 폴더 및 아티스트 탐색';

  @override
  String get brwPaletteGoPlaylistsSub => '플레이리스트 보기 및 관리';

  @override
  String get brwPaletteGoDownloadsSub => '오프라인 트랙 및 캐시된 앨범';

  @override
  String get brwPaletteDisableOfflineMode => '오프라인 모드 끄기';

  @override
  String get brwPaletteEnableOfflineMode => '오프라인 모드 켜기';

  @override
  String get brwPaletteDisableOfflineSub => '서버 동기화, 온라인 탐색 및 스크로블 업로드 재개';

  @override
  String get brwPaletteEnableOfflineSub => '로컬 다운로드 및 캐시만 사용; 스크로블은 오프라인 대기';

  @override
  String get brwPaletteOpenLocalAudio => '로컬 오디오 파일 열기…';

  @override
  String get brwPaletteOpenLocalAudioSub =>
      '디스크의 로컬 MP3, FLAC, Opus 또는 M4A 파일 직접 재생';

  @override
  String get brwAudioFilesType => '오디오 파일';

  @override
  String get brwPaletteStatsSub => '인기 아티스트, 앨범, 트랙 및 청취 요약 보기';

  @override
  String get brwPalettePlayHistory => '재생 기록';

  @override
  String get brwPalettePlayHistorySub => '최근 스크로블된 트랙의 시간순 로그';

  @override
  String get brwPaletteRescanLocalLibrary => '로컬 라이브러리 다시 스캔';

  @override
  String get brwPaletteRescanLocalLibrarySub =>
      '새로 추가되거나 업데이트된 오디오 파일이 있는지 로컬 음악 폴더 스캔';

  @override
  String get brwPaletteLocalMusicFolders => '로컬 음악 폴더';

  @override
  String get brwPaletteLocalMusicFoldersSub => '설정에서 로컬 폴더 및 M3U 플레이리스트 관리';

  @override
  String get brwPaletteLiveServerActivity => '실시간 서버 활동';

  @override
  String get brwPaletteLiveServerActivitySub => '현재 서버에서 청취자들이 재생 중인 항목 보기';

  @override
  String get brwPaletteBookmarksSub => '저장된 재생 위치에서 트랙 이어서 듣기';

  @override
  String get brwPaletteSaveBookmark => '북마크 저장…';

  @override
  String brwPaletteSaveBookmarkSub(String title) {
    return '\"$title\"의 현재 위치 북마크';
  }

  @override
  String get brwPaletteRadioSub => '서버에서 실시간 인터넷 라디오 방송국 스트리밍';

  @override
  String get brwPalettePodcastsSub => '구독 중인 팟캐스트 채널 및 에피소드 탐색';

  @override
  String get brwPaletteOnzokuManagerSub => 'API 키, 공유, 초대 및 연합 관리';

  @override
  String get brwPaletteServerAdmin => '서버 관리';

  @override
  String get brwPaletteServerAdminSub => '사용자, 라이브러리, 태거, 음향 분석, 트랜스코드 및 로그';

  @override
  String get brwPalettePlayerLayoutEditor => '플레이어 레이아웃 편집기';

  @override
  String get brwPalettePlayerLayoutEditorSub => '모듈형 재생 중 레이아웃 및 프리셋 사용자 지정';

  @override
  String get brwPaletteGoSettingsSub => '화면, 재생, 이퀄라이저 및 데스크톱 환경설정';

  @override
  String get brwPaletteToggleLightDark => '라이트 / 다크 테마 전환';

  @override
  String brwPaletteThemePrefix(String name) {
    return '테마: $name';
  }

  @override
  String get brwPaletteActiveTheme => '활성 테마';

  @override
  String get brwPaletteSwitchColorTheme => '색상 테마 전환';

  @override
  String brwPaletteLayoutPrefix(String name) {
    return '레이아웃: $name';
  }

  @override
  String get brwPaletteActiveLayout => '활성 레이아웃';

  @override
  String get brwPaletteSwitchNowPlayingLayout => '재생 중 레이아웃 전환';

  @override
  String get brwPaletteOpenQueue => '대기열 열기';

  @override
  String get brwPaletteOpenQueueSub => '도킹된 재생 대기열 패널 표시';

  @override
  String get brwPaletteToggleLyrics => '가사 전환';

  @override
  String get brwPaletteHideLyricsSub => '도킹된 가사 패널 숨기기';

  @override
  String get brwPaletteOpenLyricsSub => '오른쪽 패널에서 실시간 가사 열기';

  @override
  String get brwPaletteShortcutsSub => '모든 Kikite 데스크톱 단축키 보기';

  @override
  String get brwPaletteSearchHint => '명령어를 입력하거나 트랙, 앨범, 아티스트 검색...';

  @override
  String get brwCloseEsc => '닫기 (Esc)';

  @override
  String brwNoMatchingActionsFor(String query) {
    return '\"$query\"와(과) 일치하는 작업이 없습니다';
  }

  @override
  String get brwSectionQuickActions => '빠른 작업';

  @override
  String get brwSectionTracks => '트랙';

  @override
  String get brwMoreOptions => '더 많은 옵션';

  @override
  String get brwPlayAlbum => '앨범 재생';

  @override
  String get brwPlayTopSongs => '인기 곡 재생';

  @override
  String get brwAddTopSongsToQueue => '인기 곡을 대기열에 추가';

  @override
  String get brwStartArtistRadio => '아티스트 라디오 시작';

  @override
  String brwNoMatchesFor(String query) {
    return '\"$query\"와(과) 일치하는 항목이 없습니다';
  }

  @override
  String brwViewAllResultsFor(String query) {
    return '\"$query\"의 모든 결과 보기';
  }

  @override
  String get brwShortcutSeek5s => '-5초 / +5초 이동';

  @override
  String get brwShortcutSeek10s => '-10초 / +10초 이동';

  @override
  String get brwShortcutPrevNextTrack => '이전 / 다음 트랙';

  @override
  String get brwShortcutVolume5 => '볼륨 +5% / -5%';

  @override
  String get brwShortcutMuteUnmute => '음소거 / 음소거 해제';

  @override
  String get brwShortcutToggleShuffle => '셔플 전환';

  @override
  String get brwShortcutCycleRepeat => '반복 모드 전환';

  @override
  String get brwShortcutStarTrack => '현재 트랙 즐겨찾기 추가/해제';

  @override
  String get brwShortcutToggleLyrics => '가사 전환';

  @override
  String get brwShortcutTrackInfo => '트랙 정보 및 크레딧';

  @override
  String get brwShortcutOpenPalette => '명령 팔레트 열기';

  @override
  String get brwShortcutFocusSearch => '검색 / 필터에 포커스';

  @override
  String get brwShortcutGoToSearch => '검색으로 이동';

  @override
  String get brwShortcutToggleQueueLyrics => '대기열 및 가사 패널 전환';

  @override
  String get brwShortcutToggleExpandedPlayer => '확장 / 전체 화면 플레이어 전환';

  @override
  String get brwShortcutNavBackForward => '뒤로 / 앞으로 이동';

  @override
  String get brwShortcutCloseOverlay => '오버레이 닫기 / 플레이어 접기';

  @override
  String get brwShortcutShowShortcuts => '키보드 단축키 표시';

  @override
  String get brwCustomize => '사용자 지정';

  @override
  String get brwSectionPlayback => '재생';

  @override
  String get brwSectionNavigationView => '탐색 및 보기';

  @override
  String brwFailedListAlbums(String error) {
    return '앨범 목록 불러오기 실패: $error';
  }

  @override
  String brwErrorPrefix(String error) {
    return '오류: $error';
  }

  @override
  String brwFailedReadDroppedFiles(String error) {
    return '드롭한 파일 읽기 실패: $error';
  }

  @override
  String get brwNoSupportedDroppedFiles =>
      '지원되는 오디오 파일, 압축 파일, 커버 아트 또는 .lrc 파일을 찾을 수 없습니다.';

  @override
  String get brwAudioArchivesCompanionType => '오디오, 압축 파일 및 보조 파일';

  @override
  String get brwFilePickerUnavailable => '이 시스템에서는 파일 선택기를 사용할 수 없습니다.';

  @override
  String brwFailedReadFolder(String name, String error) {
    return '폴더 \"$name\" 읽기 실패: $error';
  }

  @override
  String brwNoSupportedFilesInFolder(String name) {
    return '\"$name\"에서 지원되는 오디오, 커버 아트 또는 .lrc 파일을 찾을 수 없습니다.';
  }

  @override
  String get brwMusicLibraryDefault => '음악 라이브러리';

  @override
  String get brwServerLibraryDefault => '서버 라이브러리';

  @override
  String get brwFileDoesNotExist => '파일이 존재하지 않습니다';

  @override
  String get brwCannotReadFileStream => '파일 스트림을 읽을 수 없습니다';

  @override
  String get brwCancelled => '취소됨';

  @override
  String brwUploadCancelledSummary(int done, int total) {
    return '업로드 취소됨 ($total개 중 $done개 완료)';
  }

  @override
  String brwUploadFailedSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '업로드 실패 (파일 $count개 실패)',
      one: '업로드 실패 (파일 1개 실패)',
    );
    return '$_temp0';
  }

  @override
  String brwUploadBeetsSummaryWithFailed(int count, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개 업로드됨 — Beets 자동 태깅 대기열에 추가됨 ($failed개 실패)',
      one: '트랙 1개 업로드됨 — Beets 자동 태깅 대기열에 추가됨 ($failed개 실패)',
    );
    return '$_temp0';
  }

  @override
  String brwUploadBeetsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '트랙 $count개 업로드됨 — Beets 자동 태깅 대기열에 추가됨',
      one: '트랙 1개 업로드됨 — Beets 자동 태깅 대기열에 추가됨',
    );
    return '$_temp0';
  }

  @override
  String brwUploadSuccessSummaryWithFailed(int count, String dest, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$dest에 트랙 $count개 업로드됨 — 라이브러리 업데이트됨 ($failed개 실패)',
      one: '$dest에 트랙 1개 업로드됨 — 라이브러리 업데이트됨 ($failed개 실패)',
    );
    return '$_temp0';
  }

  @override
  String brwUploadSuccessSummary(int count, String dest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$dest에 트랙 $count개 업로드됨 — 라이브러리 업데이트됨',
      one: '$dest에 트랙 1개 업로드됨 — 라이브러리 업데이트됨',
    );
    return '$_temp0';
  }

  @override
  String brwUploadSkippedSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '파일 $count개 건너뜀',
      one: '파일 1개 건너뜀',
    );
    return '$_temp0';
  }

  @override
  String get brwUploadFinished => '업로드 완료';

  @override
  String get brwUploadAndManageMusic => '음악 업로드 및 관리';

  @override
  String get brwManageUploads => '업로드 관리';

  @override
  String get brwMyUploadLibrary => '내 업로드 라이브러리';

  @override
  String get brwUploadEmptyHint =>
      '오디오 트랙, 압축 파일(.zip, .tar.gz, .tar.bz2), 커버 아트 또는 .lrc 가사를 추가하세요.';

  @override
  String brwFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '파일 $count개',
      one: '파일 1개',
    );
    return '$_temp0';
  }

  @override
  String get brwCancelling => '취소 중…';

  @override
  String brwUploadingProgress(int done, int total) {
    return '업로드 중 $done/$total…';
  }

  @override
  String get brwUploadAction => '업로드';

  @override
  String get brwStatusPending => '대기 중';

  @override
  String get brwStatusIngesting => '수집 중…';

  @override
  String get brwStatusUploading => '업로드 중';

  @override
  String get brwStatusQueuedForBeets => 'Beets 대기 중';

  @override
  String get brwStatusSkipped => '건너뜀';

  @override
  String brwRemoveItemTooltip(String name) {
    return '$name 제거';
  }

  @override
  String brwCouldNotLoadUploadLib(String error) {
    return '업로드 라이브러리를 불러올 수 없습니다: $error';
  }

  @override
  String get brwNoPersonalUploadLib =>
      '생성된 개인 업로드 라이브러리가 아직 없습니다 — 트랙을 업로드하여 만들어 보세요.';

  @override
  String get brwPublicToAll => '모두에게 공개';

  @override
  String brwUploadLibStats(int songs, int access, int total) {
    return '$songs곡 · $access/$total 사용자';
  }

  @override
  String brwForceScanStarted(String name) {
    return '$name의 강제 스캔을 시작했습니다';
  }

  @override
  String brwLibNowPrivate(String name) {
    return '$name이(가) 이제 비공개로 설정되었습니다';
  }

  @override
  String brwLibNowPublic(String name) {
    return '$name이(가) 이제 모든 사용자에게 공개됩니다';
  }

  @override
  String get brwMakePrivate => '비공개로 전환';

  @override
  String get brwMakePublicToAll => '모두에게 공개로 전환';

  @override
  String get brwAdminUploadLibrariesHeading => '모든 사용자의 업로드 라이브러리 (관리자)';

  @override
  String brwCouldNotLoadAdminUploadLibs(String error) {
    return '관리자 업로드 라이브러리를 불러올 수 없습니다: $error';
  }

  @override
  String get brwNoPerUserUploadLibs => '사용자별 업로드 라이브러리를 찾을 수 없습니다.';

  @override
  String brwAdminLibStats(int songs, int albums, String path) {
    return '$songs곡 · 앨범 $albums개 · $path';
  }

  @override
  String brwScanStartedFor(String name) {
    return '$name의 스캔을 시작했습니다';
  }

  @override
  String brwLibSharedWithAll(String name) {
    return '$name을(를) 모든 사용자와 공유했습니다';
  }

  @override
  String brwLibSetToPrivate(String name) {
    return '$name을(를) 비공개로 설정했습니다';
  }

  @override
  String brwRemovedLibraryEntry(String name) {
    return '라이브러리 항목 $name을(를) 제거했습니다';
  }

  @override
  String brwAlbumsInLibrary(String name) {
    return '$name의 앨범';
  }

  @override
  String get brwDefaultLibraryName => '라이브러리';

  @override
  String get brwNoAlbumsIndexedYet => '이 라이브러리에 아직 인덱싱된 앨범이 없습니다.';

  @override
  String brwShareLogInvalidUrl(String title) {
    return '실패 $title: 잘못된 스트림 URL';
  }

  @override
  String brwShareLogDownloadHttp(String title, int code) {
    return '실패 $title: 다운로드 HTTP $code';
  }

  @override
  String brwShareLogUploaded(String filename) {
    return '완료 $filename 업로드됨';
  }

  @override
  String brwShareLogOk(String item) {
    return '완료 $item';
  }

  @override
  String brwShareLogSkipReason(String name, String reason) {
    return '건너뜀 $name: $reason';
  }

  @override
  String brwShareLogFailReason(String title, String error) {
    return '실패 $title: $error';
  }

  @override
  String get brwShareLogCancelled => '건너뜀 가져오기 취소됨';

  @override
  String get brwSharedPlaylistDefault => '공유된 플레이리스트';

  @override
  String brwShareLogSavedPlaylist(String name, int count) {
    return '완료 플레이리스트 \"$name\" 저장됨 (트랙 $count개)';
  }

  @override
  String brwShareLogPlaylistFailed(String name, String error) {
    return '실패 플레이리스트 \"$name\": $error';
  }

  @override
  String brwImportedTracksToServer(int count, String server) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$server에 트랙 $count개를 가져왔습니다',
      one: '$server에 트랙 1개를 가져왔습니다',
    );
    return '$_temp0';
  }

  @override
  String get brwDefaultServerName => '서버';

  @override
  String get brwSharedItemsDefault => '공유 항목';

  @override
  String brwUploadToServer(String server) {
    return '$server에 업로드';
  }

  @override
  String brwTransferTracksToLibrary(int count, String share, String server) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$share\"에서 내 $server 라이브러리로 트랙 $count개를 전송합니다.',
      one: '\"$share\"에서 내 $server 라이브러리로 트랙 1개를 전송합니다.',
    );
    return '$_temp0';
  }

  @override
  String brwCreatePlaylistAfterUpload(String name) {
    return '업로드 후 플레이리스트 \"$name\" 만들기';
  }

  @override
  String brwImportingProgress(int current, int total) {
    return '가져오는 중 $current / $total…';
  }

  @override
  String get brwUploadAgain => '다시 업로드';

  @override
  String get brwStartUpload => '업로드 시작';

  @override
  String get plrBalanceCenter => '중앙';

  @override
  String plrBalanceLeft(int percent) {
    return '좌 $percent%';
  }

  @override
  String plrBalanceRight(int percent) {
    return '우 $percent%';
  }

  @override
  String plrEqActivePreset(String preset) {
    return '활성 · $preset';
  }

  @override
  String plrEqActivePresetWithPreamp(String preset, String preamp) {
    return '활성 · $preset · 프리앰프 $preamp';
  }

  @override
  String get plrEqOffSummary => '꺼짐 · 10밴드 EQ 및 프리앰프';

  @override
  String plrEqDeletePresetTooltip(String name) {
    return '\"$name\" 프리셋 삭제';
  }

  @override
  String get plrEqSkipSilenceSubtitleActive => '-45 dB 미만의 긴 무음 구간을 건너뜁니다';

  @override
  String get plrEqSkipSilenceSubtitleInactive => '재생 중 무음 구간을 자동으로 건너뜁니다';

  @override
  String get plrEqPresetNameHint => '예: 스튜디오 헤드폰';

  @override
  String get plrChannelsMono => '모노 (1ch)';

  @override
  String get plrChannelsStereo => '스테레오 (2ch)';

  @override
  String plrChannelsMultichannel(int count) {
    return '멀티채널 (${count}ch)';
  }

  @override
  String get plrCreditContributor => '참여자';

  @override
  String plrCopiedValue(String label) {
    return '$label 복사됨';
  }

  @override
  String plrCopyValueTooltip(String label) {
    return '$label 복사';
  }

  @override
  String plrBitDepth(int bits) {
    return '$bits비트';
  }

  @override
  String plrTrackNumber(int number) {
    return '트랙 $number';
  }

  @override
  String plrDiscNumber(int number) {
    return '디스크 $number';
  }

  @override
  String get plrRemoveFavorite => '즐겨찾기에서 제거';

  @override
  String get plrFavoriteTrack => '트랙 즐겨찾기';

  @override
  String plrReplayGainWithPeak(String gain, String peak) {
    return '$gain dB · 피크 $peak';
  }

  @override
  String get plrFilePathLower => '파일 경로';

  @override
  String get plrTrackInfoWorks => '작품';

  @override
  String get plrTrackInfoMovements => '악장';

  @override
  String get plrTrackInfoGroupings => '그룹';

  @override
  String get plrTrackInfoMusicBrainzId => 'MusicBrainz ID';

  @override
  String get plrSonicConnectToSearch => '트랙을 검색하려면 서버에 연결하세요.';

  @override
  String get plrSonicPickTwoDifferent => '음향 브리지를 만들려면 서로 다른 두 트랙을 선택하세요.';

  @override
  String get plrSonicNoActiveServer => '연결된 활성 서버가 없습니다.';

  @override
  String get plrSonicNoBridgeFound =>
      '음향 브리지를 찾지 못했습니다. 두 트랙 모두 Sonic 분석이 완료되었는지 확인하세요.';

  @override
  String plrSonicAddedBridgeToQueue(int count) {
    return '브리지 트랙 $count개를 대기열에 추가했습니다.';
  }

  @override
  String plrSonicBridgeDefaultName(String startTitle, String endTitle) {
    return '브리지: $startTitle → $endTitle';
  }

  @override
  String get plrSonicSaveBridgeTitle => '음향 브리지를 플레이리스트로 저장';

  @override
  String plrSonicSavedPlaylist(String name, int count) {
    return '\"$name\" 저장됨 (트랙 $count개).';
  }

  @override
  String plrSonicFailedSavePlaylist(String error) {
    return '플레이리스트 저장 실패: $error';
  }

  @override
  String get plrSonicPathTitle => '음향 브리지 (Sonic 경로)';

  @override
  String get plrSonicPathDescription =>
      '오디오 유사도 임베딩을 사용하여 두 트랙 사이의 매끄러운 음향 전환을 생성합니다.';

  @override
  String get plrSonicStartTrack => '시작 트랙';

  @override
  String get plrSonicDestinationTrack => '도착 트랙';

  @override
  String get plrSonicSearchStartTrack => '시작 트랙 검색';

  @override
  String get plrSonicSearchDestinationTrack => '도착 트랙 검색';

  @override
  String get plrSonicSearchHint => '제목, 아티스트 또는 앨범…';

  @override
  String get plrClearSearch => '검색 지우기';

  @override
  String get plrSonicBridgeLength => '브리지 길이:';

  @override
  String get plrSonicBuilding => '생성 중…';

  @override
  String get plrSonicBuildBridge => '브리지 만들기';

  @override
  String plrSonicPreviewCount(int count) {
    return '미리보기 (트랙 $count개)';
  }

  @override
  String get plrSavingEllipsis => '저장 중…';

  @override
  String get plrSonicSavePlaylist => '플레이리스트 저장';

  @override
  String get plrSonicAddToQueue => '대기열에 추가';

  @override
  String get plrSonicPlayBridge => '브리지 재생';

  @override
  String get plrSonicSelectUsingSearch => '아래 검색을 통해 선택하세요';

  @override
  String get plrSonicPicking => '선택 중';

  @override
  String get plrSonicChange => '변경';

  @override
  String plrClearedUpNext(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '다음 재생에서 트랙 $count개를 비웠습니다',
      one: '다음 재생에서 트랙 1개를 비웠습니다',
    );
    return '$_temp0';
  }

  @override
  String get plrRemoveFromQueue => '대기열에서 제거';

  @override
  String get plrQueueActions => '대기열 작업';

  @override
  String get plrNoMatchingTracksInQueue => '대기열에 일치하는 트랙이 없습니다';

  @override
  String get plrQueueIsEmpty => '대기열이 비어 있습니다';

  @override
  String get plrCastTitle => '기기로 캐스트';

  @override
  String get plrCastConnecting => '연결 중…';

  @override
  String get plrCastConnectedRelay => '연결됨 · 로컬 릴레이 활성';

  @override
  String get plrCastStopCasting => '캐스팅 중지';

  @override
  String get plrCastMobileOnlyNotice =>
      'Chromecast 캐스팅은 Android 또는 iOS 앱이 필요합니다.';

  @override
  String get plrCastSearching => 'Wi-Fi에서 Chromecast 기기 검색 중…';

  @override
  String get plrCastNoDevicesFound => 'Chromecast 기기를 찾을 수 없습니다.';

  @override
  String get plrCastAirplayMacSubtitle => 'macOS 시스템 오디오 출력을 전환합니다 (자동 출력 필요)';

  @override
  String get plrCastAirplayIosSubtitle => 'AirPlay 스피커 및 Apple TV로 스트리밍';

  @override
  String get plrLrclibTitleArtistRequired => '게시하려면 트랙 제목과 아티스트가 필요합니다.';

  @override
  String get plrLrclibEmptyLyrics => '게시할 내용이 없습니다: 가사가 비어 있습니다.';

  @override
  String get plrLrclibPublished => 'LRCLIB에 게시했습니다.';

  @override
  String get plrLrclibEndpointChallenge => '챌린지 요청';

  @override
  String get plrLrclibEndpointPublish => '게시';

  @override
  String get plrLrclibChallengeNotJson => 'LRCLIB 챌린지 응답이 JSON 형식이 아닙니다.';

  @override
  String get plrLrclibChallengeMissingFields =>
      'LRCLIB 챌린지 응답에 prefix/target 필드가 누락되었습니다.';

  @override
  String plrLrclibRequestFailed(String endpoint, int statusCode) {
    return 'LRCLIB $endpoint 실패 ($statusCode)';
  }

  @override
  String plrLrclibRequestFailedDetail(
    String endpoint,
    int statusCode,
    String detail,
  ) {
    return 'LRCLIB $endpoint 실패 ($statusCode): $detail';
  }

  @override
  String get plrPublishToLrclib => 'LRCLIB에 게시';

  @override
  String get plrPublishToLrclibSubtitle => '작업 증명 챌린지를 해결한 뒤 가사를 제출합니다.';

  @override
  String get plrLrclibChallengeInvalidTarget => 'LRCLIB 챌린지 대상의 길이가 잘못되었습니다.';

  @override
  String get plrLyricsRefetchedFromServer => '서버에서 가사를 다시 가져왔습니다.';

  @override
  String plrRefetchFailed(String error) {
    return '다시 가져오기 실패: $error';
  }

  @override
  String get plrLyricsEditorServerRequired =>
      '동기화 가사 편집기는 Onzoku 서버 또는 로컬 폴더 모드가 필요합니다.';

  @override
  String get plrRefetching => '다시 가져오는 중...';

  @override
  String get plrRefetchLyrics => '가사 다시 가져오기';

  @override
  String get plrLyricLineCopied => '가사 줄을 복사했습니다';

  @override
  String get plrLyricQuoteCopied => '가사 인용문을 복사했습니다';

  @override
  String get plrNoLyricsShort => '가사 없음';

  @override
  String get plrLyricsEmptySourcesHint => '로컬 태그와 가사 공급자 모두에서 텍스트를 찾지 못했습니다.';

  @override
  String get plrNoLyricsLines => '가사 줄 없음';

  @override
  String get plrEmptyLyricsPayload => '서버에서 빈 가사 데이터가 반환되었습니다.';

  @override
  String get plrLyricsModeWordSynced => '단어 동기화';

  @override
  String get plrLyricsModeLineSynced => '줄 동기화';

  @override
  String get plrLyricsModeUnsynced => '비동기화';

  @override
  String get plrHideTranslations => '번역 숨기기';

  @override
  String get plrShowTranslations => '번역 표시';

  @override
  String get plrCopyLyrics => '가사 복사';

  @override
  String get plrLyricsCopiedToClipboard => '가사를 클립보드에 복사했습니다';

  @override
  String plrProvidedBySource(String source) {
    return '$source 제공';
  }

  @override
  String get plrTapAgainToRefetch => '다시 탭하여 재요청';

  @override
  String get plrRefetchShort => '다시 가져오기';

  @override
  String get plrEditSyncedLyrics => '동기화 가사 편집';

  @override
  String get plrLocalLyricsFile => '로컬 가사 파일';

  @override
  String get plrEmbeddedTags => '내장 태그';

  @override
  String get plrLyricsEditorModeRaw => '일반 / 원본';

  @override
  String get plrLyricsEditorModeLineSync => '줄 동기화';

  @override
  String get plrLyricsEditorModeWordSync => '단어 동기화';

  @override
  String get plrNoActiveServerConnected => '연결된 활성 서버가 없습니다.';

  @override
  String get plrLocalLyricsWebUnsupported => '웹에서는 로컬 폴더 가사 편집을 지원하지 않습니다.';

  @override
  String get plrLocalTrackNotFound => '라이브러리에서 로컬 트랙을 찾을 수 없습니다.';

  @override
  String plrCouldNotLoadLocalLyrics(String error) {
    return '로컬 가사를 불러올 수 없습니다: $error';
  }

  @override
  String plrCouldNotLoadRawLyrics(String error) {
    return '원본 가사를 불러올 수 없습니다: $error';
  }

  @override
  String plrShiftedAllTimestamps(String offset) {
    return '모든 타임스탬프를 ${offset}ms 이동했습니다';
  }

  @override
  String get plrEnterValidOffsetMs =>
      '유효한 ms 단위 정수 오프셋을 입력하세요 (예: +250 또는 -300).';

  @override
  String get plrTimestampsStripped => '타임스탬프가 제거되었습니다.';

  @override
  String get plrEditTimestamp => '타임스탬프 편집';

  @override
  String get plrTimestampHintClear => '01:23.45 (지우려면 비워 두세요)';

  @override
  String get plrInvalidTimestampFormat =>
      '잘못된 타임스탬프입니다. mm:ss.xx 형식을 사용하세요 (예: 01:23.45).';

  @override
  String get plrPlaybackControlsListenOnly => '청취 전용 세션에서는 재생 컨트롤이 비활성화됩니다.';

  @override
  String get plrCannotReplaceSessionQueue =>
      '이 세션에서는 대기열을 교체할 수 없습니다. 단독으로 재생하려면 세션에서 나가세요.';

  @override
  String get plrActiveListeningSession => '활성 청취 세션';

  @override
  String plrSessionReplaceRemotePrompt(String device) {
    return '이 트랙은 활성 세션 대기열에 없습니다. 여기서 재생하면 $device의 대기열이 교체됩니다.';
  }

  @override
  String get plrTheRemoteDevice => '원격 기기';

  @override
  String plrSessionReplaceGroupPrompt(int count) {
    return '이 트랙은 활성 청취 세션 대기열($count대 기기)에 없습니다. 공유 대기열을 교체하거나, 단독 동기화를 위해 세션에서 나갈까요?';
  }

  @override
  String get plrLeaveAndPlaySolo => '나가고 단독 재생';

  @override
  String get plrReplaceSessionQueue => '세션 대기열 교체';

  @override
  String plrCouldNotStartTrack(String error) {
    return '트랙을 시작할 수 없습니다: $error';
  }

  @override
  String get plrLyricsFiles => '가사 파일';

  @override
  String get plrImportFileTooLarge => '파일이 너무 커서 가져올 수 없습니다 (최대 5 MB).';

  @override
  String plrImportFailed(String error) {
    return '가져오기 실패: $error';
  }

  @override
  String get plrDroppedFileTooLarge => '드롭한 파일이 너무 큽니다 (최대 5 MB).';

  @override
  String plrCouldNotReadDroppedFile(String error) {
    return '드롭한 파일을 읽을 수 없습니다: $error';
  }

  @override
  String plrNoLyricLinesInFile(String fileName) {
    return '$fileName에서 가사 줄을 찾을 수 없습니다.';
  }

  @override
  String get plrGenericFile => '파일';

  @override
  String plrLyricsImported(int count, String format) {
    return '$count줄 가져옴 ($format). 적용하려면 저장을 클릭하세요.';
  }

  @override
  String plrLyricsImportedWordSynced(int count, String format) {
    return '$count줄 가져옴 ($format, 단어 동기화). 적용하려면 저장을 클릭하세요.';
  }

  @override
  String plrLyricsImportedFrom(int count, String fileName, String format) {
    return '$fileName에서 $count줄 가져옴 ($format). 적용하려면 저장을 클릭하세요.';
  }

  @override
  String plrLyricsImportedFromWordSynced(
    int count,
    String fileName,
    String format,
  ) {
    return '$fileName에서 $count줄 가져옴 ($format, 단어 동기화). 적용하려면 저장을 클릭하세요.';
  }

  @override
  String get plrNoWordSyncedLyricsToExport => '내보낼 단어 동기화 가사가 없습니다.';

  @override
  String get plrNoLyricsToExport => '내보낼 가사가 없습니다.';

  @override
  String get plrLyricsYamlLabel => '가사 YAML';

  @override
  String get plrLrcLyricsLabel => 'LRC 가사';

  @override
  String plrExportedFileToPath(String filename, String path) {
    return '\"$filename\"을(를) $path에 내보냈습니다';
  }

  @override
  String plrCopiedFileContents(String filename) {
    return '\"$filename\" 내용을 클립보드에 복사했습니다.';
  }

  @override
  String plrExportFailed(String error) {
    return '내보내기 실패: $error';
  }

  @override
  String get plrNoLyricsToCopy => '복사할 가사가 없습니다.';

  @override
  String get plrCopiedTaggedLrc => '태그된 .lrc 가사를 클립보드에 복사했습니다.';

  @override
  String get plrCopiedPlainLyrics => '일반 가사를 클립보드에 복사했습니다.';

  @override
  String plrPublisherComplete(String label) {
    return '$label 완료.';
  }

  @override
  String plrPublisherFailed(String label, String error) {
    return '$label 실패: $error';
  }

  @override
  String get plrMissingLocalAudioPath => '로컬 오디오 파일 경로가 없습니다.';

  @override
  String plrSavedLyricsToFile(String fileName) {
    return '$fileName에 가사를 저장했습니다';
  }

  @override
  String get plrSavedWordSyncedLyrics => '단어 동기화 가사를 저장했습니다.';

  @override
  String get plrSavedLyrics => '가사를 저장했습니다.';

  @override
  String plrSaveFailed(String error) {
    return '저장 실패: $error';
  }

  @override
  String get plrRefetchedLyricsFromProviders => '공급자에서 가사를 다시 가져왔습니다.';

  @override
  String get plrRevertedUnsavedChanges => '저장하지 않은 변경 사항을 되돌렸습니다.';

  @override
  String get plrSourceEmpty => '비어 있음';

  @override
  String get plrSavedLyricsFile => '저장된 가사 파일';

  @override
  String get plrLyricsEditorTitle => '동기화 가사 편집기';

  @override
  String get plrReadOnlyLocalLyrics =>
      '읽기 전용 모드: 이 로컬 파일 위치에는 보조 가사 파일을 기록할 수 없습니다.';

  @override
  String get plrReadOnlyServerLyrics =>
      '읽기 전용 모드: 이 트랙 또는 계정은 서버에 보조 가사 파일을 기록할 수 없습니다.';

  @override
  String get plrReadOnlyBadge => '읽기 전용';

  @override
  String plrControllingDevice(String device) {
    return '$device 제어 중';
  }

  @override
  String get plrImportLyricsFile => '가사 파일 가져오기';

  @override
  String get plrExportCopyLyrics => '가사 내보내기 / 복사';

  @override
  String get plrExportLrcFile => '.lrc 파일 내보내기';

  @override
  String get plrExportLyricsYaml => '.lyricsfile.yaml 내보내기';

  @override
  String get plrCopyTaggedLrc => '태그된 .lrc 복사';

  @override
  String get plrCopyPlainLyrics => '일반 가사 복사';

  @override
  String get plrExportAction => '내보내기';

  @override
  String get plrRevertChanges => '변경 사항 되돌리기';

  @override
  String get plrRevertAction => '되돌리기';

  @override
  String get plrSavingDots => '저장 중...';

  @override
  String get plrDropLyricsToImport => '가져올 가사 파일을 드롭하세요';

  @override
  String get plrSupportedLyricsFormats =>
      '.lrc, .elrc, .ttml, .srt, .vtt, .ass, .ssa, .lyricsfile.yaml 및 .txt 지원';

  @override
  String get plrSessionBannerListenOnly =>
      '청취 전용 세션: 재생 제어는 호스트가 담당합니다. 로컬에서 탐색하고 동기화하려면 세션에서 나가세요.';

  @override
  String plrSessionBannerRemoteControl(String device) {
    return '$device 원격 제어 중: 탐색 및 재생이 공유 세션에 반영됩니다.';
  }

  @override
  String get plrAnotherDevice => '다른 기기';

  @override
  String plrSessionBannerMultiDevice(int count) {
    return '청취 세션 참여 중 ($count대 기기): 탐색이 모든 청취자에게 적용되며 재생 속도는 1.0×로 고정됩니다.';
  }

  @override
  String get plrSessionBannerConnected => '청취 세션에 연결되었습니다.';

  @override
  String get plrPlayHere => '여기서 재생';

  @override
  String get plrLeaveSessionSyncSolo => '세션 나가기 (단독 동기화)';

  @override
  String get plrUnknownError => '알 수 없는 오류';

  @override
  String get plrTrackNotLoadedInPlayer => '이 트랙은 현재 플레이어에 로드되지 않았습니다.';

  @override
  String get plrPlayThisTrack => '이 트랙 재생';

  @override
  String get plrSpeedLockedLeaveSession =>
      '다중 기기 세션에서는 1.0×로 고정됩니다. 속도를 낮추려면 세션에서 나가세요.';

  @override
  String plrPlaybackSpeedRate(String rate) {
    return '재생 속도 $rate×';
  }

  @override
  String get plrShiftAll => '전체 이동:';

  @override
  String get plrApplyShift => '이동 적용';

  @override
  String get plrStripTimestamps => '타임스탬프 제거';

  @override
  String get plrStampCurrentTimeAndNext => '현재 시간 기록 후 다음 (Space)';

  @override
  String get plrAddLine => '줄 추가';

  @override
  String get plrLineSyncShortcutsHint =>
      'Space/Enter: 기록 · ↑/↓: 선택 · Shift+Space: 재생';

  @override
  String get plrStampWordAndNext => '단어 기록 후 다음 (Space)';

  @override
  String get plrClearWordTimestamp => '단어 타임스탬프 지우기';

  @override
  String get plrWordSyncShortcutsHint => 'Space/Enter: 단어 기록 · ←/→/↑/↓: 이동';

  @override
  String get plrRawLyricsPlaceholder =>
      '일반 가사 또는 .lrc 타임스탬프를 여기에 붙여넣으세요...\n[00:12.34] 가사 첫 번째 줄';

  @override
  String get plrNoLyricsLinesYet => '아직 가사 줄이 없습니다';

  @override
  String get plrNoLyricsLinesEmptyHint =>
      '일반 / 원본 모드에서 가사를 붙여넣거나, 가사 파일(.lrc, .ttml, .srt, .vtt, .ass)을 드롭하거나, 아래에서 줄을 추가하세요.';

  @override
  String get plrAddFirstLine => '첫 번째 줄 추가';

  @override
  String get plrImportFile => '파일 가져오기';

  @override
  String get plrPlayFromHere => '여기서부터 재생';

  @override
  String get plrDisabledInListenOnly => '청취 전용 세션에서 비활성화됨';

  @override
  String get plrEmptyLinePlaceholder => '(빈 줄)';

  @override
  String get plrEditText => '텍스트 편집';

  @override
  String get plrClearTimestamp => '타임스탬프 지우기';

  @override
  String get plrInsertLineBelow => '아래에 줄 삽입';

  @override
  String get plrDeleteLine => '줄 삭제';

  @override
  String get plrWordSyncEmptyHint => '먼저 일반 / 원본 또는 줄 동기화 모드에서 가사를 추가하세요.';

  @override
  String get plrPlayLine => '줄 재생';

  @override
  String get plrQualityLocalBadge => '로컬';

  @override
  String get plrQualityOriginalBadge => '원본';

  @override
  String get plrStreamingQuality => '스트리밍 음질';

  @override
  String get plrMobileDataAdaptive => '모바일 데이터 (적응형)';

  @override
  String get plrWifiAdaptive => 'Wi-Fi (적응형)';

  @override
  String plrTranscodingFormat(String format) {
    return '트랜스코드 · $format';
  }

  @override
  String plrTranscodingFormatBitrate(String format, int bitrate) {
    return '트랜스코드 · $format · $bitrate kbps';
  }

  @override
  String plrDirectStreamFormat(String format) {
    return '직접 스트리밍 · $format';
  }

  @override
  String plrDirectStreamFormatBitrate(String format, int bitrate) {
    return '직접 스트리밍 · $format · $bitrate kbps';
  }

  @override
  String plrSourceFormat(String format) {
    return '소스: $format';
  }

  @override
  String plrSourceFormatBitrate(String format, int bitrate) {
    return '소스: $format · $bitrate kbps';
  }

  @override
  String plrEditingMobileQuality(String profile) {
    return '모바일 데이터 음질 편집 중 ($profile) · 다음 트랙부터 적용';
  }

  @override
  String plrEditingWifiQuality(String profile) {
    return 'Wi-Fi 음질 편집 중 ($profile) · 다음 트랙부터 적용';
  }

  @override
  String get plrQualityAppliesNextTrack => '음질 변경 사항은 다음 트랙부터 자연스럽게 적용됩니다';

  @override
  String get plrReadyToPlay => '재생 준비 완료';

  @override
  String plrRetryingStream(int attempt) {
    return '스트림 다시 시도 중 ($attempt/3)…';
  }

  @override
  String get plrPickAnyMusic => '앨범, 아티스트 또는 곡을 선택하세요';

  @override
  String get plrHideQueuePanelShortcut => '대기열 패널 숨기기 (Q)';

  @override
  String get plrShowQueuePanelShortcut => '대기열 패널 표시 (Q)';

  @override
  String get plrPlayQueueShortcut => '재생 대기열 (Q)';

  @override
  String get plrCloseQueue => '대기열 닫기';

  @override
  String plrCouldNotUpdateFavorite(String error) {
    return '즐겨찾기를 업데이트할 수 없습니다: $error';
  }

  @override
  String get plrPlaybackPosition => '재생 위치';

  @override
  String get plrTapAnyTrackToPlay => '재생할 트랙을 탭하세요';

  @override
  String get plrReleaseToStopClearQueue => '놓으면 중지하고 대기열 비우기';

  @override
  String get plrSwipeDownToStop => '아래로 스와이프하여 중지';

  @override
  String get plrDismiss => '닫기';

  @override
  String get plrRemoveStar => '즐겨찾기 해제';

  @override
  String get plrStar => '즐겨찾기';

  @override
  String plrRateWithStars(int rating) {
    return '평가 ($rating★)…';
  }

  @override
  String get plrRateEllipsis => '평가…';

  @override
  String get plrRemoveDownload => '다운로드 제거';

  @override
  String get plrSaveBookmarkEllipsis => '북마크 저장…';

  @override
  String get plrBuildAcousticBridgeEllipsis => '음향 브리지 만들기…';

  @override
  String get plrDownloadAlbum => '앨범 다운로드';

  @override
  String get plrDownloadPlaylist => '플레이리스트 다운로드';

  @override
  String get plrRenameEditEllipsis => '이름 변경 / 편집…';

  @override
  String get plrExportM3u8Ellipsis => 'M3U8 내보내기…';

  @override
  String get plrGoToPlaylist => '플레이리스트로 이동';

  @override
  String get plrSmartPlaylistNotFound => '서버에서 스마트 플레이리스트를 찾을 수 없습니다.';

  @override
  String plrFailedLoadSmartPlaylist(String error) {
    return '스마트 플레이리스트 불러오기 실패: $error';
  }

  @override
  String get plrDeleteSmartPlaylistTitle => '스마트 플레이리스트를 삭제할까요?';

  @override
  String plrDeleteSmartPlaylistBody(String name) {
    return '\"$name\"을(를) 삭제할까요? 스마트 플레이리스트 정의만 제거되며 오디오 파일은 삭제되지 않습니다.';
  }

  @override
  String plrDeletedPlaylist(String name) {
    return '\"$name\"을(를) 삭제했습니다';
  }

  @override
  String plrFailedDeleteSmartPlaylist(String error) {
    return '스마트 플레이리스트 삭제 실패: $error';
  }

  @override
  String plrArtistReleaseCount(int count) {
    return '발매 $count개';
  }

  @override
  String get plrPlayTopSongs => '인기 곡 재생';

  @override
  String get plrShuffleTopSongs => '인기 곡 셔플';

  @override
  String get plrAddTopSongsToQueue => '인기 곡을 대기열에 추가';

  @override
  String get plrStartArtistRadio => '아티스트 라디오 시작';

  @override
  String get plrDownloadArtist => '아티스트 다운로드';

  @override
  String plrArtistDownloadQueued(int count, String artist) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$artist\"의 트랙 $count개를 오프라인 다운로드 대기열에 추가했습니다',
      one: '\"$artist\"의 트랙 1개를 오프라인 다운로드 대기열에 추가했습니다',
    );
    return '$_temp0';
  }

  @override
  String plrArtistNoDownloadableTracks(String artist) {
    return '\"$artist\"의 다운로드 가능한 트랙을 찾을 수 없습니다';
  }

  @override
  String get plrPlayNow => '지금 재생';

  @override
  String get plrMoveToNext => '다음으로 이동';

  @override
  String get plrDismissError => '오류 닫기';

  @override
  String plrCastingToDevice(String device) {
    return '캐스팅 중 · $device';
  }

  @override
  String plrBackToLayout(String layout) {
    return '$layout(으)로 돌아가기';
  }

  @override
  String plrClearAbLoop(String start, String end) {
    return 'A↔B 구간 반복 해제 ($start–$end)';
  }

  @override
  String plrSetLoopPointB(String start) {
    return '반복 지점 B 설정 (A: $start)';
  }

  @override
  String get plrSetLoopPointA => 'A-B 구간 반복 지점 A 설정';

  @override
  String plrSpeedAndSleepTimerValue(String speed) {
    return '속도 (${speed}x) 및 취침 타이머';
  }

  @override
  String get plrSpeedAndSleepTimer => '속도 및 취침 타이머';

  @override
  String get plrExitFullscreen => '전체 화면 종료';

  @override
  String get plrFullscreen => '전체 화면';

  @override
  String get plrPlayerOptions => '플레이어 옵션';

  @override
  String get plrBackToPlayer => '플레이어로 돌아가기';

  @override
  String get plrLyricsTimingAndOptions => '가사 타이밍 및 옵션';

  @override
  String get plrHideRightPanel => '오른쪽 패널 숨기기';

  @override
  String get plrShowRightPanel => '오른쪽 패널 표시';

  @override
  String get plrExitFullscreenShortcut => '전체 화면 종료 (F)';

  @override
  String get plrFullscreenShortcut => '전체 화면 (F)';

  @override
  String get plrOutput => '출력';

  @override
  String get plrMoreTrackOptions => '더 많은 트랙 옵션';

  @override
  String plrRetryingAttempt(int attempt) {
    return '다시 시도 중 ($attempt/3)…';
  }

  @override
  String get plrQueueSavedToServer => '대기열을 서버에 저장했습니다';

  @override
  String plrFailedSaveQueue(String error) {
    return '대기열 저장 실패: $error';
  }

  @override
  String get plrLoadedQueueFromServer => '서버에서 대기열을 불러왔습니다';

  @override
  String get plrServerQueueEmpty => '서버 대기열이 비어 있습니다';

  @override
  String plrFailedLoadQueue(String error) {
    return '대기열 불러오기 실패: $error';
  }

  @override
  String plrQueueDateName(String date) {
    return '대기열 · $date';
  }

  @override
  String get plrShuffledQueue => '대기열을 셔플했습니다';

  @override
  String get plrPlayQueue => '재생 대기열';

  @override
  String get plrInstantMixAdded => '즉시 믹스가 추가되었습니다';

  @override
  String get plrCloseFilter => '필터 닫기';

  @override
  String get plrFilterQueue => '대기열 필터링';

  @override
  String get plrShowAllQueueTracks => '모든 대기열 트랙 표시';

  @override
  String get plrDownloadedOnly => '다운로드된 항목만';

  @override
  String get plrAutoExtendQueueOn => '대기열 자동 확장: 켜짐';

  @override
  String get plrAutoExtendQueueOff => '대기열 자동 확장: 꺼짐';

  @override
  String get plrSaveQueueAsPlaylist => '대기열을 플레이리스트로 저장';

  @override
  String get plrSaveQueueToServer => '대기열을 서버에 저장';

  @override
  String get plrGetQueueFromServer => '서버에서 대기열 가져오기';

  @override
  String get plrClearUpNext => '다음 재생 비우기';

  @override
  String get plrFilterQueueHint => '제목, 아티스트, 앨범으로 대기열 필터링…';

  @override
  String get plrBuildingMix => '믹스 생성 중…';

  @override
  String get plrNoDownloadedTracksInQueue => '대기열에 다운로드된 트랙이 없습니다';

  @override
  String get plrNoMatchingDownloadedTracksInQueue => '대기열에 일치하는 다운로드된 트랙이 없습니다';

  @override
  String plrCountInQueue(int count) {
    return '대기열에 $count곡';
  }

  @override
  String get plrUpNextTitle => '다음 재생';

  @override
  String plrUpNextTrack(String title) {
    return '다음 재생 · $title';
  }

  @override
  String plrAbLoopActiveTooltip(String range) {
    return 'A-B 구간 반복 활성 ($range) · 탭하여 해제';
  }

  @override
  String plrAbLoopPointASetTooltip(String time) {
    return '지점 A 설정됨 ($time) · 탭하여 B 설정, 길게 눌러 해제';
  }

  @override
  String get plrAbLoopIdleTooltip => 'A-B 구간 반복 · 탭하여 지점 A 설정';

  @override
  String get plrSpeedLockedSession => '다중 기기 세션 중에는 1.0×로 고정됩니다';

  @override
  String plrPlaybackSpeedValue(String speed) {
    return '재생 속도 ($speed)';
  }

  @override
  String get plrSleepTimerAndSpeed => '취침 타이머 및 재생 속도';

  @override
  String get plrPlaybackSpeedHeading => '재생 속도';

  @override
  String plrMinutesShort(int minutes) {
    return '$minutes분';
  }

  @override
  String get plrEndOfTrack => '트랙 종료 시';

  @override
  String get setAClearSearch => '검색 지우기';

  @override
  String get setAStatusUnavailable => '사용 불가';

  @override
  String get setAStatusInstalling => '설치 중…';

  @override
  String get setAStatusNotInstalled => '설치되지 않음';

  @override
  String get setAStatusDisabled => '비활성화됨';

  @override
  String get setAStatusReady => '준비됨';

  @override
  String get setALibraryScope => '라이브러리 범위';

  @override
  String get setAAllMyLibraries => '내 모든 라이브러리';

  @override
  String setALibraryNumber(int id) {
    return '라이브러리 $id';
  }

  @override
  String get setAMoveUp => '위로 이동';

  @override
  String get setAMoveDown => '아래로 이동';

  @override
  String get setAGapless => '끊김 없음';

  @override
  String setAStorageUsed(String size) {
    return '$size 사용 중';
  }

  @override
  String get setASearchTaggingQueueTitle => '태깅 대기열';

  @override
  String get setASearchTaggingQueueSubtitle =>
      '대기 중인 Beets 가져오기 및 라이브러리 일치 항목 검토 및 적용';

  @override
  String get setASearchEditTagsTitle => '곡/앨범/아티스트 태그 편집';

  @override
  String get setASearchEditTagsSubtitle => '기존 라이브러리 항목을 검색하여 메타데이터 태그 직접 편집';

  @override
  String get setASearchBeetsAutoTaggerTitle => 'Beets 자동 태거';

  @override
  String get setASearchBeetsAutoTaggerSubtitle =>
      '기존 곡, 앨범 또는 아티스트를 Beets 매칭 대기열에 추가';

  @override
  String get setASearchLyricsSourcesTitle => '가사 소스 및 공급자 순위';

  @override
  String get setASearchLyricsSourcesSubtitle =>
      'Onzoku 가사 공급자, 조회 추적 및 동기화 편집기 구성';

  @override
  String get setASearchSonicAnalysisTitle => '음향 분석 및 라이브러리 통계';

  @override
  String get setASearchSonicAnalysisSubtitle =>
      '오디오 분석 실행 및 BPM, 에너지, 밝기, 분위기 확인';

  @override
  String get setASearchIntegrationsTitle => 'ListenBrainz 및 MusicBrainz';

  @override
  String get setASearchIntegrationsSubtitle =>
      '스크로블링, 피드백 동기화 및 MusicBrainz 메타데이터 보강';

  @override
  String get setASearchServerDiscordTitle => '서버 측 Discord Presence';

  @override
  String get setASearchServerDiscordSubtitle => 'Onzoku에서 직접 Discord로 재생 상태 표시';

  @override
  String get setASearchPlayerLayoutsTitle => '플레이어 레이아웃 및 프리셋';

  @override
  String get setASearchPlayerLayoutsSubtitle =>
      '프리셋, 하위 레이아웃, 화면 비율, 색상 및 base64 공유';

  @override
  String get setASearchStreamingQualityTitle => '스트리밍 음질';

  @override
  String get setASearchStreamingQualitySubtitle =>
      '오디오 비트레이트, 트랜스코드 형식 및 무손실 재생';

  @override
  String get setASearchCrossfadeSubtitle => '연속된 트랙 사이를 부드럽게 페이드 전환';

  @override
  String get setASearchEqualizerSubtitle => '주파수 대역 및 EQ 프리셋 조정';

  @override
  String get setASearchDeviceNameSubtitle => '청취 세션에서 다른 기기에 표시되는 이름';

  @override
  String get setASearchNetworkAdaptiveSubtitle => '모바일 데이터용 별도 스트리밍 음질 사용';

  @override
  String get setASearchSleepTimerSubtitle => '일정 시간 또는 트랙 종료 후 자동으로 재생 일시정지';

  @override
  String get setASearchWifiOnlySubtitle => '종량제 모바일 데이터 연결 시 오프라인 다운로드 보류';

  @override
  String get setASearchOfflineStorageSubtitle => '다운로드한 트랙 및 캐시 저장 공간 관리';

  @override
  String get setASearchDownloadsFolderSubtitle => '다운로드한 오프라인 트랙의 사용자 지정 폴더 선택';

  @override
  String get setASearchExtensionsSubtitle => '프로토콜 기능 및 기능별 클라이언트 토글';

  @override
  String get setASearchLyricsConformanceSubtitle => '현재 트랙의 구조화 가사 및 큐 오프셋 검증';

  @override
  String setASearchAppVersionInfo(String version) {
    return 'v$version · 앱 버전 정보';
  }

  @override
  String get setASearchAppUpdatesSubtitle =>
      '업데이트 확인, 다운로드 및 설치 (Android에서는 Shizuku 지원)';

  @override
  String setANoSettingsMatch(String query) {
    return '\"$query\"와(과) 일치하는 설정이 없습니다.';
  }

  @override
  String get setAOnzokuRailSubtitle => '태깅, 음향 분석, 업로드 및 확장 기능';

  @override
  String get setASearchResultsTitle => '검색 결과';

  @override
  String setASearchResultsDesc(String query) {
    return '\"$query\"와(과) 일치하는 설정';
  }

  @override
  String get setAOnzokuHubSubtitle => '태깅, 업로드, 음향 분석, 가사 및 연동';

  @override
  String get setABackToSettings => '설정으로 돌아가기';

  @override
  String get setAPlayerLayoutsTitle => '플레이어 레이아웃';

  @override
  String setAIntEnrichedProgress(int enriched, int total) {
    return '$enriched/$total 보강됨';
  }

  @override
  String setAIntEnrichedProgressRunning(int enriched, int total) {
    return '$enriched/$total 보강됨 (실행 중)';
  }

  @override
  String setAIntLinkedAs(String username) {
    return '연결됨 ($username)';
  }

  @override
  String get setAIntLinked => '연결됨';

  @override
  String get setAIntNotLinked => '연결되지 않음';

  @override
  String get setAIntAccountStatus => '계정 상태';

  @override
  String get setAIntRefreshTooltip => '연동 새로고침';

  @override
  String get setAIntFeedbackSync => '피드백 동기화';

  @override
  String setAIntSyncingCount(int count) {
    return '동기화 중 ($count)';
  }

  @override
  String setAIntSyncedDate(String date) {
    return '$date 동기화됨';
  }

  @override
  String get setAIntIdle => '유휴';

  @override
  String get setAIntLbSyncStarted => 'ListenBrainz 동기화를 시작했습니다.';

  @override
  String get setAIntSyncNow => '지금 동기화';

  @override
  String get setAIntLbUnlinked => 'ListenBrainz 연결이 해제되었습니다.';

  @override
  String get setAIntUnlink => '연결 해제';

  @override
  String get setAIntLbUserTokenLabel => 'ListenBrainz 사용자 토큰';

  @override
  String get setAIntLbLinked => 'ListenBrainz가 연결되었습니다.';

  @override
  String get setAIntTokenRequired => '토큰이 필요합니다.';

  @override
  String get setAIntLink => '연결';

  @override
  String get setAIntMbEnrichmentHeading => 'MusicBrainz 보강';

  @override
  String get setAIntArtistMetadata => '아티스트 메타데이터';

  @override
  String get setAIntAlbumMetadata => '앨범 메타데이터';

  @override
  String get setAIntMbArtistStarted => 'MusicBrainz 아티스트 보강을 시작했습니다.';

  @override
  String get setAIntRunArtistEnrichment => '아티스트 보강 실행';

  @override
  String get setAIntMbAlbumStarted => 'MusicBrainz 앨범 보강을 시작했습니다.';

  @override
  String get setAIntRunAlbumEnrichment => '앨범 보강 실행';

  @override
  String get setASonicReanalysisStarted => 'Sonic 재분석을 시작했습니다.';

  @override
  String get setASonicAnalysisStarted => 'Sonic 분석을 시작했습니다.';

  @override
  String get setASonicStatusAnalyzing => '분석 중…';

  @override
  String get setASonicHeading => '음향 분석';

  @override
  String get setASonicAnalyzerStatus => '분석기 상태';

  @override
  String get setASonicRefreshTooltip => '음향 분석 상태 새로고침';

  @override
  String setASonicTracksAnalyzed(String analyzed, String total) {
    return '$analyzed / $total 트랙 분석됨';
  }

  @override
  String get setASonicAnalyzeNew => '새 트랙 분석';

  @override
  String get setASonicReanalyze => '다시 분석';

  @override
  String get setASonicNotInstalledHint =>
      '이 서버에 아직 Sonic 분석기가 설치되지 않았습니다. 서버 관리자에게 설치를 요청하세요.';

  @override
  String get setASonicStatsHeading => '라이브러리 분석 통계';

  @override
  String get setASonicNoStatsHint =>
      '이 범위에 아직 분석된 트랙이 없습니다. 새 트랙 분석을 실행하여 템포, 에너지, 밝기 및 분위기를 추출하세요.';

  @override
  String get setASonicAdminTitle => 'Sonic 작업자 및 설치 구성';

  @override
  String get setASonicAdminSubtitle =>
      '서버 관리에서 Sonic 분석기 설치, 병렬 작업자 및 자동 분석을 관리합니다';

  @override
  String setASonicBpmValue(int bpm) {
    return '$bpm BPM';
  }

  @override
  String setASonicBpmRange(int min, int max) {
    return '$min–$max BPM 범위';
  }

  @override
  String get setASonicMetricAnalyzedTracks => '분석된 트랙';

  @override
  String get setASonicMetricLibraryCoverage => '라이브러리 분석률';

  @override
  String get setASonicMetricAvgBpm => '평균 BPM';

  @override
  String get setASonicMetricAvgEnergy => '평균 에너지';

  @override
  String get setASonicMetricScale => '0–100% 척도';

  @override
  String get setASonicMetricAvgBrightness => '평균 밝기';

  @override
  String get setASonicMetricSpectralCentroid => '스펙트럼 중심';

  @override
  String get setASonicMoodDistribution => '분위기 분포';

  @override
  String get setALyricsProviderEmbedded => '내장 태그 및 .lrc';

  @override
  String get setALyricsByModelEnabled => 'lrc.red 모델 생성(byModel) 가사를 활성화했습니다.';

  @override
  String get setALyricsByModelDisabled =>
      'lrc.red 모델 생성(byModel) 가사를 비활성화했습니다.';

  @override
  String get setALyricsProvidersReset => '가사 공급자를 기본 순서로 초기화했습니다.';

  @override
  String get setALyricsTraceMissingTrackId => '트랙 ID를 입력하거나 검색에서 선택하세요.';

  @override
  String setALyricsRefetched(String trackId) {
    return '트랙 $trackId의 가사를 다시 가져왔습니다.';
  }

  @override
  String setALyricsRefetchFailed(String error) {
    return '다시 가져오기 실패: $error';
  }

  @override
  String get setALyricsSourcesHeading => '가사 소스 및 순위';

  @override
  String get setALyricsAllowByModelTitle => 'lrc.red 모델 생성(byModel) 가사 허용';

  @override
  String get setALyricsAllowByModelSubtitle =>
      '커뮤니티 동기화 가사가 없을 때 lrc.red의 AI/모델 정렬 대체 가사를 허용합니다';

  @override
  String get setALyricsPriorityTitle => '공급자 우선순위 및 동기화 단계';

  @override
  String get setALyricsPrioritySubtitle =>
      '행을 끌어 순서를 변경하여 계정의 공급자 및 동기화 수준 우선순위를 지정하세요.';

  @override
  String get setALyricsRefreshTooltip => '가사 소스 새로고침';

  @override
  String get setALyricsResetDefault => '기본값으로 재설정';

  @override
  String get setALyricsOrderSaved => '가사 공급자 순서가 저장되었습니다.';

  @override
  String get setALyricsSaveOrderDirty => '순서 저장 *';

  @override
  String get setALyricsSaveOrder => '순서 저장';

  @override
  String get setALyricsNoProviders => '사용 가능한 가사 공급자 데이터가 없습니다.';

  @override
  String get setALyricsTraceHeading => '트랙 가사 추적 및 편집기';

  @override
  String get setALyricsTraceTitle => '가사 해석 추적';

  @override
  String get setALyricsTraceSubtitle =>
      '실시간 추적은 디스크 캐시를 우회하고 모든 공급자를 확인합니다. 모든 트랙의 동기화 편집기를 열거나 보조 가사를 다시 가져올 수 있습니다.';

  @override
  String get setALyricsTrackIdLabel => '트랙 ID';

  @override
  String get setALyricsTrackIdHint => '트랙 ID를 붙여넣거나 아래에서 선택하세요';

  @override
  String get setALyricsTracing => '추적 중...';

  @override
  String get setALyricsTraceResolution => '해석 추적';

  @override
  String get setALyricsEnhancedWordSync => '향상된 동기화 (단어 동기화)';

  @override
  String get setALyricsProviderOnly => '공급자 전용 (저장된 가사 건너뛰기)';

  @override
  String get setALyricsFindTrack => '트랙 찾기';

  @override
  String get setALyricsSearchArtistOrTitle => '아티스트 또는 제목 검색';

  @override
  String get setALyricsTraceAction => '추적';

  @override
  String get setALyricsOpenEditor => '편집기 열기';

  @override
  String get setALyricsRefetchTooltip => '가사 다시 가져오기';

  @override
  String get setALyricsWinnerNone => '없음';

  @override
  String get setALyricsWinnerSavedFile => '저장된 가사 파일';

  @override
  String get setALyricsWinnerEmbedded => '내장 태그';

  @override
  String setALyricsTraceWinner(String winner) {
    return '선택됨: $winner';
  }

  @override
  String setALyricsTimingSynced(String timing) {
    return '· $timing 동기화';
  }

  @override
  String get setALyricsDiskCache => '· 디스크 캐시';

  @override
  String get setALyricsSourcePage => '소스 페이지';

  @override
  String get setALyricsRefetching => '다시 가져오는 중...';

  @override
  String get setALyricsRefetch => '다시 가져오기';

  @override
  String get setALyricsNoRungs => '기록된 단계가 없습니다.';

  @override
  String get setALyricsOutcomeChecked => '확인됨';

  @override
  String get setALyricsOutcomeSkipped => '건너뜀';

  @override
  String get setALyricsTierWord => '단어';

  @override
  String get setALyricsTierLine => '줄';

  @override
  String get setALyricsTierUnsynced => '비동기화';

  @override
  String get setATagOAuthCredentialsSaved =>
      'MetaBrainz OAuth 앱 자격 증명을 저장했습니다.';

  @override
  String setATagMbSignedInAs(String username) {
    return '$username(으)로 MusicBrainz에 로그인했습니다.';
  }

  @override
  String get setATagMbLoggedOut => 'MusicBrainz에서 로그아웃했습니다.';

  @override
  String get setATagMbLogoutErrorTitle => 'MusicBrainz 로그아웃 오류';

  @override
  String setATagMbLogoutErrorBody(String error) {
    return 'MetaBrainz에서 액세스 권한을 폐기할 수 없습니다: $error\n\n로컬에 저장된 자격 증명을 그래도 제거할까요?';
  }

  @override
  String get setATagRemoveLocally => '로컬에서 제거';

  @override
  String get setATagAppliedSuccess => '태그가 성공적으로 적용되었습니다';

  @override
  String setATagRemovedFinishedItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '대기열에서 완료된 항목 $count개를 제거했습니다',
      one: '대기열에서 완료된 항목 1개를 제거했습니다',
    );
    return '$_temp0';
  }

  @override
  String get setATagInvalidPort => '1024에서 65535 사이의 유효한 포트를 입력하세요.';

  @override
  String setATagPortInUse(int port, int suggestedPort) {
    return '포트 $port이(가) 이미 사용 중입니다 (Picard가 실행 중인가요?) — $suggestedPort 같은 다른 포트를 시도하세요.';
  }

  @override
  String setATagListenerStartError(int port, String error) {
    return '127.0.0.1:$port에서 리스너를 시작할 수 없습니다: $error';
  }

  @override
  String setATagAttachedReviewLabel(String source, String label) {
    return '$source \"$label\" — 태그 차이를 검토하고 적용을 클릭하세요';
  }

  @override
  String setATagAttachedReviewCandidate(String source) {
    return '$source 후보 — 태그 차이를 검토하고 적용을 클릭하세요';
  }

  @override
  String get setATagSourceReceivedFromMb => 'MusicBrainz에서 수신:';

  @override
  String get setATagSourceAttached => '연결됨';

  @override
  String setATagMbReceivedNoTargetSummary(String kind, String id) {
    return '$kind $id 수신됨 (검토 가능한 대기열 항목 없음)';
  }

  @override
  String setATagMbReceivedNoTargetSnack(String kind, String id) {
    return 'MusicBrainz $kind ($id)을(를) 수신했지만 대기열에 검토 가능한 항목이 없습니다.';
  }

  @override
  String setATagMbLoadingIntoTarget(String kind, String id, String target) {
    return '\"$target\"에 $kind $id 불러오는 중…';
  }

  @override
  String setATagMbAttachedQuotedToTarget(String label, String target) {
    return '\"$target\"에 \"$label\" 연결됨';
  }

  @override
  String setATagMbAttachedIdToTarget(String id, String target) {
    return '\"$target\"에 $id 연결됨';
  }

  @override
  String setATagMbFailedLoad(String id, String error) {
    return '$id 불러오기 실패: $error';
  }

  @override
  String get setATagMbRecordingEditor => 'MusicBrainz 레코딩 편집기';

  @override
  String get setATagMbReleaseEditor => 'MusicBrainz 릴리스 편집기';

  @override
  String setATagOpenedEditorWithListener(String editor, String title) {
    return '\"$title\"의 $editor을(를) 열었습니다 (제출 후 [Tagger]를 클릭하면 바로 다시 가져옵니다)';
  }

  @override
  String setATagOpenedEditor(String editor, String title) {
    return '\"$title\"의 $editor을(를) 열었습니다';
  }

  @override
  String setATagCouldNotOpenEditor(String editor) {
    return '$editor을(를) 열 수 없습니다.';
  }

  @override
  String get setATagCouldNotOpenMbSearch => '브라우저에서 MusicBrainz 검색을 열 수 없습니다.';

  @override
  String setATagSplitAndReidentified(int count) {
    return '$count개의 개별 항목으로 분할하고 다시 식별했습니다';
  }

  @override
  String setATagReidentified(String title) {
    return '\"$title\"을(를) 다시 식별했습니다';
  }

  @override
  String setATagQueuedForBeets(int count, String label) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '\"$label\" (항목 $count개)을(를) Beets 자동 태깅 대기열에 추가했습니다',
      one: '\"$label\" (항목 1개)을(를) Beets 자동 태깅 대기열에 추가했습니다',
    );
    return '$_temp0';
  }

  @override
  String setATagAutoTagFailed(String error) {
    return '자동 태깅 실패: $error';
  }

  @override
  String get setATagStatusChecking => '확인 중…';

  @override
  String setATagFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '파일 $count개',
      one: '파일 1개',
    );
    return '$_temp0';
  }

  @override
  String get setATagTaggerTarget => '태거 대상';

  @override
  String get setATagSetAsTarget => '대상으로 설정';

  @override
  String get setATagQueueStatusPendingReview => '검토 대기 중';

  @override
  String get setATagQueueStatusNeedsReview => '검토 필요';

  @override
  String get setATagQueueStatusApplied => '적용됨';

  @override
  String get setATagQueueStatusSkipped => '건너뜀';

  @override
  String get setATagQueueStatusError => '오류';

  @override
  String get setATagQueueStatusPending => '대기 중';

  @override
  String get setATagQueueStatusIdentifying => '식별 중';

  @override
  String get setATagNoAutoMatchesHint =>
      '자동 일치 항목을 찾지 못했습니다. \"검색 / MBID…\"로 MusicBrainz 릴리스를 조회하거나 \"태그 편집\"으로 수동 태깅하세요.';

  @override
  String get setATagRemoveFromQueueTooltip => '대기열에서 제거 (디스크의 오디오 파일은 유지됨)';

  @override
  String get setATagSearchMbidButton => '검색 / MBID…';

  @override
  String get setATagAddToMbTooltip =>
      '이 항목의 메타데이터가 미리 채워진 MusicBrainz 릴리스 편집기를 엽니다 (Picard처럼 POST 방식 사용)';

  @override
  String get setATagAddToMbButton => 'MusicBrainz에 추가…';

  @override
  String get setATagAddRecordingTooltip =>
      '이 트랙이 미리 채워진 MusicBrainz 단독 레코딩 편집기를 엽니다 (Picard와 동일)';

  @override
  String get setATagAddRecordingButton => '레코딩 추가…';

  @override
  String get setATagBrowseMbTooltip =>
      '초록색 [Tagger] 버튼이 활성화된 상태로 musicbrainz.org에서 검색';

  @override
  String get setATagBrowseMbButton => 'MB 탐색';

  @override
  String get setATagEditTagsButton => '태그 편집';

  @override
  String get setATagReidentifyButton => '다시 식별';

  @override
  String get setATagSplitToSinglesButton => '개별 항목으로 분할';

  @override
  String get setATagSkipButton => '건너뛰기';

  @override
  String get setATagMatchCandidate => '일치 후보';

  @override
  String setATagMatchCandidatesCount(int count) {
    return '일치 후보 ($count)';
  }

  @override
  String get setATagFieldAlbumArtist => '앨범 아티스트';

  @override
  String get setATagFieldMbTrackId => 'MB 트랙 ID';

  @override
  String get setATagFieldMbReleaseId => 'MB 릴리스 ID';

  @override
  String get setATagFieldMbRecordingId => 'MB 레코딩 ID';

  @override
  String setATagMatchPercent(int percent) {
    return '$percent% 일치';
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
      other: '변경 $changes건 ($tracksChanged/$totalTracks)',
      one: '변경 1건 ($tracksChanged/$totalTracks)',
    );
    return '$_temp0';
  }

  @override
  String get setATagNoTagChanges => '태그 변경 없음';

  @override
  String setATagHideTrackChanges(int count) {
    return '트랙 변경 숨기기 ($count)';
  }

  @override
  String setATagShowTrackChanges(int count) {
    return '트랙 변경 표시 ($count)';
  }

  @override
  String get setATagChangesOnly => '변경 사항만';

  @override
  String get setATagShowAllTags => '모든 태그 표시';

  @override
  String setATagTrackUnchangedPct(int percent) {
    return '변경 없음 · $percent%';
  }

  @override
  String setATagTrackChangedTagsPct(int count, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '태그 $count개 · $percent%',
      one: '태그 1개 · $percent%',
    );
    return '$_temp0';
  }

  @override
  String get setATagDiffEmpty => '(비어 있음)';

  @override
  String get setATagDiffClear => '(지우기)';

  @override
  String get setATagAllTagsMatch => '기존 태그가 모두 이 릴리스와 이미 일치합니다.';

  @override
  String get setATagAutoTagButton => '자동 태그';

  @override
  String get setATagSearchEmptyHint =>
      '태그를 편집하거나 Beets로 보낼 곡, 앨범 또는 아티스트를 검색하세요.';

  @override
  String setATagNoMatchingFilterFound(String filter, String query) {
    return '\"$query\"와(과) 일치하는 $filter을(를) 찾을 수 없습니다.';
  }

  @override
  String get setATagImportHeading => '가져오기 태깅 및 업로드';

  @override
  String get setATagUploadSubtitle => '오디오 파일이나 압축 파일을 보내 가져오고 태그 지정';

  @override
  String get setATagBeetsQueueTitle => 'Beets 태깅 대기열';

  @override
  String setATagItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '항목 $count개',
      one: '항목 1개',
    );
    return '$_temp0';
  }

  @override
  String get setATagClearFinishedTooltip =>
      '적용됨, 건너뜀, 오류 항목을 대기열에서 모두 제거 (디스크의 파일은 유지됨)';

  @override
  String get setATagClearFinishedButton => '완료 항목 지우기';

  @override
  String get setATagRefreshQueueTooltip => '태깅 대기열 새로고침';

  @override
  String get setATagBeetsNotInstalledHint =>
      '이 서버에 아직 Beets가 설치되지 않았습니다. 아래에서 수동으로 태그를 편집하거나 자동 매칭을 위해 Beets를 설치할 수 있습니다.';

  @override
  String get setATagOpenServerAdmin => '서버 관리 열기';

  @override
  String get setATagQueueEmpty => '태깅 대기열에 항목이 없습니다.';

  @override
  String get setATagExistingLibraryHeading => '기존 라이브러리 태깅';

  @override
  String get setATagLibrarySearchHint => '곡, 앨범 또는 아티스트 검색…';

  @override
  String get setATagServerTaggerHeading => '서버 태거 설정';

  @override
  String get setATagBeetsSetupTitle => 'Beets 설정 및 경로 템플릿';

  @override
  String get setATagBeetsSetupSubtitle => 'Beets 설치, 자동 태그 구성 및 경로 템플릿 관리';

  @override
  String get setATagMbBrowserIntegrationTitle => 'MusicBrainz 브라우저 연동';

  @override
  String get setATagStarting => '시작 중…';

  @override
  String setATagListeningPort(int port) {
    return '수신 대기 :$port';
  }

  @override
  String get setATagPortLabel => '포트';

  @override
  String setATagMbListenerActiveDesc(int port) {
    return '127.0.0.1:$port에서 수신 대기 중 (Picard 호환 tport). musicbrainz.org의 초록색 [Tagger] 버튼을 클릭하여 릴리스를 여기로 바로 연결하세요.';
  }

  @override
  String get setATagMbListenerInactiveDesc =>
      '이 메뉴에 있는 동안 musicbrainz.org의 초록색 [Tagger] 버튼에서 릴리스를 직접 수신하려면 활성화하세요 (메뉴를 나가면 자동으로 중지됩니다).';

  @override
  String setATagMbTargetLabel(String title) {
    return '대상: $title';
  }

  @override
  String get setATagMbNoTarget => '대상으로 지정된 검토 가능 대기열 항목 없음';

  @override
  String get setATagOpenMusicBrainz => 'MusicBrainz 열기';

  @override
  String get setATagMbAccountTitle => 'MusicBrainz 계정';

  @override
  String setATagMbLoggedInAs(String username) {
    return '$username(으)로 로그인됨';
  }

  @override
  String get setATagMbWaitingForBrowser => '브라우저 응답 대기 중…';

  @override
  String get setATagMbSignedOut => '로그아웃됨';

  @override
  String get setATagLoggingOut => '로그아웃 중…';

  @override
  String get setATagLogOut => '로그아웃';

  @override
  String get setATagMbOAuthConfigTooltip => 'MetaBrainz OAuth Client ID 구성';

  @override
  String get setATagAppIdButton => '앱 ID';

  @override
  String get setATagLogInButton => '로그인…';

  @override
  String get setATagMbOAuthAuthorizedDesc =>
      'MetaBrainz OAuth2 (PKCE)를 통해 인증되었습니다. 토큰은 Kikite의 암호화된 자격 증명 저장소에 보관됩니다.';

  @override
  String get setATagMbOAuthSignedOutDesc =>
      '브라우저 OAuth2 (PKCE + 루프백 리디렉션, Picard와 동일)를 통해 MusicBrainz 계정으로 로그인하세요.';

  @override
  String get setATagMbOAuthRegisterHint =>
      'Redirect URI를 http://127.0.0.1:8000/auth(대체용으로 8001–8004 포함)로 설정해 MetaBrainz에 애플리케이션을 등록한 뒤 아래에 Client ID와 Secret을 붙여넣으세요.';

  @override
  String get setATagMbOAuthClientIdLabel => 'MetaBrainz OAuth Client ID';

  @override
  String get setATagClientSecretLabel => 'Client Secret';

  @override
  String get setATagSaveAppIdButton => '앱 ID 저장';

  @override
  String get setATagRegisterOnMetaBrainz => 'MetaBrainz에 등록';

  @override
  String setATagMatchNumber(int number) {
    return '일치 항목 $number';
  }

  @override
  String get setATagModeSearchMb => 'MusicBrainz 검색';

  @override
  String get setATagModeMbidUrl => 'MusicBrainz ID / URL';

  @override
  String get setATagKindRelease => '릴리스';

  @override
  String get setATagKindRecording => '레코딩';

  @override
  String get setATagInvalidMbidError =>
      '유효한 MusicBrainz UUID 또는 musicbrainz.org 릴리스/레코딩 URL을 입력하세요.';

  @override
  String get setATagSelectButton => '선택';

  @override
  String get setATagArtistHint => '예: Daft Punk';

  @override
  String get setATagAlbumHint => '예: Discovery';

  @override
  String get setATagTitleHint => '트랙 제목 (선택 사항)';

  @override
  String get setATagFreeformQueryLabel => '자유 검색어';

  @override
  String get setATagFreeformQueryHint => '임의의 MusicBrainz 검색어 또는 카탈로그 번호';

  @override
  String get setATagMbidHelperInvalid =>
      '유효한 UUID 또는 https://musicbrainz.org/release/... 또는 /recording/... URL을 입력하세요';

  @override
  String setATagMbidDetectedRelease(String id) {
    return '감지된 릴리스 MBID: $id';
  }

  @override
  String setATagMbidDetectedRecording(String id) {
    return '감지된 레코딩 MBID: $id';
  }

  @override
  String setATagMbidValidAs(String id, String kind) {
    return '유효한 MBID ($id) — $kind(으)로 조회합니다';
  }

  @override
  String get setATagMbidInputLabel => 'MusicBrainz 릴리스 / 레코딩 ID 또는 URL';

  @override
  String get setATagMbidInputHint =>
      'https://musicbrainz.org/release/<uuid> 또는 UUID만 입력';

  @override
  String get setATagPreviewButton => '미리보기';

  @override
  String get setATagLookupAttachButton => '조회 및 연결';

  @override
  String get setATagSearchDialogTitle => 'MusicBrainz / MBID 검색';

  @override
  String get setATagNoMbMatchesFound =>
      '일치하는 MusicBrainz 항목을 찾을 수 없습니다. 검색어를 조정하거나 MBID / URL을 붙여넣어 보세요.';

  @override
  String get setATagSearchModePrompt =>
      '아티스트, 앨범, 제목 또는 자유 검색어를 입력하고 Enter를 누르거나 검색을 클릭하세요.';

  @override
  String get setATagMbidModePrompt =>
      'MusicBrainz 릴리스 또는 레코딩 URL / UUID를 붙여넣고 미리보기 또는 조회 및 연결을 클릭하세요.';

  @override
  String setATagResultsCount(int count) {
    return '결과 ($count)';
  }

  @override
  String setATagOpenInBrowserPort(int port) {
    return '브라우저에서 열기 (Tagger :$port)';
  }

  @override
  String get setATagOpenInBrowser => '브라우저에서 열기';

  @override
  String setATagTrackNumber(int number) {
    return '트랙 $number';
  }

  @override
  String get setATagEditManuallyTitle => '수동 태그 편집';

  @override
  String setATagTrackOfTotal(int current, int total) {
    return '트랙 ($total 중 $current)';
  }

  @override
  String get setATagCopyAlbumTooltip =>
      '아티스트, 앨범, 앨범 아티스트, 연도, 장르, 디스크 및 릴리스 ID를 모든 트랙에 복사';

  @override
  String get setATagCopyAlbumButton => '앨범 정보 전체 복사';

  @override
  String get setATagApplyTagsButton => '태그 적용';

  @override
  String get setBActiveBadge => '활성';

  @override
  String get setBScanning => '스캔 중…';

  @override
  String get setBRescan => '다시 스캔';

  @override
  String get setBDiscordDisplayAppName => '앱 이름';

  @override
  String get setBDiscordDisplaySongTitle => '곡 제목';

  @override
  String get setBDiscordDisplayArtistName => '아티스트 이름';

  @override
  String get setBDiscordActivityListening => '듣는 중';

  @override
  String get setBDiscordActivityPlaying => '플레이 중';

  @override
  String get setBDiscordActivityWatching => '시청 중';

  @override
  String get setBDiscordActivityCompeting => '경쟁 중';

  @override
  String get setBDiscordCoverArtServerLocal =>
      '공개 서버 아트를 우선 사용하며, 로컬/LAN 서버는 MusicBrainz + CAA로 대체합니다.';

  @override
  String get setBDiscordCoverArtServerRemote =>
      '공개 서버 아트를 우선 사용하며, 실패 시 MusicBrainz + CAA로 대체합니다.';

  @override
  String get setBDiscordCoverArtMusicBrainz =>
      'MusicBrainz + Cover Art Archive를 우선 조회하고, 실패 시 공개 서버 아트로 대체합니다.';

  @override
  String get setBDiscordCoverArtNone =>
      'Discord에서 커버 아트를 비활성화하고 기본 Kikite 아이콘을 표시합니다.';

  @override
  String get setBDiscordImagePriorityServer => '공개 서버 커버';

  @override
  String get setBDiscordImagePriorityMbz => 'MBZ + CAA';

  @override
  String setBUpdateUpToDate(String version) {
    return '최신 버전입니다 (v$version)';
  }

  @override
  String setBDiscordDefaultClientId(String clientId) {
    return '기본값: $clientId';
  }

  @override
  String get setBApplicationClientId => '애플리케이션 Client ID';

  @override
  String setBShortcutPressKeyCombo(String action) {
    return '\"$action\"에 지정할 키 조합을 누르세요 (취소하려면 Esc)…';
  }

  @override
  String get setBShortcutUnsupportedKey =>
      '지원되지 않는 키입니다 — 문자, 숫자, 화살표 또는 Space 키를 사용해 보세요.';

  @override
  String setBShortcutBoundConflict(
    String action,
    String combo,
    String conflict,
  ) {
    return '\"$action\"을(를) $combo에 할당했습니다 (\"$conflict\"에서도 사용 중).';
  }

  @override
  String setBShortcutBound(String action, String combo) {
    return '\"$action\"을(를) $combo에 할당했습니다.';
  }

  @override
  String get setBShortcutsRestoredDefaults => '모든 단축키를 기본값으로 복원했습니다.';

  @override
  String get setBResetAll => '모두 초기화';

  @override
  String get setBShortcutsHelpHint =>
      '단축키 배지를 클릭하여 다시 지정하세요. 입력 중 Esc를 누르면 취소됩니다.';

  @override
  String setBShortcutResetOne(String action) {
    return '\"$action\"을(를) 기본값으로 초기화했습니다.';
  }

  @override
  String get setBCancelCapture => '입력 취소';

  @override
  String get setBPressKey => '키 입력…';

  @override
  String get setBShortcutSpaceOrK => 'Space / K';

  @override
  String setBShortcutsCustomizedSubtitle(int count) {
    return '$count개 사용자 지정됨 · 전역 단축키 보기 및 재설정';
  }

  @override
  String get setBShortcutsDefaultSubtitle =>
      '단축키 보기 및 재설정 (Space, H, Y, I, Ctrl/Cmd+F 등)';

  @override
  String setBUpdateCurrentGitHub(String version) {
    return '현재 v$version · GitHub Releases';
  }

  @override
  String get setBUpdateCheckingGitHub => 'GitHub Releases 확인 중...';

  @override
  String setBUpdateAvailableTag(String tag) {
    return '업데이트 가능: $tag';
  }

  @override
  String setBUpdateNoReleases(String version) {
    return '현재 v$version · 아직 게시된 GitHub 릴리스가 없습니다';
  }

  @override
  String get setBUpdateCheckFailed => '업데이트 확인에 실패했습니다';

  @override
  String get setBUpdateOpenRelease => '릴리스 열기';

  @override
  String get setBUpdateCheck => '확인';

  @override
  String setBUpdateReadyFile(String filename) {
    return '준비됨: $filename';
  }

  @override
  String get setBUpdateOpenDownload => '다운로드 열기';

  @override
  String get setBUpdateShowInFolder => '폴더에서 보기';

  @override
  String setBScanningProgress(int processed, int total) {
    return '스캔 중… $processed / $total';
  }

  @override
  String get setBScanningLocalFolders => '로컬 폴더 스캔 중…';

  @override
  String get setBSwitchAddServer => '서버 전환 / 추가';

  @override
  String get setBAddOnzokuOrSubsonic => 'Onzoku 또는 OpenSubsonic 서버 추가';

  @override
  String get setBScanStatusUnavailable => '스캔 상태를 사용할 수 없음';

  @override
  String setBScanningTracksIndexed(int count) {
    return '스캔 중… 트랙 $count개 인덱싱됨';
  }

  @override
  String setBServerScanSummaryWithDate(
    String tracks,
    String folders,
    String date,
  ) {
    return '$tracks · $folders · 최근 $date';
  }

  @override
  String setBScanFailed(String error) {
    return '스캔 실패: $error';
  }

  @override
  String get setBStartScan => '스캔 시작';

  @override
  String setBSignedInAs(String username) {
    return '$username(으)로 로그인됨';
  }

  @override
  String setBClearActiveSessionFor(String serverName) {
    return '$serverName의 활성 세션 지우기';
  }

  @override
  String get setBSignOutConfirmTitle => '로그아웃할까요?';

  @override
  String setBSignOutConfirmBody(String serverName) {
    return '$serverName을(를) 제거하고 이 기기의 활성 세션을 지울까요?';
  }

  @override
  String get setBNoActiveServerConnection => '연결된 활성 서버가 없습니다.';

  @override
  String setBCouldNotLoadAccount(String error) {
    return '계정을 불러올 수 없습니다: $error';
  }

  @override
  String get setBUsernameEmptyError => '사용자 이름은 비워 둘 수 없습니다.';

  @override
  String get setBPasswordsDoNotMatch => '비밀번호가 일치하지 않습니다.';

  @override
  String get setBAccountUpdated => '계정이 업데이트되었습니다.';

  @override
  String setBFailedUpdateAccount(String error) {
    return '계정 업데이트 실패: $error';
  }

  @override
  String get setBEnterNewPasswordError => '새 비밀번호를 입력하세요.';

  @override
  String get setBUsernameUnavailableError => '이 서버에서는 사용자 이름을 사용할 수 없습니다.';

  @override
  String get setBPasswordUpdated => '비밀번호가 업데이트되었습니다.';

  @override
  String setBFailedUpdatePassword(String error) {
    return '비밀번호 업데이트 실패: $error';
  }

  @override
  String get setBManageAccount => '계정 관리';

  @override
  String get setBChangePassword => '비밀번호 변경';

  @override
  String get setBEmailOptional => '이메일 (선택 사항)';

  @override
  String get setBNewPasswordLeaveBlank => '새 비밀번호 (유지하려면 비워 두세요)';

  @override
  String get setBNewPassword => '새 비밀번호';

  @override
  String get setBConfirmPassword => '비밀번호 확인';

  @override
  String get setBKeyLabelRequired => '키 이름이 필요합니다.';

  @override
  String get setBPersonalApiKeys => '개인 API 키';

  @override
  String get setBCopyApiKeyOnce => '지금 API 키를 복사하세요 (한 번만 표시됩니다):';

  @override
  String get setBApiKeyLabel => '이름';

  @override
  String get setBApiKeyHintExample => 'Kikite 모바일';

  @override
  String get setBApiKeyNoExpiry => '만료 안 함';

  @override
  String get setBApiKeyExpiry30Days => '30일';

  @override
  String get setBApiKeyExpiry90Days => '90일';

  @override
  String get setBApiKeyExpiry1Year => '1년';

  @override
  String get setBGenerate => '생성';

  @override
  String get setBNoApiKeysYet => '아직 API 키가 없습니다.';

  @override
  String setBApiKeyCreatedDate(String date) {
    return '생성일 $date';
  }

  @override
  String setBApiKeyExpiresDate(String date) {
    return '만료일 $date';
  }

  @override
  String get setBApiKeyNoExpiryLower => '만료 없음';

  @override
  String get setBRevoke => '폐기';

  @override
  String get setBPairCodeLengthError => '6자리 페어링 코드를 입력하세요.';

  @override
  String get setBDevicePairedSuccess => '기기가 성공적으로 페어링되었습니다.';

  @override
  String get setBPairDeviceDescription =>
      'TV 또는 기기에 표시된 6자리 코드를 입력하여 계정에 로그인하세요.';

  @override
  String get setBPairingCodeLabel => '페어링 코드';

  @override
  String get setBPairDeviceButton => '기기 페어링';

  @override
  String get setBDiscordStatusConnecting => '연결 중...';

  @override
  String get setBDiscordStatusIdle => '유휴 — 재생 대기 중';

  @override
  String get setBDiscordStatusTokenRejected => '토큰 거부됨';

  @override
  String get setBDiscordStatusConnectionError => '연결 오류';

  @override
  String get setBDiscordStatusDisabled => '비활성화됨';

  @override
  String get setBDiscordCheckingStatus => '상태 확인 중...';

  @override
  String get setBDiscordTokenSaved => '토큰 저장됨 (암호화됨)';

  @override
  String get setBDiscordReconnectQr => 'Discord QR로 다시 연결';

  @override
  String get setBDiscordSignInQr => 'Discord QR로 로그인';

  @override
  String get setBDiscordTokenHintReplace => '또는 교체할 새 Discord 토큰 붙여넣기';

  @override
  String get setBDiscordTokenHintManual => '또는 Discord 사용자 토큰 직접 붙여넣기';

  @override
  String get setBDiscordShowToken => '토큰 표시';

  @override
  String get setBDiscordHideToken => '토큰 숨기기';

  @override
  String get setBPaste => '붙여넣기';

  @override
  String get setBDiscordHowToGetToken => '토큰 가져오는 방법';

  @override
  String get setBDiscordTokenHelpSteps =>
      '1. 웹 브라우저에서 Discord를 열고 개발자 도구(F12 → 콘솔)를 엽니다.\n2. 메시지가 표시되면 \"allow pasting\"을 입력하고 Enter를 누릅니다.\n3. 아래 스니펫을 복사하여 실행한 다음, 위의 붙여넣기 및 저장을 탭하세요.';

  @override
  String get setBDiscordCopiedSnippet => '개발자 도구 스니펫을 복사했습니다';

  @override
  String get setBDiscordCopySnippet => '개발자 도구 스니펫 복사';

  @override
  String get setBDiscordServerExplanation =>
      'Onzoku 서버가 유지하는 Discord 게이트웨이 연결을 통해 모든 기기(웹, 모바일, 데스크톱)에서 Discord 프로필을 업데이트합니다. 토큰은 암호화되어 안전하게 저장됩니다.';

  @override
  String get setBDiscordListenAlongHint =>
      '함께 듣기 Rich Presence(파티 인원 및 참여 버튼)는 함께 듣기 시트에서 세션별로 전환할 수 있습니다(기본값 꺼짐).';

  @override
  String get setBDiscordQrStarting => 'Discord QR 로그인 시작 중...';

  @override
  String setBDiscordQrConnectedAs(String username) {
    return '$username(으)로 연결되었습니다!';
  }

  @override
  String get setBDiscordQrConnected => 'Discord에 연결되었습니다!';

  @override
  String setBDiscordQrConfirmAs(String username) {
    return 'Discord에서 $username(으)로 로그인을 확인하세요...';
  }

  @override
  String get setBDiscordQrConfirm => 'Discord에서 로그인을 확인하세요...';

  @override
  String get setBDiscordQrExpired => 'QR 코드가 만료되었습니다. 새 코드를 생성하여 다시 시도하세요.';

  @override
  String get setBDiscordQrFailed => 'Discord QR 로그인에 실패했습니다.';

  @override
  String get setBDiscordQrScanPrompt => 'Discord 모바일 앱으로 스캔하세요';

  @override
  String get setBDiscordQrInstructions => '휴대폰에서 Discord 열기 → 설정 → QR 코드 스캔.';

  @override
  String get setBTryAgain => '다시 시도';

  @override
  String get setBDismissLayoutPreview => '레이아웃 미리보기 닫기';

  @override
  String setBRestoredDefaultLayouts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '기본 레이아웃 $count개를 복원했습니다',
      one: '기본 레이아웃 1개를 복원했습니다',
    );
    return '$_temp0';
  }

  @override
  String get setBAllDefaultLayoutsPresent => '모든 기본 레이아웃이 이미 존재합니다';

  @override
  String setBDuplicatedAs(String name) {
    return '\"$name\"(으)로 복제했습니다';
  }

  @override
  String setBDeletedPreset(String name) {
    return '\"$name\"을(를) 삭제했습니다';
  }

  @override
  String setBLayoutsSectionSubtitle(String ratio, String label) {
    return '레이아웃을 탭하여 활성화하거나 $ratio($label)용으로 편집하세요.';
  }

  @override
  String get setBNoLayoutsEmpty =>
      '레이아웃이 아직 없습니다. 새 레이아웃을 만들거나 기본 제공 레이아웃을 복원하세요.';

  @override
  String get setBNewSubLayoutButton => '새 하위 레이아웃';

  @override
  String get setBNoSubLayoutsEmpty =>
      '하위 레이아웃이 아직 없습니다. 레이아웃 버튼용 보조 보기를 만들려면 이름 앞에 \"_\"를 붙이세요.';

  @override
  String get setBVisualizerPerLayoutHint =>
      '이제 비주얼라이저 스타일, 밴드 수, 색상 모드 및 물리 효과는 레이아웃별로 사용자 지정됩니다 — 레이아웃 편집기에서 원하는 레이아웃을 열고 비주얼라이저 타일을 선택하세요.';

  @override
  String setBAspectRatioCurrentTooltip(String ratio, String label) {
    return '$ratio $label (현재)';
  }

  @override
  String get setBLayoutNew => '새로 만들기';

  @override
  String get setBImportExport => '가져오기 / 내보내기';

  @override
  String get setBRestoreDefaults => '기본값 복원';

  @override
  String setBLayoutTileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '타일 $count개',
      one: '타일 1개',
    );
    return '$_temp0';
  }

  @override
  String get setBRename => '이름 변경';

  @override
  String get setBDuplicate => '복제';

  @override
  String get setBExportShare => '내보내기 / 공유';

  @override
  String get setBNewSubLayoutTitle => '새 하위 레이아웃';

  @override
  String get setBNewLayoutTitle => '새 레이아웃';

  @override
  String get setBLayoutHintLyricsView => '가사 보기';

  @override
  String get setBLayoutHintMyStudio => '내 스튜디오';

  @override
  String get setBSubLayoutToggleTitle => '하위 레이아웃 (_)';

  @override
  String get setBStartFrom => '시작 템플릿';

  @override
  String get setBLayoutStartBlank => '빈 화면';

  @override
  String get setBLayoutStartCopyCurrent => '현재 레이아웃 복사';

  @override
  String get setBRenameLayoutTitle => '레이아웃 이름 변경';

  @override
  String get setBRenameSubLayoutSubtitle => '레이아웃 버튼용 하위 레이아웃으로 묶기';

  @override
  String setBPreviewName(String name) {
    return '미리보기 · $name';
  }

  @override
  String get setBUseLayout => '레이아웃 사용';

  @override
  String get setBNeverScanned => '스캔한 적 없음';

  @override
  String get setBScannedJustNow => '방금 스캔됨';

  @override
  String setBScannedMinutesAgo(int minutes) {
    return '$minutes분 전 스캔됨';
  }

  @override
  String setBScannedHoursAgo(int hours) {
    return '$hours시간 전 스캔됨';
  }

  @override
  String setBScannedDaysAgo(int days) {
    return '$days일 전 스캔됨';
  }

  @override
  String setBScannedOnDate(String date) {
    return '$date 스캔됨';
  }

  @override
  String setBAddedFolderScanning(String name) {
    return '\"$name\" 추가됨 — 스캔 중…';
  }

  @override
  String setBCouldNotAddFolder(String error) {
    return '폴더를 추가할 수 없습니다: $error';
  }

  @override
  String get setBAddedIosDocumentsScanning => 'Kikite 문서 폴더 추가됨 — 스캔 중…';

  @override
  String setBCouldNotAddIosDocuments(String error) {
    return '문서 폴더를 추가할 수 없습니다: $error';
  }

  @override
  String get setBDropFoldersHint => '로컬 음악에 추가할 폴더를 하나 이상 드롭하세요.';

  @override
  String setBAddedFoldersCountScanning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '폴더 $count개 추가됨 — 스캔 중…',
      one: '폴더 1개 추가됨 — 스캔 중…',
    );
    return '$_temp0';
  }

  @override
  String get setBM3uPlaylistsFileType => 'M3U 플레이리스트';

  @override
  String setBImportedM3uPlaylist(String name, String tracks) {
    return '\"$name\" 가져옴 ($tracks)';
  }

  @override
  String setBFailedImportM3u(String error) {
    return 'M3U 플레이리스트 가져오기 실패: $error';
  }

  @override
  String get setBRemoveLocalFolderTitle => '로컬 폴더를 제거할까요?';

  @override
  String setBRemoveLocalFolderBody(String name) {
    return 'Kikite의 로컬 라이브러리 인덱스에서 \"$name\"을(를) 제거할까요?\n\n디스크의 오디오 파일은 삭제되지 않습니다.';
  }

  @override
  String setBRemovedFolderFromLocal(String name) {
    return '로컬 음악에서 \"$name\"을(를) 제거했습니다';
  }

  @override
  String setBLocalFoldersEnabledSummary(String tracks, String folders) {
    return '$tracks · $folders 활성화됨';
  }

  @override
  String setBLocalFoldersEnabledTotalSummary(
    String tracks,
    String folders,
    int total,
  ) {
    return '$tracks · $folders 활성화됨 (전체 $total)';
  }

  @override
  String get setBSwitchedToLocalMusic => '로컬 음악으로 전환했습니다';

  @override
  String get setBSwitchToLocalMusic => '로컬 음악으로 전환';

  @override
  String setBScanningFolderNamed(String folder) {
    return '\"$folder\" 스캔 중…';
  }

  @override
  String get setBDiscoveringAudioFiles => '오디오 파일 검색 중…';

  @override
  String get setBFullRescan => '전체 다시 스캔';

  @override
  String get setBDropMusicFoldersActive => '음악 폴더를 놓아 추가하고 스캔하세요';

  @override
  String get setBDragDropMusicFolders => '음악 폴더를 여기로 끌어다 놓아 추가하세요';

  @override
  String get setBIosFilesAppFolderTitle => 'iOS 파일 앱 폴더';

  @override
  String get setBIosFilesAppFolderBody =>
      'Apple 파일 앱에서 \"나의 iPhone / iPad → Kikite\"로 음악을 복사하거나 이동한 뒤 아래에서 Kikite의 문서 폴더를 추가하세요.';

  @override
  String get setBAddIosDocumentsFolder => 'Kikite 문서 폴더 추가';

  @override
  String get setBNoLocalFoldersDescription =>
      'FLAC, MP3, Opus, M4A 또는 WAV 파일이 포함된 폴더를 하나 이상 추가하여 오프라인으로 탐색하고 재생하세요.';

  @override
  String setBFormatBitrateKbps(String format, int bitrate) {
    return '$format · $bitrate kbps';
  }

  @override
  String setBFormatLossless(String format) {
    return '$format · 무손실';
  }

  @override
  String get setBStreamingQualityWifi => '스트리밍 음질 (Wi-Fi)';

  @override
  String get setBStreamingQuality => '스트리밍 음질';

  @override
  String setBQualityAppliesNextTrack(String subtitle) {
    return '$subtitle. 변경 사항은 다음 트랙부터 적용됩니다.';
  }

  @override
  String get setBReplayGainTrack => '트랙';

  @override
  String get setBReplayGainPreAmpHint => '클리핑 방지 피크 제한 전에 적용되는 음량 목표치를 조정합니다.';

  @override
  String setBSecondsShort(int seconds) {
    return '$seconds초';
  }

  @override
  String get setBCrossfadeHint => '활성화하면 연속된 트랙 사이를 부드럽게 페이드 전환합니다.';

  @override
  String setBAdaptiveQualitySubtitle(String quality) {
    return '다음 트랙부터 별도의 모바일 데이터 음질($quality) 사용';
  }

  @override
  String setBMobileQualityAutoApplied(String subtitle) {
    return '$subtitle. 기기가 모바일 데이터로 전환되면 자동으로 적용됩니다.';
  }

  @override
  String get setBNetworkOffline => '감지된 네트워크: 오프라인 (인터넷 연결 없음)';

  @override
  String setBNetworkMobileData(String quality) {
    return '감지된 네트워크: 모바일 데이터 (활성 재정의: $quality)';
  }

  @override
  String setBNetworkWifiEthernet(String quality) {
    return '감지된 네트워크: Wi-Fi / 이더넷 ($quality 사용 중)';
  }

  @override
  String get setBSleepTimerPauseEndOfTrack => '트랙 종료 시 일시정지';

  @override
  String setBSleepTimerMinutesRemaining(int minutes) {
    return '$minutes분 남음';
  }

  @override
  String get setBBatteryUnrestricted => '제한 없음 — 백그라운드 종료로부터 보호됨';

  @override
  String get setBBatteryOptimized =>
      '최적화됨 — Android가 백그라운드 재생을 종료하지 않도록 탭하여 해제하세요';

  @override
  String get setBDeviceNameHelper => '청취 세션에서 다른 기기에 표시됩니다';

  @override
  String get setBUnlimited => '무제한';

  @override
  String setBFormatBitrateServer(String format, int bitrate) {
    return '$format · $bitrate kbps (서버)';
  }

  @override
  String setBFormatLosslessServer(String format) {
    return '$format · 무손실 (서버)';
  }

  @override
  String setBDownloadFormatAppliesNew(String subtitle) {
    return '$subtitle. 새 다운로드에 적용됩니다.';
  }

  @override
  String setBStorageUsed(String size) {
    return '$size 사용 중';
  }

  @override
  String get setBOfflineModeActiveSubtitle =>
      '활성 — 네트워크 새로고침 일시정지됨; 스크로블은 오프라인 대기';

  @override
  String get setBOfflineModeInactiveSubtitle =>
      '백그라운드 서버 요청 없이 로컬 다운로드 및 캐시 사용';

  @override
  String get setBWifiOnlyWaitingSubtitle => '다운로드를 재개하기 위해 Wi-Fi 연결 대기 중';

  @override
  String get setBWifiOnlyDefaultSubtitle => '종량제 모바일 데이터 연결 시 오프라인 다운로드 보류';

  @override
  String setBStorageUsedTracks(String size, int count) {
    return '$size 사용 중 · 트랙 $count개';
  }

  @override
  String setBCouldNotChooseFolder(String error) {
    return '폴더를 선택할 수 없습니다: $error';
  }

  @override
  String get setBDefaultAppFolder => '기본 앱 폴더';

  @override
  String get setBOpening => '여는 중…';

  @override
  String get setBChooseFolder => '폴더 선택…';

  @override
  String get setBDownloadsFolderCustomHint =>
      '새 다운로드는 여기에 저장되며, 기존 다운로드는 현재 위치를 유지합니다.';

  @override
  String get setBDownloadsFolderDefaultHint =>
      '새로 다운로드한 오프라인 트랙을 저장할 사용자 지정 폴더를 선택하세요.';

  @override
  String get setBCoverArtCacheCleared => '커버 아트 캐시를 지웠습니다.';

  @override
  String get setBAudioStreamCacheCleared => '오디오 스트림 캐시를 지웠습니다.';

  @override
  String get setBMetadataLyricsCacheCleared => '메타데이터 및 가사 캐시를 지웠습니다.';

  @override
  String get setBCalculating => '계산 중…';

  @override
  String setBAudioCacheStats(String size, String tracks) {
    return '$size 사용 중 · $tracks';
  }

  @override
  String setBMetadataCacheStats(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '항목 $count개 · $size',
      one: '항목 1개 · $size',
    );
    return '$_temp0';
  }

  @override
  String get setBClearing => '지우는 중…';

  @override
  String get setBLyricsConformanceNoTrackSummary =>
      '활성 트랙이 없습니다. 가사 규격 호환성을 확인하려면 재생을 시작하세요.';

  @override
  String get setBLyricsConformanceNoTrackSnack => '가사 규격 호환성을 확인하려면 트랙을 재생하세요.';

  @override
  String setBLyricsConformanceNotFound(String title) {
    return '\"$title\"에 대한 구조화 가사를 찾을 수 없습니다.';
  }

  @override
  String setBLyricsConformancePassSummary(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '통과 · \"$title\" (항목 $count개)',
      one: '통과 · \"$title\" (항목 1개)',
    );
    return '$_temp0';
  }

  @override
  String setBLyricsConformanceIssuesSummary(
    int issues,
    int total,
    String title,
  ) {
    return '문제 ($issues/$total) · \"$title\"';
  }

  @override
  String get setBLyricsConformanceDialogTitle => '가사 규격 호환성';

  @override
  String get setBLyricsConformancePreferred => '기본 선택';

  @override
  String setBLyricsConformanceRowPass(String meta) {
    return '통과 · $meta';
  }

  @override
  String setBLyricsConformanceRowFail(String meta) {
    return '실패 · $meta';
  }

  @override
  String get setBLyricsConformanceNoChecks => '적용할 수 있는 에이전트 또는 단어 큐 검사가 없습니다.';

  @override
  String setBLyricsConformanceCheckFailed(String error) {
    return '검사 실패: $error';
  }

  @override
  String setBLyricsConformanceCheckFailedSnack(String error) {
    return '가사 규격 호환성 검사 실패: $error';
  }

  @override
  String setBExtNotSupported(String desc, String serverName) {
    return '$desc · $serverName에서 지원하지 않음';
  }

  @override
  String setBExtRequiresVersion(
    String desc,
    int minVersion,
    String serverName,
    String versions,
  ) {
    return '$desc · v$minVersion+ 필요 ($serverName: v$versions)';
  }

  @override
  String setBExtSupported(String desc, String serverName) {
    return '$desc · $serverName에서 지원됨';
  }

  @override
  String setBExtSupportedVersion(
    String desc,
    String serverName,
    String versions,
  ) {
    return '$desc · $serverName에서 지원됨 (v$versions)';
  }

  @override
  String get setBExtFormPostDesc => '지원되는 경우 API 호출을 form POST로 전송';

  @override
  String get setBExtSongLyricsDesc => '곡 ID로 동기화 가사 가져오기';

  @override
  String get setBExtSongLyricsV2Desc => '향상된 단어 단위 타이밍 및 에이전트 역할 사용';

  @override
  String get setBExtSonicSimilarityDesc => '지원되는 경우 믹스에 오디오 기반 유사도 사용';

  @override
  String get setBExtIndexBasedQueueDesc => '재생 대기열과 중복 안전 활성 인덱스 동기화';

  @override
  String get setBExtPlaybackReportDesc => '실시간 재생 상태를 서버에 보고';

  @override
  String get setBExtTranscodeOffsetDesc => '곡 중간 핸드오프 및 서버 측 트랜스코드 탐색 허용';

  @override
  String get setBCheckLyricsConformanceSubtitle => '현재 트랙의 구조화 가사 및 큐 오프셋 검증';

  @override
  String setBCopiedUrlToClipboard(String url) {
    return '$url을(를) 클립보드에 복사했습니다';
  }

  @override
  String setBDownloadingUpdatePercent(int percent) {
    return '업데이트 다운로드 중 ($percent%)…';
  }

  @override
  String get setBDownloadingUpdate => '업데이트 다운로드 중…';

  @override
  String get setBCheckingForUpdates => '업데이트 확인 중…';

  @override
  String setBUpdateCurrentVersion(String version) {
    return '현재 v$version';
  }

  @override
  String setBUpdateAvailableVersion(String version) {
    return '업데이트 가능: v$version';
  }

  @override
  String get setBShizukuTimeout =>
      '권한 요청 창이 나타나지 않았습니다 — Shizuku → 승인된 애플리케이션에서 Kikite를 허용하세요.';

  @override
  String get setBShizukuPreviouslyDenied =>
      'Shizuku 권한이 이전에 거부되었습니다 — Shizuku → 승인된 애플리케이션에서 Kikite를 허용하세요.';

  @override
  String get setBShizukuDenied =>
      '권한이 거부되었습니다 — Shizuku → 승인된 애플리케이션에서 Kikite를 허용하세요.';

  @override
  String get setBShizukuNotRunning => 'Shizuku가 실행 중이 아닙니다.';

  @override
  String setBShizukuRequestErrorDetail(String error) {
    return '권한을 요청할 수 없습니다 ($error) — Shizuku → 승인된 애플리케이션에서 Kikite를 허용하세요.';
  }

  @override
  String get setBShizukuRequestError =>
      '권한을 요청할 수 없습니다 — Shizuku → 승인된 애플리케이션에서 Kikite를 허용하세요.';

  @override
  String get setBShizukuCouldNotOpen =>
      'Shizuku 앱을 열 수 없습니다. 앱 서랍에서 직접 열어 주세요.';

  @override
  String get setBShizukuChecking => 'Shizuku 상태 확인 중…';

  @override
  String get setBShizukuAuthorized => 'Shizuku 승인됨 — 무인 인앱 업데이트 준비 완료';

  @override
  String get setBShizukuDetected => 'Shizuku 감지됨 — 무인 인앱 업데이트를 위해 승인하세요';

  @override
  String get setBShizukuStandardInstaller =>
      '표준 Android 설치 관리자 사용 중 (Shizuku 미실행)';

  @override
  String get setBOpenShizuku => 'Shizuku 열기';

  @override
  String get setBRequesting => '요청 중…';

  @override
  String get setBAuthorizeShizuku => 'Shizuku 승인';

  @override
  String setBThemeActiveSource(String subtitle, String source) {
    return '$subtitle · 활성: $source';
  }

  @override
  String get setBAmbienceCoverBlur => '커버 흐림';

  @override
  String get wsBucketPortrait => '세로';

  @override
  String get wsBucketLandscape => '가로';

  @override
  String get wsCategoryMedia => '미디어';

  @override
  String get wsCategoryInfo => '정보';

  @override
  String get wsCategoryControls => '컨트롤';

  @override
  String get wsCategoryActions => '작업';

  @override
  String get wsCategoryPanels => '패널';

  @override
  String get wsModuleArtwork => '앨범 아트워크';

  @override
  String get wsModuleTransport => '재생 중 및 트랜스포트';

  @override
  String get wsModuleSyncedLyrics => '동기화 가사';

  @override
  String get wsModuleVisualizer => '오디오 비주얼라이저';

  @override
  String get wsModuleEqualizer => '10밴드 이퀄라이저';

  @override
  String get wsModuleAudioSpecs => '오디오 사양 및 코덱';

  @override
  String get wsModuleSessions => '청취 세션 및 출력';

  @override
  String get wsModuleLibrary => '라이브러리 및 검색 탐색기';

  @override
  String get wsModuleLayoutButton => '레이아웃 버튼';

  @override
  String get wsModuleTrackInfo => '트랙 정보';

  @override
  String get wsModuleSeekbar => '탐색 바';

  @override
  String get wsModulePlaybackButtons => '재생 버튼';

  @override
  String get wsModuleVolumeSlider => '볼륨 슬라이더';

  @override
  String get wsModuleActionBar => '작업 바';

  @override
  String get wsModuleActionButton => '단일 버튼';

  @override
  String get wsModuleUpNextStrip => '다음 재생 스트립';

  @override
  String get wsModuleSignalPath => '오디오 신호 경로';

  @override
  String get wsModuleStarRating => '별점 평가';

  @override
  String get wsModuleQuickActions => '빠른 작업 칩';

  @override
  String get wsModuleAlbumTracklist => '앨범 트랙 목록';

  @override
  String get wsModuleAmbientClock => '앰비언트 시계';

  @override
  String get wsModuleSpacer => '여백 / 배경';

  @override
  String get wsActionDismiss => '플레이어 닫기';

  @override
  String get wsActionRepeat => '반복';

  @override
  String get wsActionSkipBack15 => '15초 뒤로';

  @override
  String get wsActionSkipForward15 => '15초 앞으로';

  @override
  String get wsActionFavorite => '즐겨찾기';

  @override
  String get wsActionMoreOptions => '더 많은 옵션';

  @override
  String get wsActionDevices => '기기 및 세션';

  @override
  String get wsActionSpeed => '재생 속도';

  @override
  String get wsActionSleepTimer => '취침 타이머';

  @override
  String get wsActionQuality => '스트리밍 음질';

  @override
  String get wsActionAddToPlaylist => '플레이리스트에 추가';

  @override
  String get wsActionSwitchLayout => '레이아웃 전환';

  @override
  String get wsActionBackLayout => '이전 레이아웃';

  @override
  String get wsActionEditLayout => '레이아웃 편집';

  @override
  String get wsPresetStudio => '스튜디오';

  @override
  String get wsPresetStreamline => '스트림라인';

  @override
  String get wsPresetPocket => '포켓';

  @override
  String get wsPresetDeck => '데크';

  @override
  String get wsPresetLyricsFocus => '가사 집중';

  @override
  String get wsPresetAudioEngineer => '오디오 엔지니어';

  @override
  String get wsPresetMinimal => '미니멀';

  @override
  String get wsPresetCustom => '사용자 지정';

  @override
  String get wsPresetImmersive => '몰입형';

  @override
  String get wsPresetDockedSpecs => '도킹 + 사양';

  @override
  String get wsSavedLayout => '저장된 레이아웃';

  @override
  String wsLayoutDescSavedNamed(String name) {
    return '저장된 사용자 지정 플레이어 레이아웃 \"$name\".';
  }

  @override
  String get wsLayoutDescSavedGeneric => '저장된 사용자 지정 모듈형 플레이어 레이아웃.';

  @override
  String get wsLayoutDescImmersive => '중앙의 큰 아트워크와 여유로운 몰입형 재생 컨트롤.';

  @override
  String get wsLayoutDescDockedSpecs => '컴팩트한 아트워크와 인라인 오디오 사양 및 도킹된 컨트롤.';

  @override
  String get wsLayoutDescStreamline =>
      '큰 커버 아트, 빠른 가사 버튼 및 도킹된 컨트롤을 갖춘 친숙한 스트리밍 스타일 레이아웃.';

  @override
  String get wsLayoutDescPocket =>
      '대담한 커버 아트, 깔끔한 타이포그래피 및 빠른 레이아웃 버튼을 갖춘 모바일 우선 레이아웃.';

  @override
  String get wsLayoutDescDeck =>
      '라이브러리 사이드바, 오버레이 아트워크, 스펙트럼 비주얼라이저 및 대기열을 갖춘 오디오파일 데스크톱 데크.';

  @override
  String get wsLayoutDescStudio =>
      '커버, 대기열, 가사, 사양 및 비주얼라이저가 포함된 다중 패널 스튜디오 그리드.';

  @override
  String get wsLayoutDescLyricsFocus => '컴팩트한 컨트롤과 아트워크를 갖춘 가사 중심 모듈형 레이아웃.';

  @override
  String get wsLayoutDescAudioEngineer =>
      '비주얼라이저, 이퀄라이저 및 오디오 사양을 전면에 배치한 레이아웃.';

  @override
  String get wsLayoutDescMinimal => '추가 패널 없이 아트워크와 트랜스포트 컨트롤만 깔끔하게 배치한 레이아웃.';

  @override
  String get wsLayoutDescCustom => '레이아웃 편집기에서 만든 사용자 지정 모듈형 플레이어 레이아웃.';

  @override
  String get wsStyleAmbientBlur => '앰비언트 흐림';

  @override
  String get wsStyleCoverBlur => '커버 흐림';

  @override
  String get wsStyleAmbientGradient => '앰비언트 그라데이션';

  @override
  String get wsStyleCoverDominant => '커버 주색상';

  @override
  String get wsStyleCoverSecondary => '커버 보조 색상';

  @override
  String get wsStyleStaticColor => '고정 색상';

  @override
  String get wsStyleCoverTinted => '커버 틴트';

  @override
  String get wsStyleTransparent => '투명';

  @override
  String get wsStyleAutoContrast => '자동 대비';

  @override
  String get wsStyleStandard => '표준';

  @override
  String get wsStyleHidden => '숨김';

  @override
  String get wsStyleAlways => '항상 표시';

  @override
  String get wsStyleCustomColor => '사용자 지정 색상';

  @override
  String get wsStyleCoverAccent => '커버 강조색';

  @override
  String get wsHeaderNowPlaying => '재생 중';

  @override
  String get wsHeaderPlayingFromAlbum => '앨범에서 재생 중';

  @override
  String get wsRemoveFavorite => '즐겨찾기에서 제거';

  @override
  String get wsFavoriteTrack => '트랙 즐겨찾기';

  @override
  String get wsMoreTrackOptions => '더 많은 트랙 옵션';

  @override
  String wsCouldNotUpdateFavorite(String error) {
    return '즐겨찾기를 업데이트할 수 없습니다: $error';
  }

  @override
  String get wsActionShortPrev => '이전';

  @override
  String get wsActionShortRepeat1 => '1곡 반복';

  @override
  String get wsActionShortSkipBack15 => '-15초';

  @override
  String get wsActionShortSkipForward15 => '+15초';

  @override
  String get wsActionShortLike => '좋아요';

  @override
  String get wsActionShortMore => '더보기';

  @override
  String get wsActionShortUpNext => '다음 재생';

  @override
  String get wsActionShortDevices => '기기';

  @override
  String get wsActionShortSleep => '취침';

  @override
  String get wsActionShortQuality => '음질';

  @override
  String get wsActionShortEq => 'EQ';

  @override
  String get wsActionShortPlaylist => '플레이리스트';

  @override
  String get wsActionShortLayout => '레이아웃';

  @override
  String get wsSpeedLockedBySession => '공유 세션 중에는 재생 속도가 1.0×로 고정됩니다.';

  @override
  String wsBackSteps(int steps) {
    return '$steps단계 뒤로';
  }

  @override
  String wsQueueWithCount(int count) {
    return '대기열 ($count)';
  }

  @override
  String get wsQuickChipLiked => '좋아요 표시함';

  @override
  String get wsSpeed => '속도';

  @override
  String get wsEndOfQueue => '대기열의 끝';

  @override
  String get wsUpNextUpper => '다음 재생';

  @override
  String get wsSkipToNextTrack => '다음 트랙으로 건너뛰기';

  @override
  String get wsSignalSource => '소스';

  @override
  String get wsSignalEq10Band => '10밴드 EQ';

  @override
  String get wsSignalOutput => '출력';

  @override
  String get wsSignalPathLossless => '신호 경로 · 무손실';

  @override
  String get wsSignalPath => '신호 경로';

  @override
  String wsCouldNotUpdateRating(String error) {
    return '평점을 업데이트할 수 없습니다: $error';
  }

  @override
  String get wsClearRating => '평점 초기화';

  @override
  String wsRateOfFive(int stars) {
    return '5점 중 $stars점 평가';
  }

  @override
  String get wsNoAlbumPlaying => '재생 중인 앨범 없음';

  @override
  String get wsAlbumTracksUpper => '앨범 트랙';

  @override
  String get wsWeekdayMon => '월';

  @override
  String get wsWeekdayTue => '화';

  @override
  String get wsWeekdayWed => '수';

  @override
  String get wsWeekdayThu => '목';

  @override
  String get wsWeekdayFri => '금';

  @override
  String get wsWeekdaySat => '토';

  @override
  String get wsWeekdaySun => '일';

  @override
  String get wsMonthJan => '1월';

  @override
  String get wsMonthFeb => '2월';

  @override
  String get wsMonthMar => '3월';

  @override
  String get wsMonthApr => '4월';

  @override
  String get wsMonthMay => '5월';

  @override
  String get wsMonthJun => '6월';

  @override
  String get wsMonthJul => '7월';

  @override
  String get wsMonthAug => '8월';

  @override
  String get wsMonthSep => '9월';

  @override
  String get wsMonthOct => '10월';

  @override
  String get wsMonthNov => '11월';

  @override
  String get wsMonthDec => '12월';

  @override
  String get wsClockAm => '오전';

  @override
  String get wsClockPm => '오후';

  @override
  String wsClockDateFormat(String weekday, String month, int day) {
    return '$month $day일 ($weekday)';
  }

  @override
  String get wsTileTab => '타일';

  @override
  String get wsCanvasTab => '캔버스';

  @override
  String get wsHidePanel => '패널 숨기기';

  @override
  String get wsNoTileSelected => '선택된 타일 없음';

  @override
  String get wsNoTileSelectedHint => '캔버스에서 타일을 탭하여 크기, 배경 및 모듈 옵션을 조정하세요.';

  @override
  String get wsAddModule => '모듈 추가';

  @override
  String get wsAddModuleTitle => '모듈 추가';

  @override
  String wsPasteTileNamed(String label) {
    return '$label 붙여넣기';
  }

  @override
  String get wsPaletteMediaVisuals => '미디어 및 비주얼';

  @override
  String get wsPaletteTrackInfoSpecs => '트랙 정보 및 사양';

  @override
  String get wsPalettePlaybackControls => '재생 컨트롤';

  @override
  String get wsPaletteActionsButtons => '작업 및 버튼';

  @override
  String wsModuleSizeSpec(
    int defaultCols,
    int defaultRows,
    int minCols,
    int minRows,
  ) {
    return '기본 $defaultCols×$defaultRows · 최소 $minCols×$minRows';
  }

  @override
  String wsTileCoordsSummary(int colSpan, int rowSpan, int col, int row) {
    return '$colSpan×$rowSpan 위치 ($col, $row)';
  }

  @override
  String get wsPositionAndSize => '위치 및 크기';

  @override
  String get wsDimWidthShort => '너비';

  @override
  String get wsDimHeightShort => '높이';

  @override
  String get wsDimColShort => '열';

  @override
  String get wsDimRowShort => '행';

  @override
  String get wsLayerAndFraming => '레이어 및 프레이밍';

  @override
  String get wsLayerLabel => '레이어';

  @override
  String wsZIndexValue(int zIndex) {
    return 'z: $zIndex';
  }

  @override
  String get wsSendToBack => '맨 뒤로 보내기';

  @override
  String get wsBackward => '뒤로';

  @override
  String get wsBringToFront => '맨 앞으로 가져오기';

  @override
  String get wsFullBleed => '풀 블리드 (화면 끝까지 채우기)';

  @override
  String get wsFullBleedSubtitle => '바깥쪽 가장자리에서 캔버스 여백과 타일 간격을 무시합니다';

  @override
  String get wsTileOpacity => '타일 불투명도';

  @override
  String get wsCornerRadius => '모서리 반경';

  @override
  String wsPxValue(String value) {
    return '$value px';
  }

  @override
  String wsPxCompact(int value) {
    return '${value}px';
  }

  @override
  String get wsHexColorHint => '16진수 색상 (#RRGGBB)';

  @override
  String get wsShowBorder => '테두리 표시';

  @override
  String get wsColorsSection => '색상';

  @override
  String get wsColorForegroundText => '전경 / 텍스트';

  @override
  String get wsColorAccent => '강조색';

  @override
  String get wsColorIcon => '아이콘';

  @override
  String get wsColorBorder => '테두리';

  @override
  String get wsAutoHexHint => '자동 (#RRGGBB)';

  @override
  String get wsDisplaySection => '표시';

  @override
  String get wsNearEndOnly => '트랙 끝 무렵에만 표시';

  @override
  String get wsNearEndOnlySubtitle => '현재 트랙이 끝나갈 때 서서히 나타납니다';

  @override
  String get wsShowInLast => '마지막 표시 시간';

  @override
  String wsSecondsShort(int seconds) {
    return '$seconds초';
  }

  @override
  String get wsShowHeader => '헤더 표시';

  @override
  String get wsCompactControls => '컴팩트 컨트롤';

  @override
  String get wsCompactRows => '컴팩트 행';

  @override
  String get wsRowLayout => '행 레이아웃';

  @override
  String get wsRowLayoutExpanded => '확장';

  @override
  String get wsRowLayoutCompact => '컴팩트';

  @override
  String get wsCollapsibleSidePanel => '접을 수 있는 측면 패널';

  @override
  String get wsCollapsibleSidePanelSubtitle =>
      '플레이어 헤더에서 이 패널을 숨기고 나머지 타일을 중앙 정렬할 수 있게 합니다';

  @override
  String get wsArtworkSection => '아트워크';

  @override
  String get wsArtworkCoverTitle => '커버 + 제목';

  @override
  String get wsArtworkTitleOverlay => '제목 오버레이';

  @override
  String get wsArtworkCoverOnly => '커버만';

  @override
  String get wsArtworkTitleOnly => '제목만';

  @override
  String get wsArtworkFit => '아트워크 맞춤';

  @override
  String get wsArtworkFitContain => '맞춤';

  @override
  String get wsArtworkFitFill => '타일 채우기';

  @override
  String get wsArtworkShape => '아트워크 모양';

  @override
  String get wsShapeRounded => '둥근 모서리';

  @override
  String get wsShapeSquare => '정사각형';

  @override
  String get wsShapeCircle => '원형';

  @override
  String get wsShapeVinyl => '바이닐';

  @override
  String get wsEdgeFadeTitle => '가장자리 페이드';

  @override
  String get wsEdgeFadeBottom => '하단';

  @override
  String get wsEdgeFadeRadial => '방사형';

  @override
  String get wsElevatedShadow => '입체 그림자';

  @override
  String get wsElevatedShadowSubtitle => '커버 아트 뒤에 부드러운 그림자 표시';

  @override
  String get wsAlignment => '정렬';

  @override
  String get wsAlignLeft => '왼쪽';

  @override
  String get wsAlignCenter => '가운데';

  @override
  String get wsAlignRight => '오른쪽';

  @override
  String get wsTextScale => '텍스트 크기 비율';

  @override
  String get wsShowArtist => '아티스트 표시';

  @override
  String get wsShowAlbum => '앨범 표시';

  @override
  String get wsCombineArtistAlbum => '아티스트와 앨범 합치기';

  @override
  String get wsCombineArtistAlbumSubtitle => '가운뎃점으로 구분하여 한 줄에 표시';

  @override
  String get wsAccentArtistName => '아티스트 이름 강조';

  @override
  String get wsShowTrailingActions => '후행 작업 표시';

  @override
  String get wsShowTrailingActionsSubtitle => '제목 옆에 즐겨찾기 및 메뉴 버튼 표시';

  @override
  String get wsHeaderSubtitle => '헤더 부제목';

  @override
  String get wsFromAlbum => '앨범에서';

  @override
  String get wsCustomSubtitleHint => '사용자 지정 부제목 (선택 사항)';

  @override
  String get wsCustomSubtitleExample => '예: 재생 중';

  @override
  String get wsStyleLabel => '스타일';

  @override
  String get wsSeekbarSlider => '슬라이더';

  @override
  String get wsSeekbarThickPill => '두꺼운 알약형';

  @override
  String get wsSeekbarWaveform => '파형';

  @override
  String get wsSeekbarMinimalLine => '미니멀 라인';

  @override
  String get wsTimestampPosition => '타임스탬프 위치';

  @override
  String get wsPosBelow => '아래';

  @override
  String get wsPosInline => '인라인';

  @override
  String get wsPosAbove => '위';

  @override
  String get wsShowRemainingTime => '남은 시간 표시';

  @override
  String get wsShowRemainingTimeSubtitle => '총 재생 시간 대신 남은 시간(-mm:ss) 표시';

  @override
  String get wsButtonSet => '버튼 구성';

  @override
  String get wsButtonSetPlayOnly => '재생만';

  @override
  String get wsButtonSetTransport3 => '이전 / 재생 / 다음';

  @override
  String get wsButtonSetFull5 => '전체 5개';

  @override
  String get wsButtonSetSkip15 => '15초 이동';

  @override
  String get wsPlayButtonStyle => '재생 버튼 스타일';

  @override
  String get wsBtnStyleFilledCircle => '채워진 원형';

  @override
  String get wsBtnStyleWhiteCircle => '흰색 원형';

  @override
  String get wsBtnStyleSquircle => '스쿼클';

  @override
  String get wsBtnStylePlainIcon => '일반 아이콘';

  @override
  String get wsBtnStyleOutlined => '윤곽선';

  @override
  String get wsSpacing => '간격';

  @override
  String get wsSpacingSpread => '펼치기';

  @override
  String get wsSpacingClustered => '모으기';

  @override
  String get wsButtonScale => '버튼 크기 비율';

  @override
  String get wsOrientation => '방향';

  @override
  String get wsHorizontal => '가로';

  @override
  String get wsVertical => '세로';

  @override
  String get wsShowVolumeIcons => '볼륨 아이콘 표시';

  @override
  String get wsTransportOverrides => '트랜스포트 재정의';

  @override
  String get wsShowSeekbar => '탐색 바 표시';

  @override
  String get wsShowVolume => '볼륨 표시';

  @override
  String get wsShowShuffleRepeat => '셔플 / 반복 표시';

  @override
  String get wsActionBarIcons => '아이콘';

  @override
  String get wsActionBarIconLabel => '아이콘 + 라벨';

  @override
  String get wsActionBarPills => '알약형';

  @override
  String get wsActionBarSegmented => '세그먼트';

  @override
  String get wsDirection => '배치 방향';

  @override
  String get wsPrimaryLayout => '기본 레이아웃';

  @override
  String get wsSelectLayout => '레이아웃 선택';

  @override
  String get wsActionItems => '작업 항목';

  @override
  String get wsConfigureAction => '작업 구성';

  @override
  String get wsMoveUp => '위로 이동';

  @override
  String get wsMoveDown => '아래로 이동';

  @override
  String get wsRemoveAction => '작업 제거';

  @override
  String get wsTargetLayout => '대상 레이아웃';

  @override
  String get wsGoBackPreviousLayout => '뒤로 가기 (이전 레이아웃)';

  @override
  String get wsSubBadge => '하위';

  @override
  String get wsBackStepsLabel => '뒤로 갈 단계';

  @override
  String get wsBackStepsTitle => '뒤로 갈 단계';

  @override
  String get wsLabelOptional => '라벨 (선택 사항)';

  @override
  String get wsItemColor => '항목 색상';

  @override
  String get wsClosePicker => '선택기 닫기';

  @override
  String get wsAddAction => '작업 추가';

  @override
  String get wsActionLabel => '작업';

  @override
  String get wsButtonStyleLabel => '버튼 스타일';

  @override
  String get wsButtonStyleTitle => '버튼 스타일';

  @override
  String get wsBtnStyleIconOnly => '아이콘만';

  @override
  String get wsBtnStylePill => '알약형';

  @override
  String get wsBtnStyleTextTab => '텍스트 탭';

  @override
  String get wsBtnStyleFab => 'FAB';

  @override
  String get wsCustomIcon => '사용자 지정 아이콘';

  @override
  String get wsButtonLabelOptional => '버튼 라벨 (선택 사항)';

  @override
  String get wsAudioSpecsSection => '오디오 사양';

  @override
  String get wsDisplayStyle => '표시 스타일';

  @override
  String get wsSpecsInlineLine => '인라인 한 줄';

  @override
  String get wsSpecsBadgePill => '알약 배지';

  @override
  String get wsSpecsTable => '표';

  @override
  String get wsSpacerEmpty => '빈 공간';

  @override
  String get wsSpacerHorizontalDivider => '가로 구분선';

  @override
  String get wsSpacerVerticalDivider => '세로 구분선';

  @override
  String get wsSpacerGlassCard => '글래스 카드';

  @override
  String get wsClock24Hour => '24시간 형식';

  @override
  String get wsClockShowDate => '날짜 표시';

  @override
  String get wsLyricsScrolling => '스크롤';

  @override
  String get wsLyricsSpotlight => '스포트라이트';

  @override
  String get wsLyricsCaption => '자막';

  @override
  String get wsTextSize => '텍스트 크기';

  @override
  String get wsKaraokeWordHighlight => '노래방 단어 강조';

  @override
  String get wsKaraokeWordHighlightSubtitle => '재생 시간에 맞춰 현재 단어를 부드럽게 강조합니다';

  @override
  String get wsEdgeFadeLabel => '가장자리 페이드';

  @override
  String get wsEdgeFadeSubtitle => '상단 및 하단 가장자리의 줄을 부드럽게 흐리게 합니다';

  @override
  String get wsLyricsOnlyMode => '가사 전용 모드';

  @override
  String get wsHideProviderToolbar => '공급자 도구 모음 숨기기';

  @override
  String get wsHideBgInFullscreen => '전체 화면에서 배경 숨기기';

  @override
  String get wsHideBgInFullscreenSubtitle => '전체 화면에서 가사를 플레이어 배경 위에 바로 띄웁니다';

  @override
  String get wsLyricsTabBackground => '가사 탭 배경';

  @override
  String get wsLyricsBgInherit => '상속';

  @override
  String get wsLyricsBgFrostedBlur => '서리 흐림';

  @override
  String get wsLyricsBgPanel => '패널';

  @override
  String get wsLyricsTabHexHint => '가사 탭 16진수 색상 (#RRGGBB)';

  @override
  String get wsOnTap => '탭 동작';

  @override
  String get wsSeekLine => '해당 줄로 이동';

  @override
  String get wsOpenFullLyrics => '전체 가사 열기';

  @override
  String get wsFullLyricsLayoutTarget => '전체 가사 레이아웃 대상';

  @override
  String get wsAutoDefaultLyrics => '자동 (기본 _Lyrics)';

  @override
  String get wsAutoHideNoLyrics => '가사가 없으면 자동 숨김';

  @override
  String get wsFullscreen => '전체 화면';

  @override
  String get wsVisualizerSection => '비주얼라이저';

  @override
  String get wsVisBars => '막대';

  @override
  String get wsVisArea => '영역';

  @override
  String get wsVisLed => 'LED';

  @override
  String get wsVisMirrored => '대칭';

  @override
  String get wsVisLine => '선';

  @override
  String get wsVisRadial => '방사형';

  @override
  String get wsColorMode => '색상 모드';

  @override
  String get wsColorModeAmbience => '분위기';

  @override
  String get wsColorModeSpectrum => '스펙트럼';

  @override
  String get wsColorModeHeat => '히트맵';

  @override
  String get wsVisBands => '밴드';

  @override
  String get wsVisSensitivity => '감도';

  @override
  String get wsVisSmoothing => '부드러움';

  @override
  String get wsVisBarGap => '막대 간격';

  @override
  String get wsVisPeakHold => '피크 유지';

  @override
  String get wsVisReflection => '반사 효과';

  @override
  String get wsButtonAction => '버튼 작업';

  @override
  String get wsGoBack => '뒤로 가기';

  @override
  String wsOnlyMatchingAspectHint(String aspect) {
    return '$aspect 비율과 일치하는 레이아웃만 연결할 수 있습니다.';
  }

  @override
  String get wsButtonIcon => '버튼 아이콘';

  @override
  String get wsStackGroup => '스택 그룹';

  @override
  String get wsStackGroupSubtitle => '실시간 모드에서 타일을 반응형 세로 또는 가로 플렉스 스택으로 묶습니다';

  @override
  String get wsGroupA => '그룹 A';

  @override
  String get wsGroupB => '그룹 B';

  @override
  String get wsGroupC => '그룹 C';

  @override
  String get wsStackGap => '스택 간격';

  @override
  String get wsExpandWhenSidePanelHides => '측면 패널이 숨겨지면 확장';

  @override
  String get wsExpandWhenSidePanelHidesSubtitle =>
      '접을 수 있는 측면 패널이 숨겨질 때 캔버스를 채우도록 확장합니다';

  @override
  String get wsVisibilitySection => '표시 여부';

  @override
  String get wsAutoHideInactivity => '비활성 시 자동 숨김';

  @override
  String get wsHideAfter => '숨김 대기 시간';

  @override
  String get wsCopyTileTooltip => '타일 복사 (Ctrl+C)';

  @override
  String get wsCutTileTooltip => '타일 잘라내기 (Ctrl+X)';

  @override
  String get wsCut => '잘라내기';

  @override
  String wsPasteTileWithShortcut(String label) {
    return '\"$label\" 붙여넣기 (Ctrl+V)';
  }

  @override
  String get wsPasteTileTooltip => '타일 붙여넣기 (Ctrl+V)';

  @override
  String get wsPaste => '붙여넣기';

  @override
  String wsPasteStyleFromTooltip(String label) {
    return '\"$label\"의 스타일 붙여넣기 (Ctrl+Shift+V)';
  }

  @override
  String get wsPasteStyleEmptyTooltip =>
      '스타일을 붙여넣으려면 먼저 타일을 복사하세요 (Ctrl+Shift+V)';

  @override
  String wsPasteStyleNamed(String label) {
    return '스타일 붙여넣기 ($label)';
  }

  @override
  String get wsPasteStyle => '스타일 붙여넣기';

  @override
  String get wsDuplicate => '복제';

  @override
  String get wsTileRemoved => '타일이 제거되었습니다';

  @override
  String get wsCanvasAndTheme => '캔버스 및 테마';

  @override
  String get wsBackgroundSection => '배경';

  @override
  String get wsBlurStrength => '흐림 강도';

  @override
  String get wsScrimIntensity => '스크림 / 강도';

  @override
  String get wsCanvasAndGrid => '캔버스 및 그리드';

  @override
  String wsBucketDefaultGrid(String bucket, String aspect, String grid) {
    return '$bucket 기본값: $aspect ($grid 그리드)';
  }

  @override
  String get wsAllowOverlappingTiles => '타일 겹치기 허용';

  @override
  String get wsAllowOverlappingTilesSubtitle =>
      'Z-순서 및 풀 블리드를 사용하여 타일을 자유롭게 겹쳐 배치합니다';

  @override
  String get wsSnapGridDensity => '스냅 그리드 밀도';

  @override
  String get wsCanvasPadding => '캔버스 여백';

  @override
  String get wsTileGap => '타일 간격';

  @override
  String get wsSurfacesAndPanels => '표면 및 패널';

  @override
  String get wsAccentAndButtons => '강조색 및 버튼';

  @override
  String get wsTextAndIcons => '텍스트 및 아이콘';

  @override
  String get wsPlayerChrome => '플레이어 크롬';

  @override
  String get wsHeaderStyle => '헤더 스타일';

  @override
  String get wsBottomQueueBar => '하단 대기열 바';

  @override
  String get wsPulloutDrawerStyling => '풀아웃 서랍 및 바 스타일';

  @override
  String get wsDrawerBackground => '서랍 배경';

  @override
  String get wsDrawerTextColor => '서랍 텍스트 색상';

  @override
  String get wsDrawerAccentColor => '서랍 강조 색상';

  @override
  String get wsDrawerOpacity => '서랍 불투명도';

  @override
  String get wsDrawerCornerRadius => '서랍 모서리 반경';

  @override
  String get wsTriShow => '표시';

  @override
  String get wsTriHide => '숨김';

  @override
  String get wsNoRoomToAddModule => '이 그리드에 모듈을 추가할 공간이 부족합니다.';

  @override
  String get wsNoRoomToDuplicateTile => '이 그리드에 타일을 복제할 공간이 부족합니다.';

  @override
  String wsCopiedTile(String label) {
    return '\"$label\" 복사됨';
  }

  @override
  String wsCutTile(String label) {
    return '\"$label\" 잘라냄';
  }

  @override
  String get wsNoRoomToPasteTile => '이 그리드에 타일을 붙여넣을 공간이 부족합니다.';

  @override
  String wsPastedTile(String label) {
    return '\"$label\" 붙여넣음';
  }

  @override
  String wsPastedStyleOnto(String label) {
    return '\"$label\"에 스타일을 붙여넣었습니다';
  }

  @override
  String get wsShortcutsTitle => '레이아웃 편집기 단축키';

  @override
  String get wsShortcutsClipboardEditing => '클립보드 및 편집';

  @override
  String get wsShortcutCopyTile => '선택한 타일 복사';

  @override
  String get wsShortcutCutTile => '선택한 타일 잘라내기';

  @override
  String get wsShortcutPasteTile => '타일 붙여넣기 (다른 레이아웃 간에도 작동)';

  @override
  String get wsShortcutPasteStyle => '선택한 타일에 스타일 붙여넣기';

  @override
  String get wsShortcutDuplicateTile => '선택한 타일 복제';

  @override
  String get wsShortcutDeleteTile => '선택한 타일 삭제';

  @override
  String get wsShortcutsPositionSizeLayers => '위치, 크기 및 레이어';

  @override
  String get wsShortcutNudgeTile => '선택한 타일 미세 이동';

  @override
  String get wsShortcutResizeTile => '선택한 타일 크기 조정';

  @override
  String get wsShortcutLayerStep => '앞으로 가져오기 / 뒤로 보내기';

  @override
  String get wsShortcutLayerExtreme => '맨 앞으로 가져오기 / 맨 뒤로 보내기';

  @override
  String get wsShortcutCycleTile => '선택한 타일 순환';

  @override
  String get wsShortcutsEditorHistory => '편집기 및 기록';

  @override
  String get wsShortcutRedo => '다시 실행';

  @override
  String get wsShortcutSaveLayout => '레이아웃 저장';

  @override
  String get wsShortcutTogglePreview => '실시간 미리보기 전환';

  @override
  String get wsShortcutExitPreview => '미리보기 종료 / 타일 선택 해제';

  @override
  String get wsShortcutKeyArrowKeys => '화살표 키';

  @override
  String get wsShortcutKeyShiftArrows => 'Shift + 화살표';

  @override
  String get wsShortcutKeyDeleteBackspace => 'Delete / Backspace';

  @override
  String wsSavedName(String name) {
    return '\"$name\" 저장됨';
  }

  @override
  String get wsMyLayout => '내 레이아웃';

  @override
  String wsNameCopy(String name) {
    return '$name 사본';
  }

  @override
  String get wsUnsavedChangesTitle => '저장되지 않은 변경 사항';

  @override
  String wsUnsavedChangesBody(String name) {
    return '나가기 전에 \"$name\"의 편집 내용을 저장할까요?';
  }

  @override
  String get wsDiscard => '버리기';

  @override
  String get wsExitPreview => '미리보기 종료';

  @override
  String get wsEmptyPlayerLayout => '빈 플레이어 레이아웃';

  @override
  String get wsAddModules => '모듈 추가';

  @override
  String get wsInspect => '검사';

  @override
  String get wsSwitchEditedLayout => '편집 중인 레이아웃 전환';

  @override
  String get wsUndoTooltip => '실행 취소 (Ctrl+Z)';

  @override
  String get wsRedoTooltip => '다시 실행 (Ctrl+Shift+Z)';

  @override
  String get wsPreview => '미리보기';

  @override
  String get wsLivePreview => '실시간 미리보기';

  @override
  String get wsMoreOptionsLower => '더 많은 옵션';

  @override
  String get wsSaveAsEllipsis => '다른 이름으로 저장…';

  @override
  String get wsExportImport => '내보내기 / 가져오기';

  @override
  String get wsShowInspectorPanel => '검사기 패널 표시';

  @override
  String get wsSwitchScreenBucket => '화면 크기 구간 전환';

  @override
  String wsPasteTileQuoted(String label) {
    return '\"$label\" 붙여넣기';
  }

  @override
  String get wsInspectTile => '타일 검사';

  @override
  String get wsSpectrumUpper => '스펙트럼';

  @override
  String get wsIdleUpper => '유휴';

  @override
  String get wsStandbyUpper => '대기';

  @override
  String get wsEq10BandUpper => '10밴드 EQ';

  @override
  String wsRgPill(String mode) {
    return 'RG: $mode';
  }

  @override
  String get wsSpecCodecFormat => '코덱 / 형식';

  @override
  String get wsSpecSourceBitrate => '소스 비트레이트';

  @override
  String get wsSpecStreamOutput => '스트림 출력';

  @override
  String get wsSpecQualityPreset => '음질 프리셋';

  @override
  String get wsSpecRgPreAmp => 'RG 프리앰프';

  @override
  String get wsAudioSpecsUpper => '오디오 사양';

  @override
  String wsCastingToDevice(String device) {
    return '$device(으)로 캐스팅 중';
  }

  @override
  String get wsChromecast => 'Chromecast';

  @override
  String wsControllingDevice(String device) {
    return '$device 제어 중';
  }

  @override
  String get wsDeviceFallback => '기기';

  @override
  String wsSessionActiveDevices(int count) {
    return '세션 활성 ($count대 기기)';
  }

  @override
  String get wsLocalOutputSolo => '로컬 출력 · 단독 감상';

  @override
  String get wsOutputs => '출력';

  @override
  String get wsSessionsOutputsUpper => '세션 및 출력';

  @override
  String wsJoinCodeLabel(String code) {
    return '참여 코드: $code';
  }

  @override
  String get wsManageSessions => '세션 관리';

  @override
  String get wsSearchLibraryHint => '라이브러리 검색…';

  @override
  String get wsTracksTab => '트랙';

  @override
  String get wsLibraryUnavailable => '라이브러리를 사용할 수 없음';

  @override
  String get wsNoAlbums => '앨범 없음';

  @override
  String get wsOpenAlbum => '앨범 열기';

  @override
  String get wsNoArtists => '아티스트 없음';

  @override
  String get wsNoStarredTracks => '즐겨찾는 트랙 없음';

  @override
  String get wsNoMatchingTracks => '일치하는 트랙 없음';

  @override
  String get wsSaveLayoutPresetTitle => '레이아웃 프리셋 저장';

  @override
  String get wsSaveLayoutPresetDesc =>
      '언제든 전환하거나 내보낼 수 있도록 모든 화면 크기에서 현재 레이아웃을 저장합니다.';

  @override
  String get wsPresetNameLabel => '프리셋 이름';

  @override
  String get wsPresetNameHint => '예: 데스크 가사, 컴팩트 스튜디오';

  @override
  String get wsEnterPresetName => '프리셋 이름을 입력하세요.';

  @override
  String get wsCustomLayout => '사용자 지정 레이아웃';

  @override
  String get wsInvalidLayoutCode =>
      '잘못된 레이아웃 코드입니다 — 유효한 base64 또는 JSON 레이아웃을 붙여넣으세요.';

  @override
  String get wsExportImportLayoutTitle => '레이아웃 내보내기 / 가져오기';

  @override
  String get wsExportTab => '내보내기';

  @override
  String wsSubLayoutCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '하위 레이아웃 +$count개',
      one: '하위 레이아웃 +1개',
    );
    return '$_temp0';
  }

  @override
  String get wsPasteLayoutCodePrompt =>
      '아래에 Kikite base64 또는 JSON 레이아웃 코드를 붙여넣으세요.';

  @override
  String get wsClipboardEmpty => '클립보드가 비어 있습니다.';

  @override
  String wsBundledSubLayoutCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '포함된 하위 레이아웃 +$count개',
      one: '포함된 하위 레이아웃 +1개',
    );
    return '$_temp0';
  }

  @override
  String get wsLayoutBase64Copied => '레이아웃 base64가 클립보드에 복사되었습니다';

  @override
  String get wsCopyBase64 => 'Base64 복사';

  @override
  String wsImportedName(String name) {
    return '\"$name\" 가져옴';
  }

  @override
  String get wsFailedToImportLayout => '레이아웃 가져오기에 실패했습니다. 코드를 확인하고 다시 시도하세요.';

  @override
  String get wsConfirmImport => '가져오기 확인';

  @override
  String get wsEnterLayoutName => '레이아웃 이름을 입력하세요.';

  @override
  String get wsSaveLayoutAsTitle => '다른 이름으로 레이아웃 저장';

  @override
  String get wsSaveLayoutAsDesc => '원본을 변경하지 않고 이 초안으로 새 저장 레이아웃을 만듭니다.';

  @override
  String get wsSubLayoutHintExample => '예: _가사 서랍';

  @override
  String get wsLayoutHintExample => '예: 데스크 스튜디오';

  @override
  String get wsSubLayoutToggle => '하위 레이아웃 (_)';

  @override
  String get wsSubLayoutToggleSubtitle =>
      '레이아웃 버튼용 보조 레이아웃으로 묶으려면 이름 앞에 \"_\"를 붙이세요';

  @override
  String get wsSaveAsButton => '다른 이름으로 저장';

  @override
  String get finMixForYou => '맞춤 추천';

  @override
  String get finMixFresh => '신곡';

  @override
  String get finMixRewind => '되감기';

  @override
  String get finMixDeepCuts => '숨은 명곡';

  @override
  String get finMixChillFocus => '휴식 / 집중';

  @override
  String get finMixPlaysFavorites => '재생 및 즐겨찾기';

  @override
  String get finMixColdStart => '초기 추천 믹스';

  @override
  String get finMixNewlyAddedPicks => '새로 추가된 선곡';

  @override
  String get finMixMoodGenreBlend => '분위기 및 장르 블렌드';

  @override
  String get finThemeDark => '다크';

  @override
  String get finThemeLight => '라이트';

  @override
  String get finThemeAmoled => 'AMOLED';

  @override
  String get finThemeMidnight => '미드나잇';

  @override
  String get finThemeNordic => '노르딕';

  @override
  String get finThemeEspresso => '에스프레소';

  @override
  String get finThemeSakura => '사쿠라';

  @override
  String get finThemeForest => '포레스트';

  @override
  String get finThemeMaterialYou => 'Material You';

  @override
  String get finThemeMaterialYouAmoled => 'Material You AMOLED';

  @override
  String get finThemeMaterialYouSubtitle =>
      '시스템 Material You / matugen / OS 강조 색상을 자동으로 따릅니다';

  @override
  String get finThemeMaterialYouAmoledSubtitle =>
      '실시간 Material You / matugen / OS 강조 색상이 적용된 리얼 블랙 AMOLED 표면';

  @override
  String get finAccentTeal => '청록';

  @override
  String get finAccentGreen => '초록';

  @override
  String get finAccentBlue => '파랑';

  @override
  String get finAccentPurple => '보라';

  @override
  String get finAccentOrange => '주황';

  @override
  String get finAccentPink => '분홍';

  @override
  String finPlaybackCouldNotPlayNamed(String name, String error) {
    return '\"$name\"을(를) 재생할 수 없습니다: $error';
  }

  @override
  String finPlaybackCouldNotPlayAlbum(String error) {
    return '앨범을 재생할 수 없습니다: $error';
  }

  @override
  String finPlaybackCouldNotPlayPlaylist(String error) {
    return '플레이리스트를 재생할 수 없습니다: $error';
  }

  @override
  String get coreAShortcutSeekBack5s => '-5초 탐색';

  @override
  String get coreAShortcutSeekForward5s => '+5초 탐색';

  @override
  String get coreAShortcutSeekBack10s => '-10초 탐색';

  @override
  String get coreAShortcutSeekForward10s => '+10초 탐색';

  @override
  String get coreAShortcutVolumeUp => '볼륨 +5%';

  @override
  String get coreAShortcutVolumeDown => '볼륨 -5%';

  @override
  String get coreAShortcutToggleQueuePanel => '대기열 패널 전환';

  @override
  String get coreAShortcutToggleExpandedPlayer => '확장 / 전체 화면 플레이어 전환';

  @override
  String get coreAShortcutCommandCenter => '명령 센터 / 검색';

  @override
  String get coreAShortcutStepBackPlayerView => '플레이어 보기 한 단계 뒤로';

  @override
  String get coreAUpdateDownloadAndRestart => '다운로드 및 재시작';

  @override
  String get coreAUpdateDownloadAndInstall => '다운로드 및 설치';

  @override
  String get coreAUpdateDownloadAndOpenDmg => '다운로드 및 DMG 열기';

  @override
  String get coreAUpdateViewRelease => '릴리스 보기';

  @override
  String get coreAUpdateReload => '새로 고침';

  @override
  String get coreATrayNotPlaying => '재생 중 아님';

  @override
  String get coreATrayAddToFavorites => '즐겨찾기에 추가';

  @override
  String get coreATrayRemoveFromFavorites => '즐겨찾기에서 제거';

  @override
  String get coreATrayShowKikite => 'Kikite 표시';

  @override
  String get coreATrayHideKikite => 'Kikite 숨기기';

  @override
  String get coreATrayQuit => '종료';

  @override
  String get coreATrayTooltipDefault => 'Kikite 음악 플레이어';

  @override
  String get coreBSessionLinuxDesktop => 'Linux 데스크톱';

  @override
  String get coreBSessionWeb => '웹';

  @override
  String get coreBSessionErrUnsupportedOrOffline =>
      '서버가 세션을 지원하지 않거나 오프라인 상태입니다.';

  @override
  String get coreBSessionErrCodeRequired => '6자리 세션 코드를 입력하세요.';

  @override
  String get coreBSessionErrDeviceOffline => '기기가 오프라인 상태입니다.';

  @override
  String get coreBSessionErrInvalidServerUrl => '올바른 서버 URL을 입력하세요.';

  @override
  String get coreBSessionErrInvalidGuestToken =>
      '서버에서 유효한 게스트 세션 토큰을 반환하지 않았습니다.';

  @override
  String get coreBSessionErrNotFound => '세션을 찾을 수 없습니다.';

  @override
  String get coreBSessionErrNoControlPermission => '이 세션을 제어할 권한이 없습니다.';

  @override
  String get coreBSessionErrPrivateOrUnavailable => '이 세션은 비공개이거나 참여할 수 없습니다.';

  @override
  String get coreBEqPresetFlat => '플랫';

  @override
  String get coreBEqPresetBassBoost => '저음 강조';

  @override
  String get coreBEqPresetVocal => '보컬';

  @override
  String get coreBEqPresetElectronic => '일렉트로닉';

  @override
  String get coreBEqPresetRock => '록';

  @override
  String get coreBEqPresetAcoustic => '어쿠스틱';

  @override
  String get coreBEqPresetLateNight => '심야';

  @override
  String get coreBSmartRuleAllTracks => '모든 트랙';

  @override
  String get coreBSmartRuleAnd => 'AND';

  @override
  String get coreBSmartRuleOr => 'OR';

  @override
  String get coreBSmartFieldPlays => '재생 횟수';

  @override
  String get coreBSmartFieldNeverPlayed => '재생한 적 없음';

  @override
  String get coreBSmartFieldAddedWithinDays => '최근 추가 기간 (일)';

  @override
  String get coreBSmartFieldPlayedWithinDays => '최근 재생 기간 (일)';

  @override
  String get coreBSmartFieldSampleRate => '샘플레이트';

  @override
  String get coreBSmartFieldBitDepth => '비트 심도';

  @override
  String get coreBSmartFieldHasLyrics => '가사 있음';

  @override
  String get coreBSmartFieldExplicit => '유해 콘텐츠';

  @override
  String get coreBSmartFieldInPlaylist => '플레이리스트에 포함';

  @override
  String get coreBSmartFieldNotInPlaylist => '플레이리스트에 미포함';

  @override
  String get coreBSmartFieldLibrary => '라이브러리';

  @override
  String get coreBSmartOpNotContains => '포함하지 않음';

  @override
  String get coreBMbOAuthReceivedTitle => 'MusicBrainz 로그인 수신됨';

  @override
  String get coreBMbOAuthFailedTitle => 'MusicBrainz 로그인을 완료할 수 없습니다';

  @override
  String get coreBMbOAuthReceivedDetail => '이 브라우저 탭을 닫고 Kikite로 돌아가셔도 됩니다.';

  @override
  String get coreBMbOAuthFailedDetail => 'Kikite로 돌아가 다시 로그인해 주세요.';

  @override
  String get coreBMbOAuthMissingStateOrCode => 'OAuth 상태 값 또는 인증 코드가 누락되었습니다.';

  @override
  String get coreBMbOAuthErrConfigureClientId =>
      '먼저 MetaBrainz OAuth Client ID를 구성하세요.';

  @override
  String get coreBMbOAuthErrNoClientId =>
      '구성된 MetaBrainz OAuth Client ID가 없습니다. metabrainz.org에서 설치형 애플리케이션(Installed application)을 등록하고 Client ID를 입력하세요.';

  @override
  String get coreBMbOAuthErrLoopbackListener =>
      'MusicBrainz 로그인 리디렉션을 수신할 로컬 루프백 리스너를 시작할 수 없습니다.';

  @override
  String get coreBMbOAuthErrOpenBrowser =>
      '브라우저에서 MusicBrainz 로그인 페이지를 열 수 없습니다.';

  @override
  String get coreBMbOAuthErrStateMismatch =>
      'MusicBrainz 로그인 상태 확인에 실패했습니다. 다시 시도해 주세요.';

  @override
  String coreBMbOAuthErrRejected(String reason) {
    return 'MusicBrainz 로그인이 거부되었습니다: $reason';
  }

  @override
  String get coreBMbOAuthErrNoCode => 'MusicBrainz에서 인증 코드를 반환하지 않았습니다.';

  @override
  String get coreBMbOAuthErrTimedOut =>
      '브라우저 승인을 기다리던 중 MusicBrainz 로그인 시간이 초과되었습니다.';

  @override
  String get coreBMbOAuthErrCancelled => 'MusicBrainz 로그인이 취소되었습니다.';

  @override
  String get coreBMbOAuthErrTokenExchangeFailed => '토큰 교환 실패';

  @override
  String get coreBMbOAuthErrUnexpectedTokenResp =>
      'MetaBrainz 토큰 엔드포인트에서 예기치 않은 응답을 받았습니다.';

  @override
  String get coreBMbOAuthErrMissingTokens =>
      'MetaBrainz 토큰 응답에 액세스 토큰 또는 새로고침 토큰이 누락되었습니다.';

  @override
  String get coreBMbOAuthErrMissingAccessToken =>
      'MusicBrainz 액세스 토큰이 누락되었습니다.';

  @override
  String get coreBMbOAuthErrFetchProfileFailed =>
      'MusicBrainz 계정 프로필을 가져오지 못했습니다';

  @override
  String get coreBMbOAuthErrUnexpectedUserinfoResp =>
      'MetaBrainz userinfo 엔드포인트에서 예기치 않은 응답을 받았습니다.';

  @override
  String get coreBMbOAuthErrMissingUsername =>
      'MetaBrainz userinfo 응답에 사용자 이름이 포함되어 있지 않습니다.';

  @override
  String get coreBMbOAuthErrRevokeFailed => 'MusicBrainz 토큰을 폐기할 수 없습니다';

  @override
  String coreBMbOAuthErrHttpStatus(String message, int statusCode) {
    return '$message (HTTP $statusCode)';
  }

  @override
  String get coreCAutoForYou => '맞춤 추천';

  @override
  String get coreCAutoQuickPicks => '빠른 선곡';

  @override
  String get coreCAutoStarredTracks => '즐겨찾는 트랙';

  @override
  String get coreCAutoYourFavoriteSongs => '즐겨찾는 곡';

  @override
  String get coreCAutoShuffleAll => '전체 셔플';

  @override
  String get coreCAutoShuffleDownloads => '다운로드 항목 셔플';

  @override
  String get coreCAutoDownloadedAlbums => '다운로드한 앨범';

  @override
  String get coreCUnknownAlbum => '알 수 없는 앨범';

  @override
  String get coreCCarPlayNoOfflineTracksYet => '아직 오프라인 트랙이 없습니다';

  @override
  String coreCCarPlayDownloadedTracksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '다운로드한 트랙 $count개',
      one: '다운로드한 트랙 1개',
    );
    return '$_temp0';
  }

  @override
  String coreCCarPlayTracksAvailableOffline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '오프라인에서 재생 가능한 트랙 $count개',
      one: '오프라인에서 재생 가능한 트랙 1개',
    );
    return '$_temp0';
  }

  @override
  String get coreCCarPlayDailyOnzokuPicks => '오늘의 Onzoku 추천';

  @override
  String get coreCCarPlayInstantPersonalMix => '즉시 맞춤 믹스';

  @override
  String get coreCCarPlayInstantLibraryRadio => '즉시 라이브러리 라디오';

  @override
  String coreCCarPlayTracksReadyOffline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '오프라인 준비 완료 트랙 $count개',
      one: '오프라인 준비 완료 트랙 1개',
    );
    return '$_temp0';
  }

  @override
  String get coreCCarPlayQuickActions => '빠른 작업';

  @override
  String get coreCCarPlayForYouEmptySubtitle =>
      '서버에 연결하거나 오프라인 감상을 위해 음악을 다운로드하세요.';

  @override
  String get coreCCarPlayNoAlbums => '앨범 없음';

  @override
  String get coreCCarPlayNoAlbumsSubtitle => '앨범이 여기에 표시됩니다.';

  @override
  String get coreCCarPlayNoArtists => '아티스트 없음';

  @override
  String get coreCCarPlayNoArtistsSubtitle => '아티스트가 여기에 표시됩니다.';

  @override
  String get coreCCarPlayNoPlaylists => '플레이리스트 없음';

  @override
  String get coreCCarPlayNoPlaylistsSubtitle => '플레이리스트가 여기에 표시됩니다.';

  @override
  String get coreCCarPlayArtistNoAlbumsSubtitle => '이 아티스트의 앨범을 찾을 수 없습니다.';

  @override
  String get coreCCarPlayNoTracks => '트랙 없음';

  @override
  String get coreCCarPlayNoTracksSubtitle => '재생할 수 있는 트랙이 없습니다.';

  @override
  String get coreCAutoShuffleDownloadsSubtitle => '다운로드한 음악을 무작위 순서로 재생';

  @override
  String get coreCAutoQuickPicksSubtitle => '매일 추천 믹스 및 선곡';

  @override
  String get coreCAutoShuffleAllSubtitle => '라이브러리의 곡을 무작위로 재생';

  @override
  String get coreCAutoAvailableOffline => '오프라인 사용 가능';

  @override
  String get coreCAutoShuffleAlbum => '앨범 셔플';

  @override
  String get coreCAutoShufflePlaylist => '플레이리스트 셔플';

  @override
  String get coreCMobileUnfavorite => '즐겨찾기 해제';

  @override
  String get coreCMobileStartMix => '믹스 시작';

  @override
  String get coreCMobileNotificationChannelName => 'Kikite 재생';

  @override
  String get coreCMobileNotificationChannelDesc => '미디어 재생 컨트롤 및 잠금 화면 컨트롤';

  @override
  String get coreCErrServerUrlEmpty => '서버 URL이 비어 있습니다';

  @override
  String coreCErrInvalidServerUrl(String url) {
    return '잘못된 서버 URL: $url';
  }

  @override
  String get coreCErrShareNotFound => '공유 항목을 찾을 수 없습니다';

  @override
  String get coreCErrRequestTimedOut => '요청 시간이 초과되었습니다';

  @override
  String get coreCErrRequestTimedOutAfter30s => '30초 후 요청 시간이 초과되었습니다';

  @override
  String coreCErrServerUnreachable(String error) {
    return '서버에 연결할 수 없습니다: $error';
  }

  @override
  String coreCErrNetworkError(String error) {
    return '네트워크 오류: $error';
  }

  @override
  String coreCErrHttpFromServer(int statusCode) {
    return '서버에서 HTTP $statusCode 오류 반환';
  }

  @override
  String coreCErrHttpAuthFailed(int statusCode) {
    return 'HTTP $statusCode 인증 실패';
  }

  @override
  String coreCErrInvalidServerResponse(String error) {
    return '잘못된 서버 응답: $error';
  }

  @override
  String get coreCErrMissingSubsonicEnvelope => 'subsonic-response 래퍼가 누락되었습니다';

  @override
  String get coreCErrUnknownOpenSubsonic => '알 수 없는 OpenSubsonic 오류';

  @override
  String get coreCErrAlbumNotFound => '앨범을 찾을 수 없습니다';

  @override
  String get coreCErrArtistNotFound => '아티스트를 찾을 수 없습니다';

  @override
  String get coreCErrPlaylistNotFound => '플레이리스트를 찾을 수 없습니다';

  @override
  String get coreCErrSongNotFound => '곡을 찾을 수 없습니다';

  @override
  String get coreCErrShareCreationEmpty => '공유 생성 시 빈 응답이 반환되었습니다';

  @override
  String get coreCErrUploadTimedOut => '업로드 시간이 초과되었습니다';

  @override
  String coreCErrUploadNetworkError(String error) {
    return '업로드 네트워크 오류: $error';
  }

  @override
  String coreCErrUploadError(String error) {
    return '업로드 오류: $error';
  }

  @override
  String get coreCErrServerNoUpload => '서버가 upload.view를 지원하지 않습니다';

  @override
  String coreCErrUploadAuthFailed(int statusCode) {
    return '업로드 인증 실패 (HTTP $statusCode)';
  }

  @override
  String get coreCErrUploadTooLarge => '업로드 거부됨: 파일이 너무 큽니다 (HTTP 413)';

  @override
  String coreCErrUploadFailedHttpFromServer(int statusCode) {
    return '업로드 실패: 서버에서 HTTP $statusCode 반환';
  }

  @override
  String coreCErrUploadFailedHttp(int statusCode) {
    return '업로드 실패 (HTTP $statusCode)';
  }

  @override
  String coreCErrInvalidUploadResponse(String error) {
    return '잘못된 업로드 응답: $error';
  }

  @override
  String get coreCErrUploadFailed => '업로드 실패';

  @override
  String get coreCErrUploadBatchFinalizeTimedOut => '업로드 일괄 완료 처리 시간이 초과되었습니다';

  @override
  String coreCErrUploadBatchFinalizeNetworkError(String error) {
    return '업로드 일괄 완료 네트워크 오류: $error';
  }

  @override
  String coreCErrUploadBatchFinalizeError(String error) {
    return '업로드 일괄 완료 오류: $error';
  }

  @override
  String coreCErrUploadBatchFinalizeFailedHttp(int statusCode) {
    return '업로드 일괄 완료 실패 (HTTP $statusCode)';
  }

  @override
  String coreCErrInvalidUploadBatchFinalizeResponse(String error) {
    return '잘못된 업로드 일괄 완료 응답: $error';
  }

  @override
  String get coreCErrUploadBatchFinalizeFailed => '업로드 일괄 완료 실패';

  @override
  String get coreCErrNoKeyReturned => '반환된 키가 없습니다';

  @override
  String get coreCLabelLogDownload => '로그 다운로드';

  @override
  String get coreCLabelPlaylistExport => '플레이리스트 내보내기';

  @override
  String coreCErrLabeledTimedOut(String label) {
    return '$label 시간이 초과되었습니다';
  }

  @override
  String coreCErrLabeledNetworkError(String label, String error) {
    return '$label 네트워크 오류: $error';
  }

  @override
  String coreCErrLabeledError(String label, String error) {
    return '$label 오류: $error';
  }

  @override
  String coreCErrLabeledFailedHttp(String label, int statusCode) {
    return '$label 실패 (HTTP $statusCode)';
  }

  @override
  String coreCErrLabeledAuthFailed(String label, int statusCode) {
    return '$label 인증 실패 (HTTP $statusCode)';
  }

  @override
  String coreCErrLocalEndpointUnsupported(String endpoint) {
    return '로컬 폴더 모드에서는 \"$endpoint\" 엔드포인트를 지원하지 않습니다';
  }

  @override
  String get coreCLocalUntitledPlaylist => '제목 없는 플레이리스트';

  @override
  String coreCErrLocalReadPlaylistFile(String path, String error) {
    return '플레이리스트 파일 \"$path\"을(를) 읽을 수 없습니다: $error';
  }

  @override
  String get explicitBadgeLabel => '성인용(Explicit)';

  @override
  String get tagEditorExplicitStatus => '성인용 콘텐츠';

  @override
  String get tagEditorExplicitUnset => '설정 안 함';

  @override
  String get tagEditorExplicitExplicit => '성인용';

  @override
  String get tagEditorExplicitClean => '클린';

  @override
  String get setATagExplicitHeading => '성인용 곡 자동 태거';

  @override
  String get setATagExplicitDescription =>
      'Deezer 및 iTunes를 통해 성인용/클린 트랙을 자동으로 감지해 Onzoku 데이터베이스를 업데이트하고, 선택적으로 오디오 파일에 EXPLICIT 및 ITUNESADVISORY 태그를 기록합니다.';

  @override
  String get setATagExplicitStarted => '성인용 곡 태거를 시작했습니다.';

  @override
  String get setATagExplicitCancelled => '성인용 곡 태거가 취소되었습니다.';

  @override
  String setATagExplicitStatExplicit(int count) {
    return '성인용 $count곡';
  }

  @override
  String setATagExplicitStatClean(int count) {
    return '클린 $count곡';
  }

  @override
  String setATagExplicitStatUntagged(int count) {
    return '미태그 $count곡';
  }

  @override
  String setATagExplicitProgressRunning(int processed, int total) {
    return '$processed / $total곡 스캔 중…';
  }

  @override
  String setATagExplicitProgressDone(int processed, int total) {
    return '$processed / $total곡 처리 완료';
  }

  @override
  String setATagExplicitRunSummary(int explicit, int clean, int notFound) {
    return '성인용 $explicit · 클린 $clean · 미일치 $notFound';
  }

  @override
  String get setATagExplicitWriteTagsTitle => '오디오 파일에 태그 기록';

  @override
  String get setATagExplicitWriteTagsSubtitle =>
      '디스크의 오디오 파일에 EXPLICIT 및 ITUNESADVISORY 태그를 포함합니다';

  @override
  String get setATagExplicitForceTitle => '이미 태그된 트랙 다시 검사';

  @override
  String get setATagExplicitForceSubtitle => '이미 성인용 또는 클린 태그가 있는 트랙을 다시 확인합니다';

  @override
  String get setATagExplicitRunButton => '성인용 태거 실행';

  @override
  String get setATagExplicitStopButton => '중지';
}
