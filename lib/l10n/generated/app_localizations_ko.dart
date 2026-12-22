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
      'mpv audio-exclusive를 통해 하드웨어 독점 액세스를 요청합니다';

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
}
