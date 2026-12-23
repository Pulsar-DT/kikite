import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('ja'),
    Locale('ko'),
    Locale('pt'),
    Locale('ru'),
    Locale('zh'),
    Locale('zh', 'TW'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Kikite'**
  String get appTitle;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get commonConfirm;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get commonCreate;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// No description provided for @commonRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// No description provided for @commonReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get commonReset;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get commonRefresh;

  /// No description provided for @commonPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get commonPlay;

  /// No description provided for @commonPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get commonPause;

  /// No description provided for @commonShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get commonShuffle;

  /// No description provided for @commonQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get commonQueue;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get commonPrevious;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @commonClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// No description provided for @commonCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get commonCopy;

  /// No description provided for @commonCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get commonCopied;

  /// No description provided for @commonShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get commonShare;

  /// No description provided for @commonDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get commonDownload;

  /// No description provided for @commonDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get commonDownloaded;

  /// No description provided for @commonDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get commonDownloading;

  /// No description provided for @commonApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get commonApply;

  /// No description provided for @commonAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get commonAuto;

  /// No description provided for @commonNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get commonNone;

  /// No description provided for @commonAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get commonAll;

  /// No description provided for @commonUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get commonUnknown;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @commonError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get commonError;

  /// No description provided for @commonOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get commonOffline;

  /// No description provided for @commonOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get commonOnline;

  /// No description provided for @commonSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get commonSeeAll;

  /// No description provided for @commonPlayAll.
  ///
  /// In en, this message translates to:
  /// **'Play all'**
  String get commonPlayAll;

  /// No description provided for @commonShuffleAll.
  ///
  /// In en, this message translates to:
  /// **'Shuffle all'**
  String get commonShuffleAll;

  /// No description provided for @commonSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get commonSignOut;

  /// No description provided for @commonConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get commonConnect;

  /// No description provided for @commonDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get commonDisconnect;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// No description provided for @navLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// No description provided for @navDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get navDownloads;

  /// No description provided for @navStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get navStats;

  /// No description provided for @navListeningStats.
  ///
  /// In en, this message translates to:
  /// **'Listening Stats'**
  String get navListeningStats;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navOnzoku.
  ///
  /// In en, this message translates to:
  /// **'Onzoku'**
  String get navOnzoku;

  /// No description provided for @navLocalLibrary.
  ///
  /// In en, this message translates to:
  /// **'Local Library'**
  String get navLocalLibrary;

  /// No description provided for @navPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get navPlaylists;

  /// No description provided for @navAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get navAlbums;

  /// No description provided for @navArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get navArtists;

  /// No description provided for @navGenres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get navGenres;

  /// No description provided for @navFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get navFavorites;

  /// No description provided for @navSongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get navSongs;

  /// No description provided for @navRadio.
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get navRadio;

  /// No description provided for @navQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get navQueue;

  /// No description provided for @navLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get navLyrics;

  /// No description provided for @navNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now Playing'**
  String get navNowPlaying;

  /// No description provided for @navBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get navBack;

  /// No description provided for @navForward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get navForward;

  /// No description provided for @navCollapseSidebar.
  ///
  /// In en, this message translates to:
  /// **'Collapse sidebar'**
  String get navCollapseSidebar;

  /// No description provided for @navExpandSidebar.
  ///
  /// In en, this message translates to:
  /// **'Expand sidebar'**
  String get navExpandSidebar;

  /// No description provided for @navToggleRightPanel.
  ///
  /// In en, this message translates to:
  /// **'Toggle queue & lyrics panel'**
  String get navToggleRightPanel;

  /// No description provided for @navSearchPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search songs, albums, artists…'**
  String get navSearchPlaceholder;

  /// No description provided for @navListenAlong.
  ///
  /// In en, this message translates to:
  /// **'Listen Along'**
  String get navListenAlong;

  /// No description provided for @navWorkspaces.
  ///
  /// In en, this message translates to:
  /// **'Workspaces'**
  String get navWorkspaces;

  /// No description provided for @navLocalFoldersMode.
  ///
  /// In en, this message translates to:
  /// **'Local Folders'**
  String get navLocalFoldersMode;

  /// No description provided for @homeGoodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get homeGoodMorning;

  /// No description provided for @homeGoodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get homeGoodAfternoon;

  /// No description provided for @homeGoodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get homeGoodEvening;

  /// No description provided for @homeQuickPicks.
  ///
  /// In en, this message translates to:
  /// **'Quick picks'**
  String get homeQuickPicks;

  /// No description provided for @homeRecentlyPlayed.
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get homeRecentlyPlayed;

  /// No description provided for @homeRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get homeRecentlyAdded;

  /// No description provided for @homeMostPlayed.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get homeMostPlayed;

  /// No description provided for @homeFavoriteTracks.
  ///
  /// In en, this message translates to:
  /// **'Favorite tracks'**
  String get homeFavoriteTracks;

  /// No description provided for @homeRandomAlbums.
  ///
  /// In en, this message translates to:
  /// **'Discover albums'**
  String get homeRandomAlbums;

  /// No description provided for @homePinnedPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get homePinnedPlaylists;

  /// No description provided for @homeEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your library is ready'**
  String get homeEmptyTitle;

  /// No description provided for @homeEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start listening to build your personalized home feed.'**
  String get homeEmptySubtitle;

  /// No description provided for @homeLocalEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No local music found yet'**
  String get homeLocalEmptyTitle;

  /// No description provided for @homeLocalEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add a music folder in Settings to browse and play tracks offline.'**
  String get homeLocalEmptySubtitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search songs, albums, artists, playlists…'**
  String get searchHint;

  /// No description provided for @searchTracks.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get searchTracks;

  /// No description provided for @searchAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get searchAlbums;

  /// No description provided for @searchArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get searchArtists;

  /// No description provided for @searchPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get searchPlaylists;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching results'**
  String get searchNoResults;

  /// No description provided for @searchNoResultsFor.
  ///
  /// In en, this message translates to:
  /// **'No results for \"{query}\"'**
  String searchNoResultsFor(String query);

  /// No description provided for @searchRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecent;

  /// No description provided for @searchClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get searchClearHistory;

  /// No description provided for @searchFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchFilterAll;

  /// No description provided for @searchFilterDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get searchFilterDownloaded;

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryTitle;

  /// No description provided for @librarySongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get librarySongs;

  /// No description provided for @libraryAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get libraryAlbums;

  /// No description provided for @libraryArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get libraryArtists;

  /// No description provided for @libraryPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get libraryPlaylists;

  /// No description provided for @libraryGenres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get libraryGenres;

  /// No description provided for @libraryFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get libraryFolders;

  /// No description provided for @libraryStarred.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get libraryStarred;

  /// No description provided for @librarySortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get librarySortBy;

  /// No description provided for @librarySortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get librarySortTitle;

  /// No description provided for @librarySortArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get librarySortArtist;

  /// No description provided for @librarySortAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get librarySortAlbum;

  /// No description provided for @librarySortYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get librarySortYear;

  /// No description provided for @librarySortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get librarySortRecent;

  /// No description provided for @librarySortMostPlayed.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get librarySortMostPlayed;

  /// No description provided for @libraryViewGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get libraryViewGrid;

  /// No description provided for @libraryViewTable.
  ///
  /// In en, this message translates to:
  /// **'Table view'**
  String get libraryViewTable;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get libraryEmpty;

  /// No description provided for @trackCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 tracks} =1{1 track} other{{count} tracks}}'**
  String trackCountLabel(int count);

  /// No description provided for @albumCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 albums} =1{1 album} other{{count} albums}}'**
  String albumCountLabel(int count);

  /// No description provided for @folderCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 folders} =1{1 folder} other{{count} folders}}'**
  String folderCountLabel(int count);

  /// No description provided for @actionPlayNext.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get actionPlayNext;

  /// No description provided for @actionAddToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add to queue'**
  String get actionAddToQueue;

  /// No description provided for @actionAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get actionAddToPlaylist;

  /// No description provided for @actionRemoveFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get actionRemoveFromPlaylist;

  /// No description provided for @actionGoToAlbum.
  ///
  /// In en, this message translates to:
  /// **'Go to album'**
  String get actionGoToAlbum;

  /// No description provided for @actionGoToArtist.
  ///
  /// In en, this message translates to:
  /// **'Go to artist'**
  String get actionGoToArtist;

  /// No description provided for @actionStartRadio.
  ///
  /// In en, this message translates to:
  /// **'Start radio'**
  String get actionStartRadio;

  /// No description provided for @actionInstantMix.
  ///
  /// In en, this message translates to:
  /// **'Instant mix'**
  String get actionInstantMix;

  /// No description provided for @actionSongInfo.
  ///
  /// In en, this message translates to:
  /// **'Track info'**
  String get actionSongInfo;

  /// No description provided for @actionEditTags.
  ///
  /// In en, this message translates to:
  /// **'Edit tags'**
  String get actionEditTags;

  /// No description provided for @actionStarTrack.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get actionStarTrack;

  /// No description provided for @actionUnstarTrack.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get actionUnstarTrack;

  /// No description provided for @actionCreatePlaylist.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get actionCreatePlaylist;

  /// No description provided for @actionRenamePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Rename playlist'**
  String get actionRenamePlaylist;

  /// No description provided for @actionDeletePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get actionDeletePlaylist;

  /// No description provided for @playlistNameHint.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get playlistNameHint;

  /// No description provided for @downloadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloadsTitle;

  /// No description provided for @downloadsActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get downloadsActive;

  /// No description provided for @downloadsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get downloadsCompleted;

  /// No description provided for @downloadsQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get downloadsQueued;

  /// No description provided for @downloadsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get downloadsFailed;

  /// No description provided for @downloadsClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get downloadsClearAll;

  /// No description provided for @downloadsPauseAll.
  ///
  /// In en, this message translates to:
  /// **'Pause all'**
  String get downloadsPauseAll;

  /// No description provided for @downloadsResumeAll.
  ///
  /// In en, this message translates to:
  /// **'Resume all'**
  String get downloadsResumeAll;

  /// No description provided for @downloadsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No downloaded tracks'**
  String get downloadsEmptyTitle;

  /// No description provided for @downloadsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Download albums, playlists, or songs for offline listening.'**
  String get downloadsEmptySubtitle;

  /// No description provided for @downloadsOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Offline mode'**
  String get downloadsOfflineMode;

  /// No description provided for @downloadsOfflineModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only show and play tracks cached on this device'**
  String get downloadsOfflineModeSubtitle;

  /// No description provided for @downloadsWifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi only downloads'**
  String get downloadsWifiOnly;

  /// No description provided for @downloadsAutoSync.
  ///
  /// In en, this message translates to:
  /// **'Auto-sync downloads'**
  String get downloadsAutoSync;

  /// No description provided for @playerNothingPlaying.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing'**
  String get playerNothingPlaying;

  /// No description provided for @playerUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get playerUpNext;

  /// No description provided for @playerQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your queue is empty'**
  String get playerQueueEmpty;

  /// No description provided for @playerClearQueue.
  ///
  /// In en, this message translates to:
  /// **'Clear queue'**
  String get playerClearQueue;

  /// No description provided for @playerSaveAsPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save as playlist'**
  String get playerSaveAsPlaylist;

  /// No description provided for @playerRepeatOff.
  ///
  /// In en, this message translates to:
  /// **'Repeat off'**
  String get playerRepeatOff;

  /// No description provided for @playerRepeatAll.
  ///
  /// In en, this message translates to:
  /// **'Repeat all'**
  String get playerRepeatAll;

  /// No description provided for @playerRepeatOne.
  ///
  /// In en, this message translates to:
  /// **'Repeat one'**
  String get playerRepeatOne;

  /// No description provided for @playerShuffleOn.
  ///
  /// In en, this message translates to:
  /// **'Shuffle on'**
  String get playerShuffleOn;

  /// No description provided for @playerShuffleOff.
  ///
  /// In en, this message translates to:
  /// **'Shuffle off'**
  String get playerShuffleOff;

  /// No description provided for @playerLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get playerLyrics;

  /// No description provided for @playerNoLyrics.
  ///
  /// In en, this message translates to:
  /// **'No lyrics available'**
  String get playerNoLyrics;

  /// No description provided for @playerSyncedLyrics.
  ///
  /// In en, this message translates to:
  /// **'Synced lyrics'**
  String get playerSyncedLyrics;

  /// No description provided for @playerPlainLyrics.
  ///
  /// In en, this message translates to:
  /// **'Plain lyrics'**
  String get playerPlainLyrics;

  /// No description provided for @playerSearchLyrics.
  ///
  /// In en, this message translates to:
  /// **'Search lyrics'**
  String get playerSearchLyrics;

  /// No description provided for @playerAudioSpecs.
  ///
  /// In en, this message translates to:
  /// **'Audio specs'**
  String get playerAudioSpecs;

  /// No description provided for @playerSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get playerSleepTimer;

  /// No description provided for @playerEqualizer.
  ///
  /// In en, this message translates to:
  /// **'Equalizer'**
  String get playerEqualizer;

  /// No description provided for @playerVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get playerVolume;

  /// No description provided for @playerMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get playerMute;

  /// No description provided for @playerUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get playerUnmute;

  /// No description provided for @playerExpand.
  ///
  /// In en, this message translates to:
  /// **'Expand player'**
  String get playerExpand;

  /// No description provided for @playerCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse player'**
  String get playerCollapse;

  /// No description provided for @playerCast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get playerCast;

  /// No description provided for @playerLayouts.
  ///
  /// In en, this message translates to:
  /// **'Player layouts'**
  String get playerLayouts;

  /// No description provided for @playerVisualizer.
  ///
  /// In en, this message translates to:
  /// **'Audio visualizer'**
  String get playerVisualizer;

  /// No description provided for @onboardingWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Kikite'**
  String get onboardingWelcome;

  /// No description provided for @onboardingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect your Onzoku or OpenSubsonic music server, or listen directly from local folders.'**
  String get onboardingSubtitle;

  /// No description provided for @onboardingConnectServer.
  ///
  /// In en, this message translates to:
  /// **'Connect to a server'**
  String get onboardingConnectServer;

  /// No description provided for @onboardingLocalFolders.
  ///
  /// In en, this message translates to:
  /// **'Listen from local folders'**
  String get onboardingLocalFolders;

  /// No description provided for @onboardingLocalFoldersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No server needed — scan local audio files directly on this device'**
  String get onboardingLocalFoldersSubtitle;

  /// No description provided for @onboardingServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get onboardingServerUrl;

  /// No description provided for @onboardingUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get onboardingUsername;

  /// No description provided for @onboardingPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get onboardingPassword;

  /// No description provided for @onboardingSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get onboardingSignIn;

  /// No description provided for @onboardingTestConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get onboardingTestConnection;

  /// No description provided for @onboardingAddFolder.
  ///
  /// In en, this message translates to:
  /// **'Add music folder'**
  String get onboardingAddFolder;

  /// No description provided for @onboardingRescanFolders.
  ///
  /// In en, this message translates to:
  /// **'Rescan folders'**
  String get onboardingRescanFolders;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsCategoryServer.
  ///
  /// In en, this message translates to:
  /// **'Server & Account'**
  String get settingsCategoryServer;

  /// No description provided for @settingsCategoryLocalLibrary.
  ///
  /// In en, this message translates to:
  /// **'Local Library'**
  String get settingsCategoryLocalLibrary;

  /// No description provided for @settingsCategoryAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsCategoryAppearance;

  /// No description provided for @settingsCategoryPlayerLayouts.
  ///
  /// In en, this message translates to:
  /// **'Player & Layouts'**
  String get settingsCategoryPlayerLayouts;

  /// No description provided for @settingsCategoryPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback & Audio'**
  String get settingsCategoryPlayback;

  /// No description provided for @settingsCategoryDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads & Cache'**
  String get settingsCategoryDownloads;

  /// No description provided for @settingsCategoryDiscord.
  ///
  /// In en, this message translates to:
  /// **'Discord Rich Presence'**
  String get settingsCategoryDiscord;

  /// No description provided for @settingsCategoryAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get settingsCategoryAdvanced;

  /// No description provided for @settingsCategoryAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsCategoryAbout;

  /// No description provided for @settingsNoServerConnected.
  ///
  /// In en, this message translates to:
  /// **'No server connected'**
  String get settingsNoServerConnected;

  /// No description provided for @settingsLocalFoldersBadge.
  ///
  /// In en, this message translates to:
  /// **'Local folders'**
  String get settingsLocalFoldersBadge;

  /// No description provided for @settingsNoFoldersAdded.
  ///
  /// In en, this message translates to:
  /// **'No folders added'**
  String get settingsNoFoldersAdded;

  /// No description provided for @settingsConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get settingsConnected;

  /// No description provided for @settingsRichPresence.
  ///
  /// In en, this message translates to:
  /// **'Rich Presence'**
  String get settingsRichPresence;

  /// No description provided for @settingsAdvancedDesktopSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Extensions, shortcuts & logs'**
  String get settingsAdvancedDesktopSubtitle;

  /// No description provided for @settingsAdvancedMobileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Extensions, logs & diagnostics'**
  String get settingsAdvancedMobileSubtitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Kikite\'s display language or follow your OS locale'**
  String get settingsLanguageSubtitle;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// No description provided for @settingsFollowSystemTheme.
  ///
  /// In en, this message translates to:
  /// **'Follow system light/dark'**
  String get settingsFollowSystemTheme;

  /// No description provided for @settingsFollowSystemThemeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically switch between your chosen Light and Dark themes when OS appearance changes'**
  String get settingsFollowSystemThemeSubtitle;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsThemeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the base surface palette across Kikite'**
  String get settingsThemeSubtitle;

  /// No description provided for @settingsLightModeTheme.
  ///
  /// In en, this message translates to:
  /// **'Light mode theme'**
  String get settingsLightModeTheme;

  /// No description provided for @settingsLightModeThemeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used when your system is in Light mode'**
  String get settingsLightModeThemeSubtitle;

  /// No description provided for @settingsDarkModeTheme.
  ///
  /// In en, this message translates to:
  /// **'Dark mode theme'**
  String get settingsDarkModeTheme;

  /// No description provided for @settingsDarkModeThemeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used when your system is in Dark mode'**
  String get settingsDarkModeThemeSubtitle;

  /// No description provided for @settingsAccentColor.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get settingsAccentColor;

  /// No description provided for @settingsAccentColorFallbackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fallback seed color when the OS does not expose a dynamic accent'**
  String get settingsAccentColorFallbackSubtitle;

  /// No description provided for @settingsAccentColorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Highlight color for active controls, indicators, and focus states'**
  String get settingsAccentColorSubtitle;

  /// No description provided for @settingsBackgroundAmbience.
  ///
  /// In en, this message translates to:
  /// **'Background ambience'**
  String get settingsBackgroundAmbience;

  /// No description provided for @settingsBackgroundAmbienceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Artwork-derived backdrop style behind detail and player views'**
  String get settingsBackgroundAmbienceSubtitle;

  /// No description provided for @settingsTvMode.
  ///
  /// In en, this message translates to:
  /// **'TV / 10-Foot Mode'**
  String get settingsTvMode;

  /// No description provided for @settingsTvModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Leanback D-pad interface for televisions and big screens'**
  String get settingsTvModeSubtitle;

  /// No description provided for @settingsCustomTitleBar.
  ///
  /// In en, this message translates to:
  /// **'Custom window titlebar (frameless)'**
  String get settingsCustomTitleBar;

  /// No description provided for @settingsCustomTitleBarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide the OS window frame and use the top bar to drag, minimize, maximize, and close the window.'**
  String get settingsCustomTitleBarSubtitle;

  /// No description provided for @settingsCustomTitleBarRestart.
  ///
  /// In en, this message translates to:
  /// **'Restart Kikite to apply the new window titlebar style.'**
  String get settingsCustomTitleBarRestart;

  /// No description provided for @settingsTransparentWindow.
  ///
  /// In en, this message translates to:
  /// **'Transparent window'**
  String get settingsTransparentWindow;

  /// No description provided for @settingsTransparentWindowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Make window surfaces translucent on desktop (works with any theme and compositor blur)'**
  String get settingsTransparentWindowSubtitle;

  /// No description provided for @settingsWindowOpacity.
  ///
  /// In en, this message translates to:
  /// **'Window opacity'**
  String get settingsWindowOpacity;

  /// No description provided for @settingsWindowOpacitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Surface opacity when window transparency is enabled ({percent}%)'**
  String settingsWindowOpacitySubtitle(int percent);

  /// No description provided for @settingsMinimizeToTray.
  ///
  /// In en, this message translates to:
  /// **'Minimize to system tray'**
  String get settingsMinimizeToTray;

  /// No description provided for @settingsMinimizeToTraySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep Kikite running in the system tray when closing the window'**
  String get settingsMinimizeToTraySubtitle;

  /// No description provided for @settingsTopSearchBar.
  ///
  /// In en, this message translates to:
  /// **'Desktop top bar search'**
  String get settingsTopSearchBar;

  /// No description provided for @settingsTopSearchBarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show the floating search bar at the top of the desktop shell'**
  String get settingsTopSearchBarSubtitle;

  /// No description provided for @settingsDynamicAppIcon.
  ///
  /// In en, this message translates to:
  /// **'Dynamic app icon'**
  String get settingsDynamicAppIcon;

  /// No description provided for @settingsDynamicAppIconSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Match launcher icon to accent color (brief launcher refresh on change)'**
  String get settingsDynamicAppIconSubtitle;

  /// No description provided for @tvNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'Now Playing'**
  String get tvNowPlaying;

  /// No description provided for @tvLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tvLibrary;

  /// No description provided for @tvSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get tvSearch;

  /// No description provided for @tvSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tvSettings;

  /// No description provided for @tvExitTvMode.
  ///
  /// In en, this message translates to:
  /// **'Exit TV Mode'**
  String get tvExitTvMode;

  /// No description provided for @tvPressOkToPlay.
  ///
  /// In en, this message translates to:
  /// **'Press OK to play'**
  String get tvPressOkToPlay;

  /// No description provided for @settingsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search settings…'**
  String get settingsSearchHint;

  /// No description provided for @settingsCategoryServerDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage connected servers, account, library scans, and shares.'**
  String get settingsCategoryServerDesc;

  /// No description provided for @settingsCategoryLocalLibraryDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage local music folders, scanning, and M3U playlists on this device.'**
  String get settingsCategoryLocalLibraryDesc;

  /// No description provided for @settingsCategoryAppearanceDesc.
  ///
  /// In en, this message translates to:
  /// **'Theme, accent palette, ambience, and window chrome.'**
  String get settingsCategoryAppearanceDesc;

  /// No description provided for @settingsCategoryPlayerLayoutsDesc.
  ///
  /// In en, this message translates to:
  /// **'Presets, sub-layouts, aspect ratios, colors, sharing, and player display options.'**
  String get settingsCategoryPlayerLayoutsDesc;

  /// No description provided for @settingsCategoryPlaybackDesc.
  ///
  /// In en, this message translates to:
  /// **'Streaming quality, ReplayGain, crossfade, equalizer, output device, and sleep timer.'**
  String get settingsCategoryPlaybackDesc;

  /// No description provided for @settingsCategoryDownloadsDesc.
  ///
  /// In en, this message translates to:
  /// **'Download location, storage cap, Wi-Fi rules, and offline track management.'**
  String get settingsCategoryDownloadsDesc;

  /// No description provided for @settingsCategoryDiscordDesc.
  ///
  /// In en, this message translates to:
  /// **'Desktop local IPC Rich Presence.'**
  String get settingsCategoryDiscordDesc;

  /// No description provided for @settingsCategoryAdvancedDesc.
  ///
  /// In en, this message translates to:
  /// **'OpenSubsonic protocol extensions, keyboard shortcuts, diagnostic logs, and lyrics conformance.'**
  String get settingsCategoryAdvancedDesc;

  /// No description provided for @settingsCategoryAboutDesc.
  ///
  /// In en, this message translates to:
  /// **'App version, automatic updates, and project links.'**
  String get settingsCategoryAboutDesc;

  /// No description provided for @settingsManageLocalFolders.
  ///
  /// In en, this message translates to:
  /// **'Manage local music folders'**
  String get settingsManageLocalFolders;

  /// No description provided for @settingsManageLocalFoldersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add, enable, rescan, or remove folders on this device'**
  String get settingsManageLocalFoldersSubtitle;

  /// No description provided for @settingsConnectRemoteServer.
  ///
  /// In en, this message translates to:
  /// **'Connect a remote server'**
  String get settingsConnectRemoteServer;

  /// No description provided for @settingsConnectRemoteServerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Switch servers or add Onzoku / OpenSubsonic server'**
  String get settingsConnectRemoteServerSubtitle;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage username, email, and password'**
  String get settingsAccountSubtitle;

  /// No description provided for @settingsLibraryScanStatus.
  ///
  /// In en, this message translates to:
  /// **'Library scan status'**
  String get settingsLibraryScanStatus;

  /// No description provided for @settingsLibraryScanStatusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Check indexed tracks and trigger library scans'**
  String get settingsLibraryScanStatusSubtitle;

  /// No description provided for @settingsUploadMusic.
  ///
  /// In en, this message translates to:
  /// **'Upload music'**
  String get settingsUploadMusic;

  /// No description provided for @settingsUploadMusicSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send audio files or archives to the server'**
  String get settingsUploadMusicSubtitle;

  /// No description provided for @settingsManageShares.
  ///
  /// In en, this message translates to:
  /// **'Manage shares'**
  String get settingsManageShares;

  /// No description provided for @settingsManageSharesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View, copy, or revoke shared media links'**
  String get settingsManageSharesSubtitle;

  /// No description provided for @settingsApiKeys.
  ///
  /// In en, this message translates to:
  /// **'API keys'**
  String get settingsApiKeys;

  /// No description provided for @settingsApiKeysSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Generate and revoke personal API keys for your account'**
  String get settingsApiKeysSubtitle;

  /// No description provided for @settingsPairTvDevice.
  ///
  /// In en, this message translates to:
  /// **'Pair a TV / Device'**
  String get settingsPairTvDevice;

  /// No description provided for @settingsPairTvDeviceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Approve a 6-character pairing code shown on another screen'**
  String get settingsPairTvDeviceSubtitle;

  /// No description provided for @settingsOpenInKikiteApp.
  ///
  /// In en, this message translates to:
  /// **'Open in Kikite App'**
  String get settingsOpenInKikiteApp;

  /// No description provided for @settingsOpenInKikiteAppSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to this server in the native app'**
  String get settingsOpenInKikiteAppSubtitle;

  /// No description provided for @settingsServerAdmin.
  ///
  /// In en, this message translates to:
  /// **'Server admin'**
  String get settingsServerAdmin;

  /// No description provided for @settingsServerAdminSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Overview, scan, users, keys, sonic, transcode & logs'**
  String get settingsServerAdminSubtitle;

  /// No description provided for @settingsSignOutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove server and clear active session'**
  String get settingsSignOutSubtitle;

  /// No description provided for @settingsOnzokuManager.
  ///
  /// In en, this message translates to:
  /// **'Onzoku Manager'**
  String get settingsOnzokuManager;

  /// No description provided for @settingsOnzokuManagerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Switch to dedicated Onzoku tagging, uploads, sonic & server tools'**
  String get settingsOnzokuManagerSubtitle;

  /// No description provided for @settingsConnectedServer.
  ///
  /// In en, this message translates to:
  /// **'Connected server'**
  String get settingsConnectedServer;

  /// No description provided for @settingsLocalFoldersActiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local folders active — switch or connect a remote server'**
  String get settingsLocalFoldersActiveSubtitle;

  /// No description provided for @settingsSwitchServersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Switch, add, or edit server connections'**
  String get settingsSwitchServersSubtitle;

  /// No description provided for @settingsMusicFolders.
  ///
  /// In en, this message translates to:
  /// **'Music folders'**
  String get settingsMusicFolders;

  /// No description provided for @settingsRescanFolder.
  ///
  /// In en, this message translates to:
  /// **'Rescan folder'**
  String get settingsRescanFolder;

  /// No description provided for @settingsRemoveFolder.
  ///
  /// In en, this message translates to:
  /// **'Remove folder'**
  String get settingsRemoveFolder;

  /// No description provided for @settingsLocalFoldersManageTitle.
  ///
  /// In en, this message translates to:
  /// **'Local music folders'**
  String get settingsLocalFoldersManageTitle;

  /// No description provided for @settingsLocalFoldersManageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage on-device folders for offline local playback'**
  String get settingsLocalFoldersManageSubtitle;

  /// No description provided for @settingsAddFolderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick or drop a folder on this device to index audio files'**
  String get settingsAddFolderSubtitle;

  /// No description provided for @settingsRescanLocalLibrary.
  ///
  /// In en, this message translates to:
  /// **'Rescan local library'**
  String get settingsRescanLocalLibrary;

  /// No description provided for @settingsRescanLocalLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scan configured local folders for new or updated tracks'**
  String get settingsRescanLocalLibrarySubtitle;

  /// No description provided for @settingsImportM3u.
  ///
  /// In en, this message translates to:
  /// **'Import M3U playlist'**
  String get settingsImportM3u;

  /// No description provided for @settingsImportM3uSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import an .m3u or .m3u8 playlist into Local Music'**
  String get settingsImportM3uSubtitle;

  /// No description provided for @settingsLayoutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Layouts'**
  String get settingsLayoutsTitle;

  /// No description provided for @settingsSubLayoutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sub-layouts (_)'**
  String get settingsSubLayoutsTitle;

  /// No description provided for @settingsSubLayoutsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Triggered by Layout Buttons inside other layouts'**
  String get settingsSubLayoutsSubtitle;

  /// No description provided for @settingsPlayerDisplayOptions.
  ///
  /// In en, this message translates to:
  /// **'Player Display Options'**
  String get settingsPlayerDisplayOptions;

  /// No description provided for @settingsDefaultSidePanelTab.
  ///
  /// In en, this message translates to:
  /// **'Default side panel tab'**
  String get settingsDefaultSidePanelTab;

  /// No description provided for @settingsDefaultSidePanelTabSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Initial tab shown when opening the expanded player side panel'**
  String get settingsDefaultSidePanelTabSubtitle;

  /// No description provided for @settingsShowInlineAudioSpecs.
  ///
  /// In en, this message translates to:
  /// **'Show inline audio specs'**
  String get settingsShowInlineAudioSpecs;

  /// No description provided for @settingsShowInlineAudioSpecsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display codec, sample rate, bit depth, and bitrate pills on the player'**
  String get settingsShowInlineAudioSpecsSubtitle;

  /// No description provided for @settingsShowPersistentBottomBar.
  ///
  /// In en, this message translates to:
  /// **'Show persistent bottom bar'**
  String get settingsShowPersistentBottomBar;

  /// No description provided for @settingsShowPersistentBottomBarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep the docked transport and scrubber bar visible at the bottom'**
  String get settingsShowPersistentBottomBarSubtitle;

  /// No description provided for @settingsShowSidePanel.
  ///
  /// In en, this message translates to:
  /// **'Show side panel (Queue / Lyrics)'**
  String get settingsShowSidePanel;

  /// No description provided for @settingsShowSidePanelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open the side panel alongside artwork on wide screens'**
  String get settingsShowSidePanelSubtitle;

  /// No description provided for @settingsShowAmbientVisualizer.
  ///
  /// In en, this message translates to:
  /// **'Show ambient visualizer'**
  String get settingsShowAmbientVisualizer;

  /// No description provided for @settingsShowAmbientVisualizerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Render subtle audio-reactive ambience behind the expanded player'**
  String get settingsShowAmbientVisualizerSubtitle;

  /// No description provided for @settingsPreviewLayout.
  ///
  /// In en, this message translates to:
  /// **'Preview layout'**
  String get settingsPreviewLayout;

  /// No description provided for @settingsEditLayout.
  ///
  /// In en, this message translates to:
  /// **'Edit layout'**
  String get settingsEditLayout;

  /// No description provided for @settingsLayoutOptions.
  ///
  /// In en, this message translates to:
  /// **'Layout options'**
  String get settingsLayoutOptions;

  /// No description provided for @settingsLayoutName.
  ///
  /// In en, this message translates to:
  /// **'Layout name'**
  String get settingsLayoutName;

  /// No description provided for @settingsPreviousPreset.
  ///
  /// In en, this message translates to:
  /// **'Previous preset'**
  String get settingsPreviousPreset;

  /// No description provided for @settingsNextPreset.
  ///
  /// In en, this message translates to:
  /// **'Next preset'**
  String get settingsNextPreset;

  /// No description provided for @settingsClosePreview.
  ///
  /// In en, this message translates to:
  /// **'Close preview'**
  String get settingsClosePreview;

  /// No description provided for @settingsReplayGain.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain'**
  String get settingsReplayGain;

  /// No description provided for @settingsReplayGainSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Normalize playback loudness using track or album gain tags'**
  String get settingsReplayGainSubtitle;

  /// No description provided for @settingsGaplessPlayback.
  ///
  /// In en, this message translates to:
  /// **'Gapless playback'**
  String get settingsGaplessPlayback;

  /// No description provided for @settingsGaplessPlaybackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Seamless transitions between consecutive tracks'**
  String get settingsGaplessPlaybackSubtitle;

  /// No description provided for @settingsAutoExtendQueue.
  ///
  /// In en, this message translates to:
  /// **'Auto-extend queue'**
  String get settingsAutoExtendQueue;

  /// No description provided for @settingsAutoExtendQueueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Append similar tracks when fewer than 2 songs remain'**
  String get settingsAutoExtendQueueSubtitle;

  /// No description provided for @settingsPrioritizeServerQueue.
  ///
  /// In en, this message translates to:
  /// **'Prioritize server queue'**
  String get settingsPrioritizeServerQueue;

  /// No description provided for @settingsPrioritizeServerQueueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prefer the server play queue over the local queue on launch and when returning to the app while paused'**
  String get settingsPrioritizeServerQueueSubtitle;

  /// No description provided for @settingsSwipeDownMiniPlayer.
  ///
  /// In en, this message translates to:
  /// **'Swipe down mini player to stop'**
  String get settingsSwipeDownMiniPlayer;

  /// No description provided for @settingsSwipeDownMiniPlayerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Slide the bottom mini player downward to stop playback and clear the queue'**
  String get settingsSwipeDownMiniPlayerSubtitle;

  /// No description provided for @settingsDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get settingsDeviceName;

  /// No description provided for @settingsNetworkAdaptiveQuality.
  ///
  /// In en, this message translates to:
  /// **'Network-adaptive quality'**
  String get settingsNetworkAdaptiveQuality;

  /// No description provided for @settingsKeepScreenOn.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on while playing'**
  String get settingsKeepScreenOn;

  /// No description provided for @settingsKeepScreenOnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prevent the screen from sleeping during active audio playback'**
  String get settingsKeepScreenOnSubtitle;

  /// No description provided for @settingsPreventSleep.
  ///
  /// In en, this message translates to:
  /// **'Prevent sleep while playing'**
  String get settingsPreventSleep;

  /// No description provided for @settingsPreventSleepSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prevents system sleep during playback'**
  String get settingsPreventSleepSubtitle;

  /// No description provided for @settingsDisableBatteryOptimization.
  ///
  /// In en, this message translates to:
  /// **'Disable battery optimization'**
  String get settingsDisableBatteryOptimization;

  /// No description provided for @settingsAudioOutputDevice.
  ///
  /// In en, this message translates to:
  /// **'Audio output device'**
  String get settingsAudioOutputDevice;

  /// No description provided for @settingsAudioOutputDeviceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select which audio output device receives playback.'**
  String get settingsAudioOutputDeviceSubtitle;

  /// No description provided for @settingsDownloadFormat.
  ///
  /// In en, this message translates to:
  /// **'Download format'**
  String get settingsDownloadFormat;

  /// No description provided for @settingsOfflineStorageLimit.
  ///
  /// In en, this message translates to:
  /// **'Offline storage limit'**
  String get settingsOfflineStorageLimit;

  /// No description provided for @settingsOfflineStorageLimitSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Least-recently-played offline tracks are evicted automatically when the cap is exceeded.'**
  String get settingsOfflineStorageLimitSubtitle;

  /// No description provided for @settingsAutoSyncCollections.
  ///
  /// In en, this message translates to:
  /// **'Auto-sync downloaded collections'**
  String get settingsAutoSyncCollections;

  /// No description provided for @settingsAutoSyncCollectionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically fetch new tracks added to downloaded playlists and albums on Wi-Fi'**
  String get settingsAutoSyncCollectionsSubtitle;

  /// No description provided for @settingsAutoDownloadStarred.
  ///
  /// In en, this message translates to:
  /// **'Auto-download starred tracks'**
  String get settingsAutoDownloadStarred;

  /// No description provided for @settingsAutoDownloadStarredSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically save favorited tracks for offline playback'**
  String get settingsAutoDownloadStarredSubtitle;

  /// No description provided for @settingsOfflineStorageAndDownloads.
  ///
  /// In en, this message translates to:
  /// **'Offline storage & downloads'**
  String get settingsOfflineStorageAndDownloads;

  /// No description provided for @settingsCacheAndStorage.
  ///
  /// In en, this message translates to:
  /// **'Cache & Storage'**
  String get settingsCacheAndStorage;

  /// No description provided for @settingsAudioStreamCache.
  ///
  /// In en, this message translates to:
  /// **'Audio stream cache'**
  String get settingsAudioStreamCache;

  /// No description provided for @settingsAudioStreamCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prefetched upcoming tracks cached on disk for instant playback. Least-recently-used tracks are evicted when the cap is exceeded.'**
  String get settingsAudioStreamCacheSubtitle;

  /// No description provided for @settingsCoverArtCache.
  ///
  /// In en, this message translates to:
  /// **'Cover art cache'**
  String get settingsCoverArtCache;

  /// No description provided for @settingsCoverArtCacheSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Disk-cached album and artist artwork. Least-recently-used images are evicted when the cap is exceeded.'**
  String get settingsCoverArtCacheSubtitle;

  /// No description provided for @settingsDesktopRichPresenceHeading.
  ///
  /// In en, this message translates to:
  /// **'Desktop Rich Presence (Local IPC)'**
  String get settingsDesktopRichPresenceHeading;

  /// No description provided for @settingsDiscordRpcSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Broadcast current track to the local Discord client over IPC'**
  String get settingsDiscordRpcSubtitle;

  /// No description provided for @settingsShowWhenPaused.
  ///
  /// In en, this message translates to:
  /// **'Show when paused'**
  String get settingsShowWhenPaused;

  /// No description provided for @settingsShowWhenPausedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep presence visible while playback is paused'**
  String get settingsShowWhenPausedSubtitle;

  /// No description provided for @settingsShowTimestamps.
  ///
  /// In en, this message translates to:
  /// **'Show timestamps'**
  String get settingsShowTimestamps;

  /// No description provided for @settingsShowTimestampsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display elapsed/remaining progress bar in Discord'**
  String get settingsShowTimestampsSubtitle;

  /// No description provided for @settingsDiscordStatusDisplay.
  ///
  /// In en, this message translates to:
  /// **'Discord status display'**
  String get settingsDiscordStatusDisplay;

  /// No description provided for @settingsDiscordStatusDisplaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what appears as the primary status line'**
  String get settingsDiscordStatusDisplaySubtitle;

  /// No description provided for @settingsActivityType.
  ///
  /// In en, this message translates to:
  /// **'Activity type'**
  String get settingsActivityType;

  /// No description provided for @settingsActivityTypeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Verb shown next to Kikite in your Discord profile'**
  String get settingsActivityTypeSubtitle;

  /// No description provided for @settingsCoverArtSource.
  ///
  /// In en, this message translates to:
  /// **'Cover art source'**
  String get settingsCoverArtSource;

  /// No description provided for @settingsDiscordClientId.
  ///
  /// In en, this message translates to:
  /// **'Discord Client ID'**
  String get settingsDiscordClientId;

  /// No description provided for @settingsDiscordAppClientId.
  ///
  /// In en, this message translates to:
  /// **'Discord Application / Client ID'**
  String get settingsDiscordAppClientId;

  /// No description provided for @settingsServerDiscordHeading.
  ///
  /// In en, this message translates to:
  /// **'Server-side Discord Presence (All Devices)'**
  String get settingsServerDiscordHeading;

  /// No description provided for @settingsEnableServerDiscord.
  ///
  /// In en, this message translates to:
  /// **'Enable server-side Discord Presence'**
  String get settingsEnableServerDiscord;

  /// No description provided for @settingsEnableServerDiscordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Updates your Discord status from Web, Mobile, and Desktop via Onzoku'**
  String get settingsEnableServerDiscordSubtitle;

  /// No description provided for @settingsStatusDisplayText.
  ///
  /// In en, this message translates to:
  /// **'Status display text'**
  String get settingsStatusDisplayText;

  /// No description provided for @settingsOpenSubsonicExtensions.
  ///
  /// In en, this message translates to:
  /// **'OpenSubsonic extensions'**
  String get settingsOpenSubsonicExtensions;

  /// No description provided for @settingsExtFormPost.
  ///
  /// In en, this message translates to:
  /// **'Use POST requests (formPost)'**
  String get settingsExtFormPost;

  /// No description provided for @settingsExtSongLyrics.
  ///
  /// In en, this message translates to:
  /// **'Structured lyrics (songLyrics)'**
  String get settingsExtSongLyrics;

  /// No description provided for @settingsExtSongLyricsV2.
  ///
  /// In en, this message translates to:
  /// **'Word-sync lyrics (songLyrics v2)'**
  String get settingsExtSongLyricsV2;

  /// No description provided for @settingsExtSonicSimilarity.
  ///
  /// In en, this message translates to:
  /// **'Sonic similarity (sonicSimilarity)'**
  String get settingsExtSonicSimilarity;

  /// No description provided for @settingsExtIndexBasedQueue.
  ///
  /// In en, this message translates to:
  /// **'Index-based queue (indexBasedQueue)'**
  String get settingsExtIndexBasedQueue;

  /// No description provided for @settingsExtPlaybackReport.
  ///
  /// In en, this message translates to:
  /// **'Playback reporting (playbackReport)'**
  String get settingsExtPlaybackReport;

  /// No description provided for @settingsExtTranscodeOffset.
  ///
  /// In en, this message translates to:
  /// **'Transcode time offset (transcodeOffset)'**
  String get settingsExtTranscodeOffset;

  /// No description provided for @settingsToolsAndDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Tools & diagnostics'**
  String get settingsToolsAndDiagnostics;

  /// No description provided for @settingsKeyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get settingsKeyboardShortcuts;

  /// No description provided for @settingsKeyboardShortcutsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Space/K play-pause, arrows seek & volume, Shift+arrows skip'**
  String get settingsKeyboardShortcutsSubtitle;

  /// No description provided for @settingsAppLogs.
  ///
  /// In en, this message translates to:
  /// **'App logs'**
  String get settingsAppLogs;

  /// No description provided for @settingsAppLogsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View, filter, and export client logs'**
  String get settingsAppLogsSubtitle;

  /// No description provided for @settingsCheckLyricsConformance.
  ///
  /// In en, this message translates to:
  /// **'Check lyrics conformance'**
  String get settingsCheckLyricsConformance;

  /// No description provided for @settingsDesktopHeading.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get settingsDesktopHeading;

  /// No description provided for @settingsResetToDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get settingsResetToDefault;

  /// No description provided for @settingsCheckUpdatesAuto.
  ///
  /// In en, this message translates to:
  /// **'Check for updates automatically'**
  String get settingsCheckUpdatesAuto;

  /// No description provided for @settingsCheckUpdatesAutoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Periodically check GitHub Releases in the background'**
  String get settingsCheckUpdatesAutoSubtitle;

  /// No description provided for @settingsLinksHeading.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get settingsLinksHeading;

  /// No description provided for @settingsGitHubRepo.
  ///
  /// In en, this message translates to:
  /// **'GitHub Repository'**
  String get settingsGitHubRepo;

  /// No description provided for @settingsReleases.
  ///
  /// In en, this message translates to:
  /// **'Releases'**
  String get settingsReleases;

  /// No description provided for @settingsReleasesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Download builds & view release notes'**
  String get settingsReleasesSubtitle;

  /// No description provided for @settingsReportIssue.
  ///
  /// In en, this message translates to:
  /// **'Report an Issue'**
  String get settingsReportIssue;

  /// No description provided for @settingsReportIssueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Submit bug reports or feature requests on GitHub'**
  String get settingsReportIssueSubtitle;

  /// No description provided for @settingsReCheckShizuku.
  ///
  /// In en, this message translates to:
  /// **'Re-check Shizuku status'**
  String get settingsReCheckShizuku;

  /// No description provided for @ambienceOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get ambienceOff;

  /// No description provided for @ambienceSolid.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get ambienceSolid;

  /// No description provided for @ambienceGradient.
  ///
  /// In en, this message translates to:
  /// **'Gradient'**
  String get ambienceGradient;

  /// No description provided for @ambienceBlur.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get ambienceBlur;

  /// No description provided for @tvModeAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get tvModeAuto;

  /// No description provided for @tvModeOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get tvModeOn;

  /// No description provided for @tvModeOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get tvModeOff;

  /// No description provided for @detailAddTracks.
  ///
  /// In en, this message translates to:
  /// **'Add tracks'**
  String get detailAddTracks;

  /// No description provided for @detailClearFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear filter'**
  String get detailClearFilter;

  /// No description provided for @detailClonePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Clone Playlist…'**
  String get detailClonePlaylist;

  /// No description provided for @detailFilterPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Filter playlist…'**
  String get detailFilterPlaylist;

  /// No description provided for @detailFilterTracks.
  ///
  /// In en, this message translates to:
  /// **'Filter tracks…'**
  String get detailFilterTracks;

  /// No description provided for @detailMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options…'**
  String get detailMoreOptions;

  /// No description provided for @detailPlaylistTools.
  ///
  /// In en, this message translates to:
  /// **'Playlist tools'**
  String get detailPlaylistTools;

  /// No description provided for @detailRemoveDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Remove Duplicates'**
  String get detailRemoveDuplicates;

  /// No description provided for @detailSavePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save playlist'**
  String get detailSavePlaylist;

  /// No description provided for @detailSimilarArtists.
  ///
  /// In en, this message translates to:
  /// **'Similar artists'**
  String get detailSimilarArtists;

  /// No description provided for @detailSinglesAndEps.
  ///
  /// In en, this message translates to:
  /// **'Singles & EPs'**
  String get detailSinglesAndEps;

  /// No description provided for @detailSortAndSaveOrder.
  ///
  /// In en, this message translates to:
  /// **'Sort & Save Order…'**
  String get detailSortAndSaveOrder;

  /// No description provided for @detailPlaylistEmpty.
  ///
  /// In en, this message translates to:
  /// **'This playlist has no tracks yet.'**
  String get detailPlaylistEmpty;

  /// No description provided for @detailTopSongs.
  ///
  /// In en, this message translates to:
  /// **'Top songs'**
  String get detailTopSongs;

  /// No description provided for @detailTrackOptions.
  ///
  /// In en, this message translates to:
  /// **'Track options'**
  String get detailTrackOptions;

  /// No description provided for @detailUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get detailUndo;

  /// No description provided for @lyricsAddOrEdit.
  ///
  /// In en, this message translates to:
  /// **'Add / Edit lyrics'**
  String get lyricsAddOrEdit;

  /// No description provided for @lyricsBilingual.
  ///
  /// In en, this message translates to:
  /// **'Bilingual'**
  String get lyricsBilingual;

  /// No description provided for @lyricsCopyLine.
  ///
  /// In en, this message translates to:
  /// **'Copy line'**
  String get lyricsCopyLine;

  /// No description provided for @lyricsCopyQuote.
  ///
  /// In en, this message translates to:
  /// **'Copy shareable quote'**
  String get lyricsCopyQuote;

  /// No description provided for @lyricsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load lyrics'**
  String get lyricsLoadError;

  /// No description provided for @lyricsFollow.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get lyricsFollow;

  /// No description provided for @lyricsInstrumental.
  ///
  /// In en, this message translates to:
  /// **'Instrumental'**
  String get lyricsInstrumental;

  /// No description provided for @lyricsOptions.
  ///
  /// In en, this message translates to:
  /// **'Lyrics options'**
  String get lyricsOptions;

  /// No description provided for @lyricsTrack.
  ///
  /// In en, this message translates to:
  /// **'Lyrics track'**
  String get lyricsTrack;

  /// No description provided for @lyricsNoneFound.
  ///
  /// In en, this message translates to:
  /// **'No lyrics found'**
  String get lyricsNoneFound;

  /// No description provided for @lyricsNoTrackPlaying.
  ///
  /// In en, this message translates to:
  /// **'No track playing'**
  String get lyricsNoTrackPlaying;

  /// No description provided for @lyricsOpenSyncedEditor.
  ///
  /// In en, this message translates to:
  /// **'Open Synced Lyrics Editor'**
  String get lyricsOpenSyncedEditor;

  /// No description provided for @lyricsInstrumentalNotice.
  ///
  /// In en, this message translates to:
  /// **'Source marks this recording as instrumental.'**
  String get lyricsInstrumentalNotice;

  /// No description provided for @lyricsStartPlayingHint.
  ///
  /// In en, this message translates to:
  /// **'Start playing a track to load synced lyrics.'**
  String get lyricsStartPlayingHint;

  /// No description provided for @lyricsTapToReset.
  ///
  /// In en, this message translates to:
  /// **'Tap to reset'**
  String get lyricsTapToReset;

  /// No description provided for @lyricsTimingOffset.
  ///
  /// In en, this message translates to:
  /// **'Timing offset (saved per track)'**
  String get lyricsTimingOffset;

  /// No description provided for @trackInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Track Info & Credits'**
  String get trackInfoTitle;

  /// No description provided for @trackInfoAudioSpecs.
  ///
  /// In en, this message translates to:
  /// **'Audio Specifications'**
  String get trackInfoAudioSpecs;

  /// No description provided for @trackInfoFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get trackInfoFormat;

  /// No description provided for @trackInfoBitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get trackInfoBitrate;

  /// No description provided for @trackInfoResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get trackInfoResolution;

  /// No description provided for @trackInfoChannels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get trackInfoChannels;

  /// No description provided for @trackInfoDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get trackInfoDuration;

  /// No description provided for @trackInfoFileSize.
  ///
  /// In en, this message translates to:
  /// **'File Size'**
  String get trackInfoFileSize;

  /// No description provided for @trackInfoFilePath.
  ///
  /// In en, this message translates to:
  /// **'File Path'**
  String get trackInfoFilePath;

  /// No description provided for @trackInfoMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get trackInfoMetadata;

  /// No description provided for @trackInfoTrackDisc.
  ///
  /// In en, this message translates to:
  /// **'Track / Disc'**
  String get trackInfoTrackDisc;

  /// No description provided for @trackInfoYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get trackInfoYear;

  /// No description provided for @trackInfoBpm.
  ///
  /// In en, this message translates to:
  /// **'BPM'**
  String get trackInfoBpm;

  /// No description provided for @trackInfoGenres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get trackInfoGenres;

  /// No description provided for @trackInfoMoods.
  ///
  /// In en, this message translates to:
  /// **'Moods'**
  String get trackInfoMoods;

  /// No description provided for @trackInfoPlayCount.
  ///
  /// In en, this message translates to:
  /// **'Play Count'**
  String get trackInfoPlayCount;

  /// No description provided for @trackInfoLastPlayed.
  ///
  /// In en, this message translates to:
  /// **'Last Played'**
  String get trackInfoLastPlayed;

  /// No description provided for @trackInfoAverageRating.
  ///
  /// In en, this message translates to:
  /// **'Average Rating'**
  String get trackInfoAverageRating;

  /// No description provided for @trackInfoReplayGainTrack.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain (Track)'**
  String get trackInfoReplayGainTrack;

  /// No description provided for @trackInfoReplayGainAlbum.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain (Album)'**
  String get trackInfoReplayGainAlbum;

  /// No description provided for @trackInfoCredits.
  ///
  /// In en, this message translates to:
  /// **'Credits & Liner Notes'**
  String get trackInfoCredits;

  /// No description provided for @trackInfoComposer.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get trackInfoComposer;

  /// No description provided for @trackInfoComment.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get trackInfoComment;

  /// No description provided for @trackInfoNoDetails.
  ///
  /// In en, this message translates to:
  /// **'No details available'**
  String get trackInfoNoDetails;

  /// No description provided for @eqTitle.
  ///
  /// In en, this message translates to:
  /// **'Equalizer & Audio DSP'**
  String get eqTitle;

  /// No description provided for @eq10Band.
  ///
  /// In en, this message translates to:
  /// **'10-band equalizer'**
  String get eq10Band;

  /// No description provided for @eqAudiophileDsp.
  ///
  /// In en, this message translates to:
  /// **'AUDIOPHILE DSP'**
  String get eqAudiophileDsp;

  /// No description provided for @eqPreset.
  ///
  /// In en, this message translates to:
  /// **'Preset'**
  String get eqPreset;

  /// No description provided for @eqSavePreset.
  ///
  /// In en, this message translates to:
  /// **'Save Preset…'**
  String get eqSavePreset;

  /// No description provided for @eqSavePresetTitle.
  ///
  /// In en, this message translates to:
  /// **'Save EQ Preset'**
  String get eqSavePresetTitle;

  /// No description provided for @eqSavePresetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Saves current 10-band EQ curve and preamp'**
  String get eqSavePresetSubtitle;

  /// No description provided for @eqPreamp.
  ///
  /// In en, this message translates to:
  /// **'Preamp'**
  String get eqPreamp;

  /// No description provided for @eqExclusiveMode.
  ///
  /// In en, this message translates to:
  /// **'Exclusive / bit-perfect audio mode'**
  String get eqExclusiveMode;

  /// No description provided for @eqExclusiveModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Bypasses software EQ, DSP, ReplayGain, crossfade, speed, and visualizer for bit-perfect output'**
  String get eqExclusiveModeSubtitle;

  /// No description provided for @eqExclusiveModeBypassNotice.
  ///
  /// In en, this message translates to:
  /// **'Bit-perfect output active: software EQ, DSP filters, ReplayGain, crossfade, playback speed, and visualizer are bypassed. Keep app volume at 100% and adjust volume on your DAC.'**
  String get eqExclusiveModeBypassNotice;

  /// No description provided for @eqExclusiveModeLinuxHint.
  ///
  /// In en, this message translates to:
  /// **'Linux: PipeWire receives untouched PCM at native sample rates. For direct hardware lock, select an ALSA device in Settings → Playback → Audio output device.'**
  String get eqExclusiveModeLinuxHint;

  /// No description provided for @eqMonoDownmix.
  ///
  /// In en, this message translates to:
  /// **'Mono downmix'**
  String get eqMonoDownmix;

  /// No description provided for @eqMonoDownmixSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fold left and right channels equally to mono'**
  String get eqMonoDownmixSubtitle;

  /// No description provided for @eqStereoBalance.
  ///
  /// In en, this message translates to:
  /// **'L/R Stereo balance'**
  String get eqStereoBalance;

  /// No description provided for @eqPitchShift.
  ///
  /// In en, this message translates to:
  /// **'Pitch shift'**
  String get eqPitchShift;

  /// No description provided for @eqSkipSilence.
  ///
  /// In en, this message translates to:
  /// **'Skip silence'**
  String get eqSkipSilence;

  /// No description provided for @sessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Listening session'**
  String get sessionTitle;

  /// No description provided for @sessionRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh sessions'**
  String get sessionRefresh;

  /// No description provided for @sessionListenHere.
  ///
  /// In en, this message translates to:
  /// **'Listen here'**
  String get sessionListenHere;

  /// No description provided for @sessionListenHereSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play synchronized audio on this device too'**
  String get sessionListenHereSubtitle;

  /// No description provided for @sessionShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share session (Listen-Along)'**
  String get sessionShareTitle;

  /// No description provided for @sessionShareSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow other users on this server to join with a code'**
  String get sessionShareSubtitle;

  /// No description provided for @sessionShowInDiscord.
  ///
  /// In en, this message translates to:
  /// **'Show in Discord RPC'**
  String get sessionShowInDiscord;

  /// No description provided for @sessionGuestAccess.
  ///
  /// In en, this message translates to:
  /// **'Guest access'**
  String get sessionGuestAccess;

  /// No description provided for @sessionJoinCode.
  ///
  /// In en, this message translates to:
  /// **'Join code'**
  String get sessionJoinCode;

  /// No description provided for @sessionJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get sessionJoin;

  /// No description provided for @sessionLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get sessionLeave;

  /// No description provided for @sessionLeaveFull.
  ///
  /// In en, this message translates to:
  /// **'Leave session'**
  String get sessionLeaveFull;

  /// No description provided for @sessionJoinRemoteGuest.
  ///
  /// In en, this message translates to:
  /// **'Join remote Listen-Along as Guest'**
  String get sessionJoinRemoteGuest;

  /// No description provided for @sessionJoinAsGuestTitle.
  ///
  /// In en, this message translates to:
  /// **'Join Listen-Along as Guest'**
  String get sessionJoinAsGuestTitle;

  /// No description provided for @sessionJoinAsGuestAction.
  ///
  /// In en, this message translates to:
  /// **'Join as Guest'**
  String get sessionJoinAsGuestAction;

  /// No description provided for @sessionDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get sessionDisplayName;

  /// No description provided for @sessionGuestNotice.
  ///
  /// In en, this message translates to:
  /// **'Temporary guest session — no server account will be saved.'**
  String get sessionGuestNotice;

  /// No description provided for @sessionControl.
  ///
  /// In en, this message translates to:
  /// **'Control'**
  String get sessionControl;

  /// No description provided for @sessionListenOnly.
  ///
  /// In en, this message translates to:
  /// **'Listen only'**
  String get sessionListenOnly;

  /// No description provided for @sessionFullQueue.
  ///
  /// In en, this message translates to:
  /// **'Full queue'**
  String get sessionFullQueue;

  /// No description provided for @playlistEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit playlist'**
  String get playlistEdit;

  /// No description provided for @playlistClone.
  ///
  /// In en, this message translates to:
  /// **'Clone playlist'**
  String get playlistClone;

  /// No description provided for @playlistDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist?'**
  String get playlistDeleteConfirm;

  /// No description provided for @playlistDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get playlistDescription;

  /// No description provided for @playlistDescriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get playlistDescriptionOptional;

  /// No description provided for @playlistPublic.
  ///
  /// In en, this message translates to:
  /// **'Public playlist'**
  String get playlistPublic;

  /// No description provided for @playlistImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get playlistImport;

  /// No description provided for @playlistDuplicateTracks.
  ///
  /// In en, this message translates to:
  /// **'Duplicate tracks'**
  String get playlistDuplicateTracks;

  /// No description provided for @playlistAddAnyway.
  ///
  /// In en, this message translates to:
  /// **'Add Anyway'**
  String get playlistAddAnyway;

  /// No description provided for @playlistInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'In playlist'**
  String get playlistInPlaylist;

  /// No description provided for @playlistAscending.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get playlistAscending;

  /// No description provided for @playlistDescending.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get playlistDescending;

  /// No description provided for @playlistAppendTracks.
  ///
  /// In en, this message translates to:
  /// **'Append tracks'**
  String get playlistAppendTracks;

  /// No description provided for @playlistReplaceTracks.
  ///
  /// In en, this message translates to:
  /// **'Replace tracks'**
  String get playlistReplaceTracks;

  /// No description provided for @playlistNoDuplicates.
  ///
  /// In en, this message translates to:
  /// **'No duplicate tracks found'**
  String get playlistNoDuplicates;

  /// No description provided for @smartPlaylistTemplates.
  ///
  /// In en, this message translates to:
  /// **'Templates:'**
  String get smartPlaylistTemplates;

  /// No description provided for @smartPlaylistAddRule.
  ///
  /// In en, this message translates to:
  /// **'Add rule'**
  String get smartPlaylistAddRule;

  /// No description provided for @smartPlaylistAddGroup.
  ///
  /// In en, this message translates to:
  /// **'Add rule group'**
  String get smartPlaylistAddGroup;

  /// No description provided for @smartPlaylistAllAnd.
  ///
  /// In en, this message translates to:
  /// **'All (AND)'**
  String get smartPlaylistAllAnd;

  /// No description provided for @smartPlaylistAnyOr.
  ///
  /// In en, this message translates to:
  /// **'Any (OR)'**
  String get smartPlaylistAnyOr;

  /// No description provided for @smartPlaylistField.
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get smartPlaylistField;

  /// No description provided for @smartPlaylistOperator.
  ///
  /// In en, this message translates to:
  /// **'Operator'**
  String get smartPlaylistOperator;

  /// No description provided for @smartPlaylistValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get smartPlaylistValue;

  /// No description provided for @smartPlaylistMaxItems.
  ///
  /// In en, this message translates to:
  /// **'Max items'**
  String get smartPlaylistMaxItems;

  /// No description provided for @smartPlaylistYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get smartPlaylistYes;

  /// No description provided for @smartPlaylistNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get smartPlaylistNo;

  /// No description provided for @sharesTitle.
  ///
  /// In en, this message translates to:
  /// **'Shares'**
  String get sharesTitle;

  /// No description provided for @sharesCreateLink.
  ///
  /// In en, this message translates to:
  /// **'Create Share Link'**
  String get sharesCreateLink;

  /// No description provided for @sharesEditShare.
  ///
  /// In en, this message translates to:
  /// **'Edit Share'**
  String get sharesEditShare;

  /// No description provided for @sharesDeleteShare.
  ///
  /// In en, this message translates to:
  /// **'Delete share'**
  String get sharesDeleteShare;

  /// No description provided for @sharesDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete share?'**
  String get sharesDeleteConfirm;

  /// No description provided for @sharesCopyUrl.
  ///
  /// In en, this message translates to:
  /// **'Copy URL'**
  String get sharesCopyUrl;

  /// No description provided for @sharesShowQr.
  ///
  /// In en, this message translates to:
  /// **'Show QR code'**
  String get sharesShowQr;

  /// No description provided for @sharesExpires.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get sharesExpires;

  /// No description provided for @sharesNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get sharesNever;

  /// No description provided for @sharesIn24Hours.
  ///
  /// In en, this message translates to:
  /// **'In 24 hours'**
  String get sharesIn24Hours;

  /// No description provided for @sharesIn7Days.
  ///
  /// In en, this message translates to:
  /// **'In 7 days'**
  String get sharesIn7Days;

  /// No description provided for @sharesIn30Days.
  ///
  /// In en, this message translates to:
  /// **'In 30 days'**
  String get sharesIn30Days;

  /// No description provided for @sharesPasswordOptional.
  ///
  /// In en, this message translates to:
  /// **'Password (optional)'**
  String get sharesPasswordOptional;

  /// No description provided for @sharesLeaveBlankOpen.
  ///
  /// In en, this message translates to:
  /// **'Leave blank for open link'**
  String get sharesLeaveBlankOpen;

  /// No description provided for @sharesRemovePassword.
  ///
  /// In en, this message translates to:
  /// **'Remove password protection'**
  String get sharesRemovePassword;

  /// No description provided for @sharesUpdated.
  ///
  /// In en, this message translates to:
  /// **'Share updated'**
  String get sharesUpdated;

  /// No description provided for @sleepTimerEndOfTrack.
  ///
  /// In en, this message translates to:
  /// **'End of current track'**
  String get sleepTimerEndOfTrack;

  /// No description provided for @sleepTimerTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off timer'**
  String get sleepTimerTurnOff;

  /// No description provided for @paletteGoHome.
  ///
  /// In en, this message translates to:
  /// **'Go to Home'**
  String get paletteGoHome;

  /// No description provided for @paletteGoLibrary.
  ///
  /// In en, this message translates to:
  /// **'Go to Library'**
  String get paletteGoLibrary;

  /// No description provided for @paletteGoPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Go to Playlists'**
  String get paletteGoPlaylists;

  /// No description provided for @paletteGoDownloads.
  ///
  /// In en, this message translates to:
  /// **'Go to Downloads'**
  String get paletteGoDownloads;

  /// No description provided for @paletteGoSettings.
  ///
  /// In en, this message translates to:
  /// **'Go to Settings'**
  String get paletteGoSettings;

  /// No description provided for @palettePlayPause.
  ///
  /// In en, this message translates to:
  /// **'Play / Pause'**
  String get palettePlayPause;

  /// No description provided for @paletteNextTrack.
  ///
  /// In en, this message translates to:
  /// **'Next Track'**
  String get paletteNextTrack;

  /// No description provided for @palettePreviousTrack.
  ///
  /// In en, this message translates to:
  /// **'Previous Track'**
  String get palettePreviousTrack;

  /// No description provided for @paletteToggleShuffle.
  ///
  /// In en, this message translates to:
  /// **'Toggle Shuffle'**
  String get paletteToggleShuffle;

  /// No description provided for @paletteCycleRepeat.
  ///
  /// In en, this message translates to:
  /// **'Cycle Repeat Mode'**
  String get paletteCycleRepeat;

  /// No description provided for @paletteCancelSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Cancel Sleep Timer'**
  String get paletteCancelSleepTimer;

  /// No description provided for @paletteCycleTheme.
  ///
  /// In en, this message translates to:
  /// **'Cycle Color Theme'**
  String get paletteCycleTheme;

  /// No description provided for @paletteCycleLayout.
  ///
  /// In en, this message translates to:
  /// **'Cycle Player Layout'**
  String get paletteCycleLayout;

  /// No description provided for @paletteBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get paletteBookmarks;

  /// No description provided for @paletteKeyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard Shortcuts'**
  String get paletteKeyboardShortcuts;

  /// No description provided for @podcastsTitle.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get podcastsTitle;

  /// No description provided for @podcastsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage subscriptions, download episodes, and listen'**
  String get podcastsSubtitle;

  /// No description provided for @podcastsSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get podcastsSubscribe;

  /// No description provided for @podcastsSubscribeTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to Podcast'**
  String get podcastsSubscribeTitle;

  /// No description provided for @podcastsRssFeedUrl.
  ///
  /// In en, this message translates to:
  /// **'RSS Feed URL'**
  String get podcastsRssFeedUrl;

  /// No description provided for @podcastsNoSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'No podcast subscriptions'**
  String get podcastsNoSubscriptions;

  /// No description provided for @podcastsNoEpisodes.
  ///
  /// In en, this message translates to:
  /// **'No episodes available for this channel yet.'**
  String get podcastsNoEpisodes;

  /// No description provided for @podcastsNoRecentEpisodes.
  ///
  /// In en, this message translates to:
  /// **'No recent podcast episodes'**
  String get podcastsNoRecentEpisodes;

  /// No description provided for @podcastsPlayEpisode.
  ///
  /// In en, this message translates to:
  /// **'Play episode'**
  String get podcastsPlayEpisode;

  /// No description provided for @podcastsDownloadEpisode.
  ///
  /// In en, this message translates to:
  /// **'Download episode on server'**
  String get podcastsDownloadEpisode;

  /// No description provided for @podcastsDeleteChannel.
  ///
  /// In en, this message translates to:
  /// **'Delete channel'**
  String get podcastsDeleteChannel;

  /// No description provided for @podcastsDeleteEpisode.
  ///
  /// In en, this message translates to:
  /// **'Delete episode'**
  String get podcastsDeleteEpisode;

  /// No description provided for @podcastsUnsubscribe.
  ///
  /// In en, this message translates to:
  /// **'Unsubscribe Channel'**
  String get podcastsUnsubscribe;

  /// No description provided for @podcastsRefreshAll.
  ///
  /// In en, this message translates to:
  /// **'Refresh all podcasts on server'**
  String get podcastsRefreshAll;

  /// No description provided for @radioTitle.
  ///
  /// In en, this message translates to:
  /// **'Internet Radio'**
  String get radioTitle;

  /// No description provided for @radioSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stream live internet radio stations configured on your server'**
  String get radioSubtitle;

  /// No description provided for @radioAddStation.
  ///
  /// In en, this message translates to:
  /// **'Add Station'**
  String get radioAddStation;

  /// No description provided for @radioEditStation.
  ///
  /// In en, this message translates to:
  /// **'Edit station'**
  String get radioEditStation;

  /// No description provided for @radioDeleteStation.
  ///
  /// In en, this message translates to:
  /// **'Delete Radio Station'**
  String get radioDeleteStation;

  /// No description provided for @radioNoStations.
  ///
  /// In en, this message translates to:
  /// **'No internet radio stations'**
  String get radioNoStations;

  /// No description provided for @radioNoStationsHint.
  ///
  /// In en, this message translates to:
  /// **'Add a stream URL to start listening to live radio stations.'**
  String get radioNoStationsHint;

  /// No description provided for @radioStationName.
  ///
  /// In en, this message translates to:
  /// **'Station name'**
  String get radioStationName;

  /// No description provided for @radioStreamUrl.
  ///
  /// In en, this message translates to:
  /// **'Stream URL'**
  String get radioStreamUrl;

  /// No description provided for @radioHomepageUrl.
  ///
  /// In en, this message translates to:
  /// **'Homepage URL (optional)'**
  String get radioHomepageUrl;

  /// No description provided for @radioPlayStation.
  ///
  /// In en, this message translates to:
  /// **'Play station'**
  String get radioPlayStation;

  /// No description provided for @radioRefreshStations.
  ///
  /// In en, this message translates to:
  /// **'Refresh stations'**
  String get radioRefreshStations;

  /// No description provided for @radioLiveBadge.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get radioLiveBadge;

  /// No description provided for @tagEditorOpenTagging.
  ///
  /// In en, this message translates to:
  /// **'Open Tagging'**
  String get tagEditorOpenTagging;

  /// No description provided for @tagEditorArtists.
  ///
  /// In en, this message translates to:
  /// **'Artist(s)'**
  String get tagEditorArtists;

  /// No description provided for @tagEditorAlbumArtists.
  ///
  /// In en, this message translates to:
  /// **'Album Artist(s)'**
  String get tagEditorAlbumArtists;

  /// No description provided for @tagEditorAlbumTitle.
  ///
  /// In en, this message translates to:
  /// **'Album Title'**
  String get tagEditorAlbumTitle;

  /// No description provided for @tagEditorGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get tagEditorGenre;

  /// No description provided for @tagEditorTrack.
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get tagEditorTrack;

  /// No description provided for @tagEditorTrackTotal.
  ///
  /// In en, this message translates to:
  /// **'Track Total'**
  String get tagEditorTrackTotal;

  /// No description provided for @tagEditorDisc.
  ///
  /// In en, this message translates to:
  /// **'Disc'**
  String get tagEditorDisc;

  /// No description provided for @tagEditorDiscTotal.
  ///
  /// In en, this message translates to:
  /// **'Disc Total'**
  String get tagEditorDiscTotal;

  /// No description provided for @tagEditorLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get tagEditorLabel;

  /// No description provided for @tagEditorAutoTagBeets.
  ///
  /// In en, this message translates to:
  /// **'Auto-tag with Beets'**
  String get tagEditorAutoTagBeets;

  /// No description provided for @tagEditorAutoTagAlbumBeets.
  ///
  /// In en, this message translates to:
  /// **'Auto-tag Album with Beets'**
  String get tagEditorAutoTagAlbumBeets;

  /// No description provided for @tagEditorAutoTagArtistBeets.
  ///
  /// In en, this message translates to:
  /// **'Auto-tag Artist with Beets'**
  String get tagEditorAutoTagArtistBeets;

  /// No description provided for @tagEditorNewArtistName.
  ///
  /// In en, this message translates to:
  /// **'New Artist Name'**
  String get tagEditorNewArtistName;

  /// No description provided for @uploadFilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Upload files'**
  String get uploadFilesTitle;

  /// No description provided for @uploadAddFiles.
  ///
  /// In en, this message translates to:
  /// **'Add Files'**
  String get uploadAddFiles;

  /// No description provided for @uploadAddFolder.
  ///
  /// In en, this message translates to:
  /// **'Add Folder'**
  String get uploadAddFolder;

  /// No description provided for @uploadBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get uploadBrowse;

  /// No description provided for @uploadDestination.
  ///
  /// In en, this message translates to:
  /// **'Upload destination'**
  String get uploadDestination;

  /// No description provided for @uploadDestinationFolder.
  ///
  /// In en, this message translates to:
  /// **'Destination folder'**
  String get uploadDestinationFolder;

  /// No description provided for @uploadServerDefault.
  ///
  /// In en, this message translates to:
  /// **'Server default'**
  String get uploadServerDefault;

  /// No description provided for @uploadYourLibrary.
  ///
  /// In en, this message translates to:
  /// **'Your upload library'**
  String get uploadYourLibrary;

  /// No description provided for @uploadPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get uploadPrivate;

  /// No description provided for @uploadVisibleToAll.
  ///
  /// In en, this message translates to:
  /// **'Visible to all'**
  String get uploadVisibleToAll;

  /// No description provided for @uploadDropHint.
  ///
  /// In en, this message translates to:
  /// **'Drop audio files or folders to upload'**
  String get uploadDropHint;

  /// No description provided for @uploadNoFilesQueued.
  ///
  /// In en, this message translates to:
  /// **'No files queued yet'**
  String get uploadNoFilesQueued;

  /// No description provided for @uploadScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get uploadScan;

  /// No description provided for @authServers.
  ///
  /// In en, this message translates to:
  /// **'Servers'**
  String get authServers;

  /// No description provided for @authAddServer.
  ///
  /// In en, this message translates to:
  /// **'Add server'**
  String get authAddServer;

  /// No description provided for @authEditServer.
  ///
  /// In en, this message translates to:
  /// **'Edit server'**
  String get authEditServer;

  /// No description provided for @settingsReplayGainPreAmp.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain pre-amp'**
  String get settingsReplayGainPreAmp;

  /// No description provided for @settingsCrossfade.
  ///
  /// In en, this message translates to:
  /// **'Crossfade'**
  String get settingsCrossfade;

  /// No description provided for @settingsMobileDataQuality.
  ///
  /// In en, this message translates to:
  /// **'Mobile data quality'**
  String get settingsMobileDataQuality;

  /// No description provided for @settingsDownloadsFolder.
  ///
  /// In en, this message translates to:
  /// **'Downloads folder'**
  String get settingsDownloadsFolder;

  /// No description provided for @settingsMetadataLyricsCache.
  ///
  /// In en, this message translates to:
  /// **'Metadata & lyrics cache'**
  String get settingsMetadataLyricsCache;

  /// No description provided for @settingsAppUpdates.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get settingsAppUpdates;

  /// No description provided for @settingsCheckForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for Updates'**
  String get settingsCheckForUpdates;

  /// No description provided for @admTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get admTabOverview;

  /// No description provided for @admTabUsers.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get admTabUsers;

  /// No description provided for @admTabKeys.
  ///
  /// In en, this message translates to:
  /// **'Keys'**
  String get admTabKeys;

  /// No description provided for @admTabTagger.
  ///
  /// In en, this message translates to:
  /// **'Tagger'**
  String get admTabTagger;

  /// No description provided for @admTabSonic.
  ///
  /// In en, this message translates to:
  /// **'Sonic'**
  String get admTabSonic;

  /// No description provided for @admTabTranscode.
  ///
  /// In en, this message translates to:
  /// **'Transcode'**
  String get admTabTranscode;

  /// No description provided for @admTabLogs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get admTabLogs;

  /// No description provided for @admNoActiveServerConnected.
  ///
  /// In en, this message translates to:
  /// **'No active server connected.'**
  String get admNoActiveServerConnected;

  /// No description provided for @admNoActiveOnzokuServer.
  ///
  /// In en, this message translates to:
  /// **'No active Onzoku server connected.'**
  String get admNoActiveOnzokuServer;

  /// No description provided for @admExitAdmin.
  ///
  /// In en, this message translates to:
  /// **'Exit admin'**
  String get admExitAdmin;

  /// No description provided for @admTitle.
  ///
  /// In en, this message translates to:
  /// **'Onzoku Admin'**
  String get admTitle;

  /// No description provided for @admHeaderAdminBadge.
  ///
  /// In en, this message translates to:
  /// **'admin'**
  String get admHeaderAdminBadge;

  /// No description provided for @admLiveScanStatus.
  ///
  /// In en, this message translates to:
  /// **'Live scan status'**
  String get admLiveScanStatus;

  /// No description provided for @admManageScans.
  ///
  /// In en, this message translates to:
  /// **'Manage scans'**
  String get admManageScans;

  /// No description provided for @admScanningInProgress.
  ///
  /// In en, this message translates to:
  /// **'Scanning in progress'**
  String get admScanningInProgress;

  /// No description provided for @admScanPaused.
  ///
  /// In en, this message translates to:
  /// **'Scan paused'**
  String get admScanPaused;

  /// No description provided for @admIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get admIdle;

  /// No description provided for @admLastCompletedScan.
  ///
  /// In en, this message translates to:
  /// **'Last completed scan'**
  String get admLastCompletedScan;

  /// No description provided for @admServerInfo.
  ///
  /// In en, this message translates to:
  /// **'Server info'**
  String get admServerInfo;

  /// No description provided for @admVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get admVersion;

  /// No description provided for @admCommit.
  ///
  /// In en, this message translates to:
  /// **'Commit'**
  String get admCommit;

  /// No description provided for @admBuilt.
  ///
  /// In en, this message translates to:
  /// **'Built'**
  String get admBuilt;

  /// No description provided for @admUptime.
  ///
  /// In en, this message translates to:
  /// **'Uptime'**
  String get admUptime;

  /// No description provided for @admStorageTranscodeRuntime.
  ///
  /// In en, this message translates to:
  /// **'Storage & transcode runtime'**
  String get admStorageTranscodeRuntime;

  /// No description provided for @admDatabaseEngine.
  ///
  /// In en, this message translates to:
  /// **'Database engine'**
  String get admDatabaseEngine;

  /// No description provided for @admSearchIndexFts.
  ///
  /// In en, this message translates to:
  /// **'Search index (FTS)'**
  String get admSearchIndexFts;

  /// No description provided for @admFtsHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy ({rows}/{total})'**
  String admFtsHealthy(int rows, int total);

  /// No description provided for @admFtsDrift.
  ///
  /// In en, this message translates to:
  /// **'Drift ({rows}/{total})'**
  String admFtsDrift(int rows, int total);

  /// No description provided for @admNotFoundWithPath.
  ///
  /// In en, this message translates to:
  /// **'Not found ({path})'**
  String admNotFoundWithPath(String path);

  /// No description provided for @admLibraryTotals.
  ///
  /// In en, this message translates to:
  /// **'Library totals'**
  String get admLibraryTotals;

  /// No description provided for @admLibraries.
  ///
  /// In en, this message translates to:
  /// **'Libraries'**
  String get admLibraries;

  /// No description provided for @admTracks.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get admTracks;

  /// No description provided for @admMediaSize.
  ///
  /// In en, this message translates to:
  /// **'Media size'**
  String get admMediaSize;

  /// No description provided for @admTotalDuration.
  ///
  /// In en, this message translates to:
  /// **'Total duration'**
  String get admTotalDuration;

  /// No description provided for @admScannerAndLibraries.
  ///
  /// In en, this message translates to:
  /// **'Scanner & libraries'**
  String get admScannerAndLibraries;

  /// No description provided for @admAddLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add library'**
  String get admAddLibrary;

  /// No description provided for @admTriggerScan.
  ///
  /// In en, this message translates to:
  /// **'Trigger scan'**
  String get admTriggerScan;

  /// No description provided for @admNoLibrariesRegistered.
  ///
  /// In en, this message translates to:
  /// **'No libraries registered.'**
  String get admNoLibrariesRegistered;

  /// No description provided for @admRemoveLibraryConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{name}\"?'**
  String admRemoveLibraryConfirmTitle(String name);

  /// No description provided for @admRemoveLibraryConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Unregisters {path} from Onzoku. Audio files on disk are kept.'**
  String admRemoveLibraryConfirmBody(String path);

  /// No description provided for @admScanStateScanning.
  ///
  /// In en, this message translates to:
  /// **'scanning'**
  String get admScanStateScanning;

  /// No description provided for @admLibraryStatsSummary.
  ///
  /// In en, this message translates to:
  /// **'{songs} tracks · {albums} albums · {artists} artists · {size}'**
  String admLibraryStatsSummary(
    int songs,
    int albums,
    int artists,
    String size,
  );

  /// No description provided for @admForceRescan.
  ///
  /// In en, this message translates to:
  /// **'Force rescan'**
  String get admForceRescan;

  /// No description provided for @admAddMusicLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Add music library'**
  String get admAddMusicLibraryTitle;

  /// No description provided for @admServerDirectoryPath.
  ///
  /// In en, this message translates to:
  /// **'Server directory path'**
  String get admServerDirectoryPath;

  /// No description provided for @admRoleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get admRoleAdmin;

  /// No description provided for @admRoleStream.
  ///
  /// In en, this message translates to:
  /// **'Stream'**
  String get admRoleStream;

  /// No description provided for @admRoleUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get admRoleUpload;

  /// No description provided for @admRoleJukebox.
  ///
  /// In en, this message translates to:
  /// **'Jukebox'**
  String get admRoleJukebox;

  /// No description provided for @admRoleChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get admRoleChat;

  /// No description provided for @admRoleCoverArt.
  ///
  /// In en, this message translates to:
  /// **'Cover art'**
  String get admRoleCoverArt;

  /// No description provided for @admPasswordRequiredToCreateUser.
  ///
  /// In en, this message translates to:
  /// **'Password is required to create a user.'**
  String get admPasswordRequiredToCreateUser;

  /// No description provided for @admCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'{label} copied to clipboard.'**
  String admCopiedToClipboard(String label);

  /// No description provided for @admCopyLabel.
  ///
  /// In en, this message translates to:
  /// **'Copy {label}'**
  String admCopyLabel(String label);

  /// No description provided for @admPasswordResetLinkReady.
  ///
  /// In en, this message translates to:
  /// **'Password reset link ready'**
  String get admPasswordResetLinkReady;

  /// No description provided for @admInviteLinkReady.
  ///
  /// In en, this message translates to:
  /// **'Invite link ready'**
  String get admInviteLinkReady;

  /// No description provided for @admResetLinkDescription.
  ///
  /// In en, this message translates to:
  /// **'Share this one-time link with {username} so they can set a new password.'**
  String admResetLinkDescription(String username);

  /// No description provided for @admInviteLinkDescription.
  ///
  /// In en, this message translates to:
  /// **'Share this one-time link with {username} so they can set their own password and sign in.'**
  String admInviteLinkDescription(String username);

  /// No description provided for @admWebSetupUrl.
  ///
  /// In en, this message translates to:
  /// **'Web setup URL'**
  String get admWebSetupUrl;

  /// No description provided for @admKikiteAppLink.
  ///
  /// In en, this message translates to:
  /// **'Kikite app link'**
  String get admKikiteAppLink;

  /// No description provided for @admSingleUseLinkExpires.
  ///
  /// In en, this message translates to:
  /// **'Single-use link · expires in 72 hours.'**
  String get admSingleUseLinkExpires;

  /// No description provided for @admDeleteUserConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{username}\"?'**
  String admDeleteUserConfirmTitle(String username);

  /// No description provided for @admDeleteUserConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Removes this account and its sessions/playlists from the server.'**
  String get admDeleteUserConfirmBody;

  /// No description provided for @admUsersCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Users ({count})'**
  String admUsersCountTitle(int count);

  /// No description provided for @admAddUser.
  ///
  /// In en, this message translates to:
  /// **'Add user'**
  String get admAddUser;

  /// No description provided for @admNoUsersReturned.
  ///
  /// In en, this message translates to:
  /// **'No users returned.'**
  String get admNoUsersReturned;

  /// No description provided for @admUserBadgeAdmin.
  ///
  /// In en, this message translates to:
  /// **'admin'**
  String get admUserBadgeAdmin;

  /// No description provided for @admUserBadgeUser.
  ///
  /// In en, this message translates to:
  /// **'user'**
  String get admUserBadgeUser;

  /// No description provided for @admMaxBitrateShort.
  ///
  /// In en, this message translates to:
  /// **'max {bitrate}k'**
  String admMaxBitrateShort(int bitrate);

  /// No description provided for @admLastSeenDate.
  ///
  /// In en, this message translates to:
  /// **'seen {date}'**
  String admLastSeenDate(String date);

  /// No description provided for @admEditUser.
  ///
  /// In en, this message translates to:
  /// **'Edit user'**
  String get admEditUser;

  /// No description provided for @admDeleteUser.
  ///
  /// In en, this message translates to:
  /// **'Delete user'**
  String get admDeleteUser;

  /// No description provided for @admCreateUser.
  ///
  /// In en, this message translates to:
  /// **'Create user'**
  String get admCreateUser;

  /// No description provided for @admEditUsername.
  ///
  /// In en, this message translates to:
  /// **'Edit {username}'**
  String admEditUsername(String username);

  /// No description provided for @admSendInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Send one-time invite link'**
  String get admSendInviteLink;

  /// No description provided for @admSendInviteLinkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'User sets their own password (uncheck to set a manual password)'**
  String get admSendInviteLinkSubtitle;

  /// No description provided for @admNewPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'New password (leave blank to keep)'**
  String get admNewPasswordHint;

  /// No description provided for @admGeneratePasswordResetLink.
  ///
  /// In en, this message translates to:
  /// **'Generate password reset link'**
  String get admGeneratePasswordResetLink;

  /// No description provided for @admEmailOptional.
  ///
  /// In en, this message translates to:
  /// **'Email (optional)'**
  String get admEmailOptional;

  /// No description provided for @admMaxBitrateKbpsHint.
  ///
  /// In en, this message translates to:
  /// **'Max bitrate kbps (0 = unlimited)'**
  String get admMaxBitrateKbpsHint;

  /// No description provided for @admPermissionsHeader.
  ///
  /// In en, this message translates to:
  /// **'PERMISSIONS'**
  String get admPermissionsHeader;

  /// No description provided for @admLibrariesHeader.
  ///
  /// In en, this message translates to:
  /// **'LIBRARIES'**
  String get admLibrariesHeader;

  /// No description provided for @admCreateAndGenerateLink.
  ///
  /// In en, this message translates to:
  /// **'Create & generate link'**
  String get admCreateAndGenerateLink;

  /// No description provided for @admKeyLabelRequired.
  ///
  /// In en, this message translates to:
  /// **'Key label is required.'**
  String get admKeyLabelRequired;

  /// No description provided for @admCopyApiKeyNow.
  ///
  /// In en, this message translates to:
  /// **'Copy your API key now (shown once):'**
  String get admCopyApiKeyNow;

  /// No description provided for @admCreateApiKey.
  ///
  /// In en, this message translates to:
  /// **'Create API key'**
  String get admCreateApiKey;

  /// No description provided for @admApiKeyLabelHint.
  ///
  /// In en, this message translates to:
  /// **'Kikite Web'**
  String get admApiKeyLabelHint;

  /// No description provided for @admCurrentUser.
  ///
  /// In en, this message translates to:
  /// **'Current user'**
  String get admCurrentUser;

  /// No description provided for @admNeverExpires.
  ///
  /// In en, this message translates to:
  /// **'Never expires'**
  String get admNeverExpires;

  /// No description provided for @admExpiry30Days.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get admExpiry30Days;

  /// No description provided for @admExpiry90Days.
  ///
  /// In en, this message translates to:
  /// **'90 days'**
  String get admExpiry90Days;

  /// No description provided for @admExpiry1Year.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get admExpiry1Year;

  /// No description provided for @admGenerateKey.
  ///
  /// In en, this message translates to:
  /// **'Generate key'**
  String get admGenerateKey;

  /// No description provided for @admActiveKeysCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Active keys ({count})'**
  String admActiveKeysCountTitle(int count);

  /// No description provided for @admNoApiKeysCreated.
  ///
  /// In en, this message translates to:
  /// **'No API keys created.'**
  String get admNoApiKeysCreated;

  /// No description provided for @admKeyCreatedDate.
  ///
  /// In en, this message translates to:
  /// **'created {date}'**
  String admKeyCreatedDate(String date);

  /// No description provided for @admKeyExpiresDate.
  ///
  /// In en, this message translates to:
  /// **'expires {date}'**
  String admKeyExpiresDate(String date);

  /// No description provided for @admKeyNoExpiry.
  ///
  /// In en, this message translates to:
  /// **'no expiry'**
  String get admKeyNoExpiry;

  /// No description provided for @admRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get admRevoke;

  /// No description provided for @admClearTranscodeCacheConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear transcode cache?'**
  String get admClearTranscodeCacheConfirmTitle;

  /// No description provided for @admClearTranscodeCacheConfirmBodyWithStats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This will remove 1 cached transcode file ({size}) from the server.} other{This will remove {count} cached transcode files ({size}) from the server.}}'**
  String admClearTranscodeCacheConfirmBodyWithStats(int count, String size);

  /// No description provided for @admClearTranscodeCacheConfirmBodyDefault.
  ///
  /// In en, this message translates to:
  /// **'This will remove all cached transcoded audio files from the server.'**
  String get admClearTranscodeCacheConfirmBodyDefault;

  /// No description provided for @admClearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear Cache'**
  String get admClearCache;

  /// No description provided for @admClearedTranscodeCacheSnackbar.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Cleared 1 cached transcode file.} other{Cleared {count} cached transcode files.}}'**
  String admClearedTranscodeCacheSnackbar(int count);

  /// No description provided for @admFailedToClearCache.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear cache: {error}'**
  String admFailedToClearCache(String error);

  /// No description provided for @admTranscodeProfilesCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Transcode profiles ({count})'**
  String admTranscodeProfilesCountTitle(int count);

  /// No description provided for @admNewProfile.
  ///
  /// In en, this message translates to:
  /// **'New profile'**
  String get admNewProfile;

  /// No description provided for @admNoProfilesReturned.
  ///
  /// In en, this message translates to:
  /// **'No profiles returned.'**
  String get admNoProfilesReturned;

  /// No description provided for @admTranscodeProfileBitrateTitle.
  ///
  /// In en, this message translates to:
  /// **'{format} · {bitrate} kbps'**
  String admTranscodeProfileBitrateTitle(String format, int bitrate);

  /// No description provided for @admTranscodeProfileLosslessTitle.
  ///
  /// In en, this message translates to:
  /// **'{format} · Lossless / Copy'**
  String admTranscodeProfileLosslessTitle(String format);

  /// No description provided for @admProfileBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'{id} · built-in'**
  String admProfileBuiltIn(String id);

  /// No description provided for @admProfileCustom.
  ///
  /// In en, this message translates to:
  /// **'{id} · custom'**
  String admProfileCustom(String id);

  /// No description provided for @admDeleteProfile.
  ///
  /// In en, this message translates to:
  /// **'Delete profile'**
  String get admDeleteProfile;

  /// No description provided for @admUserClientOverridesCountTitle.
  ///
  /// In en, this message translates to:
  /// **'User & client overrides ({count})'**
  String admUserClientOverridesCountTitle(int count);

  /// No description provided for @admAddOverride.
  ///
  /// In en, this message translates to:
  /// **'Add override'**
  String get admAddOverride;

  /// No description provided for @admNoOverridesConfigured.
  ///
  /// In en, this message translates to:
  /// **'No per-user or per-client transcode overrides configured.'**
  String get admNoOverridesConfigured;

  /// No description provided for @admAllClients.
  ///
  /// In en, this message translates to:
  /// **'All clients'**
  String get admAllClients;

  /// No description provided for @admTranscodeOverrideFormatBitrate.
  ///
  /// In en, this message translates to:
  /// **'{format} @ {bitrate} kbps'**
  String admTranscodeOverrideFormatBitrate(String format, int bitrate);

  /// No description provided for @admTranscodeCacheFfmpegStatus.
  ///
  /// In en, this message translates to:
  /// **'Transcode Cache & FFmpeg Status'**
  String get admTranscodeCacheFfmpegStatus;

  /// No description provided for @admRefreshTranscodeStats.
  ///
  /// In en, this message translates to:
  /// **'Refresh transcode stats'**
  String get admRefreshTranscodeStats;

  /// No description provided for @admClearTranscodeCache.
  ///
  /// In en, this message translates to:
  /// **'Clear Transcode Cache'**
  String get admClearTranscodeCache;

  /// No description provided for @admTranscodeStatsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Transcode stats unavailable: {error}'**
  String admTranscodeStatsUnavailable(String error);

  /// No description provided for @admNoTranscodeCacheData.
  ///
  /// In en, this message translates to:
  /// **'No transcode cache data returned.'**
  String get admNoTranscodeCacheData;

  /// No description provided for @admAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get admAvailable;

  /// No description provided for @admUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get admUnavailable;

  /// No description provided for @admFfmpegPath.
  ///
  /// In en, this message translates to:
  /// **'FFmpeg path'**
  String get admFfmpegPath;

  /// No description provided for @admCachedFiles.
  ///
  /// In en, this message translates to:
  /// **'Cached files'**
  String get admCachedFiles;

  /// No description provided for @admCacheDiskUsage.
  ///
  /// In en, this message translates to:
  /// **'Cache disk usage'**
  String get admCacheDiskUsage;

  /// No description provided for @admMaxConcurrentJobs.
  ///
  /// In en, this message translates to:
  /// **'Max concurrent jobs'**
  String get admMaxConcurrentJobs;

  /// No description provided for @admCacheDirectory.
  ///
  /// In en, this message translates to:
  /// **'Cache directory'**
  String get admCacheDirectory;

  /// No description provided for @admCreateTranscodeProfile.
  ///
  /// In en, this message translates to:
  /// **'Create transcode profile'**
  String get admCreateTranscodeProfile;

  /// No description provided for @admBitrateKbpsCopyHint.
  ///
  /// In en, this message translates to:
  /// **'Bitrate kbps (0 = copy / lossless)'**
  String get admBitrateKbpsCopyHint;

  /// No description provided for @admSetUserClientOverride.
  ///
  /// In en, this message translates to:
  /// **'Set user/client override'**
  String get admSetUserClientOverride;

  /// No description provided for @admClientNameBlankHint.
  ///
  /// In en, this message translates to:
  /// **'Client name (blank = all clients)'**
  String get admClientNameBlankHint;

  /// No description provided for @admClientNameExampleHint.
  ///
  /// In en, this message translates to:
  /// **'Kikite Mobile'**
  String get admClientNameExampleHint;

  /// No description provided for @admBitrateKbpsLabel.
  ///
  /// In en, this message translates to:
  /// **'Bitrate kbps'**
  String get admBitrateKbpsLabel;

  /// No description provided for @admSaveOverride.
  ///
  /// In en, this message translates to:
  /// **'Save override'**
  String get admSaveOverride;

  /// No description provided for @admSettingsAppliedLive.
  ///
  /// In en, this message translates to:
  /// **'Settings applied live.'**
  String get admSettingsAppliedLive;

  /// No description provided for @admSavedAndAppliedLive.
  ///
  /// In en, this message translates to:
  /// **'Saved and applied live.'**
  String get admSavedAndAppliedLive;

  /// No description provided for @admChangesApplyLiveNotice.
  ///
  /// In en, this message translates to:
  /// **'Changes apply live immediately without restarting Onzoku.'**
  String get admChangesApplyLiveNotice;

  /// No description provided for @admSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get admSaveChanges;

  /// No description provided for @admPublicAccess.
  ///
  /// In en, this message translates to:
  /// **'Public access'**
  String get admPublicAccess;

  /// No description provided for @admPublicUrl.
  ///
  /// In en, this message translates to:
  /// **'Public URL'**
  String get admPublicUrl;

  /// No description provided for @admPublicUrlSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used for Discord cover art, Listen-Along links, public shares, and invites — even when you connect over a local IP.'**
  String get admPublicUrlSubtitle;

  /// No description provided for @admFederation.
  ///
  /// In en, this message translates to:
  /// **'Federation'**
  String get admFederation;

  /// No description provided for @admEnableFederation.
  ///
  /// In en, this message translates to:
  /// **'Enable federation'**
  String get admEnableFederation;

  /// No description provided for @admEnableFederationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow federated listening sessions and cross-server track streaming. Refreshes server capabilities automatically.'**
  String get admEnableFederationSubtitle;

  /// No description provided for @admFederationEnabledLive.
  ///
  /// In en, this message translates to:
  /// **'Federation enabled live.'**
  String get admFederationEnabledLive;

  /// No description provided for @admFederationDisabledLive.
  ///
  /// In en, this message translates to:
  /// **'Federation disabled live.'**
  String get admFederationDisabledLive;

  /// No description provided for @admAllowPrivateLanPeers.
  ///
  /// In en, this message translates to:
  /// **'Allow private / LAN peers'**
  String get admAllowPrivateLanPeers;

  /// No description provided for @admAllowPrivateLanPeersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permit federation requests to RFC1918, loopback, and local network addresses'**
  String get admAllowPrivateLanPeersSubtitle;

  /// No description provided for @admPrivatePeerPolicyUpdatedLive.
  ///
  /// In en, this message translates to:
  /// **'Private peer policy updated live.'**
  String get admPrivatePeerPolicyUpdatedLive;

  /// No description provided for @admFederationCacheSizeMb.
  ///
  /// In en, this message translates to:
  /// **'Federation cache size (MB)'**
  String get admFederationCacheSizeMb;

  /// No description provided for @admFederationCacheSizeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Disk cache budget for proxied remote tracks and cover art (10–10240 MB)'**
  String get admFederationCacheSizeSubtitle;

  /// No description provided for @admLibraryScannerAndWatcher.
  ///
  /// In en, this message translates to:
  /// **'Library scanner & watcher'**
  String get admLibraryScannerAndWatcher;

  /// No description provided for @admWatchLibraryFolders.
  ///
  /// In en, this message translates to:
  /// **'Watch library folders'**
  String get admWatchLibraryFolders;

  /// No description provided for @admWatchLibraryFoldersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically detect new, modified, or removed audio files on disk'**
  String get admWatchLibraryFoldersSubtitle;

  /// No description provided for @admFolderWatcherEnabledLive.
  ///
  /// In en, this message translates to:
  /// **'Folder watcher enabled live.'**
  String get admFolderWatcherEnabledLive;

  /// No description provided for @admFolderWatcherDisabledLive.
  ///
  /// In en, this message translates to:
  /// **'Folder watcher disabled live.'**
  String get admFolderWatcherDisabledLive;

  /// No description provided for @admWatchDebounceSeconds.
  ///
  /// In en, this message translates to:
  /// **'Watch debounce (seconds)'**
  String get admWatchDebounceSeconds;

  /// No description provided for @admWatchDebounceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Wait time after filesystem events settle before triggering an incremental scan (1–300 s)'**
  String get admWatchDebounceSubtitle;

  /// No description provided for @admPeriodicScanInterval.
  ///
  /// In en, this message translates to:
  /// **'Periodic scan interval'**
  String get admPeriodicScanInterval;

  /// No description provided for @admPeriodicScanIntervalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Go duration string such as 30m, 6h, or 24h (leave empty or 0 to disable)'**
  String get admPeriodicScanIntervalSubtitle;

  /// No description provided for @admPeriodicScanIntervalHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 6h'**
  String get admPeriodicScanIntervalHint;

  /// No description provided for @admComputeReplayGain.
  ///
  /// In en, this message translates to:
  /// **'Compute ReplayGain during scan'**
  String get admComputeReplayGain;

  /// No description provided for @admComputeReplayGainSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Calculate loudness tags automatically for tracks missing ReplayGain metadata'**
  String get admComputeReplayGainSubtitle;

  /// No description provided for @admReplayGainSettingAppliedLive.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain scan setting applied live.'**
  String get admReplayGainSettingAppliedLive;

  /// No description provided for @admUploadsAndDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Uploads & diagnostics'**
  String get admUploadsAndDiagnostics;

  /// No description provided for @admUploadFolder.
  ///
  /// In en, this message translates to:
  /// **'Upload folder'**
  String get admUploadFolder;

  /// No description provided for @admUploadFolderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Server directory path where uploaded audio files and archives are stored'**
  String get admUploadFolderSubtitle;

  /// No description provided for @admLogLevel.
  ///
  /// In en, this message translates to:
  /// **'Log level'**
  String get admLogLevel;

  /// No description provided for @admLogLevelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Runtime verbosity for server logs and the live Logs tab'**
  String get admLogLevelSubtitle;

  /// No description provided for @admLogLevelDebug.
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get admLogLevelDebug;

  /// No description provided for @admLogLevelInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get admLogLevelInfo;

  /// No description provided for @admLogLevelWarn.
  ///
  /// In en, this message translates to:
  /// **'Warn'**
  String get admLogLevelWarn;

  /// No description provided for @admLogLevelSetTo.
  ///
  /// In en, this message translates to:
  /// **'Log level set to {level}.'**
  String admLogLevelSetTo(String level);

  /// No description provided for @admUninstallSonicTitle.
  ///
  /// In en, this message translates to:
  /// **'Uninstall Sonic Analyzer?'**
  String get admUninstallSonicTitle;

  /// No description provided for @admUninstallSonicBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the server-managed Sonic Analyzer virtual environment. Your music library files will not be touched.'**
  String get admUninstallSonicBody;

  /// No description provided for @admUninstall.
  ///
  /// In en, this message translates to:
  /// **'Uninstall'**
  String get admUninstall;

  /// No description provided for @admSonicUninstalled.
  ///
  /// In en, this message translates to:
  /// **'Sonic Analyzer uninstalled.'**
  String get admSonicUninstalled;

  /// No description provided for @admParallelWorkersUpdated.
  ///
  /// In en, this message translates to:
  /// **'Parallel workers updated to {count}.'**
  String admParallelWorkersUpdated(int count);

  /// No description provided for @admInstallingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Installing…'**
  String get admInstallingEllipsis;

  /// No description provided for @admAnalyzingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Analyzing…'**
  String get admAnalyzingEllipsis;

  /// No description provided for @admInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get admInstalled;

  /// No description provided for @admNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get admNotInstalled;

  /// No description provided for @admSonicAnalyzer.
  ///
  /// In en, this message translates to:
  /// **'Sonic Analyzer'**
  String get admSonicAnalyzer;

  /// No description provided for @admSonicAnalyzerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Extracts tempo, energy, brightness, moods, and acoustic fingerprints across your library.'**
  String get admSonicAnalyzerSubtitle;

  /// No description provided for @admRefreshStatus.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get admRefreshStatus;

  /// No description provided for @admStatusAndActions.
  ///
  /// In en, this message translates to:
  /// **'Status & actions'**
  String get admStatusAndActions;

  /// No description provided for @admStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get admStatus;

  /// No description provided for @admMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get admMissing;

  /// No description provided for @admTracksAnalyzedProgress.
  ///
  /// In en, this message translates to:
  /// **'{analyzed} / {total} tracks analyzed'**
  String admTracksAnalyzedProgress(String analyzed, String total);

  /// No description provided for @admInstallingSonicVenv.
  ///
  /// In en, this message translates to:
  /// **'Installing Sonic Analyzer in server virtual environment…'**
  String get admInstallingSonicVenv;

  /// No description provided for @admMissingServerDepsSonic.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Missing server dependency: {deps}. Install on the server to enable Sonic Analyzer.} other{Missing server dependencies: {deps}. Install on the server to enable Sonic Analyzer.}}'**
  String admMissingServerDepsSonic(int count, String deps);

  /// No description provided for @admSonicInstallStarted.
  ///
  /// In en, this message translates to:
  /// **'Sonic Analyzer installation started.'**
  String get admSonicInstallStarted;

  /// No description provided for @admInstallSonicAnalyzer.
  ///
  /// In en, this message translates to:
  /// **'Install Sonic Analyzer'**
  String get admInstallSonicAnalyzer;

  /// No description provided for @admSonicAnalysisStopped.
  ///
  /// In en, this message translates to:
  /// **'Sonic analysis stopped.'**
  String get admSonicAnalysisStopped;

  /// No description provided for @admStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get admStop;

  /// No description provided for @admSonicAnalysisStarted.
  ///
  /// In en, this message translates to:
  /// **'Sonic analysis started.'**
  String get admSonicAnalysisStarted;

  /// No description provided for @admAnalyzeNew.
  ///
  /// In en, this message translates to:
  /// **'Analyze New'**
  String get admAnalyzeNew;

  /// No description provided for @admFullSonicReanalysisStarted.
  ///
  /// In en, this message translates to:
  /// **'Full sonic re-analysis started.'**
  String get admFullSonicReanalysisStarted;

  /// No description provided for @admReanalyzeAll.
  ///
  /// In en, this message translates to:
  /// **'Re-analyze All'**
  String get admReanalyzeAll;

  /// No description provided for @admConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Configuration'**
  String get admConfiguration;

  /// No description provided for @admAutoAnalyzeAfterScan.
  ///
  /// In en, this message translates to:
  /// **'Auto-analyze after scan'**
  String get admAutoAnalyzeAfterScan;

  /// No description provided for @admAutoAnalyzeAfterScanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically extract sonic features for new tracks when a library scan finishes.'**
  String get admAutoAnalyzeAfterScanSubtitle;

  /// No description provided for @admAutoAnalyzeEnabled.
  ///
  /// In en, this message translates to:
  /// **'Auto-analyze after scan enabled.'**
  String get admAutoAnalyzeEnabled;

  /// No description provided for @admAutoAnalyzeDisabled.
  ///
  /// In en, this message translates to:
  /// **'Auto-analyze after scan disabled.'**
  String get admAutoAnalyzeDisabled;

  /// No description provided for @admParallelWorkers.
  ///
  /// In en, this message translates to:
  /// **'Parallel workers'**
  String get admParallelWorkers;

  /// No description provided for @admParallelWorkersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Concurrent analyzer processes used during library runs.'**
  String get admParallelWorkersSubtitle;

  /// No description provided for @admWorkersOfCores.
  ///
  /// In en, this message translates to:
  /// **'{max, plural, =1{{active} of 1 core} other{{active} of {max} cores}}'**
  String admWorkersOfCores(int max, int active);

  /// No description provided for @admDecreaseWorkers.
  ///
  /// In en, this message translates to:
  /// **'Decrease workers'**
  String get admDecreaseWorkers;

  /// No description provided for @admIncreaseWorkers.
  ///
  /// In en, this message translates to:
  /// **'Increase workers'**
  String get admIncreaseWorkers;

  /// No description provided for @admPerLibrarySonicStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Per-library Sonic stats & analysis'**
  String get admPerLibrarySonicStatsTitle;

  /// No description provided for @admSonicStatsSummaryWithProgress.
  ///
  /// In en, this message translates to:
  /// **'{analyzed} / {total} tracks analyzed ({percent}%). Detailed BPM, energy, mood distribution, and per-library analysis live in Onzoku Manager → Sonic.'**
  String admSonicStatsSummaryWithProgress(
    String analyzed,
    String total,
    int percent,
  );

  /// No description provided for @admSonicStatsSummaryDefault.
  ///
  /// In en, this message translates to:
  /// **'Detailed BPM, energy, mood distribution, and per-library analysis live in Onzoku Manager → Sonic.'**
  String get admSonicStatsSummaryDefault;

  /// No description provided for @admOpenSonic.
  ///
  /// In en, this message translates to:
  /// **'Open Sonic'**
  String get admOpenSonic;

  /// No description provided for @admInstallLog.
  ///
  /// In en, this message translates to:
  /// **'Install log'**
  String get admInstallLog;

  /// No description provided for @admUninstallBeetsTitle.
  ///
  /// In en, this message translates to:
  /// **'Uninstall Beets Tagger?'**
  String get admUninstallBeetsTitle;

  /// No description provided for @admUninstallBeetsBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the server-managed Beets virtual environment. Your music library files will not be touched.'**
  String get admUninstallBeetsBody;

  /// No description provided for @admTaggerSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Tagger settings saved'**
  String get admTaggerSettingsSaved;

  /// No description provided for @admBeetsBackend.
  ///
  /// In en, this message translates to:
  /// **'Beets Backend'**
  String get admBeetsBackend;

  /// No description provided for @admRefreshTagger.
  ///
  /// In en, this message translates to:
  /// **'Refresh tagger'**
  String get admRefreshTagger;

  /// No description provided for @admPython3Ready.
  ///
  /// In en, this message translates to:
  /// **'Python 3 Ready'**
  String get admPython3Ready;

  /// No description provided for @admPython3Missing.
  ///
  /// In en, this message translates to:
  /// **'Python 3 Missing'**
  String get admPython3Missing;

  /// No description provided for @admFpcalcReady.
  ///
  /// In en, this message translates to:
  /// **'fpcalc Ready'**
  String get admFpcalcReady;

  /// No description provided for @admFpcalcMissing.
  ///
  /// In en, this message translates to:
  /// **'fpcalc Missing'**
  String get admFpcalcMissing;

  /// No description provided for @admInstallingBeetsEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Installing Beets…'**
  String get admInstallingBeetsEllipsis;

  /// No description provided for @admBeetsVersion.
  ///
  /// In en, this message translates to:
  /// **'Beets {version}'**
  String admBeetsVersion(String version);

  /// No description provided for @admBeetsInstalled.
  ///
  /// In en, this message translates to:
  /// **'Beets Installed'**
  String get admBeetsInstalled;

  /// No description provided for @admBeetsNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Beets Not Installed'**
  String get admBeetsNotInstalled;

  /// No description provided for @admInstallingBeetsVenv.
  ///
  /// In en, this message translates to:
  /// **'Installing Beets in server virtual environment…'**
  String get admInstallingBeetsVenv;

  /// No description provided for @admWorkingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Working…'**
  String get admWorkingEllipsis;

  /// No description provided for @admUninstallBeets.
  ///
  /// In en, this message translates to:
  /// **'Uninstall Beets'**
  String get admUninstallBeets;

  /// No description provided for @admInstallBeets.
  ///
  /// In en, this message translates to:
  /// **'Install Beets'**
  String get admInstallBeets;

  /// No description provided for @admTaggerSettings.
  ///
  /// In en, this message translates to:
  /// **'Tagger Settings'**
  String get admTaggerSettings;

  /// No description provided for @admAutoTagUploads.
  ///
  /// In en, this message translates to:
  /// **'Auto-tag uploads'**
  String get admAutoTagUploads;

  /// No description provided for @admAutoTagUploadsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically identify newly uploaded tracks with Beets'**
  String get admAutoTagUploadsSubtitle;

  /// No description provided for @admAlwaysReview.
  ///
  /// In en, this message translates to:
  /// **'Always review'**
  String get admAlwaysReview;

  /// No description provided for @admAlwaysReviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hold all matches in the review queue before writing tags'**
  String get admAlwaysReviewSubtitle;

  /// No description provided for @admOrganizeFiles.
  ///
  /// In en, this message translates to:
  /// **'Organize files'**
  String get admOrganizeFiles;

  /// No description provided for @admOrganizeFilesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rename and move files using the path template on apply'**
  String get admOrganizeFilesSubtitle;

  /// No description provided for @admFetchCoverArt.
  ///
  /// In en, this message translates to:
  /// **'Fetch cover art'**
  String get admFetchCoverArt;

  /// No description provided for @admFetchCoverArtSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Download and embed album artwork when available'**
  String get admFetchCoverArtSubtitle;

  /// No description provided for @admAcoustIdFingerprinting.
  ///
  /// In en, this message translates to:
  /// **'AcoustID fingerprinting'**
  String get admAcoustIdFingerprinting;

  /// No description provided for @admAcoustIdFingerprintingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use fpcalc acoustic fingerprints for untagged audio'**
  String get admAcoustIdFingerprintingSubtitle;

  /// No description provided for @admPathTemplate.
  ///
  /// In en, this message translates to:
  /// **'Path template'**
  String get admPathTemplate;

  /// No description provided for @admPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get admPreview;

  /// No description provided for @admLibraryTaggingReviewQueue.
  ///
  /// In en, this message translates to:
  /// **'Library Tagging & Review Queue'**
  String get admLibraryTaggingReviewQueue;

  /// No description provided for @admLibraryTaggingReviewQueueBody.
  ///
  /// In en, this message translates to:
  /// **'Review queued Beets matches and edit song, album, or artist tags in Onzoku Manager → Tagging.'**
  String get admLibraryTaggingReviewQueueBody;

  /// No description provided for @admDownloadedOnzokuLog.
  ///
  /// In en, this message translates to:
  /// **'Downloaded onzoku.log'**
  String get admDownloadedOnzokuLog;

  /// No description provided for @admSavedLogsToPath.
  ///
  /// In en, this message translates to:
  /// **'Saved logs to {path}'**
  String admSavedLogsToPath(String path);

  /// No description provided for @admLogDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Log download failed: {error}'**
  String admLogDownloadFailed(String error);

  /// No description provided for @admFilterTextHint.
  ///
  /// In en, this message translates to:
  /// **'Filter text…'**
  String get admFilterTextHint;

  /// No description provided for @admRefreshLogs.
  ///
  /// In en, this message translates to:
  /// **'Refresh logs'**
  String get admRefreshLogs;

  /// No description provided for @admNoMatchingLogEntries.
  ///
  /// In en, this message translates to:
  /// **'No matching log entries.'**
  String get admNoMatchingLogEntries;

  /// No description provided for @admLogRingBufferFooter.
  ///
  /// In en, this message translates to:
  /// **'Ring buffer capacity: {capacity} lines · showing {showing}'**
  String admLogRingBufferFooter(int capacity, int showing);

  /// No description provided for @admMgrUploadLabel.
  ///
  /// In en, this message translates to:
  /// **'Uploads & Ingest'**
  String get admMgrUploadLabel;

  /// No description provided for @admMgrUploadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upload audio files, archives & import into your library'**
  String get admMgrUploadSubtitle;

  /// No description provided for @admMgrUploadDescription.
  ///
  /// In en, this message translates to:
  /// **'Upload music files or archives directly to your Onzoku server and route them through your library or Beets tagging pipeline.'**
  String get admMgrUploadDescription;

  /// No description provided for @admMgrTaggingLabel.
  ///
  /// In en, this message translates to:
  /// **'Tagging & Beets'**
  String get admMgrTaggingLabel;

  /// No description provided for @admMgrTaggingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Beets review queue, per-track diffs & library tag editor'**
  String get admMgrTaggingSubtitle;

  /// No description provided for @admMgrTaggingDescription.
  ///
  /// In en, this message translates to:
  /// **'Review matched Beets candidates with full per-track tag diffs, auto-tag imports, and edit metadata across songs, albums, and artists.'**
  String get admMgrTaggingDescription;

  /// No description provided for @admMgrSonicLabel.
  ///
  /// In en, this message translates to:
  /// **'Sonic Analysis'**
  String get admMgrSonicLabel;

  /// No description provided for @admMgrSonicSubtitle.
  ///
  /// In en, this message translates to:
  /// **'96-dim audio embeddings, mood/BPM stats & library analysis'**
  String get admMgrSonicSubtitle;

  /// No description provided for @admMgrSonicDescription.
  ///
  /// In en, this message translates to:
  /// **'Inspect library acoustic coverage (mood, BPM, energy, brightness) and run Sonic Similarity analysis.'**
  String get admMgrSonicDescription;

  /// No description provided for @admMgrLyricsLabel.
  ///
  /// In en, this message translates to:
  /// **'Lyrics & Sync'**
  String get admMgrLyricsLabel;

  /// No description provided for @admMgrLyricsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Provider priority, track lookup trace & synced lyrics editor'**
  String get admMgrLyricsSubtitle;

  /// No description provided for @admMgrLyricsDescription.
  ///
  /// In en, this message translates to:
  /// **'Configure Onzoku lyrics providers, inspect lookup traces, and edit word/line-synced lyrics.'**
  String get admMgrLyricsDescription;

  /// No description provided for @admMgrIntegrationsLabel.
  ///
  /// In en, this message translates to:
  /// **'Integrations'**
  String get admMgrIntegrationsLabel;

  /// No description provided for @admMgrIntegrationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'ListenBrainz scrobbling & MusicBrainz enrichment'**
  String get admMgrIntegrationsSubtitle;

  /// No description provided for @admMgrIntegrationsDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage server-side ListenBrainz scrobbling, feedback sync, and MusicBrainz metadata enrichment.'**
  String get admMgrIntegrationsDescription;

  /// No description provided for @admMgrDiscordLabel.
  ///
  /// In en, this message translates to:
  /// **'Discord Presence'**
  String get admMgrDiscordLabel;

  /// No description provided for @admMgrDiscordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Server-side Discord gateway rich presence'**
  String get admMgrDiscordSubtitle;

  /// No description provided for @admMgrDiscordDescription.
  ///
  /// In en, this message translates to:
  /// **'Broadcast playback from Onzoku directly to Discord without needing a desktop app open.'**
  String get admMgrDiscordDescription;

  /// No description provided for @admMgrApiKeysLabel.
  ///
  /// In en, this message translates to:
  /// **'API Keys'**
  String get admMgrApiKeysLabel;

  /// No description provided for @admMgrApiKeysSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Generate and revoke personal Onzoku API keys'**
  String get admMgrApiKeysSubtitle;

  /// No description provided for @admMgrApiKeysDescription.
  ///
  /// In en, this message translates to:
  /// **'Manage personal API keys for signing into Kikite clients, integrations, and automation.'**
  String get admMgrApiKeysDescription;

  /// No description provided for @admNotConnectedToOnzoku.
  ///
  /// In en, this message translates to:
  /// **'Not connected to an Onzoku server'**
  String get admNotConnectedToOnzoku;

  /// No description provided for @admNotConnectedToOnzokuSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect to an Onzoku server to access tagging, uploads, Sonic analysis, and server tools.'**
  String get admNotConnectedToOnzokuSubtitle;

  /// No description provided for @admReturnToKikite.
  ///
  /// In en, this message translates to:
  /// **'Return to Kikite'**
  String get admReturnToKikite;

  /// No description provided for @admBackToKikite.
  ///
  /// In en, this message translates to:
  /// **'Back to Kikite'**
  String get admBackToKikite;

  /// No description provided for @admBackToPlayer.
  ///
  /// In en, this message translates to:
  /// **'Back to Player'**
  String get admBackToPlayer;

  /// No description provided for @admUploadMusicFilesOrArchives.
  ///
  /// In en, this message translates to:
  /// **'Upload music files or archives'**
  String get admUploadMusicFilesOrArchives;

  /// No description provided for @admTargetLibrary.
  ///
  /// In en, this message translates to:
  /// **'Target library: {name}'**
  String admTargetLibrary(String name);

  /// No description provided for @admUploadMusicSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send audio files, folders, or zip/tar archives to Onzoku'**
  String get admUploadMusicSubtitle;

  /// No description provided for @admUploadNotEnabled.
  ///
  /// In en, this message translates to:
  /// **'Upload is not enabled for your account on this server'**
  String get admUploadNotEnabled;

  /// No description provided for @admReviewBeetsTaggingQueue.
  ///
  /// In en, this message translates to:
  /// **'Review Beets tagging queue'**
  String get admReviewBeetsTaggingQueue;

  /// No description provided for @admReviewBeetsTaggingQueueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Inspect incoming uploads, compare per-track tag diffs, and apply matches'**
  String get admReviewBeetsTaggingQueueSubtitle;

  /// No description provided for @admManagePersonalApiKeys.
  ///
  /// In en, this message translates to:
  /// **'Manage personal API keys'**
  String get admManagePersonalApiKeys;

  /// No description provided for @admManagePersonalApiKeysSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Generate and revoke API keys for signing into Kikite clients and integrations'**
  String get admManagePersonalApiKeysSubtitle;

  /// No description provided for @miscAcceptInvite.
  ///
  /// In en, this message translates to:
  /// **'Accept Invite'**
  String get miscAcceptInvite;

  /// No description provided for @miscActiveListenAlongTargetCode.
  ///
  /// In en, this message translates to:
  /// **'Active Listen-Along target (code: {code})'**
  String miscActiveListenAlongTargetCode(String code);

  /// No description provided for @miscActiveListenersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 active listener} other{{count} active listeners}}'**
  String miscActiveListenersCount(int count);

  /// No description provided for @miscActiveSessions.
  ///
  /// In en, this message translates to:
  /// **'Active sessions'**
  String get miscActiveSessions;

  /// No description provided for @miscAddHeader.
  ///
  /// In en, this message translates to:
  /// **'Add header'**
  String get miscAddHeader;

  /// No description provided for @miscAddToPlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get miscAddToPlaylistTitle;

  /// No description provided for @miscAddToQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to Queue'**
  String get miscAddToQueueTitle;

  /// No description provided for @miscAddedItemToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Added \"{name}\" to favorites'**
  String miscAddedItemToFavorites(String name);

  /// No description provided for @miscAdvancedNetworking.
  ///
  /// In en, this message translates to:
  /// **'Advanced networking'**
  String get miscAdvancedNetworking;

  /// No description provided for @miscAdvancedNetworkingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'LAN failover, custom headers, self-signed TLS'**
  String get miscAdvancedNetworkingSubtitle;

  /// No description provided for @miscAllLibraries.
  ///
  /// In en, this message translates to:
  /// **'All Libraries'**
  String get miscAllLibraries;

  /// No description provided for @miscAlwaysReadyTvTarget.
  ///
  /// In en, this message translates to:
  /// **'Always-Ready TV Target Session'**
  String get miscAlwaysReadyTvTarget;

  /// No description provided for @miscAlwaysReadyTvTargetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-advertise a solo Listen-Along session so phones can hand off to this TV'**
  String get miscAlwaysReadyTvTargetSubtitle;

  /// No description provided for @miscApiToken.
  ///
  /// In en, this message translates to:
  /// **'API Token'**
  String get miscApiToken;

  /// No description provided for @miscApiTokenHelp.
  ///
  /// In en, this message translates to:
  /// **'Recommended. Create an API key in your server settings; works across all endpoints.'**
  String get miscApiTokenHelp;

  /// No description provided for @miscApiTokenUpper.
  ///
  /// In en, this message translates to:
  /// **'API TOKEN'**
  String get miscApiTokenUpper;

  /// No description provided for @miscAppLogsTitle.
  ///
  /// In en, this message translates to:
  /// **'App Logs'**
  String get miscAppLogsTitle;

  /// No description provided for @miscApproveTv.
  ///
  /// In en, this message translates to:
  /// **'Approve TV'**
  String get miscApproveTv;

  /// No description provided for @miscApproveTvPairing.
  ///
  /// In en, this message translates to:
  /// **'Approve TV Pairing'**
  String get miscApproveTvPairing;

  /// No description provided for @miscApproving.
  ///
  /// In en, this message translates to:
  /// **'Approving…'**
  String get miscApproving;

  /// No description provided for @miscAudioUpper.
  ///
  /// In en, this message translates to:
  /// **'AUDIO'**
  String get miscAudioUpper;

  /// No description provided for @miscAuthenticationUpper.
  ///
  /// In en, this message translates to:
  /// **'AUTHENTICATION'**
  String get miscAuthenticationUpper;

  /// No description provided for @miscBookmarkNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Great guitar solo, resume chapter 3…'**
  String get miscBookmarkNoteHint;

  /// No description provided for @miscBookmarkSavedAt.
  ///
  /// In en, this message translates to:
  /// **'Bookmark saved at {position}'**
  String miscBookmarkSavedAt(String position);

  /// No description provided for @miscBookmarksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Resume tracks, audiobooks, and mixes right where you left off'**
  String get miscBookmarksSubtitle;

  /// No description provided for @miscBrowseDownloads.
  ///
  /// In en, this message translates to:
  /// **'Browse downloads'**
  String get miscBrowseDownloads;

  /// No description provided for @miscBrowseMusic.
  ///
  /// In en, this message translates to:
  /// **'Browse Music'**
  String get miscBrowseMusic;

  /// No description provided for @miscBulkAddedToFavorites.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 track to Favorites.} other{Added {count} tracks to Favorites.}}'**
  String miscBulkAddedToFavorites(int count);

  /// No description provided for @miscBulkAddedToQueue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 track to queue.} other{Added {count} tracks to queue.}}'**
  String miscBulkAddedToQueue(int count);

  /// No description provided for @miscBulkPlayingNext.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Playing 1 track next.} other{Playing {count} tracks next.}}'**
  String miscBulkPlayingNext(int count);

  /// No description provided for @miscBulkQueuedForDownload.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Queued 1 track for download.} other{Queued {count} tracks for download.}}'**
  String miscBulkQueuedForDownload(int count);

  /// No description provided for @miscBulkRemovedFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Removed 1 track from Favorites.} other{Removed {count} tracks from Favorites.}}'**
  String miscBulkRemovedFromFavorites(int count);

  /// No description provided for @miscCastAndAirPlay.
  ///
  /// In en, this message translates to:
  /// **'Cast & AirPlay'**
  String get miscCastAndAirPlay;

  /// No description provided for @miscCastPlaybackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cast playback to a speaker or TV'**
  String get miscCastPlaybackSubtitle;

  /// No description provided for @miscCastToDevice.
  ///
  /// In en, this message translates to:
  /// **'Cast to device'**
  String get miscCastToDevice;

  /// No description provided for @miscCastingActive.
  ///
  /// In en, this message translates to:
  /// **'Casting active'**
  String get miscCastingActive;

  /// No description provided for @miscCastingToDevice.
  ///
  /// In en, this message translates to:
  /// **'Casting to {deviceName}'**
  String miscCastingToDevice(String deviceName);

  /// No description provided for @miscClearLogsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get miscClearLogsTooltip;

  /// No description provided for @miscClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get miscClearSearch;

  /// No description provided for @miscClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get miscClearSelection;

  /// No description provided for @miscClearedRating.
  ///
  /// In en, this message translates to:
  /// **'Cleared rating'**
  String get miscClearedRating;

  /// No description provided for @miscClosePanel.
  ///
  /// In en, this message translates to:
  /// **'Close panel'**
  String get miscClosePanel;

  /// No description provided for @miscCodeExpiredUpper.
  ///
  /// In en, this message translates to:
  /// **'CODE EXPIRED'**
  String get miscCodeExpiredUpper;

  /// No description provided for @miscCompleteSetupAndSignIn.
  ///
  /// In en, this message translates to:
  /// **'Complete setup & sign in'**
  String get miscCompleteSetupAndSignIn;

  /// No description provided for @miscConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get miscConfirmPassword;

  /// No description provided for @miscConnectMusicServer.
  ///
  /// In en, this message translates to:
  /// **'Connect to a music server'**
  String get miscConnectMusicServer;

  /// No description provided for @miscConnectOnzokuServer.
  ///
  /// In en, this message translates to:
  /// **'Connect your Onzoku server'**
  String get miscConnectOnzokuServer;

  /// No description provided for @miscConnectServer.
  ///
  /// In en, this message translates to:
  /// **'Connect Server'**
  String get miscConnectServer;

  /// No description provided for @miscConnectedTapToManage.
  ///
  /// In en, this message translates to:
  /// **'Connected · Tap to manage'**
  String get miscConnectedTapToManage;

  /// No description provided for @miscConnectingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get miscConnectingEllipsis;

  /// No description provided for @miscConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed: {error}'**
  String miscConnectionFailed(String error);

  /// No description provided for @miscControllingDevice.
  ///
  /// In en, this message translates to:
  /// **'Controlling \"{deviceName}\"'**
  String miscControllingDevice(String deviceName);

  /// No description provided for @miscControllingRemote.
  ///
  /// In en, this message translates to:
  /// **'Controlling {deviceName}'**
  String miscControllingRemote(String deviceName);

  /// No description provided for @miscCopiedAllLogsCount.
  ///
  /// In en, this message translates to:
  /// **'Copied {count} log(s) to clipboard'**
  String miscCopiedAllLogsCount(int count);

  /// No description provided for @miscCopiedFilteredLogsCount.
  ///
  /// In en, this message translates to:
  /// **'Copied {count} {level} log(s) to clipboard'**
  String miscCopiedFilteredLogsCount(int count, String level);

  /// No description provided for @miscCopiedLogEntry.
  ///
  /// In en, this message translates to:
  /// **'Copied log entry to clipboard'**
  String get miscCopiedLogEntry;

  /// No description provided for @miscCopiedShareUrl.
  ///
  /// In en, this message translates to:
  /// **'Copied share URL: {url}'**
  String miscCopiedShareUrl(String url);

  /// No description provided for @miscCopyAllLogsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy all logs'**
  String get miscCopyAllLogsTooltip;

  /// No description provided for @miscCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get miscCopyCode;

  /// No description provided for @miscCopyEntry.
  ///
  /// In en, this message translates to:
  /// **'Copy entry'**
  String get miscCopyEntry;

  /// No description provided for @miscCopyFilteredLogsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy {level} logs'**
  String miscCopyFilteredLogsTooltip(String level);

  /// No description provided for @miscCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get miscCopyLink;

  /// No description provided for @miscCouldNotAccessDocumentsFolder.
  ///
  /// In en, this message translates to:
  /// **'Could not access Documents folder: {error}'**
  String miscCouldNotAccessDocumentsFolder(String error);

  /// No description provided for @miscCouldNotDeleteBookmark.
  ///
  /// In en, this message translates to:
  /// **'Could not delete bookmark: {error}'**
  String miscCouldNotDeleteBookmark(String error);

  /// No description provided for @miscCouldNotLoadAlbumTracks.
  ///
  /// In en, this message translates to:
  /// **'Could not load album tracks: {error}'**
  String miscCouldNotLoadAlbumTracks(String error);

  /// No description provided for @miscCouldNotLoadArtist.
  ///
  /// In en, this message translates to:
  /// **'Could not load artist: {error}'**
  String miscCouldNotLoadArtist(String error);

  /// No description provided for @miscCouldNotLoadFromServer.
  ///
  /// In en, this message translates to:
  /// **'Could not load from server'**
  String get miscCouldNotLoadFromServer;

  /// No description provided for @miscCouldNotLoadHandoffTrack.
  ///
  /// In en, this message translates to:
  /// **'Could not load track from handoff link.'**
  String get miscCouldNotLoadHandoffTrack;

  /// No description provided for @miscCouldNotLoadHomeFeed.
  ///
  /// In en, this message translates to:
  /// **'Could not load Home feed: {error}'**
  String miscCouldNotLoadHomeFeed(String error);

  /// No description provided for @miscCouldNotLoadLibrary.
  ///
  /// In en, this message translates to:
  /// **'Could not load library: {error}'**
  String miscCouldNotLoadLibrary(String error);

  /// No description provided for @miscCouldNotLoadPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Could not load playlist: {error}'**
  String miscCouldNotLoadPlaylist(String error);

  /// No description provided for @miscCouldNotOpenFolderPicker.
  ///
  /// In en, this message translates to:
  /// **'Could not open folder picker: {error}'**
  String miscCouldNotOpenFolderPicker(String error);

  /// No description provided for @miscCouldNotPlayTrack.
  ///
  /// In en, this message translates to:
  /// **'Could not play track: {error}'**
  String miscCouldNotPlayTrack(String error);

  /// No description provided for @miscCouldNotSaveBookmark.
  ///
  /// In en, this message translates to:
  /// **'Could not save bookmark: {error}'**
  String miscCouldNotSaveBookmark(String error);

  /// No description provided for @miscCouldNotStartTvPairing.
  ///
  /// In en, this message translates to:
  /// **'Could not start TV pairing: {error}'**
  String miscCouldNotStartTvPairing(String error);

  /// No description provided for @miscCouldNotUpdateFavorite.
  ///
  /// In en, this message translates to:
  /// **'Could not update favorite: {error}'**
  String miscCouldNotUpdateFavorite(String error);

  /// No description provided for @miscCouldNotUpdateFavorites.
  ///
  /// In en, this message translates to:
  /// **'Could not update favorites: {error}'**
  String miscCouldNotUpdateFavorites(String error);

  /// No description provided for @miscCurrentSession.
  ///
  /// In en, this message translates to:
  /// **'Current session'**
  String get miscCurrentSession;

  /// No description provided for @miscCustomHttpHeadersHelp.
  ///
  /// In en, this message translates to:
  /// **'Optional proxy auth headers such as CF-Access-Client-Id and CF-Access-Client-Secret.'**
  String get miscCustomHttpHeadersHelp;

  /// No description provided for @miscCustomHttpHeadersUpper.
  ///
  /// In en, this message translates to:
  /// **'CUSTOM HTTP HEADERS'**
  String get miscCustomHttpHeadersUpper;

  /// No description provided for @miscDeleteBookmark.
  ///
  /// In en, this message translates to:
  /// **'Delete bookmark'**
  String get miscDeleteBookmark;

  /// No description provided for @miscDeviceFallback.
  ///
  /// In en, this message translates to:
  /// **'device'**
  String get miscDeviceFallback;

  /// No description provided for @miscDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get miscDevices;

  /// No description provided for @miscDiscNumberUpper.
  ///
  /// In en, this message translates to:
  /// **'DISC {disc}'**
  String miscDiscNumberUpper(int disc);

  /// No description provided for @miscDiscography.
  ///
  /// In en, this message translates to:
  /// **'Discography'**
  String get miscDiscography;

  /// No description provided for @miscDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get miscDismiss;

  /// No description provided for @miscDownloadFormatAac192.
  ///
  /// In en, this message translates to:
  /// **'AAC · 192 kbps'**
  String get miscDownloadFormatAac192;

  /// No description provided for @miscDownloadFormatAac192Subtitle.
  ///
  /// In en, this message translates to:
  /// **'192 kbps AAC (.m4a)'**
  String get miscDownloadFormatAac192Subtitle;

  /// No description provided for @miscDownloadFormatAac256.
  ///
  /// In en, this message translates to:
  /// **'AAC · 256 kbps'**
  String get miscDownloadFormatAac256;

  /// No description provided for @miscDownloadFormatAac256Subtitle.
  ///
  /// In en, this message translates to:
  /// **'256 kbps AAC (.m4a)'**
  String get miscDownloadFormatAac256Subtitle;

  /// No description provided for @miscDownloadFormatFlac.
  ///
  /// In en, this message translates to:
  /// **'FLAC · Lossless'**
  String get miscDownloadFormatFlac;

  /// No description provided for @miscDownloadFormatFlacSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lossless FLAC transcode'**
  String get miscDownloadFormatFlacSubtitle;

  /// No description provided for @miscDownloadFormatMp3Kbps128.
  ///
  /// In en, this message translates to:
  /// **'MP3 · 128 kbps'**
  String get miscDownloadFormatMp3Kbps128;

  /// No description provided for @miscDownloadFormatMp3Kbps128Subtitle.
  ///
  /// In en, this message translates to:
  /// **'128 kbps MP3 for smaller downloads'**
  String get miscDownloadFormatMp3Kbps128Subtitle;

  /// No description provided for @miscDownloadFormatMp3Kbps192.
  ///
  /// In en, this message translates to:
  /// **'MP3 · 192 kbps'**
  String get miscDownloadFormatMp3Kbps192;

  /// No description provided for @miscDownloadFormatMp3Kbps192Subtitle.
  ///
  /// In en, this message translates to:
  /// **'192 kbps MP3'**
  String get miscDownloadFormatMp3Kbps192Subtitle;

  /// No description provided for @miscDownloadFormatMp3Kbps320.
  ///
  /// In en, this message translates to:
  /// **'MP3 · 320 kbps'**
  String get miscDownloadFormatMp3Kbps320;

  /// No description provided for @miscDownloadFormatMp3Kbps320Subtitle.
  ///
  /// In en, this message translates to:
  /// **'320 kbps MP3 for maximum compatibility'**
  String get miscDownloadFormatMp3Kbps320Subtitle;

  /// No description provided for @miscDownloadFormatOpus128.
  ///
  /// In en, this message translates to:
  /// **'OPUS · 128 kbps'**
  String get miscDownloadFormatOpus128;

  /// No description provided for @miscDownloadFormatOpus128Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Compact 128 kbps Opus for smaller offline storage'**
  String get miscDownloadFormatOpus128Subtitle;

  /// No description provided for @miscDownloadFormatOpus192.
  ///
  /// In en, this message translates to:
  /// **'OPUS · 192 kbps'**
  String get miscDownloadFormatOpus192;

  /// No description provided for @miscDownloadFormatOpus192Subtitle.
  ///
  /// In en, this message translates to:
  /// **'High-efficiency 192 kbps Opus'**
  String get miscDownloadFormatOpus192Subtitle;

  /// No description provided for @miscDownloadFormatOpus256.
  ///
  /// In en, this message translates to:
  /// **'OPUS · 256 kbps'**
  String get miscDownloadFormatOpus256;

  /// No description provided for @miscDownloadFormatOpus256Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Near-transparent 256 kbps Opus'**
  String get miscDownloadFormatOpus256Subtitle;

  /// No description provided for @miscDownloadFormatOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original (Lossless / Source)'**
  String get miscDownloadFormatOriginal;

  /// No description provided for @miscDownloadFormatOriginalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save the original source file without transcoding'**
  String get miscDownloadFormatOriginalSubtitle;

  /// No description provided for @miscDownloadFormatSameAsStreaming.
  ///
  /// In en, this message translates to:
  /// **'Same as streaming quality'**
  String get miscDownloadFormatSameAsStreaming;

  /// No description provided for @miscDownloadFormatSameAsStreamingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Follow your active streaming quality setting'**
  String get miscDownloadFormatSameAsStreamingSubtitle;

  /// No description provided for @miscEditShareLower.
  ///
  /// In en, this message translates to:
  /// **'Edit share'**
  String get miscEditShareLower;

  /// No description provided for @miscEmailOptional.
  ///
  /// In en, this message translates to:
  /// **'Email (optional)'**
  String get miscEmailOptional;

  /// No description provided for @miscEnterCodeToApproveUpper.
  ///
  /// In en, this message translates to:
  /// **'ENTER THIS CODE TO APPROVE'**
  String get miscEnterCodeToApproveUpper;

  /// No description provided for @miscEnterCredentialsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your credentials to start listening.'**
  String get miscEnterCredentialsSubtitle;

  /// No description provided for @miscEnterNewPasswordToReplace.
  ///
  /// In en, this message translates to:
  /// **'Enter new password to replace'**
  String get miscEnterNewPasswordToReplace;

  /// No description provided for @miscEnterOnzokuServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Please enter your Onzoku server URL.'**
  String get miscEnterOnzokuServerUrl;

  /// No description provided for @miscEnterSharePassword.
  ///
  /// In en, this message translates to:
  /// **'Enter the share password to listen.'**
  String get miscEnterSharePassword;

  /// No description provided for @miscEnterValidServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid server URL (e.g. https://music.example.com)'**
  String get miscEnterValidServerUrl;

  /// No description provided for @miscExitMiniPlayer.
  ///
  /// In en, this message translates to:
  /// **'Exit mini-player'**
  String get miscExitMiniPlayer;

  /// No description provided for @miscExitTvModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Return to the standard Kikite interface'**
  String get miscExitTvModeSubtitle;

  /// No description provided for @miscExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get miscExpired;

  /// No description provided for @miscExpiresDate.
  ///
  /// In en, this message translates to:
  /// **'Expires {date}'**
  String miscExpiresDate(String date);

  /// No description provided for @miscExpiresIn.
  ///
  /// In en, this message translates to:
  /// **'Expires in {countdown}'**
  String miscExpiresIn(String countdown);

  /// No description provided for @miscExternalLinkApiKeyPrompt.
  ///
  /// In en, this message translates to:
  /// **'An external link wants to sign you into this server using an API key:'**
  String get miscExternalLinkApiKeyPrompt;

  /// No description provided for @miscFailedToConnectPairedKey.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect with paired key: {error}'**
  String miscFailedToConnectPairedKey(String error);

  /// No description provided for @miscFailedToDeleteShare.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete share: {error}'**
  String miscFailedToDeleteShare(String error);

  /// No description provided for @miscFailedToSaveLogs.
  ///
  /// In en, this message translates to:
  /// **'Failed to save logs: {error}'**
  String miscFailedToSaveLogs(String error);

  /// No description provided for @miscFailedToSetRating.
  ///
  /// In en, this message translates to:
  /// **'Failed to set rating: {error}'**
  String miscFailedToSetRating(String error);

  /// No description provided for @miscFailedToShareLogs.
  ///
  /// In en, this message translates to:
  /// **'Failed to share logs: {error}'**
  String miscFailedToShareLogs(String error);

  /// No description provided for @miscFailedToUpdateShare.
  ///
  /// In en, this message translates to:
  /// **'Failed to update share: {error}'**
  String miscFailedToUpdateShare(String error);

  /// No description provided for @miscFavoriteAlbums.
  ///
  /// In en, this message translates to:
  /// **'Favorite Albums'**
  String get miscFavoriteAlbums;

  /// No description provided for @miscFavoriteArtists.
  ///
  /// In en, this message translates to:
  /// **'Favorite Artists'**
  String get miscFavoriteArtists;

  /// No description provided for @miscFavoriteSongs.
  ///
  /// In en, this message translates to:
  /// **'Favorite Songs'**
  String get miscFavoriteSongs;

  /// No description provided for @miscFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get miscFieldRequired;

  /// No description provided for @miscFilterByMusicLibrary.
  ///
  /// In en, this message translates to:
  /// **'Filter by music library'**
  String get miscFilterByMusicLibrary;

  /// No description provided for @miscFullPlayer.
  ///
  /// In en, this message translates to:
  /// **'Full player'**
  String get miscFullPlayer;

  /// No description provided for @miscGenerateCode.
  ///
  /// In en, this message translates to:
  /// **'Generate Code'**
  String get miscGenerateCode;

  /// No description provided for @miscGenerateNewCode.
  ///
  /// In en, this message translates to:
  /// **'Generate New Code'**
  String get miscGenerateNewCode;

  /// No description provided for @miscGeneratingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Generating...'**
  String get miscGeneratingEllipsis;

  /// No description provided for @miscGoOnline.
  ///
  /// In en, this message translates to:
  /// **'Go online'**
  String get miscGoOnline;

  /// No description provided for @miscGoToKikite.
  ///
  /// In en, this message translates to:
  /// **'Go to Kikite'**
  String get miscGoToKikite;

  /// No description provided for @miscGuestCouldNotJoin.
  ///
  /// In en, this message translates to:
  /// **'Could not join guest session.'**
  String get miscGuestCouldNotJoin;

  /// No description provided for @miscGuestDisplayNameHint.
  ///
  /// In en, this message translates to:
  /// **'Your name in the session'**
  String get miscGuestDisplayNameHint;

  /// No description provided for @miscGuestEnterJoinCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the session join code.'**
  String get miscGuestEnterJoinCode;

  /// No description provided for @miscGuestEnterServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter the Onzoku server URL.'**
  String get miscGuestEnterServerUrl;

  /// No description provided for @miscGuestHostLabel.
  ///
  /// In en, this message translates to:
  /// **'Guest · {host}'**
  String miscGuestHostLabel(String host);

  /// No description provided for @miscGuestListenAlongCount.
  ///
  /// In en, this message translates to:
  /// **'Guest Listen-Along ({countLabel})'**
  String miscGuestListenAlongCount(String countLabel);

  /// No description provided for @miscGuestShareMode.
  ///
  /// In en, this message translates to:
  /// **'Guest share mode'**
  String get miscGuestShareMode;

  /// No description provided for @miscHeaderName.
  ///
  /// In en, this message translates to:
  /// **'Header name'**
  String get miscHeaderName;

  /// No description provided for @miscHidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get miscHidePassword;

  /// No description provided for @miscHideQr.
  ///
  /// In en, this message translates to:
  /// **'Hide QR'**
  String get miscHideQr;

  /// No description provided for @miscHideQueueLyricsPanelShortcut.
  ///
  /// In en, this message translates to:
  /// **'Hide Queue & Lyrics panel (Q)'**
  String get miscHideQueueLyricsPanelShortcut;

  /// No description provided for @miscHistoryUnavailableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your server does not expose getScrobbles.view. Connect to a server with scrobble history enabled.'**
  String get miscHistoryUnavailableSubtitle;

  /// No description provided for @miscHistoryUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Listening History unavailable'**
  String get miscHistoryUnavailableTitle;

  /// No description provided for @miscImplicitSessionHint.
  ///
  /// In en, this message translates to:
  /// **'Implicit session on this device · share or join from another device anytime'**
  String get miscImplicitSessionHint;

  /// No description provided for @miscIncorrectPasswordRetry.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password. Please try again.'**
  String get miscIncorrectPasswordRetry;

  /// No description provided for @miscInvalidPairingPayload.
  ///
  /// In en, this message translates to:
  /// **'Server returned an invalid pairing payload.'**
  String get miscInvalidPairingPayload;

  /// No description provided for @miscInvalidServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Invalid server URL'**
  String get miscInvalidServerUrl;

  /// No description provided for @miscInviteAssignedAccount.
  ///
  /// In en, this message translates to:
  /// **'Assigned account: {username}'**
  String miscInviteAssignedAccount(String username);

  /// No description provided for @miscInviteChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking invite link…'**
  String get miscInviteChecking;

  /// No description provided for @miscInviteEnterNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter a new password.'**
  String get miscInviteEnterNewPassword;

  /// No description provided for @miscInviteInvalidDefault.
  ///
  /// In en, this message translates to:
  /// **'This invite link is invalid, expired, or has already been used.'**
  String get miscInviteInvalidDefault;

  /// No description provided for @miscInviteLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load invite: {error}'**
  String miscInviteLoadError(String error);

  /// No description provided for @miscInvitePasswordResetFor.
  ///
  /// In en, this message translates to:
  /// **'Password reset for {username}'**
  String miscInvitePasswordResetFor(String username);

  /// No description provided for @miscInvitePasswordsMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get miscInvitePasswordsMismatch;

  /// No description provided for @miscInviteResetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get miscInviteResetPasswordTitle;

  /// No description provided for @miscInviteServerUrlMissing.
  ///
  /// In en, this message translates to:
  /// **'Server URL is missing from this invite link. Enter your Onzoku server URL below to continue.'**
  String get miscInviteServerUrlMissing;

  /// No description provided for @miscInviteSetupAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your account'**
  String get miscInviteSetupAccountTitle;

  /// No description provided for @miscInviteSetupFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to complete setup: {error}'**
  String miscInviteSetupFailed(String error);

  /// No description provided for @miscInviteUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Invite link unavailable'**
  String get miscInviteUnavailable;

  /// No description provided for @miscInviteUsernameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Username cannot be empty.'**
  String get miscInviteUsernameEmpty;

  /// No description provided for @miscJoinCodeHelpFederated.
  ///
  /// In en, this message translates to:
  /// **'Accepts CODE or CODE@server.example.com for federated servers.'**
  String get miscJoinCodeHelpFederated;

  /// No description provided for @miscJoinCodeHelpGuest.
  ///
  /// In en, this message translates to:
  /// **'Enter CODE@server.example.com to join a remote Onzoku Listen-Along as a temporary guest.'**
  String get miscJoinCodeHelpGuest;

  /// No description provided for @miscJoinCodeHintFederated.
  ///
  /// In en, this message translates to:
  /// **'K7M9P2 or K7M9P2@server.example.com'**
  String get miscJoinCodeHintFederated;

  /// No description provided for @miscJoinListenAlongGuest.
  ///
  /// In en, this message translates to:
  /// **'Join a Listen-Along as Guest'**
  String get miscJoinListenAlongGuest;

  /// No description provided for @miscJoinWithCode.
  ///
  /// In en, this message translates to:
  /// **'Join with code'**
  String get miscJoinWithCode;

  /// No description provided for @miscKeepCurrentExpiryDate.
  ///
  /// In en, this message translates to:
  /// **'Keep current ({date})'**
  String miscKeepCurrentExpiryDate(String date);

  /// No description provided for @miscKeepCurrentExpiryNever.
  ///
  /// In en, this message translates to:
  /// **'Keep current (Never)'**
  String get miscKeepCurrentExpiryNever;

  /// No description provided for @miscKikiteDocuments.
  ///
  /// In en, this message translates to:
  /// **'Kikite Documents'**
  String get miscKikiteDocuments;

  /// No description provided for @miscKikiteTv.
  ///
  /// In en, this message translates to:
  /// **'Kikite TV'**
  String get miscKikiteTv;

  /// No description provided for @miscKikiteUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Kikite v{version} is available'**
  String miscKikiteUpdateAvailable(String version);

  /// No description provided for @miscLegacyUpAuth.
  ///
  /// In en, this message translates to:
  /// **'Legacy u/p auth'**
  String get miscLegacyUpAuth;

  /// No description provided for @miscLegacyUpAuthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only for older Subsonic servers without token support'**
  String get miscLegacyUpAuthSubtitle;

  /// No description provided for @miscLibraryFolderFallback.
  ///
  /// In en, this message translates to:
  /// **'Library {id}'**
  String miscLibraryFolderFallback(String id);

  /// No description provided for @miscListenerCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 listener} other{{count} listeners}}'**
  String miscListenerCount(int count);

  /// No description provided for @miscListeningCount.
  ///
  /// In en, this message translates to:
  /// **'{count} listening'**
  String miscListeningCount(int count);

  /// No description provided for @miscListeningHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your recently played tracks in chronological order'**
  String get miscListeningHistorySubtitle;

  /// No description provided for @miscListeningHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Listening History'**
  String get miscListeningHistoryTitle;

  /// No description provided for @miscListeningTogetherCount.
  ///
  /// In en, this message translates to:
  /// **'Listening together ({countLabel})'**
  String miscListeningTogetherCount(String countLabel);

  /// No description provided for @miscLiveActivitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Active listeners across this server right now'**
  String get miscLiveActivitySubtitle;

  /// No description provided for @miscLiveActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Live Server Activity'**
  String get miscLiveActivityTitle;

  /// No description provided for @miscLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get miscLoadMore;

  /// No description provided for @miscLocalBadge.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get miscLocalBadge;

  /// No description provided for @miscLocalFoldersOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Local folders on this device'**
  String get miscLocalFoldersOnDevice;

  /// No description provided for @miscLocalLanUrlHelp.
  ///
  /// In en, this message translates to:
  /// **'Used automatically when reachable on your local network; fails back to the primary URL otherwise.'**
  String get miscLocalLanUrlHelp;

  /// No description provided for @miscLocalLanUrlOptionalUpper.
  ///
  /// In en, this message translates to:
  /// **'LOCAL LAN URL (OPTIONAL)'**
  String get miscLocalLanUrlOptionalUpper;

  /// No description provided for @miscLogLevelAllLower.
  ///
  /// In en, this message translates to:
  /// **'all'**
  String get miscLogLevelAllLower;

  /// No description provided for @miscLogLevelErrorLower.
  ///
  /// In en, this message translates to:
  /// **'error'**
  String get miscLogLevelErrorLower;

  /// No description provided for @miscLogLevelWarn.
  ///
  /// In en, this message translates to:
  /// **'Warn'**
  String get miscLogLevelWarn;

  /// No description provided for @miscLogLevelWarnLower.
  ///
  /// In en, this message translates to:
  /// **'warn'**
  String get miscLogLevelWarnLower;

  /// No description provided for @miscLogsFileTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Log / Text files'**
  String get miscLogsFileTypeLabel;

  /// No description provided for @miscLogsShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Kikite App Logs'**
  String get miscLogsShareSubject;

  /// No description provided for @miscLyricsEditor.
  ///
  /// In en, this message translates to:
  /// **'Lyrics Editor'**
  String get miscLyricsEditor;

  /// No description provided for @miscManageLocalFolders.
  ///
  /// In en, this message translates to:
  /// **'Manage local folders'**
  String get miscManageLocalFolders;

  /// No description provided for @miscManualLogin.
  ///
  /// In en, this message translates to:
  /// **'Manual Login'**
  String get miscManualLogin;

  /// No description provided for @miscMaximize.
  ///
  /// In en, this message translates to:
  /// **'Maximize'**
  String get miscMaximize;

  /// No description provided for @miscMiniPlayerAlwaysOnTop.
  ///
  /// In en, this message translates to:
  /// **'Mini-player (always on top)'**
  String get miscMiniPlayerAlwaysOnTop;

  /// No description provided for @miscMinimize.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get miscMinimize;

  /// No description provided for @miscMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get miscMoreActions;

  /// No description provided for @miscMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get miscMoreOptions;

  /// No description provided for @miscMusicServerFallback.
  ///
  /// In en, this message translates to:
  /// **'Music Server'**
  String get miscMusicServerFallback;

  /// No description provided for @miscNameUpper.
  ///
  /// In en, this message translates to:
  /// **'NAME'**
  String get miscNameUpper;

  /// No description provided for @miscNetworkMobileData.
  ///
  /// In en, this message translates to:
  /// **'Mobile Data'**
  String get miscNetworkMobileData;

  /// No description provided for @miscNetworkWifiEthernet.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi / Ethernet'**
  String get miscNetworkWifiEthernet;

  /// No description provided for @miscNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get miscNewPassword;

  /// No description provided for @miscNewPasswordKeepBlank.
  ///
  /// In en, this message translates to:
  /// **'New password (leave blank to keep)'**
  String get miscNewPasswordKeepBlank;

  /// No description provided for @miscNextTrackLower.
  ///
  /// In en, this message translates to:
  /// **'Next track'**
  String get miscNextTrackLower;

  /// No description provided for @miscNoActiveListenersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When someone on this server starts playing music, they will show up here.'**
  String get miscNoActiveListenersSubtitle;

  /// No description provided for @miscNoActiveListenersTitle.
  ///
  /// In en, this message translates to:
  /// **'No active listeners right now'**
  String get miscNoActiveListenersTitle;

  /// No description provided for @miscNoActiveServerConnected.
  ///
  /// In en, this message translates to:
  /// **'No active server connected.'**
  String get miscNoActiveServerConnected;

  /// No description provided for @miscNoActiveSessionsHint.
  ///
  /// In en, this message translates to:
  /// **'Start playing on any device to create a live listening session automatically, or join one with a code below.'**
  String get miscNoActiveSessionsHint;

  /// No description provided for @miscNoActiveShares.
  ///
  /// In en, this message translates to:
  /// **'No active shares yet. Right-click any track, album, or playlist to share.'**
  String get miscNoActiveShares;

  /// No description provided for @miscNoAlbumsFound.
  ///
  /// In en, this message translates to:
  /// **'No albums found'**
  String get miscNoAlbumsFound;

  /// No description provided for @miscNoArtistsFound.
  ///
  /// In en, this message translates to:
  /// **'No artists found'**
  String get miscNoArtistsFound;

  /// No description provided for @miscNoBookmarksHint.
  ///
  /// In en, this message translates to:
  /// **'Use \"Save Bookmark…\" from the Now Playing menu to save your current playback position.'**
  String get miscNoBookmarksHint;

  /// No description provided for @miscNoBookmarksYet.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks saved yet'**
  String get miscNoBookmarksYet;

  /// No description provided for @miscNoFavoritesYet.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get miscNoFavoritesYet;

  /// No description provided for @miscNoFolderSelected.
  ///
  /// In en, this message translates to:
  /// **'No folder selected. You can add folders anytime in Settings.'**
  String get miscNoFolderSelected;

  /// No description provided for @miscNoInternetOfflineBanner.
  ///
  /// In en, this message translates to:
  /// **'No internet connection — offline mode'**
  String get miscNoInternetOfflineBanner;

  /// No description provided for @miscNoListeningHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Tracks you listen to will appear here with timestamps.'**
  String get miscNoListeningHistoryHint;

  /// No description provided for @miscNoListeningHistoryYet.
  ///
  /// In en, this message translates to:
  /// **'No listening history yet'**
  String get miscNoListeningHistoryYet;

  /// No description provided for @miscNoLogEntries.
  ///
  /// In en, this message translates to:
  /// **'No log entries'**
  String get miscNoLogEntries;

  /// No description provided for @miscNoMatchesForQuery.
  ///
  /// In en, this message translates to:
  /// **'No matches for \"{query}\".'**
  String miscNoMatchesForQuery(String query);

  /// No description provided for @miscNoPlaylistsFound.
  ///
  /// In en, this message translates to:
  /// **'No playlists found'**
  String get miscNoPlaylistsFound;

  /// No description provided for @miscNoPlaylistsYet.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet'**
  String get miscNoPlaylistsYet;

  /// No description provided for @miscNoServersSavedPairAbove.
  ///
  /// In en, this message translates to:
  /// **'No servers saved yet. Pair a server above.'**
  String get miscNoServersSavedPairAbove;

  /// No description provided for @miscNoteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get miscNoteOptional;

  /// No description provided for @miscNothingPlayingTvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick an album, playlist, or song to start listening on your TV.'**
  String get miscNothingPlayingTvSubtitle;

  /// No description provided for @miscNothingPlayingYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing yet'**
  String get miscNothingPlayingYet;

  /// No description provided for @miscOfflineModeActiveBanner.
  ///
  /// In en, this message translates to:
  /// **'Offline mode active — playing from local downloads'**
  String get miscOfflineModeActiveBanner;

  /// No description provided for @miscOledBurnInPixelShift.
  ///
  /// In en, this message translates to:
  /// **'OLED Burn-In Pixel Shift'**
  String get miscOledBurnInPixelShift;

  /// No description provided for @miscOledBurnInPixelShiftSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Subtly drift Now Playing elements while screensaver is active'**
  String get miscOledBurnInPixelShiftSubtitle;

  /// No description provided for @miscOnlyContinueIfTrusted.
  ///
  /// In en, this message translates to:
  /// **'Only continue if you opened this link yourself and trust this server.'**
  String get miscOnlyContinueIfTrusted;

  /// No description provided for @miscOnzokuServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Onzoku Server URL'**
  String get miscOnzokuServerUrl;

  /// No description provided for @miscOpenApp.
  ///
  /// In en, this message translates to:
  /// **'Open app'**
  String get miscOpenApp;

  /// No description provided for @miscOpenInKikite.
  ///
  /// In en, this message translates to:
  /// **'Open in Kikite'**
  String get miscOpenInKikite;

  /// No description provided for @miscOpenLocalMode.
  ///
  /// In en, this message translates to:
  /// **'Open Local Mode'**
  String get miscOpenLocalMode;

  /// No description provided for @miscOtherActiveSessions.
  ///
  /// In en, this message translates to:
  /// **'Other active sessions'**
  String get miscOtherActiveSessions;

  /// No description provided for @miscPairApproveError.
  ///
  /// In en, this message translates to:
  /// **'Could not approve pairing code: {error}'**
  String miscPairApproveError(String error);

  /// No description provided for @miscPairApproveSignInFirst.
  ///
  /// In en, this message translates to:
  /// **'Sign in to an Onzoku server first to approve this TV.'**
  String get miscPairApproveSignInFirst;

  /// No description provided for @miscPairApproveSuccess.
  ///
  /// In en, this message translates to:
  /// **'TV paired! You can return to your TV now.'**
  String get miscPairApproveSuccess;

  /// No description provided for @miscPairNewServer.
  ///
  /// In en, this message translates to:
  /// **'Pair New Server'**
  String get miscPairNewServer;

  /// No description provided for @miscPairSwitchServer.
  ///
  /// In en, this message translates to:
  /// **'Pair / Switch Server'**
  String get miscPairSwitchServer;

  /// No description provided for @miscPairTv.
  ///
  /// In en, this message translates to:
  /// **'Pair TV'**
  String get miscPairTv;

  /// No description provided for @miscPairTvDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Pair TV / Device'**
  String get miscPairTvDeviceTitle;

  /// No description provided for @miscPairTvNow.
  ///
  /// In en, this message translates to:
  /// **'Pair TV Now'**
  String get miscPairTvNow;

  /// No description provided for @miscPairTvPromptSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pair this TV with a quick QR scan or 6-digit code.'**
  String get miscPairTvPromptSubtitle;

  /// No description provided for @miscPairTvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR code on your phone or enter the code in your browser — no TV typing required.'**
  String get miscPairTvSubtitle;

  /// No description provided for @miscPairTvWithOnzoku.
  ///
  /// In en, this message translates to:
  /// **'Pair TV with Onzoku'**
  String get miscPairTvWithOnzoku;

  /// No description provided for @miscPairingApprovedConnecting.
  ///
  /// In en, this message translates to:
  /// **'Pairing approved! Connecting TV...'**
  String get miscPairingApprovedConnecting;

  /// No description provided for @miscPairingMissingApiKey.
  ///
  /// In en, this message translates to:
  /// **'Pairing approved, but server did not return an API key.'**
  String get miscPairingMissingApiKey;

  /// No description provided for @miscPasswordProtected.
  ///
  /// In en, this message translates to:
  /// **'Password protected'**
  String get miscPasswordProtected;

  /// No description provided for @miscPasteApiKey.
  ///
  /// In en, this message translates to:
  /// **'Paste API key'**
  String get miscPasteApiKey;

  /// No description provided for @miscPlayAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Play All'**
  String get miscPlayAllTitle;

  /// No description provided for @miscPlayInInstalledApp.
  ///
  /// In en, this message translates to:
  /// **'Play in the installed app'**
  String get miscPlayInInstalledApp;

  /// No description provided for @miscPlayNextTitle.
  ///
  /// In en, this message translates to:
  /// **'Play Next'**
  String get miscPlayNextTitle;

  /// No description provided for @miscPlayingAudio.
  ///
  /// In en, this message translates to:
  /// **'Playing audio'**
  String get miscPlayingAudio;

  /// No description provided for @miscPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get miscPlaylist;

  /// No description provided for @miscPodcastChannelDeleted.
  ///
  /// In en, this message translates to:
  /// **'Podcast channel deleted'**
  String get miscPodcastChannelDeleted;

  /// No description provided for @miscPodcastCollapseEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Collapse episodes'**
  String get miscPodcastCollapseEpisodes;

  /// No description provided for @miscPodcastCouldNotDeleteChannel.
  ///
  /// In en, this message translates to:
  /// **'Could not delete channel: {error}'**
  String miscPodcastCouldNotDeleteChannel(String error);

  /// No description provided for @miscPodcastCouldNotDeleteEpisode.
  ///
  /// In en, this message translates to:
  /// **'Could not delete episode: {error}'**
  String miscPodcastCouldNotDeleteEpisode(String error);

  /// No description provided for @miscPodcastDeleteChannelBody.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\" and its server episodes?'**
  String miscPodcastDeleteChannelBody(String title);

  /// No description provided for @miscPodcastDownloadRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Download request failed: {error}'**
  String miscPodcastDownloadRequestFailed(String error);

  /// No description provided for @miscPodcastDownloadRequested.
  ///
  /// In en, this message translates to:
  /// **'Requested server download for \"{title}\"'**
  String miscPodcastDownloadRequested(String title);

  /// No description provided for @miscPodcastEpisodeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode} other{{count} episodes}}'**
  String miscPodcastEpisodeCount(int count);

  /// No description provided for @miscPodcastEpisodeDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted episode \"{title}\"'**
  String miscPodcastEpisodeDeleted(String title);

  /// No description provided for @miscPodcastInvalidRssUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http(s) RSS URL'**
  String get miscPodcastInvalidRssUrl;

  /// No description provided for @miscPodcastNoSubscriptionsHint.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to an RSS feed URL to browse and stream episodes.'**
  String get miscPodcastNoSubscriptionsHint;

  /// No description provided for @miscPodcastRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed: {error}'**
  String miscPodcastRefreshFailed(String error);

  /// No description provided for @miscPodcastRefreshRequested.
  ///
  /// In en, this message translates to:
  /// **'Podcast refresh requested on server'**
  String get miscPodcastRefreshRequested;

  /// No description provided for @miscPodcastShowEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Show episodes'**
  String get miscPodcastShowEpisodes;

  /// No description provided for @miscPodcastStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'completed'**
  String get miscPodcastStatusCompleted;

  /// No description provided for @miscPodcastStatusDownloading.
  ///
  /// In en, this message translates to:
  /// **'downloading'**
  String get miscPodcastStatusDownloading;

  /// No description provided for @miscPodcastStatusError.
  ///
  /// In en, this message translates to:
  /// **'error'**
  String get miscPodcastStatusError;

  /// No description provided for @miscPodcastStatusSkipped.
  ///
  /// In en, this message translates to:
  /// **'skipped'**
  String get miscPodcastStatusSkipped;

  /// No description provided for @miscPodcastSubscribeRssFeed.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to RSS Feed'**
  String get miscPodcastSubscribeRssFeed;

  /// No description provided for @miscPodcastSubscribed.
  ///
  /// In en, this message translates to:
  /// **'Subscribed to podcast feed'**
  String get miscPodcastSubscribed;

  /// No description provided for @miscPodcastSubscriptionFailed.
  ///
  /// In en, this message translates to:
  /// **'Subscription failed: {error}'**
  String miscPodcastSubscriptionFailed(String error);

  /// No description provided for @miscPodcastTabChannels.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get miscPodcastTabChannels;

  /// No description provided for @miscPodcastTabNewestEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Newest Episodes'**
  String get miscPodcastTabNewestEpisodes;

  /// No description provided for @miscPopularTracks.
  ///
  /// In en, this message translates to:
  /// **'Popular Tracks'**
  String get miscPopularTracks;

  /// No description provided for @miscPreviousTrackLower.
  ///
  /// In en, this message translates to:
  /// **'Previous track'**
  String get miscPreviousTrackLower;

  /// No description provided for @miscProtectShareWithPassword.
  ///
  /// In en, this message translates to:
  /// **'Protect share with a password'**
  String get miscProtectShareWithPassword;

  /// No description provided for @miscProtectedShare.
  ///
  /// In en, this message translates to:
  /// **'Protected Share'**
  String get miscProtectedShare;

  /// No description provided for @miscQrShort.
  ///
  /// In en, this message translates to:
  /// **'QR'**
  String get miscQrShort;

  /// No description provided for @miscQualityBalancedOpusLabel.
  ///
  /// In en, this message translates to:
  /// **'Balanced · 192 OPUS'**
  String get miscQualityBalancedOpusLabel;

  /// No description provided for @miscQualityBalancedOpusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'192 kbps Opus — high efficiency over bandwidth'**
  String get miscQualityBalancedOpusSubtitle;

  /// No description provided for @miscQualityDataSaverMp3Label.
  ///
  /// In en, this message translates to:
  /// **'Data Saver · 192 MP3'**
  String get miscQualityDataSaverMp3Label;

  /// No description provided for @miscQualityDataSaverMp3Subtitle.
  ///
  /// In en, this message translates to:
  /// **'192 kbps MP3 for slower connections'**
  String get miscQualityDataSaverMp3Subtitle;

  /// No description provided for @miscQualityHighMp3Label.
  ///
  /// In en, this message translates to:
  /// **'High · 320 MP3'**
  String get miscQualityHighMp3Label;

  /// No description provided for @miscQualityHighMp3Subtitle.
  ///
  /// In en, this message translates to:
  /// **'320 kbps MP3 transcode for broad compatibility'**
  String get miscQualityHighMp3Subtitle;

  /// No description provided for @miscQualityMaxLabel.
  ///
  /// In en, this message translates to:
  /// **'Max (Original)'**
  String get miscQualityMaxLabel;

  /// No description provided for @miscQualityMaxSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stream original lossless or source file directly'**
  String get miscQualityMaxSubtitle;

  /// No description provided for @miscQueueIsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get miscQueueIsEmpty;

  /// No description provided for @miscQuickPick.
  ///
  /// In en, this message translates to:
  /// **'Quick Pick'**
  String get miscQuickPick;

  /// No description provided for @miscRadioAddStationTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Radio Station'**
  String get miscRadioAddStationTitle;

  /// No description provided for @miscRadioAddedStation.
  ///
  /// In en, this message translates to:
  /// **'Added station \"{name}\"'**
  String miscRadioAddedStation(String name);

  /// No description provided for @miscRadioCouldNotDeleteStation.
  ///
  /// In en, this message translates to:
  /// **'Could not delete station: {error}'**
  String miscRadioCouldNotDeleteStation(String error);

  /// No description provided for @miscRadioCouldNotSaveStation.
  ///
  /// In en, this message translates to:
  /// **'Could not save station: {error}'**
  String miscRadioCouldNotSaveStation(String error);

  /// No description provided for @miscRadioDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{name}\" from your internet radio stations?'**
  String miscRadioDeleteConfirmBody(String name);

  /// No description provided for @miscRadioDeleteStationTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete station'**
  String get miscRadioDeleteStationTooltip;

  /// No description provided for @miscRadioDeletedStation.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\"'**
  String miscRadioDeletedStation(String name);

  /// No description provided for @miscRadioEditStationTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Radio Station'**
  String get miscRadioEditStationTitle;

  /// No description provided for @miscRadioInvalidStreamUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http(s) stream URL'**
  String get miscRadioInvalidStreamUrl;

  /// No description provided for @miscRadioStationNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. SomaFM Groove Salad'**
  String get miscRadioStationNameHint;

  /// No description provided for @miscRadioUpdatedStation.
  ///
  /// In en, this message translates to:
  /// **'Updated station \"{name}\"'**
  String miscRadioUpdatedStation(String name);

  /// No description provided for @miscRateItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Rate \"{title}\"'**
  String miscRateItemTitle(String title);

  /// No description provided for @miscRateOutOfFive.
  ///
  /// In en, this message translates to:
  /// **'Rate {star} / 5'**
  String miscRateOutOfFive(int star);

  /// No description provided for @miscRatedOutOfFive.
  ///
  /// In en, this message translates to:
  /// **'Rated {rating} / 5'**
  String miscRatedOutOfFive(int rating);

  /// No description provided for @miscRecentlyAddedTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get miscRecentlyAddedTitle;

  /// No description provided for @miscRecentlyPlayedTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently Played'**
  String get miscRecentlyPlayedTitle;

  /// No description provided for @miscRefreshBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Refresh bookmarks'**
  String get miscRefreshBookmarks;

  /// No description provided for @miscRefreshHistoryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh history'**
  String get miscRefreshHistoryTooltip;

  /// No description provided for @miscRefreshLibrary.
  ///
  /// In en, this message translates to:
  /// **'Refresh library'**
  String get miscRefreshLibrary;

  /// No description provided for @miscRefreshLiveActivityTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh live activity'**
  String get miscRefreshLiveActivityTooltip;

  /// No description provided for @miscReleaseCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 release} other{{count} releases}}'**
  String miscReleaseCount(int count);

  /// No description provided for @miscRemoteControl.
  ///
  /// In en, this message translates to:
  /// **'Remote control'**
  String get miscRemoteControl;

  /// No description provided for @miscRemoteDeviceCount.
  ///
  /// In en, this message translates to:
  /// **'{count} remote'**
  String miscRemoteDeviceCount(int count);

  /// No description provided for @miscRemoveHeader.
  ///
  /// In en, this message translates to:
  /// **'Remove header'**
  String get miscRemoveHeader;

  /// No description provided for @miscRemoveLocalLibraryBody.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{name}\" from your saved libraries? Your audio files on disk will not be deleted.'**
  String miscRemoveLocalLibraryBody(String name);

  /// No description provided for @miscRemoveLocalMusicConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove Local Music?'**
  String get miscRemoveLocalMusicConfirm;

  /// No description provided for @miscRemoveLocalMusicProfile.
  ///
  /// In en, this message translates to:
  /// **'Remove Local Music profile'**
  String get miscRemoveLocalMusicProfile;

  /// No description provided for @miscRemoveSavedServerBody.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{name}\" ({url}) from your saved servers?'**
  String miscRemoveSavedServerBody(String name, String url);

  /// No description provided for @miscRemoveServer.
  ///
  /// In en, this message translates to:
  /// **'Remove server'**
  String get miscRemoveServer;

  /// No description provided for @miscRemoveServerConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove server?'**
  String get miscRemoveServerConfirm;

  /// No description provided for @miscRemovedBookmarkFor.
  ///
  /// In en, this message translates to:
  /// **'Removed bookmark for \"{title}\"'**
  String miscRemovedBookmarkFor(String title);

  /// No description provided for @miscRemovedItemFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Removed \"{name}\" from favorites'**
  String miscRemovedItemFromFavorites(String name);

  /// No description provided for @miscRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed'**
  String get miscRequestFailed;

  /// No description provided for @miscRequestingPairingCode.
  ///
  /// In en, this message translates to:
  /// **'Requesting pairing code...'**
  String get miscRequestingPairingCode;

  /// No description provided for @miscResetPasswordAndSignIn.
  ///
  /// In en, this message translates to:
  /// **'Reset password & sign in'**
  String get miscResetPasswordAndSignIn;

  /// No description provided for @miscRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get miscRestore;

  /// No description provided for @miscRetryNow.
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get miscRetryNow;

  /// No description provided for @miscRevokeShareConfirm.
  ///
  /// In en, this message translates to:
  /// **'Revoke the share link \"{label}\"? Anyone with the link will no longer be able to access it.'**
  String miscRevokeShareConfirm(String label);

  /// No description provided for @miscSaveAllLogsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Save all logs to file'**
  String get miscSaveAllLogsTooltip;

  /// No description provided for @miscSaveBookmarkTitle.
  ///
  /// In en, this message translates to:
  /// **'Save Bookmark'**
  String get miscSaveBookmarkTitle;

  /// No description provided for @miscSaveFilteredLogsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Save {level} logs to file'**
  String miscSaveFilteredLogsTooltip(String level);

  /// No description provided for @miscSavedLogsToPath.
  ///
  /// In en, this message translates to:
  /// **'Saved logs to {path}'**
  String miscSavedLogsToPath(String path);

  /// No description provided for @miscSavedPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Saved playlist \"{name}\"'**
  String miscSavedPlaylist(String name);

  /// No description provided for @miscSavingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get miscSavingEllipsis;

  /// No description provided for @miscScanWithKikiteJoin.
  ///
  /// In en, this message translates to:
  /// **'Scan with Kikite to join Listen-Along ({code})'**
  String miscScanWithKikiteJoin(String code);

  /// No description provided for @miscScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning'**
  String get miscScanning;

  /// No description provided for @miscScanningCount.
  ///
  /// In en, this message translates to:
  /// **'Scanning ({count})'**
  String miscScanningCount(int count);

  /// No description provided for @miscScanningFoldersEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Scanning folders…'**
  String get miscScanningFoldersEllipsis;

  /// No description provided for @miscScanningProgress.
  ///
  /// In en, this message translates to:
  /// **'Scanning ({processed}/{total})'**
  String miscScanningProgress(int processed, int total);

  /// No description provided for @miscScreensaverDelay.
  ///
  /// In en, this message translates to:
  /// **'Screensaver Delay'**
  String get miscScreensaverDelay;

  /// No description provided for @miscScreensaverDelaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fade controls during Now Playing playback after inactivity'**
  String get miscScreensaverDelaySubtitle;

  /// No description provided for @miscSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed: {error}'**
  String miscSearchFailed(String error);

  /// No description provided for @miscSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get miscSelect;

  /// No description provided for @miscSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get miscSelectAll;

  /// No description provided for @miscSelectArtist.
  ///
  /// In en, this message translates to:
  /// **'Select artist'**
  String get miscSelectArtist;

  /// No description provided for @miscSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String miscSelectedCount(int count);

  /// No description provided for @miscServerNameHint.
  ///
  /// In en, this message translates to:
  /// **'Onzoku Home'**
  String get miscServerNameHint;

  /// No description provided for @miscServerUnreachableOfflineBanner.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable — offline mode'**
  String get miscServerUnreachableOfflineBanner;

  /// No description provided for @miscServerUrlAndCredsRequired.
  ///
  /// In en, this message translates to:
  /// **'Server URL and credentials are required.'**
  String get miscServerUrlAndCredsRequired;

  /// No description provided for @miscSessionCouldNotJoinCode.
  ///
  /// In en, this message translates to:
  /// **'Could not join session {code}.'**
  String miscSessionCouldNotJoinCode(String code);

  /// No description provided for @miscSessionJoinedCode.
  ///
  /// In en, this message translates to:
  /// **'Joined listening session {code}'**
  String miscSessionJoinedCode(String code);

  /// No description provided for @miscSessionLabel.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get miscSessionLabel;

  /// No description provided for @miscSetRatingTapAgain.
  ///
  /// In en, this message translates to:
  /// **'Set rating {star} (tap again to clear)'**
  String miscSetRatingTapAgain(int star);

  /// No description provided for @miscShareAllLogsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share all logs'**
  String get miscShareAllLogsTooltip;

  /// No description provided for @miscShareAndCopy.
  ///
  /// In en, this message translates to:
  /// **'Share & Copy'**
  String get miscShareAndCopy;

  /// No description provided for @miscShareDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Album / track note'**
  String get miscShareDescriptionHint;

  /// No description provided for @miscShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Share failed: {error}'**
  String miscShareFailed(String error);

  /// No description provided for @miscShareFilteredLogsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share {level} logs'**
  String miscShareFilteredLogsTooltip(String level);

  /// No description provided for @miscShareLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'This share could not be loaded.'**
  String get miscShareLoadFailed;

  /// No description provided for @miscShareNoPlayableTracks.
  ///
  /// In en, this message translates to:
  /// **'This share does not contain any playable tracks.'**
  String get miscShareNoPlayableTracks;

  /// No description provided for @miscShareNoServerUrl.
  ///
  /// In en, this message translates to:
  /// **'No server URL provided for this share link.'**
  String get miscShareNoServerUrl;

  /// No description provided for @miscSharePassword.
  ///
  /// In en, this message translates to:
  /// **'Share password'**
  String get miscSharePassword;

  /// No description provided for @miscShareSummary.
  ///
  /// In en, this message translates to:
  /// **'{items} items · {visits} visits'**
  String miscShareSummary(int items, int visits);

  /// No description provided for @miscShareSummaryWithExpiry.
  ///
  /// In en, this message translates to:
  /// **'{items} items · {visits} visits · exp {expiry}'**
  String miscShareSummaryWithExpiry(int items, int visits, String expiry);

  /// No description provided for @miscShareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Share unavailable'**
  String get miscShareUnavailable;

  /// No description provided for @miscSharedAlbum.
  ///
  /// In en, this message translates to:
  /// **'Shared Album'**
  String get miscSharedAlbum;

  /// No description provided for @miscSharedBy.
  ///
  /// In en, this message translates to:
  /// **'Shared by {username}'**
  String miscSharedBy(String username);

  /// No description provided for @miscSharedPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Shared Playlist'**
  String get miscSharedPlaylist;

  /// No description provided for @miscSharingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Sharing…'**
  String get miscSharingEllipsis;

  /// No description provided for @miscShowInDiscordRpcSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Friends see a \"Join Listen-Along\" button on your Discord profile (hidden on your own profile; requires an https:// public URL)'**
  String get miscShowInDiscordRpcSubtitle;

  /// No description provided for @miscShowPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get miscShowPassword;

  /// No description provided for @miscShowQueueLyricsPanelShortcut.
  ///
  /// In en, this message translates to:
  /// **'Show Queue & Lyrics panel (Q)'**
  String get miscShowQueueLyricsPanelShortcut;

  /// No description provided for @miscSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign in failed: {error}'**
  String miscSignInFailed(String error);

  /// No description provided for @miscSignInToPlayTrack.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a server first to play this track.'**
  String get miscSignInToPlayTrack;

  /// No description provided for @miscSignInToServer.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {serverName}'**
  String miscSignInToServer(String serverName);

  /// No description provided for @miscSignInToServerGeneric.
  ///
  /// In en, this message translates to:
  /// **'Sign in to server'**
  String get miscSignInToServerGeneric;

  /// No description provided for @miscSignInToViewPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Sign in to view playlists'**
  String get miscSignInToViewPlaylists;

  /// No description provided for @miscSignIntoServerQuestion.
  ///
  /// In en, this message translates to:
  /// **'Sign into {serverName}?'**
  String miscSignIntoServerQuestion(String serverName);

  /// No description provided for @miscSignedIntoServer.
  ///
  /// In en, this message translates to:
  /// **'Signed into {serverName}'**
  String miscSignedIntoServer(String serverName);

  /// No description provided for @miscSleepTimerActiveEndOfTrack.
  ///
  /// In en, this message translates to:
  /// **'Active: Pause at end of current track'**
  String get miscSleepTimerActiveEndOfTrack;

  /// No description provided for @miscSleepTimerMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String miscSleepTimerMinutes(int minutes);

  /// No description provided for @miscSleepTimerRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining: {countdown}'**
  String miscSleepTimerRemaining(String countdown);

  /// No description provided for @miscSolo.
  ///
  /// In en, this message translates to:
  /// **'Solo'**
  String get miscSolo;

  /// No description provided for @miscStar.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get miscStar;

  /// No description provided for @miscStarsOfFive.
  ///
  /// In en, this message translates to:
  /// **'{rating} of 5 stars'**
  String miscStarsOfFive(int rating);

  /// No description provided for @miscStatsActivitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Currently playing across this server'**
  String get miscStatsActivitySubtitle;

  /// No description provided for @miscStatsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play some tracks and come back to see your top artists, albums, tracks, and genres.'**
  String get miscStatsEmptySubtitle;

  /// No description provided for @miscStatsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No listening history for {rangeLabel}'**
  String miscStatsEmptyTitle(String rangeLabel);

  /// No description provided for @miscStatsHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Recent scrobbles in chronological order'**
  String get miscStatsHistorySubtitle;

  /// No description provided for @miscStatsHoursListened.
  ///
  /// In en, this message translates to:
  /// **'Hours Listened'**
  String get miscStatsHoursListened;

  /// No description provided for @miscStatsPlaysCount.
  ///
  /// In en, this message translates to:
  /// **'{count} plays'**
  String miscStatsPlaysCount(int count);

  /// No description provided for @miscStatsRange1yDesc.
  ///
  /// In en, this message translates to:
  /// **'Last year'**
  String get miscStatsRange1yDesc;

  /// No description provided for @miscStatsRange1yPill.
  ///
  /// In en, this message translates to:
  /// **'1Y'**
  String get miscStatsRange1yPill;

  /// No description provided for @miscStatsRange30dDesc.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get miscStatsRange30dDesc;

  /// No description provided for @miscStatsRange30dPill.
  ///
  /// In en, this message translates to:
  /// **'30D'**
  String get miscStatsRange30dPill;

  /// No description provided for @miscStatsRange7dDesc.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get miscStatsRange7dDesc;

  /// No description provided for @miscStatsRange7dPill.
  ///
  /// In en, this message translates to:
  /// **'7D'**
  String get miscStatsRange7dPill;

  /// No description provided for @miscStatsRange90dDesc.
  ///
  /// In en, this message translates to:
  /// **'Last 90 days'**
  String get miscStatsRange90dDesc;

  /// No description provided for @miscStatsRange90dPill.
  ///
  /// In en, this message translates to:
  /// **'90D'**
  String get miscStatsRange90dPill;

  /// No description provided for @miscStatsRangeAllDesc.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get miscStatsRangeAllDesc;

  /// No description provided for @miscStatsRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh stats'**
  String get miscStatsRefreshTooltip;

  /// No description provided for @miscStatsSaveTopTracksPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save Top Tracks as Playlist'**
  String get miscStatsSaveTopTracksPlaylist;

  /// No description provided for @miscStatsSectionHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get miscStatsSectionHistory;

  /// No description provided for @miscStatsSectionLiveActivity.
  ///
  /// In en, this message translates to:
  /// **'Live Activity'**
  String get miscStatsSectionLiveActivity;

  /// No description provided for @miscStatsSectionOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get miscStatsSectionOverview;

  /// No description provided for @miscStatsTopAlbums.
  ///
  /// In en, this message translates to:
  /// **'Top Albums'**
  String get miscStatsTopAlbums;

  /// No description provided for @miscStatsTopArtists.
  ///
  /// In en, this message translates to:
  /// **'Top Artists'**
  String get miscStatsTopArtists;

  /// No description provided for @miscStatsTopGenres.
  ///
  /// In en, this message translates to:
  /// **'Top Genres'**
  String get miscStatsTopGenres;

  /// No description provided for @miscStatsTopTracks.
  ///
  /// In en, this message translates to:
  /// **'Top Tracks'**
  String get miscStatsTopTracks;

  /// No description provided for @miscStatsTotalPlays.
  ///
  /// In en, this message translates to:
  /// **'Total Plays'**
  String get miscStatsTotalPlays;

  /// No description provided for @miscStatsUnavailableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your current Subsonic server does not expose /rest/onzoku/stats. Connect to an Onzoku server to view your listening recap.'**
  String get miscStatsUnavailableSubtitle;

  /// No description provided for @miscStatsUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Listening Stats unavailable on this server'**
  String get miscStatsUnavailableTitle;

  /// No description provided for @miscStatsUniqueAlbums.
  ///
  /// In en, this message translates to:
  /// **'Unique Albums'**
  String get miscStatsUniqueAlbums;

  /// No description provided for @miscStatsUniqueArtists.
  ///
  /// In en, this message translates to:
  /// **'Unique Artists'**
  String get miscStatsUniqueArtists;

  /// No description provided for @miscStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get miscStatusPaused;

  /// No description provided for @miscStatusPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get miscStatusPlaying;

  /// No description provided for @miscStreamToAirPlaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stream to AirPlay speakers & Apple TV'**
  String get miscStreamToAirPlaySubtitle;

  /// No description provided for @miscSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get miscSwitch;

  /// No description provided for @miscSwitchServer.
  ///
  /// In en, this message translates to:
  /// **'Switch server'**
  String get miscSwitchServer;

  /// No description provided for @miscThisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get miscThisDevice;

  /// No description provided for @miscTimeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String miscTimeHoursAgo(int hours);

  /// No description provided for @miscTimeHoursMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m ago'**
  String miscTimeHoursMinutesAgo(int hours, int minutes);

  /// No description provided for @miscTimeJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get miscTimeJustNow;

  /// No description provided for @miscTimeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String miscTimeMinutesAgo(int minutes);

  /// No description provided for @miscTimeYesterdayAt.
  ///
  /// In en, this message translates to:
  /// **'Yesterday {time}'**
  String miscTimeYesterdayAt(String time);

  /// No description provided for @miscToggleShuffleLower.
  ///
  /// In en, this message translates to:
  /// **'Toggle shuffle'**
  String get miscToggleShuffleLower;

  /// No description provided for @miscTokenAuthHelp.
  ///
  /// In en, this message translates to:
  /// **'Uses OpenSubsonic salted token auth (MD5) unless legacy u/p is enabled below.'**
  String get miscTokenAuthHelp;

  /// No description provided for @miscTracksCountRaw.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String miscTracksCountRaw(int count);

  /// No description provided for @miscTracksWillBeAdded.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks will be added.'**
  String miscTracksWillBeAdded(int count);

  /// No description provided for @miscTranscodeProfileLabelBitrate.
  ///
  /// In en, this message translates to:
  /// **'{format} · {bitRate} kbps'**
  String miscTranscodeProfileLabelBitrate(String format, int bitRate);

  /// No description provided for @miscTranscodeProfileLabelLossless.
  ///
  /// In en, this message translates to:
  /// **'{format} · Lossless'**
  String miscTranscodeProfileLabelLossless(String format);

  /// No description provided for @miscTranscodeProfileSubtitleBitrate.
  ///
  /// In en, this message translates to:
  /// **'Server transcode profile ({bitRate} kbps {format})'**
  String miscTranscodeProfileSubtitleBitrate(int bitRate, String format);

  /// No description provided for @miscTranscodeProfileSubtitleLossless.
  ///
  /// In en, this message translates to:
  /// **'Server transcode profile ({format})'**
  String miscTranscodeProfileSubtitleLossless(String format);

  /// No description provided for @miscTrustSelfSignedTls.
  ///
  /// In en, this message translates to:
  /// **'Trust self-signed TLS certificate'**
  String get miscTrustSelfSignedTls;

  /// No description provided for @miscTrustSelfSignedTlsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Security note: Only bypasses CA verification for this server\'s configured hostname(s). Enable only for trusted self-hosted servers.'**
  String get miscTrustSelfSignedTlsSubtitle;

  /// No description provided for @miscTvSearchEmptyPrompt.
  ///
  /// In en, this message translates to:
  /// **'Type a query above to search your library.'**
  String get miscTvSearchEmptyPrompt;

  /// No description provided for @miscTvSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search songs, albums, or artists...'**
  String get miscTvSearchHint;

  /// No description provided for @miscTvSettings.
  ///
  /// In en, this message translates to:
  /// **'TV Settings'**
  String get miscTvSettings;

  /// No description provided for @miscUnknownArtist.
  ///
  /// In en, this message translates to:
  /// **'Unknown Artist'**
  String get miscUnknownArtist;

  /// No description provided for @miscUnknownTrack.
  ///
  /// In en, this message translates to:
  /// **'Unknown track'**
  String get miscUnknownTrack;

  /// No description provided for @miscUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get miscUnlock;

  /// No description provided for @miscUnrated.
  ///
  /// In en, this message translates to:
  /// **'Unrated'**
  String get miscUnrated;

  /// No description provided for @miscUnstar.
  ///
  /// In en, this message translates to:
  /// **'Unstar'**
  String get miscUnstar;

  /// No description provided for @miscUpNextCount.
  ///
  /// In en, this message translates to:
  /// **'Up Next ({count})'**
  String miscUpNextCount(int count);

  /// No description provided for @miscUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get miscUpdate;

  /// No description provided for @miscUpdateCredentials.
  ///
  /// In en, this message translates to:
  /// **'Update credentials'**
  String get miscUpdateCredentials;

  /// No description provided for @miscUploadToServer.
  ///
  /// In en, this message translates to:
  /// **'Upload to {serverName}'**
  String miscUploadToServer(String serverName);

  /// No description provided for @miscUrlUpper.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get miscUrlUpper;

  /// No description provided for @miscUseKikiteDocumentsFolder.
  ///
  /// In en, this message translates to:
  /// **'Use Kikite Documents Folder'**
  String get miscUseKikiteDocumentsFolder;

  /// No description provided for @miscUsernameAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Username & Password'**
  String get miscUsernameAndPassword;

  /// No description provided for @miscUsernameHintLower.
  ///
  /// In en, this message translates to:
  /// **'username'**
  String get miscUsernameHintLower;

  /// No description provided for @miscUsernameRequiredForAuthMode.
  ///
  /// In en, this message translates to:
  /// **'Username is required for {authMode}.'**
  String miscUsernameRequiredForAuthMode(String authMode);

  /// No description provided for @miscVisualizer.
  ///
  /// In en, this message translates to:
  /// **'Visualizer'**
  String get miscVisualizer;

  /// No description provided for @miscWindowTooNarrowForPanel.
  ///
  /// In en, this message translates to:
  /// **'Window is too narrow to dock the Queue & Lyrics panel.'**
  String get miscWindowTooNarrowForPanel;

  /// No description provided for @brwFailedToLoadAlbum.
  ///
  /// In en, this message translates to:
  /// **'Failed to load album: {error}'**
  String brwFailedToLoadAlbum(String error);

  /// No description provided for @brwShowAllResults.
  ///
  /// In en, this message translates to:
  /// **'Show all results'**
  String get brwShowAllResults;

  /// No description provided for @brwLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get brwLoadMore;

  /// No description provided for @brwLoadMoreSongs.
  ///
  /// In en, this message translates to:
  /// **'Load more songs'**
  String get brwLoadMoreSongs;

  /// No description provided for @brwSearchYourLibrary.
  ///
  /// In en, this message translates to:
  /// **'Search your library'**
  String get brwSearchYourLibrary;

  /// No description provided for @brwScanningLocalFolders.
  ///
  /// In en, this message translates to:
  /// **'Scanning local music folders…'**
  String get brwScanningLocalFolders;

  /// No description provided for @brwStatsCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your top artists, albums, tracks & genres'**
  String get brwStatsCardSubtitle;

  /// No description provided for @brwFeaturedPick.
  ///
  /// In en, this message translates to:
  /// **'FEATURED PICK'**
  String get brwFeaturedPick;

  /// No description provided for @brwPlayInstantMix.
  ///
  /// In en, this message translates to:
  /// **'Play instant mix'**
  String get brwPlayInstantMix;

  /// No description provided for @brwShuffleInstantMix.
  ///
  /// In en, this message translates to:
  /// **'Shuffle instant mix'**
  String get brwShuffleInstantMix;

  /// No description provided for @brwJumpBackIn.
  ///
  /// In en, this message translates to:
  /// **'JUMP BACK IN'**
  String get brwJumpBackIn;

  /// No description provided for @brwRefreshSection.
  ///
  /// In en, this message translates to:
  /// **'Refresh {title}'**
  String brwRefreshSection(String title);

  /// No description provided for @brwScrollLeft.
  ///
  /// In en, this message translates to:
  /// **'Scroll left'**
  String get brwScrollLeft;

  /// No description provided for @brwScrollRight.
  ///
  /// In en, this message translates to:
  /// **'Scroll right'**
  String get brwScrollRight;

  /// No description provided for @brwNoTracksAvailableForMix.
  ///
  /// In en, this message translates to:
  /// **'No tracks available for {title}'**
  String brwNoTracksAvailableForMix(String title);

  /// No description provided for @brwCouldNotStartMix.
  ///
  /// In en, this message translates to:
  /// **'Could not start {title}'**
  String brwCouldNotStartMix(String title);

  /// No description provided for @brwMixFavoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites Mix'**
  String get brwMixFavoritesTitle;

  /// No description provided for @brwStarredTracksCount.
  ///
  /// In en, this message translates to:
  /// **'{count} starred tracks'**
  String brwStarredTracksCount(int count);

  /// No description provided for @brwMixFavoritesSub.
  ///
  /// In en, this message translates to:
  /// **'Your loved tracks'**
  String get brwMixFavoritesSub;

  /// No description provided for @brwMixOnRepeatTitle.
  ///
  /// In en, this message translates to:
  /// **'On Repeat'**
  String get brwMixOnRepeatTitle;

  /// No description provided for @brwMixOnRepeatSub.
  ///
  /// In en, this message translates to:
  /// **'Most-played rotation'**
  String get brwMixOnRepeatSub;

  /// No description provided for @brwMixForgottenTitle.
  ///
  /// In en, this message translates to:
  /// **'Forgotten Favorites'**
  String get brwMixForgottenTitle;

  /// No description provided for @brwMixForgottenSub.
  ///
  /// In en, this message translates to:
  /// **'Less-played gems'**
  String get brwMixForgottenSub;

  /// No description provided for @brwMixNewUnplayedTitle.
  ///
  /// In en, this message translates to:
  /// **'New & Unplayed'**
  String get brwMixNewUnplayedTitle;

  /// No description provided for @brwMixNewUnplayedSub.
  ///
  /// In en, this message translates to:
  /// **'Freshly added tracks'**
  String get brwMixNewUnplayedSub;

  /// No description provided for @brwMixesTitle.
  ///
  /// In en, this message translates to:
  /// **'Mixes'**
  String get brwMixesTitle;

  /// No description provided for @brwQuickMix.
  ///
  /// In en, this message translates to:
  /// **'Quick Mix'**
  String get brwQuickMix;

  /// No description provided for @brwPlayItemTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play {title}'**
  String brwPlayItemTooltip(String title);

  /// No description provided for @brwNoActiveServerConnected.
  ///
  /// In en, this message translates to:
  /// **'No active server connected.'**
  String get brwNoActiveServerConnected;

  /// No description provided for @brwInvalidStartYear.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid start year.'**
  String get brwInvalidStartYear;

  /// No description provided for @brwInvalidEndYear.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid end year.'**
  String get brwInvalidEndYear;

  /// No description provided for @brwStartYearBeforeEndYear.
  ///
  /// In en, this message translates to:
  /// **'Start year must be before end year.'**
  String get brwStartYearBeforeEndYear;

  /// No description provided for @brwNoTracksMatchedFilters.
  ///
  /// In en, this message translates to:
  /// **'No tracks matched those filters.'**
  String get brwNoTracksMatchedFilters;

  /// No description provided for @brwFailedBuildMix.
  ///
  /// In en, this message translates to:
  /// **'Failed to build mix: {error}'**
  String brwFailedBuildMix(String error);

  /// No description provided for @brwQuickMixBuilder.
  ///
  /// In en, this message translates to:
  /// **'Quick Mix Builder'**
  String get brwQuickMixBuilder;

  /// No description provided for @brwGenreOptional.
  ///
  /// In en, this message translates to:
  /// **'Genre (optional)'**
  String get brwGenreOptional;

  /// No description provided for @brwAnyGenreHint.
  ///
  /// In en, this message translates to:
  /// **'Any genre (e.g. Rock, Jazz, Electronic)'**
  String get brwAnyGenreHint;

  /// No description provided for @brwClearGenre.
  ///
  /// In en, this message translates to:
  /// **'Clear genre'**
  String get brwClearGenre;

  /// No description provided for @brwYearRangeOptional.
  ///
  /// In en, this message translates to:
  /// **'Year range (optional)'**
  String get brwYearRangeOptional;

  /// No description provided for @brwFromYear.
  ///
  /// In en, this message translates to:
  /// **'From year'**
  String get brwFromYear;

  /// No description provided for @brwToYear.
  ///
  /// In en, this message translates to:
  /// **'To year'**
  String get brwToYear;

  /// No description provided for @brwFavoritesOnly.
  ///
  /// In en, this message translates to:
  /// **'Favorites only'**
  String get brwFavoritesOnly;

  /// No description provided for @brwFavoritesOnlySub.
  ///
  /// In en, this message translates to:
  /// **'Filter from your starred tracks'**
  String get brwFavoritesOnlySub;

  /// No description provided for @brwTrackCountLabel.
  ///
  /// In en, this message translates to:
  /// **'Track count'**
  String get brwTrackCountLabel;

  /// No description provided for @brwBuildingMix.
  ///
  /// In en, this message translates to:
  /// **'Building mix…'**
  String get brwBuildingMix;

  /// No description provided for @brwPlayMix.
  ///
  /// In en, this message translates to:
  /// **'Play Mix'**
  String get brwPlayMix;

  /// No description provided for @brwCouldNotLoadAlbums.
  ///
  /// In en, this message translates to:
  /// **'Could not load albums'**
  String get brwCouldNotLoadAlbums;

  /// No description provided for @brwNoAlbumsFound.
  ///
  /// In en, this message translates to:
  /// **'No albums found.'**
  String get brwNoAlbumsFound;

  /// No description provided for @brwRetryLoadingAlbums.
  ///
  /// In en, this message translates to:
  /// **'Retry loading albums'**
  String get brwRetryLoadingAlbums;

  /// No description provided for @brwLoadMoreAlbums.
  ///
  /// In en, this message translates to:
  /// **'Load more albums'**
  String get brwLoadMoreAlbums;

  /// No description provided for @brwNoTracksFoundForGenre.
  ///
  /// In en, this message translates to:
  /// **'No tracks found for \"{genre}\".'**
  String brwNoTracksFoundForGenre(String genre);

  /// No description provided for @brwCouldNotPlayGenre.
  ///
  /// In en, this message translates to:
  /// **'Could not play genre: {error}'**
  String brwCouldNotPlayGenre(String error);

  /// No description provided for @brwAllGenres.
  ///
  /// In en, this message translates to:
  /// **'All genres'**
  String get brwAllGenres;

  /// No description provided for @brwAlbumsCountPlus.
  ///
  /// In en, this message translates to:
  /// **'{count}+ albums'**
  String brwAlbumsCountPlus(int count);

  /// No description provided for @brwNoAlbumsTaggedWithGenre.
  ///
  /// In en, this message translates to:
  /// **'No albums tagged with \"{genre}\".'**
  String brwNoAlbumsTaggedWithGenre(String genre);

  /// No description provided for @brwNoGenresFound.
  ///
  /// In en, this message translates to:
  /// **'No genres found'**
  String get brwNoGenresFound;

  /// No description provided for @brwGenresCount.
  ///
  /// In en, this message translates to:
  /// **'{count} genres'**
  String brwGenresCount(int count);

  /// No description provided for @brwFilteredGenresCount.
  ///
  /// In en, this message translates to:
  /// **'{filtered} of {total} genres'**
  String brwFilteredGenresCount(int filtered, int total);

  /// No description provided for @brwFilterGenresHint.
  ///
  /// In en, this message translates to:
  /// **'Filter genres…'**
  String get brwFilterGenresHint;

  /// No description provided for @brwNoGenresMatch.
  ///
  /// In en, this message translates to:
  /// **'No genres match \"{query}\"'**
  String brwNoGenresMatch(String query);

  /// No description provided for @brwDecadeBefore1960.
  ///
  /// In en, this message translates to:
  /// **'Before 1960'**
  String get brwDecadeBefore1960;

  /// No description provided for @brwDecadeLabel.
  ///
  /// In en, this message translates to:
  /// **'{year}s'**
  String brwDecadeLabel(int year);

  /// No description provided for @brwNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get brwNewest;

  /// No description provided for @brwOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest'**
  String get brwOldest;

  /// No description provided for @brwAlbumsInDecade.
  ///
  /// In en, this message translates to:
  /// **'{count} albums in {decade}'**
  String brwAlbumsInDecade(String count, String decade);

  /// No description provided for @brwNoAlbumsFromDecade.
  ///
  /// In en, this message translates to:
  /// **'No albums from {decade}.'**
  String brwNoAlbumsFromDecade(String decade);

  /// No description provided for @brwAllLibraries.
  ///
  /// In en, this message translates to:
  /// **'All Libraries'**
  String get brwAllLibraries;

  /// No description provided for @brwLibraryWithId.
  ///
  /// In en, this message translates to:
  /// **'Library {id}'**
  String brwLibraryWithId(String id);

  /// No description provided for @brwUpOneFolder.
  ///
  /// In en, this message translates to:
  /// **'Up one folder'**
  String get brwUpOneFolder;

  /// No description provided for @brwRootFolder.
  ///
  /// In en, this message translates to:
  /// **'Root'**
  String get brwRootFolder;

  /// No description provided for @brwPlayWithCount.
  ///
  /// In en, this message translates to:
  /// **'Play ({count})'**
  String brwPlayWithCount(int count);

  /// No description provided for @brwFilterFolderHint.
  ///
  /// In en, this message translates to:
  /// **'Filter folder…'**
  String get brwFilterFolderHint;

  /// No description provided for @brwFolderEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty.'**
  String get brwFolderEmpty;

  /// No description provided for @brwNoItemsMatch.
  ///
  /// In en, this message translates to:
  /// **'No items match \"{query}\".'**
  String brwNoItemsMatch(String query);

  /// No description provided for @brwTracksTab.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get brwTracksTab;

  /// No description provided for @brwDecadesTab.
  ///
  /// In en, this message translates to:
  /// **'Decades'**
  String get brwDecadesTab;

  /// No description provided for @brwSortNameAz.
  ///
  /// In en, this message translates to:
  /// **'Name (A–Z)'**
  String get brwSortNameAz;

  /// No description provided for @brwSortNameZa.
  ///
  /// In en, this message translates to:
  /// **'Name (Z–A)'**
  String get brwSortNameZa;

  /// No description provided for @brwSortHighestRated.
  ///
  /// In en, this message translates to:
  /// **'Highest rated'**
  String get brwSortHighestRated;

  /// No description provided for @brwSortArtistAzDash.
  ///
  /// In en, this message translates to:
  /// **'Artist (A–Z)'**
  String get brwSortArtistAzDash;

  /// No description provided for @brwSortMostReleases.
  ///
  /// In en, this message translates to:
  /// **'Most releases'**
  String get brwSortMostReleases;

  /// No description provided for @brwSortTitleAzDash.
  ///
  /// In en, this message translates to:
  /// **'Title (A–Z)'**
  String get brwSortTitleAzDash;

  /// No description provided for @brwSortTitleZaDash.
  ///
  /// In en, this message translates to:
  /// **'Title (Z–A)'**
  String get brwSortTitleZaDash;

  /// No description provided for @brwSortAlbumAzDash.
  ///
  /// In en, this message translates to:
  /// **'Album (A–Z)'**
  String get brwSortAlbumAzDash;

  /// No description provided for @brwSortMostTracks.
  ///
  /// In en, this message translates to:
  /// **'Most tracks'**
  String get brwSortMostTracks;

  /// No description provided for @brwScanningTracksProgress.
  ///
  /// In en, this message translates to:
  /// **'Scanning ({count} tracks)…'**
  String brwScanningTracksProgress(int count);

  /// No description provided for @brwScanLibrary.
  ///
  /// In en, this message translates to:
  /// **'Scan library'**
  String get brwScanLibrary;

  /// No description provided for @brwLibraryScanStarted.
  ///
  /// In en, this message translates to:
  /// **'Library scan started'**
  String get brwLibraryScanStarted;

  /// No description provided for @brwScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Scan failed: {error}'**
  String brwScanFailed(String error);

  /// No description provided for @brwHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get brwHistory;

  /// No description provided for @brwFilterEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Filter…'**
  String get brwFilterEllipsis;

  /// No description provided for @brwLoadingAlbums.
  ///
  /// In en, this message translates to:
  /// **'Loading albums…'**
  String get brwLoadingAlbums;

  /// No description provided for @brwFilteredAlbumsCount.
  ///
  /// In en, this message translates to:
  /// **'{filtered} of {total} albums'**
  String brwFilteredAlbumsCount(int filtered, int total);

  /// No description provided for @brwAlbumsCountPlain.
  ///
  /// In en, this message translates to:
  /// **'{count} albums'**
  String brwAlbumsCountPlain(int count);

  /// No description provided for @brwFilterAlbumsHint.
  ///
  /// In en, this message translates to:
  /// **'Filter albums…'**
  String get brwFilterAlbumsHint;

  /// No description provided for @brwNoAlbumsMatch.
  ///
  /// In en, this message translates to:
  /// **'No albums match \"{query}\"'**
  String brwNoAlbumsMatch(String query);

  /// No description provided for @brwNoAlbums.
  ///
  /// In en, this message translates to:
  /// **'No albums'**
  String get brwNoAlbums;

  /// No description provided for @brwNoArtists.
  ///
  /// In en, this message translates to:
  /// **'No artists'**
  String get brwNoArtists;

  /// No description provided for @brwFilteredArtistsCount.
  ///
  /// In en, this message translates to:
  /// **'{filtered} of {total} artists'**
  String brwFilteredArtistsCount(int filtered, int total);

  /// No description provided for @brwArtistsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} artists'**
  String brwArtistsCount(int count);

  /// No description provided for @brwFilterArtistsHint.
  ///
  /// In en, this message translates to:
  /// **'Filter artists…'**
  String get brwFilterArtistsHint;

  /// No description provided for @brwNoArtistsMatch.
  ///
  /// In en, this message translates to:
  /// **'No artists match \"{query}\"'**
  String brwNoArtistsMatch(String query);

  /// No description provided for @brwReleasesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} releases'**
  String brwReleasesCount(int count);

  /// No description provided for @brwLoadingTracks.
  ///
  /// In en, this message translates to:
  /// **'Loading tracks…'**
  String get brwLoadingTracks;

  /// No description provided for @brwFilteredTracksCount.
  ///
  /// In en, this message translates to:
  /// **'{filtered} of {total} tracks'**
  String brwFilteredTracksCount(int filtered, int total);

  /// No description provided for @brwFilteredTracksCountPlus.
  ///
  /// In en, this message translates to:
  /// **'{filtered} of {total}+ tracks'**
  String brwFilteredTracksCountPlus(int filtered, int total);

  /// No description provided for @brwTracksCountPlain.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String brwTracksCountPlain(int count);

  /// No description provided for @brwTracksCountPlus.
  ///
  /// In en, this message translates to:
  /// **'{count}+ tracks'**
  String brwTracksCountPlus(int count);

  /// No description provided for @brwCouldNotLoadLibraryTracks.
  ///
  /// In en, this message translates to:
  /// **'Could not load library tracks'**
  String get brwCouldNotLoadLibraryTracks;

  /// No description provided for @brwNoTracksMatch.
  ///
  /// In en, this message translates to:
  /// **'No tracks match \"{query}\"'**
  String brwNoTracksMatch(String query);

  /// No description provided for @brwNoTracksInLibrary.
  ///
  /// In en, this message translates to:
  /// **'No tracks found in your library.'**
  String get brwNoTracksInLibrary;

  /// No description provided for @brwLoadMoreTracks.
  ///
  /// In en, this message translates to:
  /// **'Load more tracks'**
  String get brwLoadMoreTracks;

  /// No description provided for @brwRetryLoadingTracks.
  ///
  /// In en, this message translates to:
  /// **'Retry loading tracks'**
  String get brwRetryLoadingTracks;

  /// No description provided for @brwNoFavoritesYet.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get brwNoFavoritesYet;

  /// No description provided for @brwFilterFavoritesHint.
  ///
  /// In en, this message translates to:
  /// **'Filter favorites…'**
  String get brwFilterFavoritesHint;

  /// No description provided for @brwNoFavoritesMatch.
  ///
  /// In en, this message translates to:
  /// **'No favorites match \"{query}\"'**
  String brwNoFavoritesMatch(String query);

  /// No description provided for @brwStarredArtists.
  ///
  /// In en, this message translates to:
  /// **'Starred artists'**
  String get brwStarredArtists;

  /// No description provided for @brwStarredAlbums.
  ///
  /// In en, this message translates to:
  /// **'Starred albums'**
  String get brwStarredAlbums;

  /// No description provided for @brwStarredSongs.
  ///
  /// In en, this message translates to:
  /// **'Starred songs'**
  String get brwStarredSongs;

  /// No description provided for @brwM3uPlaylistsFileTypeSimple.
  ///
  /// In en, this message translates to:
  /// **'M3U Playlists'**
  String get brwM3uPlaylistsFileTypeSimple;

  /// No description provided for @brwImportedLocalM3u.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Imported \"{name}\" (1 track)} other{Imported \"{name}\" ({count} tracks)}}'**
  String brwImportedLocalM3u(String name, int count);

  /// No description provided for @brwFailedImportM3u.
  ///
  /// In en, this message translates to:
  /// **'Failed to import M3U: {error}'**
  String brwFailedImportM3u(String error);

  /// No description provided for @brwFilteredPlaylistsCount.
  ///
  /// In en, this message translates to:
  /// **'{filtered} of {total} playlists'**
  String brwFilteredPlaylistsCount(int filtered, int total);

  /// No description provided for @brwPlaylistsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} playlists'**
  String brwPlaylistsCount(int count);

  /// No description provided for @brwFilterPlaylistsHint.
  ///
  /// In en, this message translates to:
  /// **'Filter playlists…'**
  String get brwFilterPlaylistsHint;

  /// No description provided for @brwImportM3u.
  ///
  /// In en, this message translates to:
  /// **'Import M3U'**
  String get brwImportM3u;

  /// No description provided for @brwImportM3u8.
  ///
  /// In en, this message translates to:
  /// **'Import M3U8'**
  String get brwImportM3u8;

  /// No description provided for @brwNewSmartPlaylistLower.
  ///
  /// In en, this message translates to:
  /// **'New smart playlist'**
  String get brwNewSmartPlaylistLower;

  /// No description provided for @brwNoPlaylistsMatch.
  ///
  /// In en, this message translates to:
  /// **'No playlists match \"{query}\"'**
  String brwNoPlaylistsMatch(String query);

  /// No description provided for @brwNoPlaylistsYet.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet'**
  String get brwNoPlaylistsYet;

  /// No description provided for @brwCreatePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Create playlist'**
  String get brwCreatePlaylist;

  /// No description provided for @brwSmartPlaylistTooltip.
  ///
  /// In en, this message translates to:
  /// **'Smart playlist'**
  String get brwSmartPlaylistTooltip;

  /// No description provided for @brwPlaylistActions.
  ///
  /// In en, this message translates to:
  /// **'Playlist actions'**
  String get brwPlaylistActions;

  /// No description provided for @brwTableHeaderTime.
  ///
  /// In en, this message translates to:
  /// **'TIME'**
  String get brwTableHeaderTime;

  /// No description provided for @brwAlbumOptions.
  ///
  /// In en, this message translates to:
  /// **'Album options'**
  String get brwAlbumOptions;

  /// No description provided for @brwTableHeaderOwner.
  ///
  /// In en, this message translates to:
  /// **'OWNER'**
  String get brwTableHeaderOwner;

  /// No description provided for @brwDiscTitle.
  ///
  /// In en, this message translates to:
  /// **'Disc {disc} — {title}'**
  String brwDiscTitle(int disc, String title);

  /// No description provided for @brwDiscNumber.
  ///
  /// In en, this message translates to:
  /// **'Disc {disc}'**
  String brwDiscNumber(int disc);

  /// No description provided for @brwFilteredOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{filtered} of {total}'**
  String brwFilteredOfTotal(int filtered, int total);

  /// No description provided for @brwDownloadForOffline.
  ///
  /// In en, this message translates to:
  /// **'Download for offline'**
  String get brwDownloadForOffline;

  /// No description provided for @brwExportM3u8.
  ///
  /// In en, this message translates to:
  /// **'Export M3U8'**
  String get brwExportM3u8;

  /// No description provided for @brwQueuedArtistTracksOffline.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Queued 1 track by \"{artist}\" for offline download} other{Queued {count} tracks by \"{artist}\" for offline download}}'**
  String brwQueuedArtistTracksOffline(int count, String artist);

  /// No description provided for @brwNoDownloadableTracksForArtist.
  ///
  /// In en, this message translates to:
  /// **'No downloadable tracks found for \"{artist}\"'**
  String brwNoDownloadableTracksForArtist(String artist);

  /// No description provided for @brwReleaseCountPlural.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 release} other{{count} releases}}'**
  String brwReleaseCountPlural(int count);

  /// No description provided for @brwTopSongsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 top song} other{{count} top songs}}'**
  String brwTopSongsCount(int count);

  /// No description provided for @brwShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get brwShowLess;

  /// No description provided for @brwShowAllCount.
  ///
  /// In en, this message translates to:
  /// **'Show all ({count})'**
  String brwShowAllCount(int count);

  /// No description provided for @brwRemovedTracksFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Removed 1 track from playlist} other{Removed {count} tracks from playlist}}'**
  String brwRemovedTracksFromPlaylist(int count);

  /// No description provided for @brwFailedRemoveTracks.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove tracks: {error}'**
  String brwFailedRemoveTracks(String error);

  /// No description provided for @brwFailedRestoreTrack.
  ///
  /// In en, this message translates to:
  /// **'Failed to restore \"{title}\": {error}'**
  String brwFailedRestoreTrack(String title, String error);

  /// No description provided for @brwRemovedTrackFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Removed \"{title}\" from playlist'**
  String brwRemovedTrackFromPlaylist(String title);

  /// No description provided for @brwFailedRemoveTrack.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove \"{title}\": {error}'**
  String brwFailedRemoveTrack(String title, String error);

  /// No description provided for @brwFailedReorderPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to reorder playlist: {error}'**
  String brwFailedReorderPlaylist(String error);

  /// No description provided for @brwByOwner.
  ///
  /// In en, this message translates to:
  /// **'by {owner}'**
  String brwByOwner(String owner);

  /// No description provided for @brwPublicLabel.
  ///
  /// In en, this message translates to:
  /// **'Public'**
  String get brwPublicLabel;

  /// No description provided for @brwSmartBadge.
  ///
  /// In en, this message translates to:
  /// **'Smart'**
  String get brwSmartBadge;

  /// No description provided for @brwQuickPickNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Quick pick \"{id}\" is not available.'**
  String brwQuickPickNotAvailable(String id);

  /// No description provided for @brwQuickPickInstantMixBadge.
  ///
  /// In en, this message translates to:
  /// **'QUICK PICK · INSTANT MIX'**
  String get brwQuickPickInstantMixBadge;

  /// No description provided for @brwBeetsQueuedSnackBar.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Queued 1 item for Beets tagging — review in Onzoku Manager → Tagging} other{Queued {count} items for Beets tagging — review in Onzoku Manager → Tagging}}'**
  String brwBeetsQueuedSnackBar(int count);

  /// No description provided for @brwNoActiveServerConnection.
  ///
  /// In en, this message translates to:
  /// **'No active server connection.'**
  String get brwNoActiveServerConnection;

  /// No description provided for @brwTagEditorInvalidNumbers.
  ///
  /// In en, this message translates to:
  /// **'Year, track, and disc values must be whole numbers.'**
  String get brwTagEditorInvalidNumbers;

  /// No description provided for @brwUpdatedSongTags.
  ///
  /// In en, this message translates to:
  /// **'Updated song tags'**
  String get brwUpdatedSongTags;

  /// No description provided for @brwEditSongTags.
  ///
  /// In en, this message translates to:
  /// **'Edit song tags'**
  String get brwEditSongTags;

  /// No description provided for @brwSeparateArtistsHint.
  ///
  /// In en, this message translates to:
  /// **'Separate multiple artists with ;'**
  String get brwSeparateArtistsHint;

  /// No description provided for @brwYearMustBeWholeNumber.
  ///
  /// In en, this message translates to:
  /// **'Year must be a whole number.'**
  String get brwYearMustBeWholeNumber;

  /// No description provided for @brwNoFieldsModified.
  ///
  /// In en, this message translates to:
  /// **'No fields were modified.'**
  String get brwNoFieldsModified;

  /// No description provided for @brwUpdatedTracksFailed.
  ///
  /// In en, this message translates to:
  /// **'Updated {updated} tracks ({failed} failed)'**
  String brwUpdatedTracksFailed(int updated, int failed);

  /// No description provided for @brwUpdatedTagsOnTracks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Updated tags on 1 track} other{Updated tags on {count} tracks}}'**
  String brwUpdatedTagsOnTracks(int count);

  /// No description provided for @brwEditAlbumTagsNamed.
  ///
  /// In en, this message translates to:
  /// **'Edit album tags — {name}'**
  String brwEditAlbumTagsNamed(String name);

  /// No description provided for @brwEditAlbumTags.
  ///
  /// In en, this message translates to:
  /// **'Edit album tags'**
  String get brwEditAlbumTags;

  /// No description provided for @brwOnlyModifiedFieldsWritten.
  ///
  /// In en, this message translates to:
  /// **'Only modified fields are written to all tracks in this album'**
  String get brwOnlyModifiedFieldsWritten;

  /// No description provided for @brwTrackArtistsBatchOverride.
  ///
  /// In en, this message translates to:
  /// **'Track Artist(s) (optional batch override)'**
  String get brwTrackArtistsBatchOverride;

  /// No description provided for @brwLeaveBlankKeepTrackArtists.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to keep per-track artists'**
  String get brwLeaveBlankKeepTrackArtists;

  /// No description provided for @brwArtistNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Artist name cannot be empty.'**
  String get brwArtistNameEmpty;

  /// No description provided for @brwSelectAtLeastOneTagField.
  ///
  /// In en, this message translates to:
  /// **'Select at least one tag field to update.'**
  String get brwSelectAtLeastOneTagField;

  /// No description provided for @brwRenamedArtistAcrossTracks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Renamed artist across 1 track} other{Renamed artist across {count} tracks}}'**
  String brwRenamedArtistAcrossTracks(int count);

  /// No description provided for @brwEditArtistTagsNamed.
  ///
  /// In en, this message translates to:
  /// **'Edit artist tags — {name}'**
  String brwEditArtistTagsNamed(String name);

  /// No description provided for @brwEditArtistTags.
  ///
  /// In en, this message translates to:
  /// **'Edit artist tags'**
  String get brwEditArtistTags;

  /// No description provided for @brwUpdateTrackArtists.
  ///
  /// In en, this message translates to:
  /// **'Update track artists'**
  String get brwUpdateTrackArtists;

  /// No description provided for @brwUpdateAlbumArtists.
  ///
  /// In en, this message translates to:
  /// **'Update album artists'**
  String get brwUpdateAlbumArtists;

  /// No description provided for @brwCoArtistsPreserved.
  ///
  /// In en, this message translates to:
  /// **'Co-artists in ;-separated artist tags are preserved.'**
  String get brwCoArtistsPreserved;

  /// No description provided for @brwCreatedSmartPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Created smart playlist \"{name}\"'**
  String brwCreatedSmartPlaylist(String name);

  /// No description provided for @brwUpdatedSmartPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Updated smart playlist \"{name}\"'**
  String brwUpdatedSmartPlaylist(String name);

  /// No description provided for @brwFailedSaveSmartPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to save smart playlist: {error}'**
  String brwFailedSaveSmartPlaylist(String error);

  /// No description provided for @brwEnterValidNumberFor.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number for \"{field}\".'**
  String brwEnterValidNumberFor(String field);

  /// No description provided for @brwEnterValueFor.
  ///
  /// In en, this message translates to:
  /// **'Enter a value for \"{field}\".'**
  String brwEnterValueFor(String field);

  /// No description provided for @brwPleaseEnterPlaylistName.
  ///
  /// In en, this message translates to:
  /// **'Please enter a playlist name.'**
  String get brwPleaseEnterPlaylistName;

  /// No description provided for @brwSortRandom.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get brwSortRandom;

  /// No description provided for @brwSortTitleAz.
  ///
  /// In en, this message translates to:
  /// **'Title (A-Z)'**
  String get brwSortTitleAz;

  /// No description provided for @brwSortArtistAz.
  ///
  /// In en, this message translates to:
  /// **'Artist (A-Z)'**
  String get brwSortArtistAz;

  /// No description provided for @brwSortYearNewest.
  ///
  /// In en, this message translates to:
  /// **'Year (newest)'**
  String get brwSortYearNewest;

  /// No description provided for @brwSortYearOldest.
  ///
  /// In en, this message translates to:
  /// **'Year (oldest)'**
  String get brwSortYearOldest;

  /// No description provided for @brwSortBpmSlowest.
  ///
  /// In en, this message translates to:
  /// **'BPM (slowest)'**
  String get brwSortBpmSlowest;

  /// No description provided for @brwSortBpmFastest.
  ///
  /// In en, this message translates to:
  /// **'BPM (fastest)'**
  String get brwSortBpmFastest;

  /// No description provided for @brwSortEnergyHighest.
  ///
  /// In en, this message translates to:
  /// **'Energy (highest)'**
  String get brwSortEnergyHighest;

  /// No description provided for @brwSortDurationShortest.
  ///
  /// In en, this message translates to:
  /// **'Duration (shortest)'**
  String get brwSortDurationShortest;

  /// No description provided for @brwSortDurationLongest.
  ///
  /// In en, this message translates to:
  /// **'Duration (longest)'**
  String get brwSortDurationLongest;

  /// No description provided for @brwOpContains.
  ///
  /// In en, this message translates to:
  /// **'contains'**
  String get brwOpContains;

  /// No description provided for @brwOpNotContains.
  ///
  /// In en, this message translates to:
  /// **'does not contain'**
  String get brwOpNotContains;

  /// No description provided for @brwOpIs.
  ///
  /// In en, this message translates to:
  /// **'is'**
  String get brwOpIs;

  /// No description provided for @brwOpIsNot.
  ///
  /// In en, this message translates to:
  /// **'is not'**
  String get brwOpIsNot;

  /// No description provided for @brwOpStartsWith.
  ///
  /// In en, this message translates to:
  /// **'starts with'**
  String get brwOpStartsWith;

  /// No description provided for @brwOpEndsWith.
  ///
  /// In en, this message translates to:
  /// **'ends with'**
  String get brwOpEndsWith;

  /// No description provided for @brwTemplateUnplayedFavorites.
  ///
  /// In en, this message translates to:
  /// **'Unplayed Favorites'**
  String get brwTemplateUnplayedFavorites;

  /// No description provided for @brwTemplateRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get brwTemplateRecentlyAdded;

  /// No description provided for @brwTemplateLosslessOnly.
  ///
  /// In en, this message translates to:
  /// **'Lossless Only'**
  String get brwTemplateLosslessOnly;

  /// No description provided for @brwTemplateHighEnergy.
  ///
  /// In en, this message translates to:
  /// **'High Energy'**
  String get brwTemplateHighEnergy;

  /// No description provided for @brwTemplateForgottenGems.
  ///
  /// In en, this message translates to:
  /// **'Forgotten Gems'**
  String get brwTemplateForgottenGems;

  /// No description provided for @brwHintExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. {example}'**
  String brwHintExample(String example);

  /// No description provided for @brwHintExplicitClean.
  ///
  /// In en, this message translates to:
  /// **'explicit / clean'**
  String get brwHintExplicitClean;

  /// No description provided for @brwHintPlaylistId.
  ///
  /// In en, this message translates to:
  /// **'Playlist ID'**
  String get brwHintPlaylistId;

  /// No description provided for @brwHintSmartPlaylistName.
  ///
  /// In en, this message translates to:
  /// **'e.g. Late Night Favorites'**
  String get brwHintSmartPlaylistName;

  /// No description provided for @brwRuleFieldRating.
  ///
  /// In en, this message translates to:
  /// **'Rating (1–5)'**
  String get brwRuleFieldRating;

  /// No description provided for @brwRuleFieldStarred.
  ///
  /// In en, this message translates to:
  /// **'Starred'**
  String get brwRuleFieldStarred;

  /// No description provided for @brwRuleFieldNeverPlayed.
  ///
  /// In en, this message translates to:
  /// **'Never Played'**
  String get brwRuleFieldNeverPlayed;

  /// No description provided for @brwRuleFieldAddedWithinDays.
  ///
  /// In en, this message translates to:
  /// **'Added Within Days'**
  String get brwRuleFieldAddedWithinDays;

  /// No description provided for @brwRuleFieldPlayedWithinDays.
  ///
  /// In en, this message translates to:
  /// **'Played Within Days'**
  String get brwRuleFieldPlayedWithinDays;

  /// No description provided for @brwRuleFieldEnergy.
  ///
  /// In en, this message translates to:
  /// **'Energy (0–1)'**
  String get brwRuleFieldEnergy;

  /// No description provided for @brwRuleFieldBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness (0–1)'**
  String get brwRuleFieldBrightness;

  /// No description provided for @brwRuleFieldDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration (sec)'**
  String get brwRuleFieldDuration;

  /// No description provided for @brwRuleFieldMood.
  ///
  /// In en, this message translates to:
  /// **'Mood'**
  String get brwRuleFieldMood;

  /// No description provided for @brwRuleFieldRecordLabel.
  ///
  /// In en, this message translates to:
  /// **'Record Label'**
  String get brwRuleFieldRecordLabel;

  /// No description provided for @brwRuleFieldAudioFormat.
  ///
  /// In en, this message translates to:
  /// **'Audio Format'**
  String get brwRuleFieldAudioFormat;

  /// No description provided for @brwRuleFieldBitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate (kbps)'**
  String get brwRuleFieldBitrate;

  /// No description provided for @brwRuleFieldSampleRate.
  ///
  /// In en, this message translates to:
  /// **'Sample Rate (Hz)'**
  String get brwRuleFieldSampleRate;

  /// No description provided for @brwRuleFieldBitDepth.
  ///
  /// In en, this message translates to:
  /// **'Bit Depth'**
  String get brwRuleFieldBitDepth;

  /// No description provided for @brwRuleFieldLossless.
  ///
  /// In en, this message translates to:
  /// **'Lossless'**
  String get brwRuleFieldLossless;

  /// No description provided for @brwRuleFieldHasLyrics.
  ///
  /// In en, this message translates to:
  /// **'Has Lyrics'**
  String get brwRuleFieldHasLyrics;

  /// No description provided for @brwRuleFieldExplicitStatus.
  ///
  /// In en, this message translates to:
  /// **'Explicit Status'**
  String get brwRuleFieldExplicitStatus;

  /// No description provided for @brwRuleFieldInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'In Playlist'**
  String get brwRuleFieldInPlaylist;

  /// No description provided for @brwRuleFieldNotInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Not In Playlist'**
  String get brwRuleFieldNotInPlaylist;

  /// No description provided for @brwRuleFieldLibraryId.
  ///
  /// In en, this message translates to:
  /// **'Library ID'**
  String get brwRuleFieldLibraryId;

  /// No description provided for @brwNewSmartPlaylist.
  ///
  /// In en, this message translates to:
  /// **'New Smart Playlist'**
  String get brwNewSmartPlaylist;

  /// No description provided for @brwEditSmartPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Edit Smart Playlist'**
  String get brwEditSmartPlaylist;

  /// No description provided for @brwNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get brwNameLabel;

  /// No description provided for @brwPreviewingMatchingTracks.
  ///
  /// In en, this message translates to:
  /// **'Previewing matching tracks…'**
  String get brwPreviewingMatchingTracks;

  /// No description provided for @brwLivePreviewMatchingTracks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Live preview: 1 matching track} other{Live preview: {count} matching tracks}}'**
  String brwLivePreviewMatchingTracks(int count);

  /// No description provided for @brwPreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview unavailable'**
  String get brwPreviewUnavailable;

  /// No description provided for @brwMatch.
  ///
  /// In en, this message translates to:
  /// **'Match'**
  String get brwMatch;

  /// No description provided for @brwNestedGroupMatch.
  ///
  /// In en, this message translates to:
  /// **'Nested group — match'**
  String get brwNestedGroupMatch;

  /// No description provided for @brwRemoveGroup.
  ///
  /// In en, this message translates to:
  /// **'Remove group'**
  String get brwRemoveGroup;

  /// No description provided for @brwPlaylistLabel.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get brwPlaylistLabel;

  /// No description provided for @brwRemoveRule.
  ///
  /// In en, this message translates to:
  /// **'Remove rule'**
  String get brwRemoveRule;

  /// No description provided for @brwSyncedDownloadsQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Synced downloads — queued 1 new track.} other{Synced downloads — queued {count} new tracks.}}'**
  String brwSyncedDownloadsQueued(int count);

  /// No description provided for @brwAllDownloadsUpToDate.
  ///
  /// In en, this message translates to:
  /// **'All downloaded albums and playlists are up to date.'**
  String get brwAllDownloadsUpToDate;

  /// No description provided for @brwSyncedCollectionQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Synced \"{title}\" — queued 1 new track.} other{Synced \"{title}\" — queued {count} new tracks.}}'**
  String brwSyncedCollectionQueued(String title, int count);

  /// No description provided for @brwCollectionUpToDate.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" is already up to date.'**
  String brwCollectionUpToDate(String title);

  /// No description provided for @brwRedownloadingCollection.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Re-downloading 1 track from \"{title}\" at current quality.} other{Re-downloading {count} tracks from \"{title}\" at current quality.}}'**
  String brwRedownloadingCollection(int count, String title);

  /// No description provided for @brwNoTracksToRedownload.
  ///
  /// In en, this message translates to:
  /// **'No tracks available to re-download for \"{title}\".'**
  String brwNoTracksToRedownload(String title);

  /// No description provided for @brwRedownloadingTrack.
  ///
  /// In en, this message translates to:
  /// **'Re-downloading \"{title}\" at current quality.'**
  String brwRedownloadingTrack(String title);

  /// No description provided for @brwUnableToRedownloadTrack.
  ///
  /// In en, this message translates to:
  /// **'Unable to re-download \"{title}\".'**
  String brwUnableToRedownloadTrack(String title);

  /// No description provided for @brwOfflineModeOn.
  ///
  /// In en, this message translates to:
  /// **'Offline mode: ON'**
  String get brwOfflineModeOn;

  /// No description provided for @brwSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get brwSyncing;

  /// No description provided for @brwSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get brwSyncNow;

  /// No description provided for @brwOfflineDownloadsNativeOnly.
  ///
  /// In en, this message translates to:
  /// **'Offline file downloads are available on native desktop and mobile apps.'**
  String get brwOfflineDownloadsNativeOnly;

  /// No description provided for @brwCachedOfflineLyrics.
  ///
  /// In en, this message translates to:
  /// **'Cached offline lyrics for {count} tracks.'**
  String brwCachedOfflineLyrics(int count);

  /// No description provided for @brwNoNewOfflineLyrics.
  ///
  /// In en, this message translates to:
  /// **'No new lyrics available for offline tracks.'**
  String get brwNoNewOfflineLyrics;

  /// No description provided for @brwDownloadsFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter by title, artist, album, or format (e.g. flac, opus)…'**
  String get brwDownloadsFilterHint;

  /// No description provided for @brwClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get brwClearSearch;

  /// No description provided for @brwActiveAndQueuedCount.
  ///
  /// In en, this message translates to:
  /// **'Active & queued ({count})'**
  String brwActiveAndQueuedCount(int count);

  /// No description provided for @brwNoMatchingActiveDownloads.
  ///
  /// In en, this message translates to:
  /// **'No matching active downloads.'**
  String get brwNoMatchingActiveDownloads;

  /// No description provided for @brwNoActiveDownloads.
  ///
  /// In en, this message translates to:
  /// **'No active or queued downloads.'**
  String get brwNoActiveDownloads;

  /// No description provided for @brwFailedDownloadsCount.
  ///
  /// In en, this message translates to:
  /// **'Failed downloads ({count})'**
  String brwFailedDownloadsCount(int count);

  /// No description provided for @brwNoMatchingFailedDownloads.
  ///
  /// In en, this message translates to:
  /// **'No matching failed downloads.'**
  String get brwNoMatchingFailedDownloads;

  /// No description provided for @brwNoFailedDownloads.
  ///
  /// In en, this message translates to:
  /// **'No failed downloads.'**
  String get brwNoFailedDownloads;

  /// No description provided for @brwNoMatchingDownloadedAlbums.
  ///
  /// In en, this message translates to:
  /// **'No matching downloaded albums.'**
  String get brwNoMatchingDownloadedAlbums;

  /// No description provided for @brwNoDownloadedAlbums.
  ///
  /// In en, this message translates to:
  /// **'No downloaded albums yet.'**
  String get brwNoDownloadedAlbums;

  /// No description provided for @brwNoMatchingDownloadedPlaylists.
  ///
  /// In en, this message translates to:
  /// **'No matching downloaded playlists.'**
  String get brwNoMatchingDownloadedPlaylists;

  /// No description provided for @brwNoDownloadedPlaylists.
  ///
  /// In en, this message translates to:
  /// **'No downloaded playlists yet.'**
  String get brwNoDownloadedPlaylists;

  /// No description provided for @brwNoMatchingDownloadedTracks.
  ///
  /// In en, this message translates to:
  /// **'No matching downloaded tracks.'**
  String get brwNoMatchingDownloadedTracks;

  /// No description provided for @brwQueueAndTransfersCount.
  ///
  /// In en, this message translates to:
  /// **'Queue & transfers ({count})'**
  String brwQueueAndTransfersCount(int count);

  /// No description provided for @brwNoDownloadedItemsMatch.
  ///
  /// In en, this message translates to:
  /// **'No downloaded items match \"{query}\".'**
  String brwNoDownloadedItemsMatch(String query);

  /// No description provided for @brwRemoveDownloadedPlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove downloaded playlist?'**
  String get brwRemoveDownloadedPlaylistTitle;

  /// No description provided for @brwRemoveDownloadedAlbumTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove downloaded album?'**
  String get brwRemoveDownloadedAlbumTitle;

  /// No description provided for @brwRemoveOfflineDownloadsBody.
  ///
  /// In en, this message translates to:
  /// **'Remove offline downloads for \"{title}\" from this device?'**
  String brwRemoveOfflineDownloadsBody(String title);

  /// No description provided for @brwClearAllDownloadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all downloads?'**
  String get brwClearAllDownloadsTitle;

  /// No description provided for @brwClearAllDownloadsBody.
  ///
  /// In en, this message translates to:
  /// **'Removes all downloaded audio, offline covers, and cached lyrics from this device.'**
  String get brwClearAllDownloadsBody;

  /// No description provided for @brwStorageUsedOfflineTracksPaused.
  ///
  /// In en, this message translates to:
  /// **'{size} used · {count} offline tracks · Paused'**
  String brwStorageUsedOfflineTracksPaused(String size, int count);

  /// No description provided for @brwStorageUsedOfflineTracks.
  ///
  /// In en, this message translates to:
  /// **'{size} used · {count} offline tracks'**
  String brwStorageUsedOfflineTracks(String size, int count);

  /// No description provided for @brwCapUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Cap: Unlimited'**
  String get brwCapUnlimited;

  /// No description provided for @brwCapLabel.
  ///
  /// In en, this message translates to:
  /// **'Cap: {size}'**
  String brwCapLabel(String size);

  /// No description provided for @brwCachingLyrics.
  ///
  /// In en, this message translates to:
  /// **'Caching lyrics…'**
  String get brwCachingLyrics;

  /// No description provided for @brwCacheLyricsCount.
  ///
  /// In en, this message translates to:
  /// **'Cache lyrics ({count})'**
  String brwCacheLyricsCount(int count);

  /// No description provided for @brwPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get brwPaused;

  /// No description provided for @brwDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get brwDownloadFailed;

  /// No description provided for @brwOfflineProgressSize.
  ///
  /// In en, this message translates to:
  /// **'{done}/{total} offline · {size}'**
  String brwOfflineProgressSize(int done, int total, String size);

  /// No description provided for @brwMoreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get brwMoreActions;

  /// No description provided for @brwSyncCollection.
  ///
  /// In en, this message translates to:
  /// **'Sync collection'**
  String get brwSyncCollection;

  /// No description provided for @brwRedownloadAtCurrentQuality.
  ///
  /// In en, this message translates to:
  /// **'Re-download at Current Quality'**
  String get brwRedownloadAtCurrentQuality;

  /// No description provided for @brwRemoveDownload.
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get brwRemoveDownload;

  /// No description provided for @brwTrackAlreadyInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'This track is already in \"{name}\".'**
  String brwTrackAlreadyInPlaylist(String name);

  /// No description provided for @brwAllTracksAlreadyInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'All {count} tracks are already in \"{name}\".'**
  String brwAllTracksAlreadyInPlaylist(int count, String name);

  /// No description provided for @brwSomeTracksAlreadyInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'{duplicateCount} of {totalCount} tracks are already in \"{name}\".'**
  String brwSomeTracksAlreadyInPlaylist(
    int duplicateCount,
    int totalCount,
    String name,
  );

  /// No description provided for @brwSkipDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Skip Duplicates'**
  String get brwSkipDuplicates;

  /// No description provided for @brwRemovedDuplicateTracks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Removed 1 duplicate track from \"{name}\"} other{Removed {count} duplicate tracks from \"{name}\"}}'**
  String brwRemovedDuplicateTracks(int count, String name);

  /// No description provided for @brwFailedRemoveDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove duplicates: {error}'**
  String brwFailedRemoveDuplicates(String error);

  /// No description provided for @brwNeedAtLeastTwoTracksToSort.
  ///
  /// In en, this message translates to:
  /// **'Need at least 2 tracks to sort'**
  String get brwNeedAtLeastTwoTracksToSort;

  /// No description provided for @brwSortedPlaylistBy.
  ///
  /// In en, this message translates to:
  /// **'Sorted \"{name}\" by {field} ({order})'**
  String brwSortedPlaylistBy(String name, String field, String order);

  /// No description provided for @brwOrderAscendingHint.
  ///
  /// In en, this message translates to:
  /// **'A–Z / Low–High'**
  String get brwOrderAscendingHint;

  /// No description provided for @brwOrderDescendingHint.
  ///
  /// In en, this message translates to:
  /// **'Z–A / High–Low'**
  String get brwOrderDescendingHint;

  /// No description provided for @brwFailedSortPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to sort playlist: {error}'**
  String brwFailedSortPlaylist(String error);

  /// No description provided for @brwSortFieldRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get brwSortFieldRating;

  /// No description provided for @brwSortAndSaveOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort & Save Order'**
  String get brwSortAndSaveOrderTitle;

  /// No description provided for @brwSortAndSave.
  ///
  /// In en, this message translates to:
  /// **'Sort & Save'**
  String get brwSortAndSave;

  /// No description provided for @brwClone.
  ///
  /// In en, this message translates to:
  /// **'Clone'**
  String get brwClone;

  /// No description provided for @brwPlaylistCopyName.
  ///
  /// In en, this message translates to:
  /// **'{name} (Copy)'**
  String brwPlaylistCopyName(String name);

  /// No description provided for @brwCopiesTrackCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Copies 1 track} other{Copies {count} tracks}}'**
  String brwCopiesTrackCount(int count);

  /// No description provided for @brwClonedPlaylistAs.
  ///
  /// In en, this message translates to:
  /// **'Cloned playlist as \"{name}\"'**
  String brwClonedPlaylistAs(String name);

  /// No description provided for @brwFailedClonePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to clone playlist: {error}'**
  String brwFailedClonePlaylist(String error);

  /// No description provided for @brwAddsTrackCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Adds 1 track} other{Adds {count} tracks}}'**
  String brwAddsTrackCount(int count);

  /// No description provided for @brwCreatedPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Created playlist \"{name}\"'**
  String brwCreatedPlaylist(String name);

  /// No description provided for @brwFailedCreatePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to create playlist: {error}'**
  String brwFailedCreatePlaylist(String error);

  /// No description provided for @brwFailedLoadPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Failed to load playlists: {error}'**
  String brwFailedLoadPlaylists(String error);

  /// No description provided for @brwAddedItemToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Added \"{item}\" to {playlist}'**
  String brwAddedItemToPlaylist(String item, String playlist);

  /// No description provided for @brwFailedAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to add to playlist: {error}'**
  String brwFailedAddToPlaylist(String error);

  /// No description provided for @brwNewPlaylistEllipsis.
  ///
  /// In en, this message translates to:
  /// **'New playlist…'**
  String get brwNewPlaylistEllipsis;

  /// No description provided for @brwFailedUpdatePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to update playlist: {error}'**
  String brwFailedUpdatePlaylist(String error);

  /// No description provided for @brwVisibleToOtherUsers.
  ///
  /// In en, this message translates to:
  /// **'Visible to other users on this server'**
  String get brwVisibleToOtherUsers;

  /// No description provided for @brwOnlyVisibleToYou.
  ///
  /// In en, this message translates to:
  /// **'Only visible to you'**
  String get brwOnlyVisibleToYou;

  /// No description provided for @brwDeletePlaylistFromServer.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\" from the server?'**
  String brwDeletePlaylistFromServer(String name);

  /// No description provided for @brwFailedDeletePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete playlist: {error}'**
  String brwFailedDeletePlaylist(String error);

  /// No description provided for @brwAddedTracksToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 track to \"{name}\"} other{Added {count} tracks to \"{name}\"}}'**
  String brwAddedTracksToPlaylist(int count, String name);

  /// No description provided for @brwFailedAddTracks.
  ///
  /// In en, this message translates to:
  /// **'Failed to add tracks: {error}'**
  String brwFailedAddTracks(String error);

  /// No description provided for @brwAddTracksToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add tracks to {name}'**
  String brwAddTracksToPlaylist(String name);

  /// No description provided for @brwSearchSongsToAddHint.
  ///
  /// In en, this message translates to:
  /// **'Search songs to add…'**
  String get brwSearchSongsToAddHint;

  /// No description provided for @brwTypeToSearchTracks.
  ///
  /// In en, this message translates to:
  /// **'Type to search your library for tracks'**
  String get brwTypeToSearchTracks;

  /// No description provided for @brwNoTracksFoundForQuery.
  ///
  /// In en, this message translates to:
  /// **'No tracks found for \"{query}\"'**
  String brwNoTracksFoundForQuery(String query);

  /// No description provided for @brwSelectTracksToAdd.
  ///
  /// In en, this message translates to:
  /// **'Select tracks to add'**
  String get brwSelectTracksToAdd;

  /// No description provided for @brwSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String brwSelectedCount(int count);

  /// No description provided for @brwM3u8PlaylistsFileType.
  ///
  /// In en, this message translates to:
  /// **'M3U8 Playlists'**
  String get brwM3u8PlaylistsFileType;

  /// No description provided for @brwExportedFileToPath.
  ///
  /// In en, this message translates to:
  /// **'Exported \"{filename}\" to {path}'**
  String brwExportedFileToPath(String filename, String path);

  /// No description provided for @brwCopiedM3u8ToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied M3U8 export for \"{name}\" to clipboard'**
  String brwCopiedM3u8ToClipboard(String name);

  /// No description provided for @brwFailedExportM3u8.
  ///
  /// In en, this message translates to:
  /// **'Failed to export M3U8: {error}'**
  String brwFailedExportM3u8(String error);

  /// No description provided for @brwImportedPlaylistDefault.
  ///
  /// In en, this message translates to:
  /// **'Imported Playlist'**
  String get brwImportedPlaylistDefault;

  /// No description provided for @brwImportedPlaylistMatchedUnmatched.
  ///
  /// In en, this message translates to:
  /// **'Imported \"{name}\": {matched}/{total} tracks matched ({unmatched} unmatched)'**
  String brwImportedPlaylistMatchedUnmatched(
    String name,
    int matched,
    int total,
    int unmatched,
  );

  /// No description provided for @brwImportedPlaylistMatched.
  ///
  /// In en, this message translates to:
  /// **'Imported \"{name}\": {matched}/{total} tracks matched'**
  String brwImportedPlaylistMatched(String name, int matched, int total);

  /// No description provided for @brwFailedImportM3u8.
  ///
  /// In en, this message translates to:
  /// **'Failed to import M3U8: {error}'**
  String brwFailedImportM3u8(String error);

  /// No description provided for @brwM3uPlaylistsFileType.
  ///
  /// In en, this message translates to:
  /// **'M3U / M3U8 Playlists'**
  String get brwM3uPlaylistsFileType;

  /// No description provided for @brwCouldNotReadFile.
  ///
  /// In en, this message translates to:
  /// **'Could not read file: {error}'**
  String brwCouldNotReadFile(String error);

  /// No description provided for @brwChooseM3u8OrPaste.
  ///
  /// In en, this message translates to:
  /// **'Choose an M3U8 file or paste playlist entries.'**
  String get brwChooseM3u8OrPaste;

  /// No description provided for @brwImportM3u8Title.
  ///
  /// In en, this message translates to:
  /// **'Import M3U8 Playlist'**
  String get brwImportM3u8Title;

  /// No description provided for @brwImportM3u8IntoTitle.
  ///
  /// In en, this message translates to:
  /// **'Import M3U8 into \"{name}\"'**
  String brwImportM3u8IntoTitle(String name);

  /// No description provided for @brwChooseM3u8File.
  ///
  /// In en, this message translates to:
  /// **'Choose .m3u8 / .m3u file…'**
  String get brwChooseM3u8File;

  /// No description provided for @brwPlaylistNameOptionalInFile.
  ///
  /// In en, this message translates to:
  /// **'Playlist name (optional if set in file)'**
  String get brwPlaylistNameOptionalInFile;

  /// No description provided for @brwM3u8ContentLabel.
  ///
  /// In en, this message translates to:
  /// **'M3U8 / M3U content'**
  String get brwM3u8ContentLabel;

  /// No description provided for @brwCloseCommandPalette.
  ///
  /// In en, this message translates to:
  /// **'Close Command Palette'**
  String get brwCloseCommandPalette;

  /// No description provided for @brwCloseKeyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Close Keyboard Shortcuts'**
  String get brwCloseKeyboardShortcuts;

  /// No description provided for @brwSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed: {error}'**
  String brwSearchFailed(String error);

  /// No description provided for @brwPalettePauseSub.
  ///
  /// In en, this message translates to:
  /// **'Pause active playback'**
  String get brwPalettePauseSub;

  /// No description provided for @brwPaletteResumeSub.
  ///
  /// In en, this message translates to:
  /// **'Resume playback'**
  String get brwPaletteResumeSub;

  /// No description provided for @brwPaletteTogglePlaybackSub.
  ///
  /// In en, this message translates to:
  /// **'Toggle playback'**
  String get brwPaletteTogglePlaybackSub;

  /// No description provided for @brwPaletteNextTrackSub.
  ///
  /// In en, this message translates to:
  /// **'Skip to the next track in queue'**
  String get brwPaletteNextTrackSub;

  /// No description provided for @brwPalettePrevTrackSub.
  ///
  /// In en, this message translates to:
  /// **'Return to the previous track'**
  String get brwPalettePrevTrackSub;

  /// No description provided for @brwPaletteShuffleOnSub.
  ///
  /// In en, this message translates to:
  /// **'Shuffle is currently on'**
  String get brwPaletteShuffleOnSub;

  /// No description provided for @brwPaletteShuffleOffSub.
  ///
  /// In en, this message translates to:
  /// **'Shuffle the queue'**
  String get brwPaletteShuffleOffSub;

  /// No description provided for @brwPaletteCurrentValue.
  ///
  /// In en, this message translates to:
  /// **'Current: {value}'**
  String brwPaletteCurrentValue(String value);

  /// No description provided for @brwPaletteActiveValue.
  ///
  /// In en, this message translates to:
  /// **'Active: {value}'**
  String brwPaletteActiveValue(String value);

  /// No description provided for @brwPaletteSleepTimer30m.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer (30m)'**
  String get brwPaletteSleepTimer30m;

  /// No description provided for @brwPaletteSleepTimer30mSub.
  ///
  /// In en, this message translates to:
  /// **'Fade out and pause playback in 30 minutes'**
  String get brwPaletteSleepTimer30mSub;

  /// No description provided for @brwPaletteSleepAndSpeed.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer & Playback Speed'**
  String get brwPaletteSleepAndSpeed;

  /// No description provided for @brwPaletteSpeedAndSleepSub.
  ///
  /// In en, this message translates to:
  /// **'Speed: {speed} · Sleep: {sleep}'**
  String brwPaletteSpeedAndSleepSub(String speed, String sleep);

  /// No description provided for @brwPaletteEqSub.
  ///
  /// In en, this message translates to:
  /// **'Open parametric and graphic EQ presets'**
  String get brwPaletteEqSub;

  /// No description provided for @brwPaletteListeningSessions.
  ///
  /// In en, this message translates to:
  /// **'Listening Sessions'**
  String get brwPaletteListeningSessions;

  /// No description provided for @brwPaletteListeningSessionsSub.
  ///
  /// In en, this message translates to:
  /// **'Host or join a shared listening session'**
  String get brwPaletteListeningSessionsSub;

  /// No description provided for @brwPaletteSonicPath.
  ///
  /// In en, this message translates to:
  /// **'Build Acoustic Bridge (Sonic Path)'**
  String get brwPaletteSonicPath;

  /// No description provided for @brwPaletteSonicPathSub.
  ///
  /// In en, this message translates to:
  /// **'Find a smooth sonic transition between two tracks'**
  String get brwPaletteSonicPathSub;

  /// No description provided for @brwPaletteGoHomeSub.
  ///
  /// In en, this message translates to:
  /// **'Jump to your home feed'**
  String get brwPaletteGoHomeSub;

  /// No description provided for @brwPaletteGoLibrarySub.
  ///
  /// In en, this message translates to:
  /// **'Browse albums, tracks, genres, folders, and artists'**
  String get brwPaletteGoLibrarySub;

  /// No description provided for @brwPaletteGoPlaylistsSub.
  ///
  /// In en, this message translates to:
  /// **'View and manage your playlists'**
  String get brwPaletteGoPlaylistsSub;

  /// No description provided for @brwPaletteGoDownloadsSub.
  ///
  /// In en, this message translates to:
  /// **'Offline tracks and cached albums'**
  String get brwPaletteGoDownloadsSub;

  /// No description provided for @brwPaletteDisableOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Disable Offline Mode'**
  String get brwPaletteDisableOfflineMode;

  /// No description provided for @brwPaletteEnableOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Enable Offline Mode'**
  String get brwPaletteEnableOfflineMode;

  /// No description provided for @brwPaletteDisableOfflineSub.
  ///
  /// In en, this message translates to:
  /// **'Resume server sync, online browsing, and scrobble uploads'**
  String get brwPaletteDisableOfflineSub;

  /// No description provided for @brwPaletteEnableOfflineSub.
  ///
  /// In en, this message translates to:
  /// **'Use local downloads & cache only; queue scrobbles offline'**
  String get brwPaletteEnableOfflineSub;

  /// No description provided for @brwPaletteOpenLocalAudio.
  ///
  /// In en, this message translates to:
  /// **'Open Local Audio File…'**
  String get brwPaletteOpenLocalAudio;

  /// No description provided for @brwPaletteOpenLocalAudioSub.
  ///
  /// In en, this message translates to:
  /// **'Play local MP3, FLAC, Opus, or M4A files directly from disk'**
  String get brwPaletteOpenLocalAudioSub;

  /// No description provided for @brwAudioFilesType.
  ///
  /// In en, this message translates to:
  /// **'Audio files'**
  String get brwAudioFilesType;

  /// No description provided for @brwPaletteStatsSub.
  ///
  /// In en, this message translates to:
  /// **'View top artists, albums, tracks, and listening recap'**
  String get brwPaletteStatsSub;

  /// No description provided for @brwPalettePlayHistory.
  ///
  /// In en, this message translates to:
  /// **'Play History'**
  String get brwPalettePlayHistory;

  /// No description provided for @brwPalettePlayHistorySub.
  ///
  /// In en, this message translates to:
  /// **'Chronological log of recently scrobbled tracks'**
  String get brwPalettePlayHistorySub;

  /// No description provided for @brwPaletteRescanLocalLibrary.
  ///
  /// In en, this message translates to:
  /// **'Rescan Local Library'**
  String get brwPaletteRescanLocalLibrary;

  /// No description provided for @brwPaletteRescanLocalLibrarySub.
  ///
  /// In en, this message translates to:
  /// **'Scan local music folders for new or updated audio files'**
  String get brwPaletteRescanLocalLibrarySub;

  /// No description provided for @brwPaletteLocalMusicFolders.
  ///
  /// In en, this message translates to:
  /// **'Local Music Folders'**
  String get brwPaletteLocalMusicFolders;

  /// No description provided for @brwPaletteLocalMusicFoldersSub.
  ///
  /// In en, this message translates to:
  /// **'Manage local folders and M3U playlists in Settings'**
  String get brwPaletteLocalMusicFoldersSub;

  /// No description provided for @brwPaletteLiveServerActivity.
  ///
  /// In en, this message translates to:
  /// **'Live Server Activity'**
  String get brwPaletteLiveServerActivity;

  /// No description provided for @brwPaletteLiveServerActivitySub.
  ///
  /// In en, this message translates to:
  /// **'See what listeners are currently playing on the server'**
  String get brwPaletteLiveServerActivitySub;

  /// No description provided for @brwPaletteBookmarksSub.
  ///
  /// In en, this message translates to:
  /// **'Resume tracks from saved playback positions'**
  String get brwPaletteBookmarksSub;

  /// No description provided for @brwPaletteSaveBookmark.
  ///
  /// In en, this message translates to:
  /// **'Save Bookmark…'**
  String get brwPaletteSaveBookmark;

  /// No description provided for @brwPaletteSaveBookmarkSub.
  ///
  /// In en, this message translates to:
  /// **'Bookmark the current position in \"{title}\"'**
  String brwPaletteSaveBookmarkSub(String title);

  /// No description provided for @brwPaletteRadioSub.
  ///
  /// In en, this message translates to:
  /// **'Stream live internet radio stations from your server'**
  String get brwPaletteRadioSub;

  /// No description provided for @brwPalettePodcastsSub.
  ///
  /// In en, this message translates to:
  /// **'Browse subscribed podcast channels and episodes'**
  String get brwPalettePodcastsSub;

  /// No description provided for @brwPaletteOnzokuManagerSub.
  ///
  /// In en, this message translates to:
  /// **'Manage API keys, shares, invites, and federation'**
  String get brwPaletteOnzokuManagerSub;

  /// No description provided for @brwPaletteServerAdmin.
  ///
  /// In en, this message translates to:
  /// **'Server Admin'**
  String get brwPaletteServerAdmin;

  /// No description provided for @brwPaletteServerAdminSub.
  ///
  /// In en, this message translates to:
  /// **'Users, libraries, tagger, sonic, transcode, and logs'**
  String get brwPaletteServerAdminSub;

  /// No description provided for @brwPalettePlayerLayoutEditor.
  ///
  /// In en, this message translates to:
  /// **'Player Layout Editor'**
  String get brwPalettePlayerLayoutEditor;

  /// No description provided for @brwPalettePlayerLayoutEditorSub.
  ///
  /// In en, this message translates to:
  /// **'Customize modular Now Playing layout and presets'**
  String get brwPalettePlayerLayoutEditorSub;

  /// No description provided for @brwPaletteGoSettingsSub.
  ///
  /// In en, this message translates to:
  /// **'Appearance, playback, equalizer, and desktop preferences'**
  String get brwPaletteGoSettingsSub;

  /// No description provided for @brwPaletteToggleLightDark.
  ///
  /// In en, this message translates to:
  /// **'Toggle Light / Dark Theme'**
  String get brwPaletteToggleLightDark;

  /// No description provided for @brwPaletteThemePrefix.
  ///
  /// In en, this message translates to:
  /// **'Theme: {name}'**
  String brwPaletteThemePrefix(String name);

  /// No description provided for @brwPaletteActiveTheme.
  ///
  /// In en, this message translates to:
  /// **'Active theme'**
  String get brwPaletteActiveTheme;

  /// No description provided for @brwPaletteSwitchColorTheme.
  ///
  /// In en, this message translates to:
  /// **'Switch color theme'**
  String get brwPaletteSwitchColorTheme;

  /// No description provided for @brwPaletteLayoutPrefix.
  ///
  /// In en, this message translates to:
  /// **'Layout: {name}'**
  String brwPaletteLayoutPrefix(String name);

  /// No description provided for @brwPaletteActiveLayout.
  ///
  /// In en, this message translates to:
  /// **'Active layout'**
  String get brwPaletteActiveLayout;

  /// No description provided for @brwPaletteSwitchNowPlayingLayout.
  ///
  /// In en, this message translates to:
  /// **'Switch Now Playing layout'**
  String get brwPaletteSwitchNowPlayingLayout;

  /// No description provided for @brwPaletteOpenQueue.
  ///
  /// In en, this message translates to:
  /// **'Open Queue'**
  String get brwPaletteOpenQueue;

  /// No description provided for @brwPaletteOpenQueueSub.
  ///
  /// In en, this message translates to:
  /// **'Show the docked play queue panel'**
  String get brwPaletteOpenQueueSub;

  /// No description provided for @brwPaletteToggleLyrics.
  ///
  /// In en, this message translates to:
  /// **'Toggle Lyrics'**
  String get brwPaletteToggleLyrics;

  /// No description provided for @brwPaletteHideLyricsSub.
  ///
  /// In en, this message translates to:
  /// **'Hide the docked lyrics panel'**
  String get brwPaletteHideLyricsSub;

  /// No description provided for @brwPaletteOpenLyricsSub.
  ///
  /// In en, this message translates to:
  /// **'Open live lyrics in the right panel'**
  String get brwPaletteOpenLyricsSub;

  /// No description provided for @brwPaletteShortcutsSub.
  ///
  /// In en, this message translates to:
  /// **'View all Kikite desktop shortcuts'**
  String get brwPaletteShortcutsSub;

  /// No description provided for @brwPaletteSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Type a command or search tracks, albums, artists...'**
  String get brwPaletteSearchHint;

  /// No description provided for @brwCloseEsc.
  ///
  /// In en, this message translates to:
  /// **'Close (Esc)'**
  String get brwCloseEsc;

  /// No description provided for @brwNoMatchingActionsFor.
  ///
  /// In en, this message translates to:
  /// **'No matching actions for \"{query}\"'**
  String brwNoMatchingActionsFor(String query);

  /// No description provided for @brwSectionQuickActions.
  ///
  /// In en, this message translates to:
  /// **'QUICK ACTIONS'**
  String get brwSectionQuickActions;

  /// No description provided for @brwSectionTracks.
  ///
  /// In en, this message translates to:
  /// **'TRACKS'**
  String get brwSectionTracks;

  /// No description provided for @brwMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get brwMoreOptions;

  /// No description provided for @brwPlayAlbum.
  ///
  /// In en, this message translates to:
  /// **'Play album'**
  String get brwPlayAlbum;

  /// No description provided for @brwPlayTopSongs.
  ///
  /// In en, this message translates to:
  /// **'Play top songs'**
  String get brwPlayTopSongs;

  /// No description provided for @brwAddTopSongsToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add top songs to queue'**
  String get brwAddTopSongsToQueue;

  /// No description provided for @brwStartArtistRadio.
  ///
  /// In en, this message translates to:
  /// **'Start artist radio'**
  String get brwStartArtistRadio;

  /// No description provided for @brwNoMatchesFor.
  ///
  /// In en, this message translates to:
  /// **'No matches for \"{query}\"'**
  String brwNoMatchesFor(String query);

  /// No description provided for @brwViewAllResultsFor.
  ///
  /// In en, this message translates to:
  /// **'View all results for \"{query}\"'**
  String brwViewAllResultsFor(String query);

  /// No description provided for @brwShortcutSeek5s.
  ///
  /// In en, this message translates to:
  /// **'Seek -5s / +5s'**
  String get brwShortcutSeek5s;

  /// No description provided for @brwShortcutSeek10s.
  ///
  /// In en, this message translates to:
  /// **'Seek -10s / +10s'**
  String get brwShortcutSeek10s;

  /// No description provided for @brwShortcutPrevNextTrack.
  ///
  /// In en, this message translates to:
  /// **'Previous / Next track'**
  String get brwShortcutPrevNextTrack;

  /// No description provided for @brwShortcutVolume5.
  ///
  /// In en, this message translates to:
  /// **'Volume +5% / -5%'**
  String get brwShortcutVolume5;

  /// No description provided for @brwShortcutMuteUnmute.
  ///
  /// In en, this message translates to:
  /// **'Mute / Unmute'**
  String get brwShortcutMuteUnmute;

  /// No description provided for @brwShortcutToggleShuffle.
  ///
  /// In en, this message translates to:
  /// **'Toggle shuffle'**
  String get brwShortcutToggleShuffle;

  /// No description provided for @brwShortcutCycleRepeat.
  ///
  /// In en, this message translates to:
  /// **'Cycle repeat mode'**
  String get brwShortcutCycleRepeat;

  /// No description provided for @brwShortcutStarTrack.
  ///
  /// In en, this message translates to:
  /// **'Star / Favorite current track'**
  String get brwShortcutStarTrack;

  /// No description provided for @brwShortcutToggleLyrics.
  ///
  /// In en, this message translates to:
  /// **'Toggle lyrics'**
  String get brwShortcutToggleLyrics;

  /// No description provided for @brwShortcutTrackInfo.
  ///
  /// In en, this message translates to:
  /// **'Track info & credits'**
  String get brwShortcutTrackInfo;

  /// No description provided for @brwShortcutOpenPalette.
  ///
  /// In en, this message translates to:
  /// **'Open Command Palette'**
  String get brwShortcutOpenPalette;

  /// No description provided for @brwShortcutFocusSearch.
  ///
  /// In en, this message translates to:
  /// **'Focus search / filter'**
  String get brwShortcutFocusSearch;

  /// No description provided for @brwShortcutGoToSearch.
  ///
  /// In en, this message translates to:
  /// **'Go to Search'**
  String get brwShortcutGoToSearch;

  /// No description provided for @brwShortcutToggleQueueLyrics.
  ///
  /// In en, this message translates to:
  /// **'Toggle Queue & Lyrics panel'**
  String get brwShortcutToggleQueueLyrics;

  /// No description provided for @brwShortcutToggleExpandedPlayer.
  ///
  /// In en, this message translates to:
  /// **'Toggle Expanded / Fullscreen player'**
  String get brwShortcutToggleExpandedPlayer;

  /// No description provided for @brwShortcutNavBackForward.
  ///
  /// In en, this message translates to:
  /// **'Navigate back / forward'**
  String get brwShortcutNavBackForward;

  /// No description provided for @brwShortcutCloseOverlay.
  ///
  /// In en, this message translates to:
  /// **'Close overlay / collapse player'**
  String get brwShortcutCloseOverlay;

  /// No description provided for @brwShortcutShowShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Show keyboard shortcuts'**
  String get brwShortcutShowShortcuts;

  /// No description provided for @brwCustomize.
  ///
  /// In en, this message translates to:
  /// **'Customize'**
  String get brwCustomize;

  /// No description provided for @brwSectionPlayback.
  ///
  /// In en, this message translates to:
  /// **'PLAYBACK'**
  String get brwSectionPlayback;

  /// No description provided for @brwSectionNavigationView.
  ///
  /// In en, this message translates to:
  /// **'NAVIGATION & VIEW'**
  String get brwSectionNavigationView;

  /// No description provided for @brwFailedListAlbums.
  ///
  /// In en, this message translates to:
  /// **'Failed to list albums: {error}'**
  String brwFailedListAlbums(String error);

  /// No description provided for @brwErrorPrefix.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String brwErrorPrefix(String error);

  /// No description provided for @brwFailedReadDroppedFiles.
  ///
  /// In en, this message translates to:
  /// **'Failed to read dropped files: {error}'**
  String brwFailedReadDroppedFiles(String error);

  /// No description provided for @brwNoSupportedDroppedFiles.
  ///
  /// In en, this message translates to:
  /// **'No supported audio files, archives, cover art, or .lrc files found.'**
  String get brwNoSupportedDroppedFiles;

  /// No description provided for @brwAudioArchivesCompanionType.
  ///
  /// In en, this message translates to:
  /// **'Audio, Archives & Companion Files'**
  String get brwAudioArchivesCompanionType;

  /// No description provided for @brwFilePickerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'File picker is unavailable on this system.'**
  String get brwFilePickerUnavailable;

  /// No description provided for @brwFailedReadFolder.
  ///
  /// In en, this message translates to:
  /// **'Failed to read folder \"{name}\": {error}'**
  String brwFailedReadFolder(String name, String error);

  /// No description provided for @brwNoSupportedFilesInFolder.
  ///
  /// In en, this message translates to:
  /// **'No supported audio, cover art, or .lrc files found in \"{name}\".'**
  String brwNoSupportedFilesInFolder(String name);

  /// No description provided for @brwMusicLibraryDefault.
  ///
  /// In en, this message translates to:
  /// **'music library'**
  String get brwMusicLibraryDefault;

  /// No description provided for @brwServerLibraryDefault.
  ///
  /// In en, this message translates to:
  /// **'server library'**
  String get brwServerLibraryDefault;

  /// No description provided for @brwFileDoesNotExist.
  ///
  /// In en, this message translates to:
  /// **'File does not exist'**
  String get brwFileDoesNotExist;

  /// No description provided for @brwCannotReadFileStream.
  ///
  /// In en, this message translates to:
  /// **'Cannot read file stream'**
  String get brwCannotReadFileStream;

  /// No description provided for @brwCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get brwCancelled;

  /// No description provided for @brwUploadCancelledSummary.
  ///
  /// In en, this message translates to:
  /// **'Upload cancelled ({done} of {total} completed)'**
  String brwUploadCancelledSummary(int done, int total);

  /// No description provided for @brwUploadFailedSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Upload failed (1 file failed)} other{Upload failed ({count} files failed)}}'**
  String brwUploadFailedSummary(int count);

  /// No description provided for @brwUploadBeetsSummaryWithFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Uploaded 1 track — queued for Beets auto-tagging ({failed} failed)} other{Uploaded {count} tracks — queued for Beets auto-tagging ({failed} failed)}}'**
  String brwUploadBeetsSummaryWithFailed(int count, int failed);

  /// No description provided for @brwUploadBeetsSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Uploaded 1 track — queued for Beets auto-tagging} other{Uploaded {count} tracks — queued for Beets auto-tagging}}'**
  String brwUploadBeetsSummary(int count);

  /// No description provided for @brwUploadSuccessSummaryWithFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Uploaded 1 track to {dest} — library updated ({failed} failed)} other{Uploaded {count} tracks to {dest} — library updated ({failed} failed)}}'**
  String brwUploadSuccessSummaryWithFailed(int count, String dest, int failed);

  /// No description provided for @brwUploadSuccessSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Uploaded 1 track to {dest} — library updated} other{Uploaded {count} tracks to {dest} — library updated}}'**
  String brwUploadSuccessSummary(int count, String dest);

  /// No description provided for @brwUploadSkippedSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Skipped 1 file} other{Skipped {count} files}}'**
  String brwUploadSkippedSummary(int count);

  /// No description provided for @brwUploadFinished.
  ///
  /// In en, this message translates to:
  /// **'Upload finished'**
  String get brwUploadFinished;

  /// No description provided for @brwUploadAndManageMusic.
  ///
  /// In en, this message translates to:
  /// **'Upload & manage music'**
  String get brwUploadAndManageMusic;

  /// No description provided for @brwManageUploads.
  ///
  /// In en, this message translates to:
  /// **'Manage uploads'**
  String get brwManageUploads;

  /// No description provided for @brwMyUploadLibrary.
  ///
  /// In en, this message translates to:
  /// **'My upload library'**
  String get brwMyUploadLibrary;

  /// No description provided for @brwUploadEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add audio tracks, archives (.zip, .tar.gz, .tar.bz2), cover art, or .lrc lyrics.'**
  String get brwUploadEmptyHint;

  /// No description provided for @brwFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String brwFileCount(int count);

  /// No description provided for @brwCancelling.
  ///
  /// In en, this message translates to:
  /// **'Cancelling…'**
  String get brwCancelling;

  /// No description provided for @brwUploadingProgress.
  ///
  /// In en, this message translates to:
  /// **'Uploading {done}/{total}…'**
  String brwUploadingProgress(int done, int total);

  /// No description provided for @brwUploadAction.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get brwUploadAction;

  /// No description provided for @brwStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get brwStatusPending;

  /// No description provided for @brwStatusIngesting.
  ///
  /// In en, this message translates to:
  /// **'Ingesting…'**
  String get brwStatusIngesting;

  /// No description provided for @brwStatusUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get brwStatusUploading;

  /// No description provided for @brwStatusQueuedForBeets.
  ///
  /// In en, this message translates to:
  /// **'Queued for Beets'**
  String get brwStatusQueuedForBeets;

  /// No description provided for @brwStatusSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get brwStatusSkipped;

  /// No description provided for @brwRemoveItemTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String brwRemoveItemTooltip(String name);

  /// No description provided for @brwCouldNotLoadUploadLib.
  ///
  /// In en, this message translates to:
  /// **'Could not load upload library: {error}'**
  String brwCouldNotLoadUploadLib(String error);

  /// No description provided for @brwNoPersonalUploadLib.
  ///
  /// In en, this message translates to:
  /// **'No personal upload library created yet — upload a track to create one.'**
  String get brwNoPersonalUploadLib;

  /// No description provided for @brwPublicToAll.
  ///
  /// In en, this message translates to:
  /// **'Public to all'**
  String get brwPublicToAll;

  /// No description provided for @brwUploadLibStats.
  ///
  /// In en, this message translates to:
  /// **'{songs} songs · {access}/{total} users'**
  String brwUploadLibStats(int songs, int access, int total);

  /// No description provided for @brwForceScanStarted.
  ///
  /// In en, this message translates to:
  /// **'Force scan started for {name}'**
  String brwForceScanStarted(String name);

  /// No description provided for @brwLibNowPrivate.
  ///
  /// In en, this message translates to:
  /// **'{name} is now private'**
  String brwLibNowPrivate(String name);

  /// No description provided for @brwLibNowPublic.
  ///
  /// In en, this message translates to:
  /// **'{name} is now visible to all users'**
  String brwLibNowPublic(String name);

  /// No description provided for @brwMakePrivate.
  ///
  /// In en, this message translates to:
  /// **'Make private'**
  String get brwMakePrivate;

  /// No description provided for @brwMakePublicToAll.
  ///
  /// In en, this message translates to:
  /// **'Make public to all'**
  String get brwMakePublicToAll;

  /// No description provided for @brwAdminUploadLibrariesHeading.
  ///
  /// In en, this message translates to:
  /// **'All users\' upload libraries (Admin)'**
  String get brwAdminUploadLibrariesHeading;

  /// No description provided for @brwCouldNotLoadAdminUploadLibs.
  ///
  /// In en, this message translates to:
  /// **'Could not load admin upload libraries: {error}'**
  String brwCouldNotLoadAdminUploadLibs(String error);

  /// No description provided for @brwNoPerUserUploadLibs.
  ///
  /// In en, this message translates to:
  /// **'No per-user upload libraries found.'**
  String get brwNoPerUserUploadLibs;

  /// No description provided for @brwAdminLibStats.
  ///
  /// In en, this message translates to:
  /// **'{songs} songs · {albums} albums · {path}'**
  String brwAdminLibStats(int songs, int albums, String path);

  /// No description provided for @brwScanStartedFor.
  ///
  /// In en, this message translates to:
  /// **'Scan started for {name}'**
  String brwScanStartedFor(String name);

  /// No description provided for @brwLibSharedWithAll.
  ///
  /// In en, this message translates to:
  /// **'{name} shared with all users'**
  String brwLibSharedWithAll(String name);

  /// No description provided for @brwLibSetToPrivate.
  ///
  /// In en, this message translates to:
  /// **'{name} set to private'**
  String brwLibSetToPrivate(String name);

  /// No description provided for @brwRemovedLibraryEntry.
  ///
  /// In en, this message translates to:
  /// **'Removed library entry {name}'**
  String brwRemovedLibraryEntry(String name);

  /// No description provided for @brwAlbumsInLibrary.
  ///
  /// In en, this message translates to:
  /// **'Albums in {name}'**
  String brwAlbumsInLibrary(String name);

  /// No description provided for @brwDefaultLibraryName.
  ///
  /// In en, this message translates to:
  /// **'library'**
  String get brwDefaultLibraryName;

  /// No description provided for @brwNoAlbumsIndexedYet.
  ///
  /// In en, this message translates to:
  /// **'No albums indexed in this library yet.'**
  String get brwNoAlbumsIndexedYet;

  /// No description provided for @brwShareLogInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'FAIL {title}: invalid stream URL'**
  String brwShareLogInvalidUrl(String title);

  /// No description provided for @brwShareLogDownloadHttp.
  ///
  /// In en, this message translates to:
  /// **'FAIL {title}: download HTTP {code}'**
  String brwShareLogDownloadHttp(String title, int code);

  /// No description provided for @brwShareLogUploaded.
  ///
  /// In en, this message translates to:
  /// **'OK {filename} uploaded'**
  String brwShareLogUploaded(String filename);

  /// No description provided for @brwShareLogOk.
  ///
  /// In en, this message translates to:
  /// **'OK {item}'**
  String brwShareLogOk(String item);

  /// No description provided for @brwShareLogSkipReason.
  ///
  /// In en, this message translates to:
  /// **'SKIP {name}: {reason}'**
  String brwShareLogSkipReason(String name, String reason);

  /// No description provided for @brwShareLogFailReason.
  ///
  /// In en, this message translates to:
  /// **'FAIL {title}: {error}'**
  String brwShareLogFailReason(String title, String error);

  /// No description provided for @brwShareLogCancelled.
  ///
  /// In en, this message translates to:
  /// **'SKIP Import cancelled'**
  String get brwShareLogCancelled;

  /// No description provided for @brwSharedPlaylistDefault.
  ///
  /// In en, this message translates to:
  /// **'Shared Playlist'**
  String get brwSharedPlaylistDefault;

  /// No description provided for @brwShareLogSavedPlaylist.
  ///
  /// In en, this message translates to:
  /// **'OK Saved playlist \"{name}\" ({count} tracks)'**
  String brwShareLogSavedPlaylist(String name, int count);

  /// No description provided for @brwShareLogPlaylistFailed.
  ///
  /// In en, this message translates to:
  /// **'FAIL Playlist \"{name}\": {error}'**
  String brwShareLogPlaylistFailed(String name, String error);

  /// No description provided for @brwImportedTracksToServer.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Imported 1 track to {server}} other{Imported {count} tracks to {server}}}'**
  String brwImportedTracksToServer(int count, String server);

  /// No description provided for @brwDefaultServerName.
  ///
  /// In en, this message translates to:
  /// **'server'**
  String get brwDefaultServerName;

  /// No description provided for @brwSharedItemsDefault.
  ///
  /// In en, this message translates to:
  /// **'Shared items'**
  String get brwSharedItemsDefault;

  /// No description provided for @brwUploadToServer.
  ///
  /// In en, this message translates to:
  /// **'Upload to {server}'**
  String brwUploadToServer(String server);

  /// No description provided for @brwTransferTracksToLibrary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Transfer 1 track from \"{share}\" to your {server} library.} other{Transfer {count} tracks from \"{share}\" to your {server} library.}}'**
  String brwTransferTracksToLibrary(int count, String share, String server);

  /// No description provided for @brwCreatePlaylistAfterUpload.
  ///
  /// In en, this message translates to:
  /// **'Create playlist \"{name}\" after upload'**
  String brwCreatePlaylistAfterUpload(String name);

  /// No description provided for @brwImportingProgress.
  ///
  /// In en, this message translates to:
  /// **'Importing {current} / {total}…'**
  String brwImportingProgress(int current, int total);

  /// No description provided for @brwUploadAgain.
  ///
  /// In en, this message translates to:
  /// **'Upload again'**
  String get brwUploadAgain;

  /// No description provided for @brwStartUpload.
  ///
  /// In en, this message translates to:
  /// **'Start upload'**
  String get brwStartUpload;

  /// No description provided for @plrBalanceCenter.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get plrBalanceCenter;

  /// No description provided for @plrBalanceLeft.
  ///
  /// In en, this message translates to:
  /// **'L {percent}%'**
  String plrBalanceLeft(int percent);

  /// No description provided for @plrBalanceRight.
  ///
  /// In en, this message translates to:
  /// **'R {percent}%'**
  String plrBalanceRight(int percent);

  /// No description provided for @plrEqActivePreset.
  ///
  /// In en, this message translates to:
  /// **'Active · {preset}'**
  String plrEqActivePreset(String preset);

  /// No description provided for @plrEqActivePresetWithPreamp.
  ///
  /// In en, this message translates to:
  /// **'Active · {preset} · Preamp {preamp}'**
  String plrEqActivePresetWithPreamp(String preset, String preamp);

  /// No description provided for @plrEqOffSummary.
  ///
  /// In en, this message translates to:
  /// **'Off · 10-band EQ & preamp'**
  String get plrEqOffSummary;

  /// No description provided for @plrEqDeletePresetTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete preset \"{name}\"'**
  String plrEqDeletePresetTooltip(String name);

  /// No description provided for @plrEqSkipSilenceSubtitleActive.
  ///
  /// In en, this message translates to:
  /// **'Trims long silent passages below -45 dB'**
  String get plrEqSkipSilenceSubtitleActive;

  /// No description provided for @plrEqSkipSilenceSubtitleInactive.
  ///
  /// In en, this message translates to:
  /// **'Automatically skips silent passages during playback'**
  String get plrEqSkipSilenceSubtitleInactive;

  /// No description provided for @plrEqPresetNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Studio Headphones'**
  String get plrEqPresetNameHint;

  /// No description provided for @plrChannelsMono.
  ///
  /// In en, this message translates to:
  /// **'Mono (1 ch)'**
  String get plrChannelsMono;

  /// No description provided for @plrChannelsStereo.
  ///
  /// In en, this message translates to:
  /// **'Stereo (2 ch)'**
  String get plrChannelsStereo;

  /// No description provided for @plrChannelsMultichannel.
  ///
  /// In en, this message translates to:
  /// **'Multichannel ({count} ch)'**
  String plrChannelsMultichannel(int count);

  /// No description provided for @plrCreditContributor.
  ///
  /// In en, this message translates to:
  /// **'Contributor'**
  String get plrCreditContributor;

  /// No description provided for @plrCopiedValue.
  ///
  /// In en, this message translates to:
  /// **'Copied {label}'**
  String plrCopiedValue(String label);

  /// No description provided for @plrCopyValueTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy {label}'**
  String plrCopyValueTooltip(String label);

  /// No description provided for @plrBitDepth.
  ///
  /// In en, this message translates to:
  /// **'{bits}-bit'**
  String plrBitDepth(int bits);

  /// No description provided for @plrTrackNumber.
  ///
  /// In en, this message translates to:
  /// **'Track {number}'**
  String plrTrackNumber(int number);

  /// No description provided for @plrDiscNumber.
  ///
  /// In en, this message translates to:
  /// **'Disc {number}'**
  String plrDiscNumber(int number);

  /// No description provided for @plrRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove favorite'**
  String get plrRemoveFavorite;

  /// No description provided for @plrFavoriteTrack.
  ///
  /// In en, this message translates to:
  /// **'Favorite track'**
  String get plrFavoriteTrack;

  /// No description provided for @plrReplayGainWithPeak.
  ///
  /// In en, this message translates to:
  /// **'{gain} dB · peak {peak}'**
  String plrReplayGainWithPeak(String gain, String peak);

  /// No description provided for @plrFilePathLower.
  ///
  /// In en, this message translates to:
  /// **'file path'**
  String get plrFilePathLower;

  /// No description provided for @plrTrackInfoWorks.
  ///
  /// In en, this message translates to:
  /// **'Works'**
  String get plrTrackInfoWorks;

  /// No description provided for @plrTrackInfoMovements.
  ///
  /// In en, this message translates to:
  /// **'Movements'**
  String get plrTrackInfoMovements;

  /// No description provided for @plrTrackInfoGroupings.
  ///
  /// In en, this message translates to:
  /// **'Groupings'**
  String get plrTrackInfoGroupings;

  /// No description provided for @plrTrackInfoMusicBrainzId.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz ID'**
  String get plrTrackInfoMusicBrainzId;

  /// No description provided for @plrSonicConnectToSearch.
  ///
  /// In en, this message translates to:
  /// **'Connect to a server to search tracks.'**
  String get plrSonicConnectToSearch;

  /// No description provided for @plrSonicPickTwoDifferent.
  ///
  /// In en, this message translates to:
  /// **'Pick two different tracks to build an acoustic bridge.'**
  String get plrSonicPickTwoDifferent;

  /// No description provided for @plrSonicNoActiveServer.
  ///
  /// In en, this message translates to:
  /// **'No active server connection.'**
  String get plrSonicNoActiveServer;

  /// No description provided for @plrSonicNoBridgeFound.
  ///
  /// In en, this message translates to:
  /// **'No acoustic bridge found. Make sure Sonic analysis has run for both tracks.'**
  String get plrSonicNoBridgeFound;

  /// No description provided for @plrSonicAddedBridgeToQueue.
  ///
  /// In en, this message translates to:
  /// **'Added {count} bridge tracks to queue.'**
  String plrSonicAddedBridgeToQueue(int count);

  /// No description provided for @plrSonicBridgeDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Bridge: {startTitle} → {endTitle}'**
  String plrSonicBridgeDefaultName(String startTitle, String endTitle);

  /// No description provided for @plrSonicSaveBridgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Save Acoustic Bridge as Playlist'**
  String get plrSonicSaveBridgeTitle;

  /// No description provided for @plrSonicSavedPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Saved \"{name}\" ({count} tracks).'**
  String plrSonicSavedPlaylist(String name, int count);

  /// No description provided for @plrSonicFailedSavePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to save playlist: {error}'**
  String plrSonicFailedSavePlaylist(String error);

  /// No description provided for @plrSonicPathTitle.
  ///
  /// In en, this message translates to:
  /// **'Acoustic Bridge (Sonic Path)'**
  String get plrSonicPathTitle;

  /// No description provided for @plrSonicPathDescription.
  ///
  /// In en, this message translates to:
  /// **'Generate a smooth sonic transition between two tracks using audio similarity embeddings.'**
  String get plrSonicPathDescription;

  /// No description provided for @plrSonicStartTrack.
  ///
  /// In en, this message translates to:
  /// **'Start track'**
  String get plrSonicStartTrack;

  /// No description provided for @plrSonicDestinationTrack.
  ///
  /// In en, this message translates to:
  /// **'Destination track'**
  String get plrSonicDestinationTrack;

  /// No description provided for @plrSonicSearchStartTrack.
  ///
  /// In en, this message translates to:
  /// **'Search start track'**
  String get plrSonicSearchStartTrack;

  /// No description provided for @plrSonicSearchDestinationTrack.
  ///
  /// In en, this message translates to:
  /// **'Search destination track'**
  String get plrSonicSearchDestinationTrack;

  /// No description provided for @plrSonicSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Title, artist, or album…'**
  String get plrSonicSearchHint;

  /// No description provided for @plrClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get plrClearSearch;

  /// No description provided for @plrSonicBridgeLength.
  ///
  /// In en, this message translates to:
  /// **'Bridge length:'**
  String get plrSonicBridgeLength;

  /// No description provided for @plrSonicBuilding.
  ///
  /// In en, this message translates to:
  /// **'Building…'**
  String get plrSonicBuilding;

  /// No description provided for @plrSonicBuildBridge.
  ///
  /// In en, this message translates to:
  /// **'Build Bridge'**
  String get plrSonicBuildBridge;

  /// No description provided for @plrSonicPreviewCount.
  ///
  /// In en, this message translates to:
  /// **'Preview ({count} tracks)'**
  String plrSonicPreviewCount(int count);

  /// No description provided for @plrSavingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get plrSavingEllipsis;

  /// No description provided for @plrSonicSavePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save Playlist'**
  String get plrSonicSavePlaylist;

  /// No description provided for @plrSonicAddToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add to Queue'**
  String get plrSonicAddToQueue;

  /// No description provided for @plrSonicPlayBridge.
  ///
  /// In en, this message translates to:
  /// **'Play Bridge'**
  String get plrSonicPlayBridge;

  /// No description provided for @plrSonicSelectUsingSearch.
  ///
  /// In en, this message translates to:
  /// **'Select using search below'**
  String get plrSonicSelectUsingSearch;

  /// No description provided for @plrSonicPicking.
  ///
  /// In en, this message translates to:
  /// **'Picking'**
  String get plrSonicPicking;

  /// No description provided for @plrSonicChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get plrSonicChange;

  /// No description provided for @plrClearedUpNext.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Cleared 1 track from up next} other{Cleared {count} tracks from up next}}'**
  String plrClearedUpNext(int count);

  /// No description provided for @plrRemoveFromQueue.
  ///
  /// In en, this message translates to:
  /// **'Remove from queue'**
  String get plrRemoveFromQueue;

  /// No description provided for @plrQueueActions.
  ///
  /// In en, this message translates to:
  /// **'Queue actions'**
  String get plrQueueActions;

  /// No description provided for @plrNoMatchingTracksInQueue.
  ///
  /// In en, this message translates to:
  /// **'No matching tracks in queue'**
  String get plrNoMatchingTracksInQueue;

  /// No description provided for @plrQueueIsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get plrQueueIsEmpty;

  /// No description provided for @plrCastTitle.
  ///
  /// In en, this message translates to:
  /// **'Cast to device'**
  String get plrCastTitle;

  /// No description provided for @plrCastConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get plrCastConnecting;

  /// No description provided for @plrCastConnectedRelay.
  ///
  /// In en, this message translates to:
  /// **'Connected · Local relay active'**
  String get plrCastConnectedRelay;

  /// No description provided for @plrCastStopCasting.
  ///
  /// In en, this message translates to:
  /// **'Stop casting'**
  String get plrCastStopCasting;

  /// No description provided for @plrCastMobileOnlyNotice.
  ///
  /// In en, this message translates to:
  /// **'Chromecast casting requires the Android or iOS app.'**
  String get plrCastMobileOnlyNotice;

  /// No description provided for @plrCastSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching for Chromecast devices on your Wi-Fi…'**
  String get plrCastSearching;

  /// No description provided for @plrCastNoDevicesFound.
  ///
  /// In en, this message translates to:
  /// **'No Chromecast devices found.'**
  String get plrCastNoDevicesFound;

  /// No description provided for @plrCastAirplayMacSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Switches macOS system audio output (requires Auto output)'**
  String get plrCastAirplayMacSubtitle;

  /// No description provided for @plrCastAirplayIosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stream to AirPlay speakers & Apple TV'**
  String get plrCastAirplayIosSubtitle;

  /// No description provided for @plrLrclibTitleArtistRequired.
  ///
  /// In en, this message translates to:
  /// **'Track title and artist are required to publish.'**
  String get plrLrclibTitleArtistRequired;

  /// No description provided for @plrLrclibEmptyLyrics.
  ///
  /// In en, this message translates to:
  /// **'Nothing to publish: lyrics are empty.'**
  String get plrLrclibEmptyLyrics;

  /// No description provided for @plrLrclibPublished.
  ///
  /// In en, this message translates to:
  /// **'Published to LRCLIB.'**
  String get plrLrclibPublished;

  /// No description provided for @plrLrclibEndpointChallenge.
  ///
  /// In en, this message translates to:
  /// **'challenge request'**
  String get plrLrclibEndpointChallenge;

  /// No description provided for @plrLrclibEndpointPublish.
  ///
  /// In en, this message translates to:
  /// **'publish'**
  String get plrLrclibEndpointPublish;

  /// No description provided for @plrLrclibChallengeNotJson.
  ///
  /// In en, this message translates to:
  /// **'LRCLIB challenge response was not JSON.'**
  String get plrLrclibChallengeNotJson;

  /// No description provided for @plrLrclibChallengeMissingFields.
  ///
  /// In en, this message translates to:
  /// **'LRCLIB challenge response missing prefix/target.'**
  String get plrLrclibChallengeMissingFields;

  /// No description provided for @plrLrclibRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'LRCLIB {endpoint} failed ({statusCode})'**
  String plrLrclibRequestFailed(String endpoint, int statusCode);

  /// No description provided for @plrLrclibRequestFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'LRCLIB {endpoint} failed ({statusCode}): {detail}'**
  String plrLrclibRequestFailedDetail(
    String endpoint,
    int statusCode,
    String detail,
  );

  /// No description provided for @plrPublishToLrclib.
  ///
  /// In en, this message translates to:
  /// **'Publish to LRCLIB'**
  String get plrPublishToLrclib;

  /// No description provided for @plrPublishToLrclibSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Solves a proof-of-work challenge, then submits lyrics.'**
  String get plrPublishToLrclibSubtitle;

  /// No description provided for @plrLrclibChallengeInvalidTarget.
  ///
  /// In en, this message translates to:
  /// **'LRCLIB challenge target has invalid length.'**
  String get plrLrclibChallengeInvalidTarget;

  /// No description provided for @plrLyricsRefetchedFromServer.
  ///
  /// In en, this message translates to:
  /// **'Lyrics re-fetched from server.'**
  String get plrLyricsRefetchedFromServer;

  /// No description provided for @plrRefetchFailed.
  ///
  /// In en, this message translates to:
  /// **'Re-fetch failed: {error}'**
  String plrRefetchFailed(String error);

  /// No description provided for @plrLyricsEditorServerRequired.
  ///
  /// In en, this message translates to:
  /// **'Synced Lyrics Editor requires an Onzoku server or Local Folders mode.'**
  String get plrLyricsEditorServerRequired;

  /// No description provided for @plrRefetching.
  ///
  /// In en, this message translates to:
  /// **'Re-fetching...'**
  String get plrRefetching;

  /// No description provided for @plrRefetchLyrics.
  ///
  /// In en, this message translates to:
  /// **'Re-fetch lyrics'**
  String get plrRefetchLyrics;

  /// No description provided for @plrLyricLineCopied.
  ///
  /// In en, this message translates to:
  /// **'Lyric line copied'**
  String get plrLyricLineCopied;

  /// No description provided for @plrLyricQuoteCopied.
  ///
  /// In en, this message translates to:
  /// **'Lyric quote copied'**
  String get plrLyricQuoteCopied;

  /// No description provided for @plrNoLyricsShort.
  ///
  /// In en, this message translates to:
  /// **'No lyrics'**
  String get plrNoLyricsShort;

  /// No description provided for @plrLyricsEmptySourcesHint.
  ///
  /// In en, this message translates to:
  /// **'Neither local tags nor lyric providers returned text.'**
  String get plrLyricsEmptySourcesHint;

  /// No description provided for @plrNoLyricsLines.
  ///
  /// In en, this message translates to:
  /// **'No lyrics lines'**
  String get plrNoLyricsLines;

  /// No description provided for @plrEmptyLyricsPayload.
  ///
  /// In en, this message translates to:
  /// **'Empty lyrics payload returned by server.'**
  String get plrEmptyLyricsPayload;

  /// No description provided for @plrLyricsModeWordSynced.
  ///
  /// In en, this message translates to:
  /// **'Word-synced'**
  String get plrLyricsModeWordSynced;

  /// No description provided for @plrLyricsModeLineSynced.
  ///
  /// In en, this message translates to:
  /// **'Line-synced'**
  String get plrLyricsModeLineSynced;

  /// No description provided for @plrLyricsModeUnsynced.
  ///
  /// In en, this message translates to:
  /// **'Unsynced'**
  String get plrLyricsModeUnsynced;

  /// No description provided for @plrHideTranslations.
  ///
  /// In en, this message translates to:
  /// **'Hide translations'**
  String get plrHideTranslations;

  /// No description provided for @plrShowTranslations.
  ///
  /// In en, this message translates to:
  /// **'Show translations'**
  String get plrShowTranslations;

  /// No description provided for @plrCopyLyrics.
  ///
  /// In en, this message translates to:
  /// **'Copy lyrics'**
  String get plrCopyLyrics;

  /// No description provided for @plrLyricsCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Lyrics copied to clipboard'**
  String get plrLyricsCopiedToClipboard;

  /// No description provided for @plrProvidedBySource.
  ///
  /// In en, this message translates to:
  /// **'Provided by {source}'**
  String plrProvidedBySource(String source);

  /// No description provided for @plrTapAgainToRefetch.
  ///
  /// In en, this message translates to:
  /// **'Tap again to re-fetch'**
  String get plrTapAgainToRefetch;

  /// No description provided for @plrRefetchShort.
  ///
  /// In en, this message translates to:
  /// **'Re-fetch'**
  String get plrRefetchShort;

  /// No description provided for @plrEditSyncedLyrics.
  ///
  /// In en, this message translates to:
  /// **'Edit synced lyrics'**
  String get plrEditSyncedLyrics;

  /// No description provided for @plrLocalLyricsFile.
  ///
  /// In en, this message translates to:
  /// **'Local lyrics file'**
  String get plrLocalLyricsFile;

  /// No description provided for @plrEmbeddedTags.
  ///
  /// In en, this message translates to:
  /// **'Embedded tags'**
  String get plrEmbeddedTags;

  /// No description provided for @plrLyricsEditorModeRaw.
  ///
  /// In en, this message translates to:
  /// **'Plain / Raw'**
  String get plrLyricsEditorModeRaw;

  /// No description provided for @plrLyricsEditorModeLineSync.
  ///
  /// In en, this message translates to:
  /// **'Line Sync'**
  String get plrLyricsEditorModeLineSync;

  /// No description provided for @plrLyricsEditorModeWordSync.
  ///
  /// In en, this message translates to:
  /// **'Word Sync'**
  String get plrLyricsEditorModeWordSync;

  /// No description provided for @plrNoActiveServerConnected.
  ///
  /// In en, this message translates to:
  /// **'No active server connected.'**
  String get plrNoActiveServerConnected;

  /// No description provided for @plrLocalLyricsWebUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Local folder lyrics editing is not supported on web.'**
  String get plrLocalLyricsWebUnsupported;

  /// No description provided for @plrLocalTrackNotFound.
  ///
  /// In en, this message translates to:
  /// **'Local track not found in library.'**
  String get plrLocalTrackNotFound;

  /// No description provided for @plrCouldNotLoadLocalLyrics.
  ///
  /// In en, this message translates to:
  /// **'Could not load local lyrics: {error}'**
  String plrCouldNotLoadLocalLyrics(String error);

  /// No description provided for @plrCouldNotLoadRawLyrics.
  ///
  /// In en, this message translates to:
  /// **'Could not load raw lyrics: {error}'**
  String plrCouldNotLoadRawLyrics(String error);

  /// No description provided for @plrShiftedAllTimestamps.
  ///
  /// In en, this message translates to:
  /// **'Shifted all timestamps by {offset}ms'**
  String plrShiftedAllTimestamps(String offset);

  /// No description provided for @plrEnterValidOffsetMs.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid integer offset in ms (e.g. +250 or -300).'**
  String get plrEnterValidOffsetMs;

  /// No description provided for @plrTimestampsStripped.
  ///
  /// In en, this message translates to:
  /// **'Timestamps stripped.'**
  String get plrTimestampsStripped;

  /// No description provided for @plrEditTimestamp.
  ///
  /// In en, this message translates to:
  /// **'Edit timestamp'**
  String get plrEditTimestamp;

  /// No description provided for @plrTimestampHintClear.
  ///
  /// In en, this message translates to:
  /// **'01:23.45 (leave blank to clear)'**
  String get plrTimestampHintClear;

  /// No description provided for @plrInvalidTimestampFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid timestamp. Use mm:ss.xx (e.g. 01:23.45).'**
  String get plrInvalidTimestampFormat;

  /// No description provided for @plrPlaybackControlsListenOnly.
  ///
  /// In en, this message translates to:
  /// **'Playback controls are disabled in listen-only sessions.'**
  String get plrPlaybackControlsListenOnly;

  /// No description provided for @plrCannotReplaceSessionQueue.
  ///
  /// In en, this message translates to:
  /// **'Cannot replace queue in this session. Leave the session to play solo.'**
  String get plrCannotReplaceSessionQueue;

  /// No description provided for @plrActiveListeningSession.
  ///
  /// In en, this message translates to:
  /// **'Active listening session'**
  String get plrActiveListeningSession;

  /// No description provided for @plrSessionReplaceRemotePrompt.
  ///
  /// In en, this message translates to:
  /// **'This track is not in the active session queue. Playing it here will replace the queue on {device}.'**
  String plrSessionReplaceRemotePrompt(String device);

  /// No description provided for @plrTheRemoteDevice.
  ///
  /// In en, this message translates to:
  /// **'the remote device'**
  String get plrTheRemoteDevice;

  /// No description provided for @plrSessionReplaceGroupPrompt.
  ///
  /// In en, this message translates to:
  /// **'This track is not in the active listening session queue ({count} devices). Replace the shared queue, or leave the session to sync solo?'**
  String plrSessionReplaceGroupPrompt(int count);

  /// No description provided for @plrLeaveAndPlaySolo.
  ///
  /// In en, this message translates to:
  /// **'Leave & play solo'**
  String get plrLeaveAndPlaySolo;

  /// No description provided for @plrReplaceSessionQueue.
  ///
  /// In en, this message translates to:
  /// **'Replace session queue'**
  String get plrReplaceSessionQueue;

  /// No description provided for @plrCouldNotStartTrack.
  ///
  /// In en, this message translates to:
  /// **'Could not start track: {error}'**
  String plrCouldNotStartTrack(String error);

  /// No description provided for @plrLyricsFiles.
  ///
  /// In en, this message translates to:
  /// **'Lyrics files'**
  String get plrLyricsFiles;

  /// No description provided for @plrImportFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'File is too large to import (max 5 MB).'**
  String get plrImportFileTooLarge;

  /// No description provided for @plrImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String plrImportFailed(String error);

  /// No description provided for @plrDroppedFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Dropped file is too large (max 5 MB).'**
  String get plrDroppedFileTooLarge;

  /// No description provided for @plrCouldNotReadDroppedFile.
  ///
  /// In en, this message translates to:
  /// **'Could not read dropped file: {error}'**
  String plrCouldNotReadDroppedFile(String error);

  /// No description provided for @plrNoLyricLinesInFile.
  ///
  /// In en, this message translates to:
  /// **'No lyric lines found in {fileName}.'**
  String plrNoLyricLinesInFile(String fileName);

  /// No description provided for @plrGenericFile.
  ///
  /// In en, this message translates to:
  /// **'file'**
  String get plrGenericFile;

  /// No description provided for @plrLyricsImported.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} lines ({format}). Click Save to apply.'**
  String plrLyricsImported(int count, String format);

  /// No description provided for @plrLyricsImportedWordSynced.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} lines ({format}, word-synced). Click Save to apply.'**
  String plrLyricsImportedWordSynced(int count, String format);

  /// No description provided for @plrLyricsImportedFrom.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} lines from {fileName} ({format}). Click Save to apply.'**
  String plrLyricsImportedFrom(int count, String fileName, String format);

  /// No description provided for @plrLyricsImportedFromWordSynced.
  ///
  /// In en, this message translates to:
  /// **'Imported {count} lines from {fileName} ({format}, word-synced). Click Save to apply.'**
  String plrLyricsImportedFromWordSynced(
    int count,
    String fileName,
    String format,
  );

  /// No description provided for @plrNoWordSyncedLyricsToExport.
  ///
  /// In en, this message translates to:
  /// **'No word-synced lyrics to export.'**
  String get plrNoWordSyncedLyricsToExport;

  /// No description provided for @plrNoLyricsToExport.
  ///
  /// In en, this message translates to:
  /// **'No lyrics to export.'**
  String get plrNoLyricsToExport;

  /// No description provided for @plrLyricsYamlLabel.
  ///
  /// In en, this message translates to:
  /// **'Lyrics YAML'**
  String get plrLyricsYamlLabel;

  /// No description provided for @plrLrcLyricsLabel.
  ///
  /// In en, this message translates to:
  /// **'LRC Lyrics'**
  String get plrLrcLyricsLabel;

  /// No description provided for @plrExportedFileToPath.
  ///
  /// In en, this message translates to:
  /// **'Exported \"{filename}\" to {path}'**
  String plrExportedFileToPath(String filename, String path);

  /// No description provided for @plrCopiedFileContents.
  ///
  /// In en, this message translates to:
  /// **'Copied \"{filename}\" contents to clipboard.'**
  String plrCopiedFileContents(String filename);

  /// No description provided for @plrExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String plrExportFailed(String error);

  /// No description provided for @plrNoLyricsToCopy.
  ///
  /// In en, this message translates to:
  /// **'No lyrics to copy.'**
  String get plrNoLyricsToCopy;

  /// No description provided for @plrCopiedTaggedLrc.
  ///
  /// In en, this message translates to:
  /// **'Copied tagged .lrc lyrics to clipboard.'**
  String get plrCopiedTaggedLrc;

  /// No description provided for @plrCopiedPlainLyrics.
  ///
  /// In en, this message translates to:
  /// **'Copied plain lyrics to clipboard.'**
  String get plrCopiedPlainLyrics;

  /// No description provided for @plrPublisherComplete.
  ///
  /// In en, this message translates to:
  /// **'{label} complete.'**
  String plrPublisherComplete(String label);

  /// No description provided for @plrPublisherFailed.
  ///
  /// In en, this message translates to:
  /// **'{label} failed: {error}'**
  String plrPublisherFailed(String label, String error);

  /// No description provided for @plrMissingLocalAudioPath.
  ///
  /// In en, this message translates to:
  /// **'Missing local audio file path.'**
  String get plrMissingLocalAudioPath;

  /// No description provided for @plrSavedLyricsToFile.
  ///
  /// In en, this message translates to:
  /// **'Saved lyrics to {fileName}'**
  String plrSavedLyricsToFile(String fileName);

  /// No description provided for @plrSavedWordSyncedLyrics.
  ///
  /// In en, this message translates to:
  /// **'Saved word-synced lyrics.'**
  String get plrSavedWordSyncedLyrics;

  /// No description provided for @plrSavedLyrics.
  ///
  /// In en, this message translates to:
  /// **'Saved lyrics.'**
  String get plrSavedLyrics;

  /// No description provided for @plrSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed: {error}'**
  String plrSaveFailed(String error);

  /// No description provided for @plrRefetchedLyricsFromProviders.
  ///
  /// In en, this message translates to:
  /// **'Re-fetched lyrics from providers.'**
  String get plrRefetchedLyricsFromProviders;

  /// No description provided for @plrRevertedUnsavedChanges.
  ///
  /// In en, this message translates to:
  /// **'Reverted unsaved changes.'**
  String get plrRevertedUnsavedChanges;

  /// No description provided for @plrSourceEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get plrSourceEmpty;

  /// No description provided for @plrSavedLyricsFile.
  ///
  /// In en, this message translates to:
  /// **'Saved lyrics file'**
  String get plrSavedLyricsFile;

  /// No description provided for @plrLyricsEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Synced Lyrics Editor'**
  String get plrLyricsEditorTitle;

  /// No description provided for @plrReadOnlyLocalLyrics.
  ///
  /// In en, this message translates to:
  /// **'Read-only mode: cannot write sidecar lyrics for this local file location.'**
  String get plrReadOnlyLocalLyrics;

  /// No description provided for @plrReadOnlyServerLyrics.
  ///
  /// In en, this message translates to:
  /// **'Read-only mode: this track or account cannot write sidecar lyrics on the server.'**
  String get plrReadOnlyServerLyrics;

  /// No description provided for @plrReadOnlyBadge.
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get plrReadOnlyBadge;

  /// No description provided for @plrControllingDevice.
  ///
  /// In en, this message translates to:
  /// **'Controlling {device}'**
  String plrControllingDevice(String device);

  /// No description provided for @plrImportLyricsFile.
  ///
  /// In en, this message translates to:
  /// **'Import lyrics file'**
  String get plrImportLyricsFile;

  /// No description provided for @plrExportCopyLyrics.
  ///
  /// In en, this message translates to:
  /// **'Export / Copy lyrics'**
  String get plrExportCopyLyrics;

  /// No description provided for @plrExportLrcFile.
  ///
  /// In en, this message translates to:
  /// **'Export .lrc file'**
  String get plrExportLrcFile;

  /// No description provided for @plrExportLyricsYaml.
  ///
  /// In en, this message translates to:
  /// **'Export .lyricsfile.yaml'**
  String get plrExportLyricsYaml;

  /// No description provided for @plrCopyTaggedLrc.
  ///
  /// In en, this message translates to:
  /// **'Copy tagged .lrc'**
  String get plrCopyTaggedLrc;

  /// No description provided for @plrCopyPlainLyrics.
  ///
  /// In en, this message translates to:
  /// **'Copy plain lyrics'**
  String get plrCopyPlainLyrics;

  /// No description provided for @plrExportAction.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get plrExportAction;

  /// No description provided for @plrRevertChanges.
  ///
  /// In en, this message translates to:
  /// **'Revert changes'**
  String get plrRevertChanges;

  /// No description provided for @plrRevertAction.
  ///
  /// In en, this message translates to:
  /// **'Revert'**
  String get plrRevertAction;

  /// No description provided for @plrSavingDots.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get plrSavingDots;

  /// No description provided for @plrDropLyricsToImport.
  ///
  /// In en, this message translates to:
  /// **'Drop lyrics file to import'**
  String get plrDropLyricsToImport;

  /// No description provided for @plrSupportedLyricsFormats.
  ///
  /// In en, this message translates to:
  /// **'Supports .lrc, .elrc, .ttml, .srt, .vtt, .ass, .ssa, .lyricsfile.yaml, and .txt'**
  String get plrSupportedLyricsFormats;

  /// No description provided for @plrSessionBannerListenOnly.
  ///
  /// In en, this message translates to:
  /// **'Listen-only session: playback transport is controlled by the host. Leave session to scrub and sync locally.'**
  String get plrSessionBannerListenOnly;

  /// No description provided for @plrSessionBannerRemoteControl.
  ///
  /// In en, this message translates to:
  /// **'Remote-controlling {device}: seeking and playback affect the shared session.'**
  String plrSessionBannerRemoteControl(String device);

  /// No description provided for @plrAnotherDevice.
  ///
  /// In en, this message translates to:
  /// **'another device'**
  String get plrAnotherDevice;

  /// No description provided for @plrSessionBannerMultiDevice.
  ///
  /// In en, this message translates to:
  /// **'In listening session ({count} devices): seeking affects all listeners and speed is locked to 1.0×.'**
  String plrSessionBannerMultiDevice(int count);

  /// No description provided for @plrSessionBannerConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to a listening session.'**
  String get plrSessionBannerConnected;

  /// No description provided for @plrPlayHere.
  ///
  /// In en, this message translates to:
  /// **'Play here'**
  String get plrPlayHere;

  /// No description provided for @plrLeaveSessionSyncSolo.
  ///
  /// In en, this message translates to:
  /// **'Leave session (sync solo)'**
  String get plrLeaveSessionSyncSolo;

  /// No description provided for @plrUnknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get plrUnknownError;

  /// No description provided for @plrTrackNotLoadedInPlayer.
  ///
  /// In en, this message translates to:
  /// **'This track is not currently loaded in the player.'**
  String get plrTrackNotLoadedInPlayer;

  /// No description provided for @plrPlayThisTrack.
  ///
  /// In en, this message translates to:
  /// **'Play this track'**
  String get plrPlayThisTrack;

  /// No description provided for @plrSpeedLockedLeaveSession.
  ///
  /// In en, this message translates to:
  /// **'Locked to 1.0× while in a multi-device session. Leave session to slow down.'**
  String get plrSpeedLockedLeaveSession;

  /// No description provided for @plrPlaybackSpeedRate.
  ///
  /// In en, this message translates to:
  /// **'Playback speed {rate}×'**
  String plrPlaybackSpeedRate(String rate);

  /// No description provided for @plrShiftAll.
  ///
  /// In en, this message translates to:
  /// **'Shift all:'**
  String get plrShiftAll;

  /// No description provided for @plrApplyShift.
  ///
  /// In en, this message translates to:
  /// **'Apply shift'**
  String get plrApplyShift;

  /// No description provided for @plrStripTimestamps.
  ///
  /// In en, this message translates to:
  /// **'Strip timestamps'**
  String get plrStripTimestamps;

  /// No description provided for @plrStampCurrentTimeAndNext.
  ///
  /// In en, this message translates to:
  /// **'Stamp current time & next (Space)'**
  String get plrStampCurrentTimeAndNext;

  /// No description provided for @plrAddLine.
  ///
  /// In en, this message translates to:
  /// **'Add line'**
  String get plrAddLine;

  /// No description provided for @plrLineSyncShortcutsHint.
  ///
  /// In en, this message translates to:
  /// **'Space/Enter: Stamp · ↑/↓: Select · Shift+Space: Play'**
  String get plrLineSyncShortcutsHint;

  /// No description provided for @plrStampWordAndNext.
  ///
  /// In en, this message translates to:
  /// **'Stamp word & next (Space)'**
  String get plrStampWordAndNext;

  /// No description provided for @plrClearWordTimestamp.
  ///
  /// In en, this message translates to:
  /// **'Clear word timestamp'**
  String get plrClearWordTimestamp;

  /// No description provided for @plrWordSyncShortcutsHint.
  ///
  /// In en, this message translates to:
  /// **'Space/Enter: Stamp word · ←/→/↑/↓: Move'**
  String get plrWordSyncShortcutsHint;

  /// No description provided for @plrRawLyricsPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Paste plain lyrics or .lrc timestamps here...\n[00:12.34] First line of lyrics'**
  String get plrRawLyricsPlaceholder;

  /// No description provided for @plrNoLyricsLinesYet.
  ///
  /// In en, this message translates to:
  /// **'No lyrics lines yet'**
  String get plrNoLyricsLinesYet;

  /// No description provided for @plrNoLyricsLinesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Paste lyrics in Plain / Raw mode, drop a lyrics file (.lrc, .ttml, .srt, .vtt, .ass), or add a line below.'**
  String get plrNoLyricsLinesEmptyHint;

  /// No description provided for @plrAddFirstLine.
  ///
  /// In en, this message translates to:
  /// **'Add first line'**
  String get plrAddFirstLine;

  /// No description provided for @plrImportFile.
  ///
  /// In en, this message translates to:
  /// **'Import file'**
  String get plrImportFile;

  /// No description provided for @plrPlayFromHere.
  ///
  /// In en, this message translates to:
  /// **'Play from here'**
  String get plrPlayFromHere;

  /// No description provided for @plrDisabledInListenOnly.
  ///
  /// In en, this message translates to:
  /// **'Disabled in listen-only session'**
  String get plrDisabledInListenOnly;

  /// No description provided for @plrEmptyLinePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'(empty line)'**
  String get plrEmptyLinePlaceholder;

  /// No description provided for @plrEditText.
  ///
  /// In en, this message translates to:
  /// **'Edit text'**
  String get plrEditText;

  /// No description provided for @plrClearTimestamp.
  ///
  /// In en, this message translates to:
  /// **'Clear timestamp'**
  String get plrClearTimestamp;

  /// No description provided for @plrInsertLineBelow.
  ///
  /// In en, this message translates to:
  /// **'Insert line below'**
  String get plrInsertLineBelow;

  /// No description provided for @plrDeleteLine.
  ///
  /// In en, this message translates to:
  /// **'Delete line'**
  String get plrDeleteLine;

  /// No description provided for @plrWordSyncEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add lyrics in Plain / Raw or Line Sync mode first.'**
  String get plrWordSyncEmptyHint;

  /// No description provided for @plrPlayLine.
  ///
  /// In en, this message translates to:
  /// **'Play line'**
  String get plrPlayLine;

  /// No description provided for @plrQualityLocalBadge.
  ///
  /// In en, this message translates to:
  /// **'LOCAL'**
  String get plrQualityLocalBadge;

  /// No description provided for @plrQualityOriginalBadge.
  ///
  /// In en, this message translates to:
  /// **'ORIGINAL'**
  String get plrQualityOriginalBadge;

  /// No description provided for @plrStreamingQuality.
  ///
  /// In en, this message translates to:
  /// **'Streaming quality'**
  String get plrStreamingQuality;

  /// No description provided for @plrMobileDataAdaptive.
  ///
  /// In en, this message translates to:
  /// **'Mobile Data (Adaptive)'**
  String get plrMobileDataAdaptive;

  /// No description provided for @plrWifiAdaptive.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi (Adaptive)'**
  String get plrWifiAdaptive;

  /// No description provided for @plrTranscodingFormat.
  ///
  /// In en, this message translates to:
  /// **'Transcoding · {format}'**
  String plrTranscodingFormat(String format);

  /// No description provided for @plrTranscodingFormatBitrate.
  ///
  /// In en, this message translates to:
  /// **'Transcoding · {format} · {bitrate} kbps'**
  String plrTranscodingFormatBitrate(String format, int bitrate);

  /// No description provided for @plrDirectStreamFormat.
  ///
  /// In en, this message translates to:
  /// **'Direct Stream · {format}'**
  String plrDirectStreamFormat(String format);

  /// No description provided for @plrDirectStreamFormatBitrate.
  ///
  /// In en, this message translates to:
  /// **'Direct Stream · {format} · {bitrate} kbps'**
  String plrDirectStreamFormatBitrate(String format, int bitrate);

  /// No description provided for @plrSourceFormat.
  ///
  /// In en, this message translates to:
  /// **'Source: {format}'**
  String plrSourceFormat(String format);

  /// No description provided for @plrSourceFormatBitrate.
  ///
  /// In en, this message translates to:
  /// **'Source: {format} · {bitrate} kbps'**
  String plrSourceFormatBitrate(String format, int bitrate);

  /// No description provided for @plrEditingMobileQuality.
  ///
  /// In en, this message translates to:
  /// **'Editing mobile data quality ({profile}) · applies next track'**
  String plrEditingMobileQuality(String profile);

  /// No description provided for @plrEditingWifiQuality.
  ///
  /// In en, this message translates to:
  /// **'Editing Wi-Fi quality ({profile}) · applies next track'**
  String plrEditingWifiQuality(String profile);

  /// No description provided for @plrQualityAppliesNextTrack.
  ///
  /// In en, this message translates to:
  /// **'Quality changes apply seamlessly on the next track'**
  String get plrQualityAppliesNextTrack;

  /// No description provided for @plrReadyToPlay.
  ///
  /// In en, this message translates to:
  /// **'Ready to play'**
  String get plrReadyToPlay;

  /// No description provided for @plrRetryingStream.
  ///
  /// In en, this message translates to:
  /// **'Retrying stream ({attempt}/3)…'**
  String plrRetryingStream(int attempt);

  /// No description provided for @plrPickAnyMusic.
  ///
  /// In en, this message translates to:
  /// **'Pick any album, artist, or song'**
  String get plrPickAnyMusic;

  /// No description provided for @plrHideQueuePanelShortcut.
  ///
  /// In en, this message translates to:
  /// **'Hide queue panel (Q)'**
  String get plrHideQueuePanelShortcut;

  /// No description provided for @plrShowQueuePanelShortcut.
  ///
  /// In en, this message translates to:
  /// **'Show queue panel (Q)'**
  String get plrShowQueuePanelShortcut;

  /// No description provided for @plrPlayQueueShortcut.
  ///
  /// In en, this message translates to:
  /// **'Play queue (Q)'**
  String get plrPlayQueueShortcut;

  /// No description provided for @plrCloseQueue.
  ///
  /// In en, this message translates to:
  /// **'Close queue'**
  String get plrCloseQueue;

  /// No description provided for @plrCouldNotUpdateFavorite.
  ///
  /// In en, this message translates to:
  /// **'Could not update favorite: {error}'**
  String plrCouldNotUpdateFavorite(String error);

  /// No description provided for @plrPlaybackPosition.
  ///
  /// In en, this message translates to:
  /// **'Playback position'**
  String get plrPlaybackPosition;

  /// No description provided for @plrTapAnyTrackToPlay.
  ///
  /// In en, this message translates to:
  /// **'Tap any track to play'**
  String get plrTapAnyTrackToPlay;

  /// No description provided for @plrReleaseToStopClearQueue.
  ///
  /// In en, this message translates to:
  /// **'Release to stop & clear queue'**
  String get plrReleaseToStopClearQueue;

  /// No description provided for @plrSwipeDownToStop.
  ///
  /// In en, this message translates to:
  /// **'Swipe down to stop'**
  String get plrSwipeDownToStop;

  /// No description provided for @plrDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get plrDismiss;

  /// No description provided for @plrRemoveStar.
  ///
  /// In en, this message translates to:
  /// **'Remove Star'**
  String get plrRemoveStar;

  /// No description provided for @plrStar.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get plrStar;

  /// No description provided for @plrRateWithStars.
  ///
  /// In en, this message translates to:
  /// **'Rate ({rating}★)…'**
  String plrRateWithStars(int rating);

  /// No description provided for @plrRateEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Rate…'**
  String get plrRateEllipsis;

  /// No description provided for @plrRemoveDownload.
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get plrRemoveDownload;

  /// No description provided for @plrSaveBookmarkEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Save Bookmark…'**
  String get plrSaveBookmarkEllipsis;

  /// No description provided for @plrBuildAcousticBridgeEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Build Acoustic Bridge…'**
  String get plrBuildAcousticBridgeEllipsis;

  /// No description provided for @plrDownloadAlbum.
  ///
  /// In en, this message translates to:
  /// **'Download album'**
  String get plrDownloadAlbum;

  /// No description provided for @plrDownloadPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Download playlist'**
  String get plrDownloadPlaylist;

  /// No description provided for @plrRenameEditEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Rename / edit…'**
  String get plrRenameEditEllipsis;

  /// No description provided for @plrExportM3u8Ellipsis.
  ///
  /// In en, this message translates to:
  /// **'Export M3U8…'**
  String get plrExportM3u8Ellipsis;

  /// No description provided for @plrGoToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Go to playlist'**
  String get plrGoToPlaylist;

  /// No description provided for @plrSmartPlaylistNotFound.
  ///
  /// In en, this message translates to:
  /// **'Smart playlist not found on server.'**
  String get plrSmartPlaylistNotFound;

  /// No description provided for @plrFailedLoadSmartPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to load smart playlist: {error}'**
  String plrFailedLoadSmartPlaylist(String error);

  /// No description provided for @plrDeleteSmartPlaylistTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete smart playlist?'**
  String get plrDeleteSmartPlaylistTitle;

  /// No description provided for @plrDeleteSmartPlaylistBody.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? This only removes the smart playlist definition, not your audio files.'**
  String plrDeleteSmartPlaylistBody(String name);

  /// No description provided for @plrDeletedPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\"'**
  String plrDeletedPlaylist(String name);

  /// No description provided for @plrFailedDeleteSmartPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete smart playlist: {error}'**
  String plrFailedDeleteSmartPlaylist(String error);

  /// No description provided for @plrArtistReleaseCount.
  ///
  /// In en, this message translates to:
  /// **'{count} releases'**
  String plrArtistReleaseCount(int count);

  /// No description provided for @plrPlayTopSongs.
  ///
  /// In en, this message translates to:
  /// **'Play top songs'**
  String get plrPlayTopSongs;

  /// No description provided for @plrShuffleTopSongs.
  ///
  /// In en, this message translates to:
  /// **'Shuffle top songs'**
  String get plrShuffleTopSongs;

  /// No description provided for @plrAddTopSongsToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add top songs to queue'**
  String get plrAddTopSongsToQueue;

  /// No description provided for @plrStartArtistRadio.
  ///
  /// In en, this message translates to:
  /// **'Start artist radio'**
  String get plrStartArtistRadio;

  /// No description provided for @plrDownloadArtist.
  ///
  /// In en, this message translates to:
  /// **'Download Artist'**
  String get plrDownloadArtist;

  /// No description provided for @plrArtistDownloadQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Queued 1 track by \"{artist}\" for offline download} other{Queued {count} tracks by \"{artist}\" for offline download}}'**
  String plrArtistDownloadQueued(int count, String artist);

  /// No description provided for @plrArtistNoDownloadableTracks.
  ///
  /// In en, this message translates to:
  /// **'No downloadable tracks found for \"{artist}\"'**
  String plrArtistNoDownloadableTracks(String artist);

  /// No description provided for @plrPlayNow.
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get plrPlayNow;

  /// No description provided for @plrMoveToNext.
  ///
  /// In en, this message translates to:
  /// **'Move to next'**
  String get plrMoveToNext;

  /// No description provided for @plrDismissError.
  ///
  /// In en, this message translates to:
  /// **'Dismiss error'**
  String get plrDismissError;

  /// No description provided for @plrCastingToDevice.
  ///
  /// In en, this message translates to:
  /// **'CASTING · {device}'**
  String plrCastingToDevice(String device);

  /// No description provided for @plrBackToLayout.
  ///
  /// In en, this message translates to:
  /// **'Back to {layout}'**
  String plrBackToLayout(String layout);

  /// No description provided for @plrClearAbLoop.
  ///
  /// In en, this message translates to:
  /// **'Clear A↔B Loop ({start}–{end})'**
  String plrClearAbLoop(String start, String end);

  /// No description provided for @plrSetLoopPointB.
  ///
  /// In en, this message translates to:
  /// **'Set Loop Point B (A: {start})'**
  String plrSetLoopPointB(String start);

  /// No description provided for @plrSetLoopPointA.
  ///
  /// In en, this message translates to:
  /// **'Set A-B Loop Point A'**
  String get plrSetLoopPointA;

  /// No description provided for @plrSpeedAndSleepTimerValue.
  ///
  /// In en, this message translates to:
  /// **'Speed ({speed}x) & Sleep timer'**
  String plrSpeedAndSleepTimerValue(String speed);

  /// No description provided for @plrSpeedAndSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Speed & Sleep timer'**
  String get plrSpeedAndSleepTimer;

  /// No description provided for @plrExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen'**
  String get plrExitFullscreen;

  /// No description provided for @plrFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get plrFullscreen;

  /// No description provided for @plrPlayerOptions.
  ///
  /// In en, this message translates to:
  /// **'Player options'**
  String get plrPlayerOptions;

  /// No description provided for @plrBackToPlayer.
  ///
  /// In en, this message translates to:
  /// **'Back to player'**
  String get plrBackToPlayer;

  /// No description provided for @plrLyricsTimingAndOptions.
  ///
  /// In en, this message translates to:
  /// **'Lyrics timing & options'**
  String get plrLyricsTimingAndOptions;

  /// No description provided for @plrHideRightPanel.
  ///
  /// In en, this message translates to:
  /// **'Hide right panel'**
  String get plrHideRightPanel;

  /// No description provided for @plrShowRightPanel.
  ///
  /// In en, this message translates to:
  /// **'Show right panel'**
  String get plrShowRightPanel;

  /// No description provided for @plrExitFullscreenShortcut.
  ///
  /// In en, this message translates to:
  /// **'Exit fullscreen (F)'**
  String get plrExitFullscreenShortcut;

  /// No description provided for @plrFullscreenShortcut.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen (F)'**
  String get plrFullscreenShortcut;

  /// No description provided for @plrOutput.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get plrOutput;

  /// No description provided for @plrMoreTrackOptions.
  ///
  /// In en, this message translates to:
  /// **'More track options'**
  String get plrMoreTrackOptions;

  /// No description provided for @plrRetryingAttempt.
  ///
  /// In en, this message translates to:
  /// **'Retrying ({attempt}/3)…'**
  String plrRetryingAttempt(int attempt);

  /// No description provided for @plrQueueSavedToServer.
  ///
  /// In en, this message translates to:
  /// **'Queue saved to server'**
  String get plrQueueSavedToServer;

  /// No description provided for @plrFailedSaveQueue.
  ///
  /// In en, this message translates to:
  /// **'Failed to save queue: {error}'**
  String plrFailedSaveQueue(String error);

  /// No description provided for @plrLoadedQueueFromServer.
  ///
  /// In en, this message translates to:
  /// **'Loaded queue from server'**
  String get plrLoadedQueueFromServer;

  /// No description provided for @plrServerQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Server queue is empty'**
  String get plrServerQueueEmpty;

  /// No description provided for @plrFailedLoadQueue.
  ///
  /// In en, this message translates to:
  /// **'Failed to load queue: {error}'**
  String plrFailedLoadQueue(String error);

  /// No description provided for @plrQueueDateName.
  ///
  /// In en, this message translates to:
  /// **'Queue · {date}'**
  String plrQueueDateName(String date);

  /// No description provided for @plrShuffledQueue.
  ///
  /// In en, this message translates to:
  /// **'Shuffled queue'**
  String get plrShuffledQueue;

  /// No description provided for @plrPlayQueue.
  ///
  /// In en, this message translates to:
  /// **'Play queue'**
  String get plrPlayQueue;

  /// No description provided for @plrInstantMixAdded.
  ///
  /// In en, this message translates to:
  /// **'Instant mix added'**
  String get plrInstantMixAdded;

  /// No description provided for @plrCloseFilter.
  ///
  /// In en, this message translates to:
  /// **'Close filter'**
  String get plrCloseFilter;

  /// No description provided for @plrFilterQueue.
  ///
  /// In en, this message translates to:
  /// **'Filter queue'**
  String get plrFilterQueue;

  /// No description provided for @plrShowAllQueueTracks.
  ///
  /// In en, this message translates to:
  /// **'Show all queue tracks'**
  String get plrShowAllQueueTracks;

  /// No description provided for @plrDownloadedOnly.
  ///
  /// In en, this message translates to:
  /// **'Downloaded only'**
  String get plrDownloadedOnly;

  /// No description provided for @plrAutoExtendQueueOn.
  ///
  /// In en, this message translates to:
  /// **'Auto-extend queue: ON'**
  String get plrAutoExtendQueueOn;

  /// No description provided for @plrAutoExtendQueueOff.
  ///
  /// In en, this message translates to:
  /// **'Auto-extend queue: OFF'**
  String get plrAutoExtendQueueOff;

  /// No description provided for @plrSaveQueueAsPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save queue as playlist'**
  String get plrSaveQueueAsPlaylist;

  /// No description provided for @plrSaveQueueToServer.
  ///
  /// In en, this message translates to:
  /// **'Save queue to server'**
  String get plrSaveQueueToServer;

  /// No description provided for @plrGetQueueFromServer.
  ///
  /// In en, this message translates to:
  /// **'Get queue from server'**
  String get plrGetQueueFromServer;

  /// No description provided for @plrClearUpNext.
  ///
  /// In en, this message translates to:
  /// **'Clear up next'**
  String get plrClearUpNext;

  /// No description provided for @plrFilterQueueHint.
  ///
  /// In en, this message translates to:
  /// **'Filter queue by title, artist, album…'**
  String get plrFilterQueueHint;

  /// No description provided for @plrBuildingMix.
  ///
  /// In en, this message translates to:
  /// **'Building mix…'**
  String get plrBuildingMix;

  /// No description provided for @plrNoDownloadedTracksInQueue.
  ///
  /// In en, this message translates to:
  /// **'No downloaded tracks in queue'**
  String get plrNoDownloadedTracksInQueue;

  /// No description provided for @plrNoMatchingDownloadedTracksInQueue.
  ///
  /// In en, this message translates to:
  /// **'No matching downloaded tracks in queue'**
  String get plrNoMatchingDownloadedTracksInQueue;

  /// No description provided for @plrCountInQueue.
  ///
  /// In en, this message translates to:
  /// **'{count} in queue'**
  String plrCountInQueue(int count);

  /// No description provided for @plrUpNextTitle.
  ///
  /// In en, this message translates to:
  /// **'Up Next'**
  String get plrUpNextTitle;

  /// No description provided for @plrUpNextTrack.
  ///
  /// In en, this message translates to:
  /// **'Up Next · {title}'**
  String plrUpNextTrack(String title);

  /// No description provided for @plrAbLoopActiveTooltip.
  ///
  /// In en, this message translates to:
  /// **'A-B Loop active ({range}) · Tap to clear'**
  String plrAbLoopActiveTooltip(String range);

  /// No description provided for @plrAbLoopPointASetTooltip.
  ///
  /// In en, this message translates to:
  /// **'Point A set at {time} · Tap to set B, long-press to clear'**
  String plrAbLoopPointASetTooltip(String time);

  /// No description provided for @plrAbLoopIdleTooltip.
  ///
  /// In en, this message translates to:
  /// **'A-B Loop · Tap to set point A'**
  String get plrAbLoopIdleTooltip;

  /// No description provided for @plrSpeedLockedSession.
  ///
  /// In en, this message translates to:
  /// **'Locked to 1.0× during multi-device session'**
  String get plrSpeedLockedSession;

  /// No description provided for @plrPlaybackSpeedValue.
  ///
  /// In en, this message translates to:
  /// **'Playback speed ({speed})'**
  String plrPlaybackSpeedValue(String speed);

  /// No description provided for @plrSleepTimerAndSpeed.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer & playback speed'**
  String get plrSleepTimerAndSpeed;

  /// No description provided for @plrPlaybackSpeedHeading.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get plrPlaybackSpeedHeading;

  /// No description provided for @plrMinutesShort.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String plrMinutesShort(int minutes);

  /// No description provided for @plrEndOfTrack.
  ///
  /// In en, this message translates to:
  /// **'End of track'**
  String get plrEndOfTrack;

  /// No description provided for @setAClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get setAClearSearch;

  /// No description provided for @setAStatusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get setAStatusUnavailable;

  /// No description provided for @setAStatusInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing…'**
  String get setAStatusInstalling;

  /// No description provided for @setAStatusNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get setAStatusNotInstalled;

  /// No description provided for @setAStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get setAStatusDisabled;

  /// No description provided for @setAStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get setAStatusReady;

  /// No description provided for @setALibraryScope.
  ///
  /// In en, this message translates to:
  /// **'Library scope'**
  String get setALibraryScope;

  /// No description provided for @setAAllMyLibraries.
  ///
  /// In en, this message translates to:
  /// **'All my libraries'**
  String get setAAllMyLibraries;

  /// No description provided for @setALibraryNumber.
  ///
  /// In en, this message translates to:
  /// **'Library {id}'**
  String setALibraryNumber(int id);

  /// No description provided for @setAMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get setAMoveUp;

  /// No description provided for @setAMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get setAMoveDown;

  /// No description provided for @setAGapless.
  ///
  /// In en, this message translates to:
  /// **'Gapless'**
  String get setAGapless;

  /// No description provided for @setAStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'{size} used'**
  String setAStorageUsed(String size);

  /// No description provided for @setASearchTaggingQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Tagging queue'**
  String get setASearchTaggingQueueTitle;

  /// No description provided for @setASearchTaggingQueueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review and apply pending Beets import and library matches'**
  String get setASearchTaggingQueueSubtitle;

  /// No description provided for @setASearchEditTagsTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit song/album/artist tags'**
  String get setASearchEditTagsTitle;

  /// No description provided for @setASearchEditTagsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Search existing library items to edit metadata tags directly'**
  String get setASearchEditTagsSubtitle;

  /// No description provided for @setASearchBeetsAutoTaggerTitle.
  ///
  /// In en, this message translates to:
  /// **'Beets auto-tagger'**
  String get setASearchBeetsAutoTaggerTitle;

  /// No description provided for @setASearchBeetsAutoTaggerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enqueue existing songs, albums, or artists for Beets matching'**
  String get setASearchBeetsAutoTaggerSubtitle;

  /// No description provided for @setASearchLyricsSourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Lyrics sources & provider ranking'**
  String get setASearchLyricsSourcesTitle;

  /// No description provided for @setASearchLyricsSourcesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Configure Onzoku lyrics providers, trace, and synced editor'**
  String get setASearchLyricsSourcesSubtitle;

  /// No description provided for @setASearchSonicAnalysisTitle.
  ///
  /// In en, this message translates to:
  /// **'Sonic analysis & library stats'**
  String get setASearchSonicAnalysisTitle;

  /// No description provided for @setASearchSonicAnalysisSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Run audio analysis and inspect BPM, energy, brightness, and moods'**
  String get setASearchSonicAnalysisSubtitle;

  /// No description provided for @setASearchIntegrationsTitle.
  ///
  /// In en, this message translates to:
  /// **'ListenBrainz & MusicBrainz'**
  String get setASearchIntegrationsTitle;

  /// No description provided for @setASearchIntegrationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scrobbling, feedback sync, and MusicBrainz metadata enrichment'**
  String get setASearchIntegrationsSubtitle;

  /// No description provided for @setASearchServerDiscordTitle.
  ///
  /// In en, this message translates to:
  /// **'Server-side Discord Presence'**
  String get setASearchServerDiscordTitle;

  /// No description provided for @setASearchServerDiscordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Broadcast playback to Discord directly from Onzoku'**
  String get setASearchServerDiscordSubtitle;

  /// No description provided for @setASearchPlayerLayoutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Player layouts & presets'**
  String get setASearchPlayerLayoutsTitle;

  /// No description provided for @setASearchPlayerLayoutsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Presets, sub-layouts, aspect ratios, colors & base64 sharing'**
  String get setASearchPlayerLayoutsSubtitle;

  /// No description provided for @setASearchStreamingQualityTitle.
  ///
  /// In en, this message translates to:
  /// **'Streaming quality'**
  String get setASearchStreamingQualityTitle;

  /// No description provided for @setASearchStreamingQualitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Audio bitrate, transcoding format, and lossless playback'**
  String get setASearchStreamingQualitySubtitle;

  /// No description provided for @setASearchCrossfadeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Smoothly fade between consecutive tracks'**
  String get setASearchCrossfadeSubtitle;

  /// No description provided for @setASearchEqualizerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust frequency bands and EQ presets'**
  String get setASearchEqualizerSubtitle;

  /// No description provided for @setASearchDeviceNameSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Name shown to other devices in listening sessions'**
  String get setASearchDeviceNameSubtitle;

  /// No description provided for @setASearchNetworkAdaptiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use independent mobile data streaming quality'**
  String get setASearchNetworkAdaptiveSubtitle;

  /// No description provided for @setASearchSleepTimerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically pause playback after a duration or track'**
  String get setASearchSleepTimerSubtitle;

  /// No description provided for @setASearchWifiOnlySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Defer offline downloads when on metered mobile data'**
  String get setASearchWifiOnlySubtitle;

  /// No description provided for @setASearchOfflineStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage downloaded tracks and cached storage'**
  String get setASearchOfflineStorageSubtitle;

  /// No description provided for @setASearchDownloadsFolderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a custom folder for downloaded offline tracks'**
  String get setASearchDownloadsFolderSubtitle;

  /// No description provided for @setASearchExtensionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protocol capabilities and per-feature client toggles'**
  String get setASearchExtensionsSubtitle;

  /// No description provided for @setASearchLyricsConformanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Validate current track structured lyrics & cue offsets'**
  String get setASearchLyricsConformanceSubtitle;

  /// No description provided for @setASearchAppVersionInfo.
  ///
  /// In en, this message translates to:
  /// **'v{version} · App version info'**
  String setASearchAppVersionInfo(String version);

  /// No description provided for @setASearchAppUpdatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Check, download, and install updates (Shizuku on Android)'**
  String get setASearchAppUpdatesSubtitle;

  /// No description provided for @setANoSettingsMatch.
  ///
  /// In en, this message translates to:
  /// **'No settings match \"{query}\".'**
  String setANoSettingsMatch(String query);

  /// No description provided for @setAOnzokuRailSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tagging, sonic, uploads & extensions'**
  String get setAOnzokuRailSubtitle;

  /// No description provided for @setASearchResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Search results'**
  String get setASearchResultsTitle;

  /// No description provided for @setASearchResultsDesc.
  ///
  /// In en, this message translates to:
  /// **'Matching settings for \"{query}\"'**
  String setASearchResultsDesc(String query);

  /// No description provided for @setAOnzokuHubSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tagging, uploads, sonic, lyrics & integrations'**
  String get setAOnzokuHubSubtitle;

  /// No description provided for @setABackToSettings.
  ///
  /// In en, this message translates to:
  /// **'Back to Settings'**
  String get setABackToSettings;

  /// No description provided for @setAPlayerLayoutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Player Layouts'**
  String get setAPlayerLayoutsTitle;

  /// No description provided for @setAIntEnrichedProgress.
  ///
  /// In en, this message translates to:
  /// **'{enriched}/{total} enriched'**
  String setAIntEnrichedProgress(int enriched, int total);

  /// No description provided for @setAIntEnrichedProgressRunning.
  ///
  /// In en, this message translates to:
  /// **'{enriched}/{total} enriched (running)'**
  String setAIntEnrichedProgressRunning(int enriched, int total);

  /// No description provided for @setAIntLinkedAs.
  ///
  /// In en, this message translates to:
  /// **'Linked ({username})'**
  String setAIntLinkedAs(String username);

  /// No description provided for @setAIntLinked.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get setAIntLinked;

  /// No description provided for @setAIntNotLinked.
  ///
  /// In en, this message translates to:
  /// **'Not linked'**
  String get setAIntNotLinked;

  /// No description provided for @setAIntAccountStatus.
  ///
  /// In en, this message translates to:
  /// **'Account status'**
  String get setAIntAccountStatus;

  /// No description provided for @setAIntRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh integrations'**
  String get setAIntRefreshTooltip;

  /// No description provided for @setAIntFeedbackSync.
  ///
  /// In en, this message translates to:
  /// **'Feedback sync'**
  String get setAIntFeedbackSync;

  /// No description provided for @setAIntSyncingCount.
  ///
  /// In en, this message translates to:
  /// **'Syncing ({count})'**
  String setAIntSyncingCount(int count);

  /// No description provided for @setAIntSyncedDate.
  ///
  /// In en, this message translates to:
  /// **'Synced {date}'**
  String setAIntSyncedDate(String date);

  /// No description provided for @setAIntIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get setAIntIdle;

  /// No description provided for @setAIntLbSyncStarted.
  ///
  /// In en, this message translates to:
  /// **'ListenBrainz sync started.'**
  String get setAIntLbSyncStarted;

  /// No description provided for @setAIntSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get setAIntSyncNow;

  /// No description provided for @setAIntLbUnlinked.
  ///
  /// In en, this message translates to:
  /// **'ListenBrainz unlinked.'**
  String get setAIntLbUnlinked;

  /// No description provided for @setAIntUnlink.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get setAIntUnlink;

  /// No description provided for @setAIntLbUserTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'ListenBrainz user token'**
  String get setAIntLbUserTokenLabel;

  /// No description provided for @setAIntLbLinked.
  ///
  /// In en, this message translates to:
  /// **'ListenBrainz linked.'**
  String get setAIntLbLinked;

  /// No description provided for @setAIntTokenRequired.
  ///
  /// In en, this message translates to:
  /// **'Token is required.'**
  String get setAIntTokenRequired;

  /// No description provided for @setAIntLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get setAIntLink;

  /// No description provided for @setAIntMbEnrichmentHeading.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz enrichment'**
  String get setAIntMbEnrichmentHeading;

  /// No description provided for @setAIntArtistMetadata.
  ///
  /// In en, this message translates to:
  /// **'Artist metadata'**
  String get setAIntArtistMetadata;

  /// No description provided for @setAIntAlbumMetadata.
  ///
  /// In en, this message translates to:
  /// **'Album metadata'**
  String get setAIntAlbumMetadata;

  /// No description provided for @setAIntMbArtistStarted.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz artist enrichment started.'**
  String get setAIntMbArtistStarted;

  /// No description provided for @setAIntRunArtistEnrichment.
  ///
  /// In en, this message translates to:
  /// **'Run artist enrichment'**
  String get setAIntRunArtistEnrichment;

  /// No description provided for @setAIntMbAlbumStarted.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz album enrichment started.'**
  String get setAIntMbAlbumStarted;

  /// No description provided for @setAIntRunAlbumEnrichment.
  ///
  /// In en, this message translates to:
  /// **'Run album enrichment'**
  String get setAIntRunAlbumEnrichment;

  /// No description provided for @setASonicReanalysisStarted.
  ///
  /// In en, this message translates to:
  /// **'Sonic re-analysis started.'**
  String get setASonicReanalysisStarted;

  /// No description provided for @setASonicAnalysisStarted.
  ///
  /// In en, this message translates to:
  /// **'Sonic analysis started.'**
  String get setASonicAnalysisStarted;

  /// No description provided for @setASonicStatusAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'Analyzing…'**
  String get setASonicStatusAnalyzing;

  /// No description provided for @setASonicHeading.
  ///
  /// In en, this message translates to:
  /// **'Sonic Analysis'**
  String get setASonicHeading;

  /// No description provided for @setASonicAnalyzerStatus.
  ///
  /// In en, this message translates to:
  /// **'Analyzer status'**
  String get setASonicAnalyzerStatus;

  /// No description provided for @setASonicRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh sonic status'**
  String get setASonicRefreshTooltip;

  /// No description provided for @setASonicTracksAnalyzed.
  ///
  /// In en, this message translates to:
  /// **'{analyzed} / {total} tracks analyzed'**
  String setASonicTracksAnalyzed(String analyzed, String total);

  /// No description provided for @setASonicAnalyzeNew.
  ///
  /// In en, this message translates to:
  /// **'Analyze New'**
  String get setASonicAnalyzeNew;

  /// No description provided for @setASonicReanalyze.
  ///
  /// In en, this message translates to:
  /// **'Re-analyze'**
  String get setASonicReanalyze;

  /// No description provided for @setASonicNotInstalledHint.
  ///
  /// In en, this message translates to:
  /// **'Sonic Analyzer is not installed on this server yet. Ask a server admin to install it.'**
  String get setASonicNotInstalledHint;

  /// No description provided for @setASonicStatsHeading.
  ///
  /// In en, this message translates to:
  /// **'Library Analysis Stats'**
  String get setASonicStatsHeading;

  /// No description provided for @setASonicNoStatsHint.
  ///
  /// In en, this message translates to:
  /// **'No analyzed tracks in this scope yet. Run Analyze New to extract tempo, energy, brightness, and moods.'**
  String get setASonicNoStatsHint;

  /// No description provided for @setASonicAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'Configure Sonic workers & installation'**
  String get setASonicAdminTitle;

  /// No description provided for @setASonicAdminSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage Sonic Analyzer installation, parallel workers, and auto-analyze in Server Admin'**
  String get setASonicAdminSubtitle;

  /// No description provided for @setASonicBpmValue.
  ///
  /// In en, this message translates to:
  /// **'{bpm} BPM'**
  String setASonicBpmValue(int bpm);

  /// No description provided for @setASonicBpmRange.
  ///
  /// In en, this message translates to:
  /// **'{min}–{max} BPM range'**
  String setASonicBpmRange(int min, int max);

  /// No description provided for @setASonicMetricAnalyzedTracks.
  ///
  /// In en, this message translates to:
  /// **'Analyzed tracks'**
  String get setASonicMetricAnalyzedTracks;

  /// No description provided for @setASonicMetricLibraryCoverage.
  ///
  /// In en, this message translates to:
  /// **'Library coverage'**
  String get setASonicMetricLibraryCoverage;

  /// No description provided for @setASonicMetricAvgBpm.
  ///
  /// In en, this message translates to:
  /// **'Avg BPM'**
  String get setASonicMetricAvgBpm;

  /// No description provided for @setASonicMetricAvgEnergy.
  ///
  /// In en, this message translates to:
  /// **'Avg Energy'**
  String get setASonicMetricAvgEnergy;

  /// No description provided for @setASonicMetricScale.
  ///
  /// In en, this message translates to:
  /// **'0–100% scale'**
  String get setASonicMetricScale;

  /// No description provided for @setASonicMetricAvgBrightness.
  ///
  /// In en, this message translates to:
  /// **'Avg Brightness'**
  String get setASonicMetricAvgBrightness;

  /// No description provided for @setASonicMetricSpectralCentroid.
  ///
  /// In en, this message translates to:
  /// **'Spectral centroid'**
  String get setASonicMetricSpectralCentroid;

  /// No description provided for @setASonicMoodDistribution.
  ///
  /// In en, this message translates to:
  /// **'Mood Distribution'**
  String get setASonicMoodDistribution;

  /// No description provided for @setALyricsProviderEmbedded.
  ///
  /// In en, this message translates to:
  /// **'Embedded tags & .lrc'**
  String get setALyricsProviderEmbedded;

  /// No description provided for @setALyricsByModelEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled lrc.red model-generated (byModel) lyrics.'**
  String get setALyricsByModelEnabled;

  /// No description provided for @setALyricsByModelDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled lrc.red model-generated (byModel) lyrics.'**
  String get setALyricsByModelDisabled;

  /// No description provided for @setALyricsProvidersReset.
  ///
  /// In en, this message translates to:
  /// **'Lyric providers reset to default order.'**
  String get setALyricsProvidersReset;

  /// No description provided for @setALyricsTraceMissingTrackId.
  ///
  /// In en, this message translates to:
  /// **'Enter a track ID or pick one from search.'**
  String get setALyricsTraceMissingTrackId;

  /// No description provided for @setALyricsRefetched.
  ///
  /// In en, this message translates to:
  /// **'Re-fetched lyrics for track {trackId}.'**
  String setALyricsRefetched(String trackId);

  /// No description provided for @setALyricsRefetchFailed.
  ///
  /// In en, this message translates to:
  /// **'Re-fetch failed: {error}'**
  String setALyricsRefetchFailed(String error);

  /// No description provided for @setALyricsSourcesHeading.
  ///
  /// In en, this message translates to:
  /// **'Lyrics Sources & Rankings'**
  String get setALyricsSourcesHeading;

  /// No description provided for @setALyricsAllowByModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow lrc.red model-generated (byModel) lyrics'**
  String get setALyricsAllowByModelTitle;

  /// No description provided for @setALyricsAllowByModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permit AI/model-aligned fallback lyrics from lrc.red when community-synced lyrics are unavailable'**
  String get setALyricsAllowByModelSubtitle;

  /// No description provided for @setALyricsPriorityTitle.
  ///
  /// In en, this message translates to:
  /// **'Provider priority & sync tiers'**
  String get setALyricsPriorityTitle;

  /// No description provided for @setALyricsPrioritySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Drag or reorder rows to prioritize any provider and sync level for your account.'**
  String get setALyricsPrioritySubtitle;

  /// No description provided for @setALyricsRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh lyrics sources'**
  String get setALyricsRefreshTooltip;

  /// No description provided for @setALyricsResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset default'**
  String get setALyricsResetDefault;

  /// No description provided for @setALyricsOrderSaved.
  ///
  /// In en, this message translates to:
  /// **'Lyric provider order saved.'**
  String get setALyricsOrderSaved;

  /// No description provided for @setALyricsSaveOrderDirty.
  ///
  /// In en, this message translates to:
  /// **'Save order *'**
  String get setALyricsSaveOrderDirty;

  /// No description provided for @setALyricsSaveOrder.
  ///
  /// In en, this message translates to:
  /// **'Save order'**
  String get setALyricsSaveOrder;

  /// No description provided for @setALyricsNoProviders.
  ///
  /// In en, this message translates to:
  /// **'No lyric provider data available.'**
  String get setALyricsNoProviders;

  /// No description provided for @setALyricsTraceHeading.
  ///
  /// In en, this message translates to:
  /// **'Track Lyrics Trace & Editor'**
  String get setALyricsTraceHeading;

  /// No description provided for @setALyricsTraceTitle.
  ///
  /// In en, this message translates to:
  /// **'Lyrics resolution trace'**
  String get setALyricsTraceTitle;

  /// No description provided for @setALyricsTraceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Live trace bypasses disk cache and checks every provider. Open the synced editor or re-fetch sidecar lyrics for any track.'**
  String get setALyricsTraceSubtitle;

  /// No description provided for @setALyricsTrackIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Track ID'**
  String get setALyricsTrackIdLabel;

  /// No description provided for @setALyricsTrackIdHint.
  ///
  /// In en, this message translates to:
  /// **'Paste a track ID or pick one below'**
  String get setALyricsTrackIdHint;

  /// No description provided for @setALyricsTracing.
  ///
  /// In en, this message translates to:
  /// **'Tracing...'**
  String get setALyricsTracing;

  /// No description provided for @setALyricsTraceResolution.
  ///
  /// In en, this message translates to:
  /// **'Trace resolution'**
  String get setALyricsTraceResolution;

  /// No description provided for @setALyricsEnhancedWordSync.
  ///
  /// In en, this message translates to:
  /// **'Enhanced (word sync)'**
  String get setALyricsEnhancedWordSync;

  /// No description provided for @setALyricsProviderOnly.
  ///
  /// In en, this message translates to:
  /// **'Provider only (skip stored)'**
  String get setALyricsProviderOnly;

  /// No description provided for @setALyricsFindTrack.
  ///
  /// In en, this message translates to:
  /// **'Find a track'**
  String get setALyricsFindTrack;

  /// No description provided for @setALyricsSearchArtistOrTitle.
  ///
  /// In en, this message translates to:
  /// **'Search artist or title'**
  String get setALyricsSearchArtistOrTitle;

  /// No description provided for @setALyricsTraceAction.
  ///
  /// In en, this message translates to:
  /// **'Trace'**
  String get setALyricsTraceAction;

  /// No description provided for @setALyricsOpenEditor.
  ///
  /// In en, this message translates to:
  /// **'Open Editor'**
  String get setALyricsOpenEditor;

  /// No description provided for @setALyricsRefetchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Re-fetch lyrics'**
  String get setALyricsRefetchTooltip;

  /// No description provided for @setALyricsWinnerNone.
  ///
  /// In en, this message translates to:
  /// **'none'**
  String get setALyricsWinnerNone;

  /// No description provided for @setALyricsWinnerSavedFile.
  ///
  /// In en, this message translates to:
  /// **'Saved lyrics file'**
  String get setALyricsWinnerSavedFile;

  /// No description provided for @setALyricsWinnerEmbedded.
  ///
  /// In en, this message translates to:
  /// **'Embedded tags'**
  String get setALyricsWinnerEmbedded;

  /// No description provided for @setALyricsTraceWinner.
  ///
  /// In en, this message translates to:
  /// **'Winner: {winner}'**
  String setALyricsTraceWinner(String winner);

  /// No description provided for @setALyricsTimingSynced.
  ///
  /// In en, this message translates to:
  /// **'· {timing}-synced'**
  String setALyricsTimingSynced(String timing);

  /// No description provided for @setALyricsDiskCache.
  ///
  /// In en, this message translates to:
  /// **'· disk cache'**
  String get setALyricsDiskCache;

  /// No description provided for @setALyricsSourcePage.
  ///
  /// In en, this message translates to:
  /// **'Source page'**
  String get setALyricsSourcePage;

  /// No description provided for @setALyricsRefetching.
  ///
  /// In en, this message translates to:
  /// **'Re-fetching...'**
  String get setALyricsRefetching;

  /// No description provided for @setALyricsRefetch.
  ///
  /// In en, this message translates to:
  /// **'Re-fetch'**
  String get setALyricsRefetch;

  /// No description provided for @setALyricsNoRungs.
  ///
  /// In en, this message translates to:
  /// **'No rungs recorded.'**
  String get setALyricsNoRungs;

  /// No description provided for @setALyricsOutcomeChecked.
  ///
  /// In en, this message translates to:
  /// **'checked'**
  String get setALyricsOutcomeChecked;

  /// No description provided for @setALyricsOutcomeSkipped.
  ///
  /// In en, this message translates to:
  /// **'skipped'**
  String get setALyricsOutcomeSkipped;

  /// No description provided for @setALyricsTierWord.
  ///
  /// In en, this message translates to:
  /// **'Word'**
  String get setALyricsTierWord;

  /// No description provided for @setALyricsTierLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get setALyricsTierLine;

  /// No description provided for @setALyricsTierUnsynced.
  ///
  /// In en, this message translates to:
  /// **'Unsynced'**
  String get setALyricsTierUnsynced;

  /// No description provided for @setATagOAuthCredentialsSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved MetaBrainz OAuth app credentials.'**
  String get setATagOAuthCredentialsSaved;

  /// No description provided for @setATagMbSignedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in to MusicBrainz as {username}.'**
  String setATagMbSignedInAs(String username);

  /// No description provided for @setATagMbLoggedOut.
  ///
  /// In en, this message translates to:
  /// **'Logged out of MusicBrainz.'**
  String get setATagMbLoggedOut;

  /// No description provided for @setATagMbLogoutErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz Logout Error'**
  String get setATagMbLogoutErrorTitle;

  /// No description provided for @setATagMbLogoutErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Could not revoke access on MetaBrainz: {error}\n\nRemove locally stored credentials anyway?'**
  String setATagMbLogoutErrorBody(String error);

  /// No description provided for @setATagRemoveLocally.
  ///
  /// In en, this message translates to:
  /// **'Remove Locally'**
  String get setATagRemoveLocally;

  /// No description provided for @setATagAppliedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Tags applied successfully'**
  String get setATagAppliedSuccess;

  /// No description provided for @setATagRemovedFinishedItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Removed 1 finished item from queue} other{Removed {count} finished items from queue}}'**
  String setATagRemovedFinishedItems(int count);

  /// No description provided for @setATagInvalidPort.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid port between 1024 and 65535.'**
  String get setATagInvalidPort;

  /// No description provided for @setATagPortInUse.
  ///
  /// In en, this message translates to:
  /// **'Port {port} is already in use (is Picard running?) — try another port like {suggestedPort}.'**
  String setATagPortInUse(int port, int suggestedPort);

  /// No description provided for @setATagListenerStartError.
  ///
  /// In en, this message translates to:
  /// **'Could not start listener on 127.0.0.1:{port}: {error}'**
  String setATagListenerStartError(int port, String error);

  /// No description provided for @setATagAttachedReviewLabel.
  ///
  /// In en, this message translates to:
  /// **'{source} \"{label}\" — review tag diff and click Apply'**
  String setATagAttachedReviewLabel(String source, String label);

  /// No description provided for @setATagAttachedReviewCandidate.
  ///
  /// In en, this message translates to:
  /// **'{source} candidate — review tag diff and click Apply'**
  String setATagAttachedReviewCandidate(String source);

  /// No description provided for @setATagSourceReceivedFromMb.
  ///
  /// In en, this message translates to:
  /// **'Received from MusicBrainz:'**
  String get setATagSourceReceivedFromMb;

  /// No description provided for @setATagSourceAttached.
  ///
  /// In en, this message translates to:
  /// **'Attached'**
  String get setATagSourceAttached;

  /// No description provided for @setATagMbReceivedNoTargetSummary.
  ///
  /// In en, this message translates to:
  /// **'Received {kind} {id} (no reviewable queue item)'**
  String setATagMbReceivedNoTargetSummary(String kind, String id);

  /// No description provided for @setATagMbReceivedNoTargetSnack.
  ///
  /// In en, this message translates to:
  /// **'Received MusicBrainz {kind} ({id}), but there is no reviewable item in the queue.'**
  String setATagMbReceivedNoTargetSnack(String kind, String id);

  /// No description provided for @setATagMbLoadingIntoTarget.
  ///
  /// In en, this message translates to:
  /// **'Loading {kind} {id} into \"{target}\"…'**
  String setATagMbLoadingIntoTarget(String kind, String id, String target);

  /// No description provided for @setATagMbAttachedQuotedToTarget.
  ///
  /// In en, this message translates to:
  /// **'Attached \"{label}\" to \"{target}\"'**
  String setATagMbAttachedQuotedToTarget(String label, String target);

  /// No description provided for @setATagMbAttachedIdToTarget.
  ///
  /// In en, this message translates to:
  /// **'Attached {id} to \"{target}\"'**
  String setATagMbAttachedIdToTarget(String id, String target);

  /// No description provided for @setATagMbFailedLoad.
  ///
  /// In en, this message translates to:
  /// **'Failed to load {id}: {error}'**
  String setATagMbFailedLoad(String id, String error);

  /// No description provided for @setATagMbRecordingEditor.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz Recording Editor'**
  String get setATagMbRecordingEditor;

  /// No description provided for @setATagMbReleaseEditor.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz Release Editor'**
  String get setATagMbReleaseEditor;

  /// No description provided for @setATagOpenedEditorWithListener.
  ///
  /// In en, this message translates to:
  /// **'Opened {editor} for \"{title}\" (click [Tagger] after submitting to pull it straight back)'**
  String setATagOpenedEditorWithListener(String editor, String title);

  /// No description provided for @setATagOpenedEditor.
  ///
  /// In en, this message translates to:
  /// **'Opened {editor} for \"{title}\"'**
  String setATagOpenedEditor(String editor, String title);

  /// No description provided for @setATagCouldNotOpenEditor.
  ///
  /// In en, this message translates to:
  /// **'Could not open {editor}.'**
  String setATagCouldNotOpenEditor(String editor);

  /// No description provided for @setATagCouldNotOpenMbSearch.
  ///
  /// In en, this message translates to:
  /// **'Could not open MusicBrainz search in browser.'**
  String get setATagCouldNotOpenMbSearch;

  /// No description provided for @setATagSplitAndReidentified.
  ///
  /// In en, this message translates to:
  /// **'Split into {count} single item(s) and re-identified'**
  String setATagSplitAndReidentified(int count);

  /// No description provided for @setATagReidentified.
  ///
  /// In en, this message translates to:
  /// **'Re-identified \"{title}\"'**
  String setATagReidentified(String title);

  /// No description provided for @setATagQueuedForBeets.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Queued \"{label}\" (1 item) for Beets auto-tagging} other{Queued \"{label}\" ({count} items) for Beets auto-tagging}}'**
  String setATagQueuedForBeets(int count, String label);

  /// No description provided for @setATagAutoTagFailed.
  ///
  /// In en, this message translates to:
  /// **'Auto-tag failed: {error}'**
  String setATagAutoTagFailed(String error);

  /// No description provided for @setATagStatusChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get setATagStatusChecking;

  /// No description provided for @setATagFileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String setATagFileCount(int count);

  /// No description provided for @setATagTaggerTarget.
  ///
  /// In en, this message translates to:
  /// **'Tagger target'**
  String get setATagTaggerTarget;

  /// No description provided for @setATagSetAsTarget.
  ///
  /// In en, this message translates to:
  /// **'Set as target'**
  String get setATagSetAsTarget;

  /// No description provided for @setATagQueueStatusPendingReview.
  ///
  /// In en, this message translates to:
  /// **'PENDING REVIEW'**
  String get setATagQueueStatusPendingReview;

  /// No description provided for @setATagQueueStatusNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'NEEDS REVIEW'**
  String get setATagQueueStatusNeedsReview;

  /// No description provided for @setATagQueueStatusApplied.
  ///
  /// In en, this message translates to:
  /// **'APPLIED'**
  String get setATagQueueStatusApplied;

  /// No description provided for @setATagQueueStatusSkipped.
  ///
  /// In en, this message translates to:
  /// **'SKIPPED'**
  String get setATagQueueStatusSkipped;

  /// No description provided for @setATagQueueStatusError.
  ///
  /// In en, this message translates to:
  /// **'ERROR'**
  String get setATagQueueStatusError;

  /// No description provided for @setATagQueueStatusPending.
  ///
  /// In en, this message translates to:
  /// **'PENDING'**
  String get setATagQueueStatusPending;

  /// No description provided for @setATagQueueStatusIdentifying.
  ///
  /// In en, this message translates to:
  /// **'IDENTIFYING'**
  String get setATagQueueStatusIdentifying;

  /// No description provided for @setATagNoAutoMatchesHint.
  ///
  /// In en, this message translates to:
  /// **'No automatic matches found. Use \"Search / MBID…\" to look up a MusicBrainz release, or \"Edit Tags\" to tag manually.'**
  String get setATagNoAutoMatchesHint;

  /// No description provided for @setATagRemoveFromQueueTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove from queue (keeps audio files on disk)'**
  String get setATagRemoveFromQueueTooltip;

  /// No description provided for @setATagSearchMbidButton.
  ///
  /// In en, this message translates to:
  /// **'Search / MBID…'**
  String get setATagSearchMbidButton;

  /// No description provided for @setATagAddToMbTooltip.
  ///
  /// In en, this message translates to:
  /// **'Open MusicBrainz Release Editor pre-filled with this item\'s metadata (via POST, like Picard)'**
  String get setATagAddToMbTooltip;

  /// No description provided for @setATagAddToMbButton.
  ///
  /// In en, this message translates to:
  /// **'Add to MusicBrainz…'**
  String get setATagAddToMbButton;

  /// No description provided for @setATagAddRecordingTooltip.
  ///
  /// In en, this message translates to:
  /// **'Open MusicBrainz Standalone Recording editor pre-filled with this track (like Picard)'**
  String get setATagAddRecordingTooltip;

  /// No description provided for @setATagAddRecordingButton.
  ///
  /// In en, this message translates to:
  /// **'Add Recording…'**
  String get setATagAddRecordingButton;

  /// No description provided for @setATagBrowseMbTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search on musicbrainz.org with the green [Tagger] button enabled'**
  String get setATagBrowseMbTooltip;

  /// No description provided for @setATagBrowseMbButton.
  ///
  /// In en, this message translates to:
  /// **'Browse MB'**
  String get setATagBrowseMbButton;

  /// No description provided for @setATagEditTagsButton.
  ///
  /// In en, this message translates to:
  /// **'Edit Tags'**
  String get setATagEditTagsButton;

  /// No description provided for @setATagReidentifyButton.
  ///
  /// In en, this message translates to:
  /// **'Re-identify'**
  String get setATagReidentifyButton;

  /// No description provided for @setATagSplitToSinglesButton.
  ///
  /// In en, this message translates to:
  /// **'Split to Singles'**
  String get setATagSplitToSinglesButton;

  /// No description provided for @setATagSkipButton.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get setATagSkipButton;

  /// No description provided for @setATagMatchCandidate.
  ///
  /// In en, this message translates to:
  /// **'Match candidate'**
  String get setATagMatchCandidate;

  /// No description provided for @setATagMatchCandidatesCount.
  ///
  /// In en, this message translates to:
  /// **'Match candidates ({count})'**
  String setATagMatchCandidatesCount(int count);

  /// No description provided for @setATagFieldAlbumArtist.
  ///
  /// In en, this message translates to:
  /// **'Album Artist'**
  String get setATagFieldAlbumArtist;

  /// No description provided for @setATagFieldMbTrackId.
  ///
  /// In en, this message translates to:
  /// **'MB Track ID'**
  String get setATagFieldMbTrackId;

  /// No description provided for @setATagFieldMbReleaseId.
  ///
  /// In en, this message translates to:
  /// **'MB Release ID'**
  String get setATagFieldMbReleaseId;

  /// No description provided for @setATagFieldMbRecordingId.
  ///
  /// In en, this message translates to:
  /// **'MB Recording ID'**
  String get setATagFieldMbRecordingId;

  /// No description provided for @setATagMatchPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}% match'**
  String setATagMatchPercent(int percent);

  /// No description provided for @setATagChangesSummary.
  ///
  /// In en, this message translates to:
  /// **'{changes, plural, =1{1 change ({tracksChanged}/{totalTracks})} other{{changes} changes ({tracksChanged}/{totalTracks})}}'**
  String setATagChangesSummary(int changes, int tracksChanged, int totalTracks);

  /// No description provided for @setATagNoTagChanges.
  ///
  /// In en, this message translates to:
  /// **'No tag changes'**
  String get setATagNoTagChanges;

  /// No description provided for @setATagHideTrackChanges.
  ///
  /// In en, this message translates to:
  /// **'Hide track changes ({count})'**
  String setATagHideTrackChanges(int count);

  /// No description provided for @setATagShowTrackChanges.
  ///
  /// In en, this message translates to:
  /// **'Show track changes ({count})'**
  String setATagShowTrackChanges(int count);

  /// No description provided for @setATagChangesOnly.
  ///
  /// In en, this message translates to:
  /// **'Changes only'**
  String get setATagChangesOnly;

  /// No description provided for @setATagShowAllTags.
  ///
  /// In en, this message translates to:
  /// **'Show all tags'**
  String get setATagShowAllTags;

  /// No description provided for @setATagTrackUnchangedPct.
  ///
  /// In en, this message translates to:
  /// **'Unchanged · {percent}%'**
  String setATagTrackUnchangedPct(int percent);

  /// No description provided for @setATagTrackChangedTagsPct.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 tag · {percent}%} other{{count} tags · {percent}%}}'**
  String setATagTrackChangedTagsPct(int count, int percent);

  /// No description provided for @setATagDiffEmpty.
  ///
  /// In en, this message translates to:
  /// **'(empty)'**
  String get setATagDiffEmpty;

  /// No description provided for @setATagDiffClear.
  ///
  /// In en, this message translates to:
  /// **'(clear)'**
  String get setATagDiffClear;

  /// No description provided for @setATagAllTagsMatch.
  ///
  /// In en, this message translates to:
  /// **'All existing tags already match this release.'**
  String get setATagAllTagsMatch;

  /// No description provided for @setATagAutoTagButton.
  ///
  /// In en, this message translates to:
  /// **'Auto-tag'**
  String get setATagAutoTagButton;

  /// No description provided for @setATagSearchEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Search for a song, album, or artist to edit tags or send to Beets.'**
  String get setATagSearchEmptyHint;

  /// No description provided for @setATagNoMatchingFilterFound.
  ///
  /// In en, this message translates to:
  /// **'No matching {filter} found for \"{query}\".'**
  String setATagNoMatchingFilterFound(String filter, String query);

  /// No description provided for @setATagImportHeading.
  ///
  /// In en, this message translates to:
  /// **'Import Tagging & Uploads'**
  String get setATagImportHeading;

  /// No description provided for @setATagUploadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send audio files or archives to import and tag'**
  String get setATagUploadSubtitle;

  /// No description provided for @setATagBeetsQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Beets Tagging Queue'**
  String get setATagBeetsQueueTitle;

  /// No description provided for @setATagItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String setATagItemCount(int count);

  /// No description provided for @setATagClearFinishedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove all applied, skipped, and errored items from queue (keeps files on disk)'**
  String get setATagClearFinishedTooltip;

  /// No description provided for @setATagClearFinishedButton.
  ///
  /// In en, this message translates to:
  /// **'Clear finished'**
  String get setATagClearFinishedButton;

  /// No description provided for @setATagRefreshQueueTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh tagging queue'**
  String get setATagRefreshQueueTooltip;

  /// No description provided for @setATagBeetsNotInstalledHint.
  ///
  /// In en, this message translates to:
  /// **'Beets is not installed on this server yet. You can still edit tags manually below, or install Beets for automatic matching.'**
  String get setATagBeetsNotInstalledHint;

  /// No description provided for @setATagOpenServerAdmin.
  ///
  /// In en, this message translates to:
  /// **'Open Server Admin'**
  String get setATagOpenServerAdmin;

  /// No description provided for @setATagQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'No items in the tagging queue.'**
  String get setATagQueueEmpty;

  /// No description provided for @setATagExistingLibraryHeading.
  ///
  /// In en, this message translates to:
  /// **'Existing Library Tagging'**
  String get setATagExistingLibraryHeading;

  /// No description provided for @setATagLibrarySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search songs, albums, or artists…'**
  String get setATagLibrarySearchHint;

  /// No description provided for @setATagServerTaggerHeading.
  ///
  /// In en, this message translates to:
  /// **'Server Tagger Settings'**
  String get setATagServerTaggerHeading;

  /// No description provided for @setATagBeetsSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Beets setup & path templates'**
  String get setATagBeetsSetupTitle;

  /// No description provided for @setATagBeetsSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage Beets installation, auto-tag config, and path templates'**
  String get setATagBeetsSetupSubtitle;

  /// No description provided for @setATagMbBrowserIntegrationTitle.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz Browser Integration'**
  String get setATagMbBrowserIntegrationTitle;

  /// No description provided for @setATagStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get setATagStarting;

  /// No description provided for @setATagListeningPort.
  ///
  /// In en, this message translates to:
  /// **'Listening :{port}'**
  String setATagListeningPort(int port);

  /// No description provided for @setATagPortLabel.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get setATagPortLabel;

  /// No description provided for @setATagMbListenerActiveDesc.
  ///
  /// In en, this message translates to:
  /// **'Listening on 127.0.0.1:{port} (Picard-compatible tport). Click the green [Tagger] button on musicbrainz.org to attach releases directly here.'**
  String setATagMbListenerActiveDesc(int port);

  /// No description provided for @setATagMbListenerInactiveDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable to receive releases directly from musicbrainz.org\'s green [Tagger] button while in this menu (stops automatically when you leave).'**
  String get setATagMbListenerInactiveDesc;

  /// No description provided for @setATagMbTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'Target: {title}'**
  String setATagMbTargetLabel(String title);

  /// No description provided for @setATagMbNoTarget.
  ///
  /// In en, this message translates to:
  /// **'No reviewable queue item targeted'**
  String get setATagMbNoTarget;

  /// No description provided for @setATagOpenMusicBrainz.
  ///
  /// In en, this message translates to:
  /// **'Open MusicBrainz'**
  String get setATagOpenMusicBrainz;

  /// No description provided for @setATagMbAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz Account'**
  String get setATagMbAccountTitle;

  /// No description provided for @setATagMbLoggedInAs.
  ///
  /// In en, this message translates to:
  /// **'Logged in as {username}'**
  String setATagMbLoggedInAs(String username);

  /// No description provided for @setATagMbWaitingForBrowser.
  ///
  /// In en, this message translates to:
  /// **'Waiting for browser…'**
  String get setATagMbWaitingForBrowser;

  /// No description provided for @setATagMbSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Signed out'**
  String get setATagMbSignedOut;

  /// No description provided for @setATagLoggingOut.
  ///
  /// In en, this message translates to:
  /// **'Logging out…'**
  String get setATagLoggingOut;

  /// No description provided for @setATagLogOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get setATagLogOut;

  /// No description provided for @setATagMbOAuthConfigTooltip.
  ///
  /// In en, this message translates to:
  /// **'Configure MetaBrainz OAuth Client ID'**
  String get setATagMbOAuthConfigTooltip;

  /// No description provided for @setATagAppIdButton.
  ///
  /// In en, this message translates to:
  /// **'App ID'**
  String get setATagAppIdButton;

  /// No description provided for @setATagLogInButton.
  ///
  /// In en, this message translates to:
  /// **'Log in…'**
  String get setATagLogInButton;

  /// No description provided for @setATagMbOAuthAuthorizedDesc.
  ///
  /// In en, this message translates to:
  /// **'Authorized via MetaBrainz OAuth2 (PKCE). Tokens are stored in Kikite\'s encrypted credential store.'**
  String get setATagMbOAuthAuthorizedDesc;

  /// No description provided for @setATagMbOAuthSignedOutDesc.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your MusicBrainz account via browser OAuth2 (PKCE + loopback redirect, matching Picard).'**
  String get setATagMbOAuthSignedOutDesc;

  /// No description provided for @setATagMbOAuthRegisterHint.
  ///
  /// In en, this message translates to:
  /// **'Register an application on MetaBrainz with Redirect URIs http://127.0.0.1:8000/auth (plus 8001–8004 as fallbacks), then paste its Client ID & Secret below.'**
  String get setATagMbOAuthRegisterHint;

  /// No description provided for @setATagMbOAuthClientIdLabel.
  ///
  /// In en, this message translates to:
  /// **'MetaBrainz OAuth Client ID'**
  String get setATagMbOAuthClientIdLabel;

  /// No description provided for @setATagClientSecretLabel.
  ///
  /// In en, this message translates to:
  /// **'Client Secret'**
  String get setATagClientSecretLabel;

  /// No description provided for @setATagSaveAppIdButton.
  ///
  /// In en, this message translates to:
  /// **'Save App ID'**
  String get setATagSaveAppIdButton;

  /// No description provided for @setATagRegisterOnMetaBrainz.
  ///
  /// In en, this message translates to:
  /// **'Register on MetaBrainz'**
  String get setATagRegisterOnMetaBrainz;

  /// No description provided for @setATagMatchNumber.
  ///
  /// In en, this message translates to:
  /// **'Match {number}'**
  String setATagMatchNumber(int number);

  /// No description provided for @setATagModeSearchMb.
  ///
  /// In en, this message translates to:
  /// **'Search MusicBrainz'**
  String get setATagModeSearchMb;

  /// No description provided for @setATagModeMbidUrl.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz ID / URL'**
  String get setATagModeMbidUrl;

  /// No description provided for @setATagKindRelease.
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get setATagKindRelease;

  /// No description provided for @setATagKindRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get setATagKindRecording;

  /// No description provided for @setATagInvalidMbidError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid MusicBrainz UUID or musicbrainz.org release/recording URL.'**
  String get setATagInvalidMbidError;

  /// No description provided for @setATagSelectButton.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get setATagSelectButton;

  /// No description provided for @setATagArtistHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Daft Punk'**
  String get setATagArtistHint;

  /// No description provided for @setATagAlbumHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Discovery'**
  String get setATagAlbumHint;

  /// No description provided for @setATagTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Optional track title'**
  String get setATagTitleHint;

  /// No description provided for @setATagFreeformQueryLabel.
  ///
  /// In en, this message translates to:
  /// **'Freeform Query'**
  String get setATagFreeformQueryLabel;

  /// No description provided for @setATagFreeformQueryHint.
  ///
  /// In en, this message translates to:
  /// **'Any MusicBrainz query or catalog #'**
  String get setATagFreeformQueryHint;

  /// No description provided for @setATagMbidHelperInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid UUID or https://musicbrainz.org/release/... or /recording/... URL'**
  String get setATagMbidHelperInvalid;

  /// No description provided for @setATagMbidDetectedRelease.
  ///
  /// In en, this message translates to:
  /// **'Detected Release MBID: {id}'**
  String setATagMbidDetectedRelease(String id);

  /// No description provided for @setATagMbidDetectedRecording.
  ///
  /// In en, this message translates to:
  /// **'Detected Recording MBID: {id}'**
  String setATagMbidDetectedRecording(String id);

  /// No description provided for @setATagMbidValidAs.
  ///
  /// In en, this message translates to:
  /// **'Valid MBID ({id}) — will look up as {kind}'**
  String setATagMbidValidAs(String id, String kind);

  /// No description provided for @setATagMbidInputLabel.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz Release / Recording ID or URL'**
  String get setATagMbidInputLabel;

  /// No description provided for @setATagMbidInputHint.
  ///
  /// In en, this message translates to:
  /// **'https://musicbrainz.org/release/<uuid> or bare UUID'**
  String get setATagMbidInputHint;

  /// No description provided for @setATagPreviewButton.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get setATagPreviewButton;

  /// No description provided for @setATagLookupAttachButton.
  ///
  /// In en, this message translates to:
  /// **'Lookup & Attach'**
  String get setATagLookupAttachButton;

  /// No description provided for @setATagSearchDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Search MusicBrainz / MBID'**
  String get setATagSearchDialogTitle;

  /// No description provided for @setATagNoMbMatchesFound.
  ///
  /// In en, this message translates to:
  /// **'No MusicBrainz matches found. Try adjusting your search terms or pasting an MBID / URL.'**
  String get setATagNoMbMatchesFound;

  /// No description provided for @setATagSearchModePrompt.
  ///
  /// In en, this message translates to:
  /// **'Adjust Artist, Album, Title, or Freeform Query and press Enter or click Search.'**
  String get setATagSearchModePrompt;

  /// No description provided for @setATagMbidModePrompt.
  ///
  /// In en, this message translates to:
  /// **'Paste a MusicBrainz release or recording URL / UUID, then click Preview or Lookup & Attach.'**
  String get setATagMbidModePrompt;

  /// No description provided for @setATagResultsCount.
  ///
  /// In en, this message translates to:
  /// **'Results ({count})'**
  String setATagResultsCount(int count);

  /// No description provided for @setATagOpenInBrowserPort.
  ///
  /// In en, this message translates to:
  /// **'Open in Browser (Tagger :{port})'**
  String setATagOpenInBrowserPort(int port);

  /// No description provided for @setATagOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in Browser'**
  String get setATagOpenInBrowser;

  /// No description provided for @setATagTrackNumber.
  ///
  /// In en, this message translates to:
  /// **'Track {number}'**
  String setATagTrackNumber(int number);

  /// No description provided for @setATagEditManuallyTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Tags Manually'**
  String get setATagEditManuallyTitle;

  /// No description provided for @setATagTrackOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Track ({current} of {total})'**
  String setATagTrackOfTotal(int current, int total);

  /// No description provided for @setATagCopyAlbumTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy Artist, Album, Album Artist, Year, Genre, Disc & Release ID to all tracks'**
  String get setATagCopyAlbumTooltip;

  /// No description provided for @setATagCopyAlbumButton.
  ///
  /// In en, this message translates to:
  /// **'Copy album to all'**
  String get setATagCopyAlbumButton;

  /// No description provided for @setATagApplyTagsButton.
  ///
  /// In en, this message translates to:
  /// **'Apply Tags'**
  String get setATagApplyTagsButton;

  /// No description provided for @setBActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get setBActiveBadge;

  /// No description provided for @setBScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get setBScanning;

  /// No description provided for @setBRescan.
  ///
  /// In en, this message translates to:
  /// **'Rescan'**
  String get setBRescan;

  /// No description provided for @setBDiscordDisplayAppName.
  ///
  /// In en, this message translates to:
  /// **'App name'**
  String get setBDiscordDisplayAppName;

  /// No description provided for @setBDiscordDisplaySongTitle.
  ///
  /// In en, this message translates to:
  /// **'Song title'**
  String get setBDiscordDisplaySongTitle;

  /// No description provided for @setBDiscordDisplayArtistName.
  ///
  /// In en, this message translates to:
  /// **'Artist name'**
  String get setBDiscordDisplayArtistName;

  /// No description provided for @setBDiscordActivityListening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get setBDiscordActivityListening;

  /// No description provided for @setBDiscordActivityPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get setBDiscordActivityPlaying;

  /// No description provided for @setBDiscordActivityWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get setBDiscordActivityWatching;

  /// No description provided for @setBDiscordActivityCompeting.
  ///
  /// In en, this message translates to:
  /// **'Competing'**
  String get setBDiscordActivityCompeting;

  /// No description provided for @setBDiscordCoverArtServerLocal.
  ///
  /// In en, this message translates to:
  /// **'Uses public server art first; local/LAN servers fall back to MusicBrainz + CAA.'**
  String get setBDiscordCoverArtServerLocal;

  /// No description provided for @setBDiscordCoverArtServerRemote.
  ///
  /// In en, this message translates to:
  /// **'Uses public server art first; falls back to MusicBrainz + CAA.'**
  String get setBDiscordCoverArtServerRemote;

  /// No description provided for @setBDiscordCoverArtMusicBrainz.
  ///
  /// In en, this message translates to:
  /// **'Looks up MusicBrainz + Cover Art Archive first, falling back to public server art.'**
  String get setBDiscordCoverArtMusicBrainz;

  /// No description provided for @setBDiscordCoverArtNone.
  ///
  /// In en, this message translates to:
  /// **'Disable cover art in Discord and show the default Kikite icon.'**
  String get setBDiscordCoverArtNone;

  /// No description provided for @setBDiscordImagePriorityServer.
  ///
  /// In en, this message translates to:
  /// **'Public server cover'**
  String get setBDiscordImagePriorityServer;

  /// No description provided for @setBDiscordImagePriorityMbz.
  ///
  /// In en, this message translates to:
  /// **'MBZ + CAA'**
  String get setBDiscordImagePriorityMbz;

  /// No description provided for @setBUpdateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date (v{version})'**
  String setBUpdateUpToDate(String version);

  /// No description provided for @setBDiscordDefaultClientId.
  ///
  /// In en, this message translates to:
  /// **'Default: {clientId}'**
  String setBDiscordDefaultClientId(String clientId);

  /// No description provided for @setBApplicationClientId.
  ///
  /// In en, this message translates to:
  /// **'Application Client ID'**
  String get setBApplicationClientId;

  /// No description provided for @setBShortcutPressKeyCombo.
  ///
  /// In en, this message translates to:
  /// **'Press any key combo for \"{action}\" (Esc to cancel)…'**
  String setBShortcutPressKeyCombo(String action);

  /// No description provided for @setBShortcutUnsupportedKey.
  ///
  /// In en, this message translates to:
  /// **'Unsupported key — try a letter, number, arrow, or Space.'**
  String get setBShortcutUnsupportedKey;

  /// No description provided for @setBShortcutBoundConflict.
  ///
  /// In en, this message translates to:
  /// **'Bound \"{action}\" to {combo} (also used by \"{conflict}\").'**
  String setBShortcutBoundConflict(
    String action,
    String combo,
    String conflict,
  );

  /// No description provided for @setBShortcutBound.
  ///
  /// In en, this message translates to:
  /// **'Bound \"{action}\" to {combo}.'**
  String setBShortcutBound(String action, String combo);

  /// No description provided for @setBShortcutsRestoredDefaults.
  ///
  /// In en, this message translates to:
  /// **'Restored all shortcuts to defaults.'**
  String get setBShortcutsRestoredDefaults;

  /// No description provided for @setBResetAll.
  ///
  /// In en, this message translates to:
  /// **'Reset all'**
  String get setBResetAll;

  /// No description provided for @setBShortcutsHelpHint.
  ///
  /// In en, this message translates to:
  /// **'Click any shortcut badge to remap it. Press Esc while recording to cancel.'**
  String get setBShortcutsHelpHint;

  /// No description provided for @setBShortcutResetOne.
  ///
  /// In en, this message translates to:
  /// **'Reset \"{action}\" to default.'**
  String setBShortcutResetOne(String action);

  /// No description provided for @setBCancelCapture.
  ///
  /// In en, this message translates to:
  /// **'Cancel capture'**
  String get setBCancelCapture;

  /// No description provided for @setBPressKey.
  ///
  /// In en, this message translates to:
  /// **'Press key…'**
  String get setBPressKey;

  /// No description provided for @setBShortcutSpaceOrK.
  ///
  /// In en, this message translates to:
  /// **'Space / K'**
  String get setBShortcutSpaceOrK;

  /// No description provided for @setBShortcutsCustomizedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} customized · View & remap global shortcuts'**
  String setBShortcutsCustomizedSubtitle(int count);

  /// No description provided for @setBShortcutsDefaultSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View & remap shortcuts (Space, H, Y, I, Ctrl/Cmd+F, …)'**
  String get setBShortcutsDefaultSubtitle;

  /// No description provided for @setBUpdateCurrentGitHub.
  ///
  /// In en, this message translates to:
  /// **'Current v{version} · GitHub Releases'**
  String setBUpdateCurrentGitHub(String version);

  /// No description provided for @setBUpdateCheckingGitHub.
  ///
  /// In en, this message translates to:
  /// **'Checking GitHub Releases...'**
  String get setBUpdateCheckingGitHub;

  /// No description provided for @setBUpdateAvailableTag.
  ///
  /// In en, this message translates to:
  /// **'Update available: {tag}'**
  String setBUpdateAvailableTag(String tag);

  /// No description provided for @setBUpdateNoReleases.
  ///
  /// In en, this message translates to:
  /// **'Current v{version} · No GitHub releases published yet'**
  String setBUpdateNoReleases(String version);

  /// No description provided for @setBUpdateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to check for updates'**
  String get setBUpdateCheckFailed;

  /// No description provided for @setBUpdateOpenRelease.
  ///
  /// In en, this message translates to:
  /// **'Open release'**
  String get setBUpdateOpenRelease;

  /// No description provided for @setBUpdateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get setBUpdateCheck;

  /// No description provided for @setBUpdateReadyFile.
  ///
  /// In en, this message translates to:
  /// **'Ready: {filename}'**
  String setBUpdateReadyFile(String filename);

  /// No description provided for @setBUpdateOpenDownload.
  ///
  /// In en, this message translates to:
  /// **'Open download'**
  String get setBUpdateOpenDownload;

  /// No description provided for @setBUpdateShowInFolder.
  ///
  /// In en, this message translates to:
  /// **'Show in folder'**
  String get setBUpdateShowInFolder;

  /// No description provided for @setBScanningProgress.
  ///
  /// In en, this message translates to:
  /// **'Scanning… {processed} / {total}'**
  String setBScanningProgress(int processed, int total);

  /// No description provided for @setBScanningLocalFolders.
  ///
  /// In en, this message translates to:
  /// **'Scanning local folders…'**
  String get setBScanningLocalFolders;

  /// No description provided for @setBSwitchAddServer.
  ///
  /// In en, this message translates to:
  /// **'Switch / Add Server'**
  String get setBSwitchAddServer;

  /// No description provided for @setBAddOnzokuOrSubsonic.
  ///
  /// In en, this message translates to:
  /// **'Add Onzoku or an OpenSubsonic server'**
  String get setBAddOnzokuOrSubsonic;

  /// No description provided for @setBScanStatusUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Scan status unavailable'**
  String get setBScanStatusUnavailable;

  /// No description provided for @setBScanningTracksIndexed.
  ///
  /// In en, this message translates to:
  /// **'Scanning… {count} tracks indexed'**
  String setBScanningTracksIndexed(int count);

  /// No description provided for @setBServerScanSummaryWithDate.
  ///
  /// In en, this message translates to:
  /// **'{tracks} · {folders} · last {date}'**
  String setBServerScanSummaryWithDate(
    String tracks,
    String folders,
    String date,
  );

  /// No description provided for @setBScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Scan failed: {error}'**
  String setBScanFailed(String error);

  /// No description provided for @setBStartScan.
  ///
  /// In en, this message translates to:
  /// **'Start scan'**
  String get setBStartScan;

  /// No description provided for @setBSignedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {username}'**
  String setBSignedInAs(String username);

  /// No description provided for @setBClearActiveSessionFor.
  ///
  /// In en, this message translates to:
  /// **'Clear active session for {serverName}'**
  String setBClearActiveSessionFor(String serverName);

  /// No description provided for @setBSignOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get setBSignOutConfirmTitle;

  /// No description provided for @setBSignOutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Remove {serverName} and clear the active session on this device?'**
  String setBSignOutConfirmBody(String serverName);

  /// No description provided for @setBNoActiveServerConnection.
  ///
  /// In en, this message translates to:
  /// **'No active server connection.'**
  String get setBNoActiveServerConnection;

  /// No description provided for @setBCouldNotLoadAccount.
  ///
  /// In en, this message translates to:
  /// **'Could not load account: {error}'**
  String setBCouldNotLoadAccount(String error);

  /// No description provided for @setBUsernameEmptyError.
  ///
  /// In en, this message translates to:
  /// **'Username cannot be empty.'**
  String get setBUsernameEmptyError;

  /// No description provided for @setBPasswordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get setBPasswordsDoNotMatch;

  /// No description provided for @setBAccountUpdated.
  ///
  /// In en, this message translates to:
  /// **'Account updated.'**
  String get setBAccountUpdated;

  /// No description provided for @setBFailedUpdateAccount.
  ///
  /// In en, this message translates to:
  /// **'Failed to update account: {error}'**
  String setBFailedUpdateAccount(String error);

  /// No description provided for @setBEnterNewPasswordError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a new password.'**
  String get setBEnterNewPasswordError;

  /// No description provided for @setBUsernameUnavailableError.
  ///
  /// In en, this message translates to:
  /// **'Username is unavailable for this server.'**
  String get setBUsernameUnavailableError;

  /// No description provided for @setBPasswordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Password updated.'**
  String get setBPasswordUpdated;

  /// No description provided for @setBFailedUpdatePassword.
  ///
  /// In en, this message translates to:
  /// **'Failed to update password: {error}'**
  String setBFailedUpdatePassword(String error);

  /// No description provided for @setBManageAccount.
  ///
  /// In en, this message translates to:
  /// **'Manage account'**
  String get setBManageAccount;

  /// No description provided for @setBChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get setBChangePassword;

  /// No description provided for @setBEmailOptional.
  ///
  /// In en, this message translates to:
  /// **'Email (optional)'**
  String get setBEmailOptional;

  /// No description provided for @setBNewPasswordLeaveBlank.
  ///
  /// In en, this message translates to:
  /// **'New password (leave blank to keep)'**
  String get setBNewPasswordLeaveBlank;

  /// No description provided for @setBNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get setBNewPassword;

  /// No description provided for @setBConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get setBConfirmPassword;

  /// No description provided for @setBKeyLabelRequired.
  ///
  /// In en, this message translates to:
  /// **'Key label is required.'**
  String get setBKeyLabelRequired;

  /// No description provided for @setBPersonalApiKeys.
  ///
  /// In en, this message translates to:
  /// **'Personal API keys'**
  String get setBPersonalApiKeys;

  /// No description provided for @setBCopyApiKeyOnce.
  ///
  /// In en, this message translates to:
  /// **'Copy your API key now (shown once):'**
  String get setBCopyApiKeyOnce;

  /// No description provided for @setBApiKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get setBApiKeyLabel;

  /// No description provided for @setBApiKeyHintExample.
  ///
  /// In en, this message translates to:
  /// **'Kikite Mobile'**
  String get setBApiKeyHintExample;

  /// No description provided for @setBApiKeyNoExpiry.
  ///
  /// In en, this message translates to:
  /// **'No expiry'**
  String get setBApiKeyNoExpiry;

  /// No description provided for @setBApiKeyExpiry30Days.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get setBApiKeyExpiry30Days;

  /// No description provided for @setBApiKeyExpiry90Days.
  ///
  /// In en, this message translates to:
  /// **'90 days'**
  String get setBApiKeyExpiry90Days;

  /// No description provided for @setBApiKeyExpiry1Year.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get setBApiKeyExpiry1Year;

  /// No description provided for @setBGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get setBGenerate;

  /// No description provided for @setBNoApiKeysYet.
  ///
  /// In en, this message translates to:
  /// **'No API keys yet.'**
  String get setBNoApiKeysYet;

  /// No description provided for @setBApiKeyCreatedDate.
  ///
  /// In en, this message translates to:
  /// **'created {date}'**
  String setBApiKeyCreatedDate(String date);

  /// No description provided for @setBApiKeyExpiresDate.
  ///
  /// In en, this message translates to:
  /// **'expires {date}'**
  String setBApiKeyExpiresDate(String date);

  /// No description provided for @setBApiKeyNoExpiryLower.
  ///
  /// In en, this message translates to:
  /// **'no expiry'**
  String get setBApiKeyNoExpiryLower;

  /// No description provided for @setBRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get setBRevoke;

  /// No description provided for @setBPairCodeLengthError.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-character pairing code.'**
  String get setBPairCodeLengthError;

  /// No description provided for @setBDevicePairedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Device paired successfully.'**
  String get setBDevicePairedSuccess;

  /// No description provided for @setBPairDeviceDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-character code displayed on your TV or device to sign it in to your account.'**
  String get setBPairDeviceDescription;

  /// No description provided for @setBPairingCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Pairing code'**
  String get setBPairingCodeLabel;

  /// No description provided for @setBPairDeviceButton.
  ///
  /// In en, this message translates to:
  /// **'Pair device'**
  String get setBPairDeviceButton;

  /// No description provided for @setBDiscordStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get setBDiscordStatusConnecting;

  /// No description provided for @setBDiscordStatusIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle — waiting for playback'**
  String get setBDiscordStatusIdle;

  /// No description provided for @setBDiscordStatusTokenRejected.
  ///
  /// In en, this message translates to:
  /// **'Token rejected'**
  String get setBDiscordStatusTokenRejected;

  /// No description provided for @setBDiscordStatusConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Connection error'**
  String get setBDiscordStatusConnectionError;

  /// No description provided for @setBDiscordStatusDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get setBDiscordStatusDisabled;

  /// No description provided for @setBDiscordCheckingStatus.
  ///
  /// In en, this message translates to:
  /// **'Checking status...'**
  String get setBDiscordCheckingStatus;

  /// No description provided for @setBDiscordTokenSaved.
  ///
  /// In en, this message translates to:
  /// **'Token saved (encrypted)'**
  String get setBDiscordTokenSaved;

  /// No description provided for @setBDiscordReconnectQr.
  ///
  /// In en, this message translates to:
  /// **'Reconnect with Discord QR'**
  String get setBDiscordReconnectQr;

  /// No description provided for @setBDiscordSignInQr.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Discord QR'**
  String get setBDiscordSignInQr;

  /// No description provided for @setBDiscordTokenHintReplace.
  ///
  /// In en, this message translates to:
  /// **'Or paste a new Discord token to replace'**
  String get setBDiscordTokenHintReplace;

  /// No description provided for @setBDiscordTokenHintManual.
  ///
  /// In en, this message translates to:
  /// **'Or paste Discord user token manually'**
  String get setBDiscordTokenHintManual;

  /// No description provided for @setBDiscordShowToken.
  ///
  /// In en, this message translates to:
  /// **'Show token'**
  String get setBDiscordShowToken;

  /// No description provided for @setBDiscordHideToken.
  ///
  /// In en, this message translates to:
  /// **'Hide token'**
  String get setBDiscordHideToken;

  /// No description provided for @setBPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get setBPaste;

  /// No description provided for @setBDiscordHowToGetToken.
  ///
  /// In en, this message translates to:
  /// **'How to get your token'**
  String get setBDiscordHowToGetToken;

  /// No description provided for @setBDiscordTokenHelpSteps.
  ///
  /// In en, this message translates to:
  /// **'1. Open Discord in your web browser and open DevTools (F12 → Console).\n2. If prompted, type \"allow pasting\" and press Enter.\n3. Copy and run the snippet below, then tap Paste and Save above.'**
  String get setBDiscordTokenHelpSteps;

  /// No description provided for @setBDiscordCopiedSnippet.
  ///
  /// In en, this message translates to:
  /// **'Copied DevTools snippet'**
  String get setBDiscordCopiedSnippet;

  /// No description provided for @setBDiscordCopySnippet.
  ///
  /// In en, this message translates to:
  /// **'Copy DevTools snippet'**
  String get setBDiscordCopySnippet;

  /// No description provided for @setBDiscordServerExplanation.
  ///
  /// In en, this message translates to:
  /// **'Updates your Discord profile from any device (Web, Mobile, Desktop) using a Discord Gateway connection maintained by your Onzoku server. Your token is stored encrypted at rest.'**
  String get setBDiscordServerExplanation;

  /// No description provided for @setBDiscordListenAlongHint.
  ///
  /// In en, this message translates to:
  /// **'Listen-Along Rich Presence (party size & join button) is toggled per session inside the Listen Along sheet (off by default).'**
  String get setBDiscordListenAlongHint;

  /// No description provided for @setBDiscordQrStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting Discord QR login...'**
  String get setBDiscordQrStarting;

  /// No description provided for @setBDiscordQrConnectedAs.
  ///
  /// In en, this message translates to:
  /// **'Connected as {username}!'**
  String setBDiscordQrConnectedAs(String username);

  /// No description provided for @setBDiscordQrConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to Discord!'**
  String get setBDiscordQrConnected;

  /// No description provided for @setBDiscordQrConfirmAs.
  ///
  /// In en, this message translates to:
  /// **'Confirm login as {username} in Discord...'**
  String setBDiscordQrConfirmAs(String username);

  /// No description provided for @setBDiscordQrConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm login in Discord...'**
  String get setBDiscordQrConfirm;

  /// No description provided for @setBDiscordQrExpired.
  ///
  /// In en, this message translates to:
  /// **'QR code expired. Generate a new one to try again.'**
  String get setBDiscordQrExpired;

  /// No description provided for @setBDiscordQrFailed.
  ///
  /// In en, this message translates to:
  /// **'Discord QR login failed.'**
  String get setBDiscordQrFailed;

  /// No description provided for @setBDiscordQrScanPrompt.
  ///
  /// In en, this message translates to:
  /// **'Scan with the Discord mobile app'**
  String get setBDiscordQrScanPrompt;

  /// No description provided for @setBDiscordQrInstructions.
  ///
  /// In en, this message translates to:
  /// **'Open Discord on your phone → Settings → Scan QR Code.'**
  String get setBDiscordQrInstructions;

  /// No description provided for @setBTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get setBTryAgain;

  /// No description provided for @setBDismissLayoutPreview.
  ///
  /// In en, this message translates to:
  /// **'Dismiss layout preview'**
  String get setBDismissLayoutPreview;

  /// No description provided for @setBRestoredDefaultLayouts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Restored 1 default layout} other{Restored {count} default layouts}}'**
  String setBRestoredDefaultLayouts(int count);

  /// No description provided for @setBAllDefaultLayoutsPresent.
  ///
  /// In en, this message translates to:
  /// **'All default layouts are already present'**
  String get setBAllDefaultLayoutsPresent;

  /// No description provided for @setBDuplicatedAs.
  ///
  /// In en, this message translates to:
  /// **'Duplicated as \"{name}\"'**
  String setBDuplicatedAs(String name);

  /// No description provided for @setBDeletedPreset.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\"'**
  String setBDeletedPreset(String name);

  /// No description provided for @setBLayoutsSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap a layout to activate it, or edit for {ratio} ({label}).'**
  String setBLayoutsSectionSubtitle(String ratio, String label);

  /// No description provided for @setBNoLayoutsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No layouts yet. Create a new layout or restore the pre-installed defaults.'**
  String get setBNoLayoutsEmpty;

  /// No description provided for @setBNewSubLayoutButton.
  ///
  /// In en, this message translates to:
  /// **'New sub-layout'**
  String get setBNewSubLayoutButton;

  /// No description provided for @setBNoSubLayoutsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sub-layouts yet. Prefix a layout name with \"_\" to create a helper view for Layout Buttons.'**
  String get setBNoSubLayoutsEmpty;

  /// No description provided for @setBVisualizerPerLayoutHint.
  ///
  /// In en, this message translates to:
  /// **'Visualizer style, band count, color mode, and physics are now customized per layout — open any layout in the Layout Editor and select a Visualizer tile.'**
  String get setBVisualizerPerLayoutHint;

  /// No description provided for @setBAspectRatioCurrentTooltip.
  ///
  /// In en, this message translates to:
  /// **'{ratio} {label} (Current)'**
  String setBAspectRatioCurrentTooltip(String ratio, String label);

  /// No description provided for @setBLayoutNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get setBLayoutNew;

  /// No description provided for @setBImportExport.
  ///
  /// In en, this message translates to:
  /// **'Import / Export'**
  String get setBImportExport;

  /// No description provided for @setBRestoreDefaults.
  ///
  /// In en, this message translates to:
  /// **'Restore defaults'**
  String get setBRestoreDefaults;

  /// No description provided for @setBLayoutTileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 tile} other{{count} tiles}}'**
  String setBLayoutTileCount(int count);

  /// No description provided for @setBRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get setBRename;

  /// No description provided for @setBDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get setBDuplicate;

  /// No description provided for @setBExportShare.
  ///
  /// In en, this message translates to:
  /// **'Export / Share'**
  String get setBExportShare;

  /// No description provided for @setBNewSubLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'New Sub-layout'**
  String get setBNewSubLayoutTitle;

  /// No description provided for @setBNewLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'New Layout'**
  String get setBNewLayoutTitle;

  /// No description provided for @setBLayoutHintLyricsView.
  ///
  /// In en, this message translates to:
  /// **'Lyrics View'**
  String get setBLayoutHintLyricsView;

  /// No description provided for @setBLayoutHintMyStudio.
  ///
  /// In en, this message translates to:
  /// **'My Studio'**
  String get setBLayoutHintMyStudio;

  /// No description provided for @setBSubLayoutToggleTitle.
  ///
  /// In en, this message translates to:
  /// **'Sub-layout (_)'**
  String get setBSubLayoutToggleTitle;

  /// No description provided for @setBStartFrom.
  ///
  /// In en, this message translates to:
  /// **'Start from'**
  String get setBStartFrom;

  /// No description provided for @setBLayoutStartBlank.
  ///
  /// In en, this message translates to:
  /// **'Blank'**
  String get setBLayoutStartBlank;

  /// No description provided for @setBLayoutStartCopyCurrent.
  ///
  /// In en, this message translates to:
  /// **'Copy current'**
  String get setBLayoutStartCopyCurrent;

  /// No description provided for @setBRenameLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Layout'**
  String get setBRenameLayoutTitle;

  /// No description provided for @setBRenameSubLayoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Group under Sub-layouts for Layout Buttons'**
  String get setBRenameSubLayoutSubtitle;

  /// No description provided for @setBPreviewName.
  ///
  /// In en, this message translates to:
  /// **'Preview · {name}'**
  String setBPreviewName(String name);

  /// No description provided for @setBUseLayout.
  ///
  /// In en, this message translates to:
  /// **'Use Layout'**
  String get setBUseLayout;

  /// No description provided for @setBNeverScanned.
  ///
  /// In en, this message translates to:
  /// **'Never scanned'**
  String get setBNeverScanned;

  /// No description provided for @setBScannedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Scanned just now'**
  String get setBScannedJustNow;

  /// No description provided for @setBScannedMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'Scanned {minutes}m ago'**
  String setBScannedMinutesAgo(int minutes);

  /// No description provided for @setBScannedHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'Scanned {hours}h ago'**
  String setBScannedHoursAgo(int hours);

  /// No description provided for @setBScannedDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'Scanned {days}d ago'**
  String setBScannedDaysAgo(int days);

  /// No description provided for @setBScannedOnDate.
  ///
  /// In en, this message translates to:
  /// **'Scanned {date}'**
  String setBScannedOnDate(String date);

  /// No description provided for @setBAddedFolderScanning.
  ///
  /// In en, this message translates to:
  /// **'Added \"{name}\" — scanning…'**
  String setBAddedFolderScanning(String name);

  /// No description provided for @setBCouldNotAddFolder.
  ///
  /// In en, this message translates to:
  /// **'Could not add folder: {error}'**
  String setBCouldNotAddFolder(String error);

  /// No description provided for @setBAddedIosDocumentsScanning.
  ///
  /// In en, this message translates to:
  /// **'Added Kikite Documents folder — scanning…'**
  String get setBAddedIosDocumentsScanning;

  /// No description provided for @setBCouldNotAddIosDocuments.
  ///
  /// In en, this message translates to:
  /// **'Could not add Documents folder: {error}'**
  String setBCouldNotAddIosDocuments(String error);

  /// No description provided for @setBDropFoldersHint.
  ///
  /// In en, this message translates to:
  /// **'Drop one or more folders to add them to Local Music.'**
  String get setBDropFoldersHint;

  /// No description provided for @setBAddedFoldersCountScanning.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 folder — scanning…} other{Added {count} folders — scanning…}}'**
  String setBAddedFoldersCountScanning(int count);

  /// No description provided for @setBM3uPlaylistsFileType.
  ///
  /// In en, this message translates to:
  /// **'M3U Playlists'**
  String get setBM3uPlaylistsFileType;

  /// No description provided for @setBImportedM3uPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Imported \"{name}\" ({tracks})'**
  String setBImportedM3uPlaylist(String name, String tracks);

  /// No description provided for @setBFailedImportM3u.
  ///
  /// In en, this message translates to:
  /// **'Failed to import M3U playlist: {error}'**
  String setBFailedImportM3u(String error);

  /// No description provided for @setBRemoveLocalFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove local folder?'**
  String get setBRemoveLocalFolderTitle;

  /// No description provided for @setBRemoveLocalFolderBody.
  ///
  /// In en, this message translates to:
  /// **'Remove \"{name}\" from Kikite\'s local library index?\n\nYour audio files on disk will not be deleted.'**
  String setBRemoveLocalFolderBody(String name);

  /// No description provided for @setBRemovedFolderFromLocal.
  ///
  /// In en, this message translates to:
  /// **'Removed \"{name}\" from Local Music'**
  String setBRemovedFolderFromLocal(String name);

  /// No description provided for @setBLocalFoldersEnabledSummary.
  ///
  /// In en, this message translates to:
  /// **'{tracks} · {folders} enabled'**
  String setBLocalFoldersEnabledSummary(String tracks, String folders);

  /// No description provided for @setBLocalFoldersEnabledTotalSummary.
  ///
  /// In en, this message translates to:
  /// **'{tracks} · {folders} enabled ({total} total)'**
  String setBLocalFoldersEnabledTotalSummary(
    String tracks,
    String folders,
    int total,
  );

  /// No description provided for @setBSwitchedToLocalMusic.
  ///
  /// In en, this message translates to:
  /// **'Switched to Local Music'**
  String get setBSwitchedToLocalMusic;

  /// No description provided for @setBSwitchToLocalMusic.
  ///
  /// In en, this message translates to:
  /// **'Switch to Local Music'**
  String get setBSwitchToLocalMusic;

  /// No description provided for @setBScanningFolderNamed.
  ///
  /// In en, this message translates to:
  /// **'Scanning \"{folder}\"…'**
  String setBScanningFolderNamed(String folder);

  /// No description provided for @setBDiscoveringAudioFiles.
  ///
  /// In en, this message translates to:
  /// **'Discovering audio files…'**
  String get setBDiscoveringAudioFiles;

  /// No description provided for @setBFullRescan.
  ///
  /// In en, this message translates to:
  /// **'Full Rescan'**
  String get setBFullRescan;

  /// No description provided for @setBDropMusicFoldersActive.
  ///
  /// In en, this message translates to:
  /// **'Drop music folders to add and scan'**
  String get setBDropMusicFoldersActive;

  /// No description provided for @setBDragDropMusicFolders.
  ///
  /// In en, this message translates to:
  /// **'Drag and drop music folders here to add them'**
  String get setBDragDropMusicFolders;

  /// No description provided for @setBIosFilesAppFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'iOS Files App Folder'**
  String get setBIosFilesAppFolderTitle;

  /// No description provided for @setBIosFilesAppFolderBody.
  ///
  /// In en, this message translates to:
  /// **'Copy or move music into \"On My iPhone / iPad → Kikite\" in the Apple Files app, then add Kikite\'s Documents folder below.'**
  String get setBIosFilesAppFolderBody;

  /// No description provided for @setBAddIosDocumentsFolder.
  ///
  /// In en, this message translates to:
  /// **'Add Kikite Documents Folder'**
  String get setBAddIosDocumentsFolder;

  /// No description provided for @setBNoLocalFoldersDescription.
  ///
  /// In en, this message translates to:
  /// **'Add one or more folders containing FLAC, MP3, Opus, M4A, or WAV files to browse and play them offline.'**
  String get setBNoLocalFoldersDescription;

  /// No description provided for @setBFormatBitrateKbps.
  ///
  /// In en, this message translates to:
  /// **'{format} · {bitrate} kbps'**
  String setBFormatBitrateKbps(String format, int bitrate);

  /// No description provided for @setBFormatLossless.
  ///
  /// In en, this message translates to:
  /// **'{format} · Lossless'**
  String setBFormatLossless(String format);

  /// No description provided for @setBStreamingQualityWifi.
  ///
  /// In en, this message translates to:
  /// **'Streaming quality (Wi-Fi)'**
  String get setBStreamingQualityWifi;

  /// No description provided for @setBStreamingQuality.
  ///
  /// In en, this message translates to:
  /// **'Streaming quality'**
  String get setBStreamingQuality;

  /// No description provided for @setBQualityAppliesNextTrack.
  ///
  /// In en, this message translates to:
  /// **'{subtitle}. Changes apply to the next track.'**
  String setBQualityAppliesNextTrack(String subtitle);

  /// No description provided for @setBReplayGainTrack.
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get setBReplayGainTrack;

  /// No description provided for @setBReplayGainPreAmpHint.
  ///
  /// In en, this message translates to:
  /// **'Adjusts loudness target before anti-clipping peak limiting.'**
  String get setBReplayGainPreAmpHint;

  /// No description provided for @setBSecondsShort.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String setBSecondsShort(int seconds);

  /// No description provided for @setBCrossfadeHint.
  ///
  /// In en, this message translates to:
  /// **'Smoothly fades between consecutive tracks when enabled.'**
  String get setBCrossfadeHint;

  /// No description provided for @setBAdaptiveQualitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use independent mobile data quality ({quality}) on next track'**
  String setBAdaptiveQualitySubtitle(String quality);

  /// No description provided for @setBMobileQualityAutoApplied.
  ///
  /// In en, this message translates to:
  /// **'{subtitle}. Applied automatically when your device switches to mobile data.'**
  String setBMobileQualityAutoApplied(String subtitle);

  /// No description provided for @setBNetworkOffline.
  ///
  /// In en, this message translates to:
  /// **'Detected network: Offline (no internet connection)'**
  String get setBNetworkOffline;

  /// No description provided for @setBNetworkMobileData.
  ///
  /// In en, this message translates to:
  /// **'Detected network: Mobile data (active override: {quality})'**
  String setBNetworkMobileData(String quality);

  /// No description provided for @setBNetworkWifiEthernet.
  ///
  /// In en, this message translates to:
  /// **'Detected network: Wi-Fi / Ethernet (using {quality})'**
  String setBNetworkWifiEthernet(String quality);

  /// No description provided for @setBSleepTimerPauseEndOfTrack.
  ///
  /// In en, this message translates to:
  /// **'Pause at end of track'**
  String get setBSleepTimerPauseEndOfTrack;

  /// No description provided for @setBSleepTimerMinutesRemaining.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m remaining'**
  String setBSleepTimerMinutesRemaining(int minutes);

  /// No description provided for @setBBatteryUnrestricted.
  ///
  /// In en, this message translates to:
  /// **'Unrestricted — protected from background kills'**
  String get setBBatteryUnrestricted;

  /// No description provided for @setBBatteryOptimized.
  ///
  /// In en, this message translates to:
  /// **'Optimized — tap to prevent Android from killing playback in the background'**
  String get setBBatteryOptimized;

  /// No description provided for @setBDeviceNameHelper.
  ///
  /// In en, this message translates to:
  /// **'Shown to other devices in listening sessions'**
  String get setBDeviceNameHelper;

  /// No description provided for @setBUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get setBUnlimited;

  /// No description provided for @setBFormatBitrateServer.
  ///
  /// In en, this message translates to:
  /// **'{format} · {bitrate} kbps (Server)'**
  String setBFormatBitrateServer(String format, int bitrate);

  /// No description provided for @setBFormatLosslessServer.
  ///
  /// In en, this message translates to:
  /// **'{format} · Lossless (Server)'**
  String setBFormatLosslessServer(String format);

  /// No description provided for @setBDownloadFormatAppliesNew.
  ///
  /// In en, this message translates to:
  /// **'{subtitle}. Applies to new downloads.'**
  String setBDownloadFormatAppliesNew(String subtitle);

  /// No description provided for @setBStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'{size} used'**
  String setBStorageUsed(String size);

  /// No description provided for @setBOfflineModeActiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Active — network refreshes paused; scrobbles queue offline'**
  String get setBOfflineModeActiveSubtitle;

  /// No description provided for @setBOfflineModeInactiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use local downloads & cache without background server requests'**
  String get setBOfflineModeInactiveSubtitle;

  /// No description provided for @setBWifiOnlyWaitingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi connection before resuming downloads'**
  String get setBWifiOnlyWaitingSubtitle;

  /// No description provided for @setBWifiOnlyDefaultSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Defer offline downloads when on metered mobile data'**
  String get setBWifiOnlyDefaultSubtitle;

  /// No description provided for @setBStorageUsedTracks.
  ///
  /// In en, this message translates to:
  /// **'{size} used · {count} tracks'**
  String setBStorageUsedTracks(String size, int count);

  /// No description provided for @setBCouldNotChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Could not choose folder: {error}'**
  String setBCouldNotChooseFolder(String error);

  /// No description provided for @setBDefaultAppFolder.
  ///
  /// In en, this message translates to:
  /// **'Default app folder'**
  String get setBDefaultAppFolder;

  /// No description provided for @setBOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening…'**
  String get setBOpening;

  /// No description provided for @setBChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder…'**
  String get setBChooseFolder;

  /// No description provided for @setBDownloadsFolderCustomHint.
  ///
  /// In en, this message translates to:
  /// **'New downloads are saved here; existing downloads keep their current location.'**
  String get setBDownloadsFolderCustomHint;

  /// No description provided for @setBDownloadsFolderDefaultHint.
  ///
  /// In en, this message translates to:
  /// **'Choose a custom folder to store newly downloaded offline tracks.'**
  String get setBDownloadsFolderDefaultHint;

  /// No description provided for @setBCoverArtCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Cover art cache cleared.'**
  String get setBCoverArtCacheCleared;

  /// No description provided for @setBAudioStreamCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Audio stream cache cleared.'**
  String get setBAudioStreamCacheCleared;

  /// No description provided for @setBMetadataLyricsCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Metadata & lyrics cache cleared.'**
  String get setBMetadataLyricsCacheCleared;

  /// No description provided for @setBCalculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating…'**
  String get setBCalculating;

  /// No description provided for @setBAudioCacheStats.
  ///
  /// In en, this message translates to:
  /// **'{size} used · {tracks}'**
  String setBAudioCacheStats(String size, String tracks);

  /// No description provided for @setBMetadataCacheStats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry · {size}} other{{count} entries · {size}}}'**
  String setBMetadataCacheStats(int count, String size);

  /// No description provided for @setBClearing.
  ///
  /// In en, this message translates to:
  /// **'Clearing…'**
  String get setBClearing;

  /// No description provided for @setBLyricsConformanceNoTrackSummary.
  ///
  /// In en, this message translates to:
  /// **'No active track. Start playback to check lyrics conformance.'**
  String get setBLyricsConformanceNoTrackSummary;

  /// No description provided for @setBLyricsConformanceNoTrackSnack.
  ///
  /// In en, this message translates to:
  /// **'Start playing a track to check lyrics conformance.'**
  String get setBLyricsConformanceNoTrackSnack;

  /// No description provided for @setBLyricsConformanceNotFound.
  ///
  /// In en, this message translates to:
  /// **'No structured lyrics found for \"{title}\".'**
  String setBLyricsConformanceNotFound(String title);

  /// No description provided for @setBLyricsConformancePassSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{PASS · \"{title}\" (1 entry)} other{PASS · \"{title}\" ({count} entries)}}'**
  String setBLyricsConformancePassSummary(int count, String title);

  /// No description provided for @setBLyricsConformanceIssuesSummary.
  ///
  /// In en, this message translates to:
  /// **'ISSUES ({issues}/{total}) · \"{title}\"'**
  String setBLyricsConformanceIssuesSummary(
    int issues,
    int total,
    String title,
  );

  /// No description provided for @setBLyricsConformanceDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Lyrics Conformance'**
  String get setBLyricsConformanceDialogTitle;

  /// No description provided for @setBLyricsConformancePreferred.
  ///
  /// In en, this message translates to:
  /// **'preferred'**
  String get setBLyricsConformancePreferred;

  /// No description provided for @setBLyricsConformanceRowPass.
  ///
  /// In en, this message translates to:
  /// **'PASS · {meta}'**
  String setBLyricsConformanceRowPass(String meta);

  /// No description provided for @setBLyricsConformanceRowFail.
  ///
  /// In en, this message translates to:
  /// **'FAIL · {meta}'**
  String setBLyricsConformanceRowFail(String meta);

  /// No description provided for @setBLyricsConformanceNoChecks.
  ///
  /// In en, this message translates to:
  /// **'No agent or word-cue checks applicable.'**
  String get setBLyricsConformanceNoChecks;

  /// No description provided for @setBLyricsConformanceCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Check failed: {error}'**
  String setBLyricsConformanceCheckFailed(String error);

  /// No description provided for @setBLyricsConformanceCheckFailedSnack.
  ///
  /// In en, this message translates to:
  /// **'Lyrics conformance check failed: {error}'**
  String setBLyricsConformanceCheckFailedSnack(String error);

  /// No description provided for @setBExtNotSupported.
  ///
  /// In en, this message translates to:
  /// **'{desc} · Not supported by {serverName}'**
  String setBExtNotSupported(String desc, String serverName);

  /// No description provided for @setBExtRequiresVersion.
  ///
  /// In en, this message translates to:
  /// **'{desc} · Requires v{minVersion}+ ({serverName} has v{versions})'**
  String setBExtRequiresVersion(
    String desc,
    int minVersion,
    String serverName,
    String versions,
  );

  /// No description provided for @setBExtSupported.
  ///
  /// In en, this message translates to:
  /// **'{desc} · Supported by {serverName}'**
  String setBExtSupported(String desc, String serverName);

  /// No description provided for @setBExtSupportedVersion.
  ///
  /// In en, this message translates to:
  /// **'{desc} · Supported by {serverName} (v{versions})'**
  String setBExtSupportedVersion(
    String desc,
    String serverName,
    String versions,
  );

  /// No description provided for @setBExtFormPostDesc.
  ///
  /// In en, this message translates to:
  /// **'Send API calls as form POST when supported'**
  String get setBExtFormPostDesc;

  /// No description provided for @setBExtSongLyricsDesc.
  ///
  /// In en, this message translates to:
  /// **'Fetch synced lyrics by song ID'**
  String get setBExtSongLyricsDesc;

  /// No description provided for @setBExtSongLyricsV2Desc.
  ///
  /// In en, this message translates to:
  /// **'Use enhanced word-level timing & agent roles'**
  String get setBExtSongLyricsV2Desc;

  /// No description provided for @setBExtSonicSimilarityDesc.
  ///
  /// In en, this message translates to:
  /// **'Use audio-based similarity for mixes when supported'**
  String get setBExtSonicSimilarityDesc;

  /// No description provided for @setBExtIndexBasedQueueDesc.
  ///
  /// In en, this message translates to:
  /// **'Sync duplicate-safe active index with play queue'**
  String get setBExtIndexBasedQueueDesc;

  /// No description provided for @setBExtPlaybackReportDesc.
  ///
  /// In en, this message translates to:
  /// **'Report real-time playback state to server'**
  String get setBExtPlaybackReportDesc;

  /// No description provided for @setBExtTranscodeOffsetDesc.
  ///
  /// In en, this message translates to:
  /// **'Allow mid-song handoff & server-side transcode seeks'**
  String get setBExtTranscodeOffsetDesc;

  /// No description provided for @setBCheckLyricsConformanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Validate current track structured lyrics & cue offsets'**
  String get setBCheckLyricsConformanceSubtitle;

  /// No description provided for @setBCopiedUrlToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied {url} to clipboard'**
  String setBCopiedUrlToClipboard(String url);

  /// No description provided for @setBDownloadingUpdatePercent.
  ///
  /// In en, this message translates to:
  /// **'Downloading update ({percent}%)…'**
  String setBDownloadingUpdatePercent(int percent);

  /// No description provided for @setBDownloadingUpdate.
  ///
  /// In en, this message translates to:
  /// **'Downloading update…'**
  String get setBDownloadingUpdate;

  /// No description provided for @setBCheckingForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get setBCheckingForUpdates;

  /// No description provided for @setBUpdateCurrentVersion.
  ///
  /// In en, this message translates to:
  /// **'Current v{version}'**
  String setBUpdateCurrentVersion(String version);

  /// No description provided for @setBUpdateAvailableVersion.
  ///
  /// In en, this message translates to:
  /// **'Update available: v{version}'**
  String setBUpdateAvailableVersion(String version);

  /// No description provided for @setBShizukuTimeout.
  ///
  /// In en, this message translates to:
  /// **'Permission prompt didn\'t appear — open Shizuku → Authorized applications to allow Kikite.'**
  String get setBShizukuTimeout;

  /// No description provided for @setBShizukuPreviouslyDenied.
  ///
  /// In en, this message translates to:
  /// **'Shizuku permission was previously denied — open Shizuku → Authorized applications to allow Kikite.'**
  String get setBShizukuPreviouslyDenied;

  /// No description provided for @setBShizukuDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission denied — open Shizuku → Authorized applications to allow Kikite.'**
  String get setBShizukuDenied;

  /// No description provided for @setBShizukuNotRunning.
  ///
  /// In en, this message translates to:
  /// **'Shizuku is not running.'**
  String get setBShizukuNotRunning;

  /// No description provided for @setBShizukuRequestErrorDetail.
  ///
  /// In en, this message translates to:
  /// **'Could not request permission ({error}) — open Shizuku → Authorized applications to allow Kikite.'**
  String setBShizukuRequestErrorDetail(String error);

  /// No description provided for @setBShizukuRequestError.
  ///
  /// In en, this message translates to:
  /// **'Could not request permission — open Shizuku → Authorized applications to allow Kikite.'**
  String get setBShizukuRequestError;

  /// No description provided for @setBShizukuCouldNotOpen.
  ///
  /// In en, this message translates to:
  /// **'Could not open Shizuku app. Open it manually from your app drawer.'**
  String get setBShizukuCouldNotOpen;

  /// No description provided for @setBShizukuChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking Shizuku status…'**
  String get setBShizukuChecking;

  /// No description provided for @setBShizukuAuthorized.
  ///
  /// In en, this message translates to:
  /// **'Shizuku authorized — silent in-app updates ready'**
  String get setBShizukuAuthorized;

  /// No description provided for @setBShizukuDetected.
  ///
  /// In en, this message translates to:
  /// **'Shizuku detected — authorize for silent in-app updates'**
  String get setBShizukuDetected;

  /// No description provided for @setBShizukuStandardInstaller.
  ///
  /// In en, this message translates to:
  /// **'Using standard Android installer (Shizuku not running)'**
  String get setBShizukuStandardInstaller;

  /// No description provided for @setBOpenShizuku.
  ///
  /// In en, this message translates to:
  /// **'Open Shizuku'**
  String get setBOpenShizuku;

  /// No description provided for @setBRequesting.
  ///
  /// In en, this message translates to:
  /// **'Requesting…'**
  String get setBRequesting;

  /// No description provided for @setBAuthorizeShizuku.
  ///
  /// In en, this message translates to:
  /// **'Authorize Shizuku'**
  String get setBAuthorizeShizuku;

  /// No description provided for @setBThemeActiveSource.
  ///
  /// In en, this message translates to:
  /// **'{subtitle} · Active: {source}'**
  String setBThemeActiveSource(String subtitle, String source);

  /// No description provided for @setBAmbienceCoverBlur.
  ///
  /// In en, this message translates to:
  /// **'Cover Blur'**
  String get setBAmbienceCoverBlur;

  /// No description provided for @wsBucketPortrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get wsBucketPortrait;

  /// No description provided for @wsBucketLandscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get wsBucketLandscape;

  /// No description provided for @wsCategoryMedia.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get wsCategoryMedia;

  /// No description provided for @wsCategoryInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get wsCategoryInfo;

  /// No description provided for @wsCategoryControls.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get wsCategoryControls;

  /// No description provided for @wsCategoryActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get wsCategoryActions;

  /// No description provided for @wsCategoryPanels.
  ///
  /// In en, this message translates to:
  /// **'Panels'**
  String get wsCategoryPanels;

  /// No description provided for @wsModuleArtwork.
  ///
  /// In en, this message translates to:
  /// **'Album Artwork'**
  String get wsModuleArtwork;

  /// No description provided for @wsModuleTransport.
  ///
  /// In en, this message translates to:
  /// **'Now Playing & Transport'**
  String get wsModuleTransport;

  /// No description provided for @wsModuleSyncedLyrics.
  ///
  /// In en, this message translates to:
  /// **'Synced Lyrics'**
  String get wsModuleSyncedLyrics;

  /// No description provided for @wsModuleVisualizer.
  ///
  /// In en, this message translates to:
  /// **'Audio Visualizer'**
  String get wsModuleVisualizer;

  /// No description provided for @wsModuleEqualizer.
  ///
  /// In en, this message translates to:
  /// **'10-Band Equalizer'**
  String get wsModuleEqualizer;

  /// No description provided for @wsModuleAudioSpecs.
  ///
  /// In en, this message translates to:
  /// **'Audio Specs & Codec'**
  String get wsModuleAudioSpecs;

  /// No description provided for @wsModuleSessions.
  ///
  /// In en, this message translates to:
  /// **'Listening Sessions & Outputs'**
  String get wsModuleSessions;

  /// No description provided for @wsModuleLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library & Search Browser'**
  String get wsModuleLibrary;

  /// No description provided for @wsModuleLayoutButton.
  ///
  /// In en, this message translates to:
  /// **'Layout Button'**
  String get wsModuleLayoutButton;

  /// No description provided for @wsModuleTrackInfo.
  ///
  /// In en, this message translates to:
  /// **'Track Info'**
  String get wsModuleTrackInfo;

  /// No description provided for @wsModuleSeekbar.
  ///
  /// In en, this message translates to:
  /// **'Seekbar'**
  String get wsModuleSeekbar;

  /// No description provided for @wsModulePlaybackButtons.
  ///
  /// In en, this message translates to:
  /// **'Playback Buttons'**
  String get wsModulePlaybackButtons;

  /// No description provided for @wsModuleVolumeSlider.
  ///
  /// In en, this message translates to:
  /// **'Volume Slider'**
  String get wsModuleVolumeSlider;

  /// No description provided for @wsModuleActionBar.
  ///
  /// In en, this message translates to:
  /// **'Action Bar'**
  String get wsModuleActionBar;

  /// No description provided for @wsModuleActionButton.
  ///
  /// In en, this message translates to:
  /// **'Single Button'**
  String get wsModuleActionButton;

  /// No description provided for @wsModuleUpNextStrip.
  ///
  /// In en, this message translates to:
  /// **'Up Next Strip'**
  String get wsModuleUpNextStrip;

  /// No description provided for @wsModuleSignalPath.
  ///
  /// In en, this message translates to:
  /// **'Audio Signal Path'**
  String get wsModuleSignalPath;

  /// No description provided for @wsModuleStarRating.
  ///
  /// In en, this message translates to:
  /// **'Star Rating'**
  String get wsModuleStarRating;

  /// No description provided for @wsModuleQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick Action Chips'**
  String get wsModuleQuickActions;

  /// No description provided for @wsModuleAlbumTracklist.
  ///
  /// In en, this message translates to:
  /// **'Album Tracklist'**
  String get wsModuleAlbumTracklist;

  /// No description provided for @wsModuleAmbientClock.
  ///
  /// In en, this message translates to:
  /// **'Ambient Clock'**
  String get wsModuleAmbientClock;

  /// No description provided for @wsModuleSpacer.
  ///
  /// In en, this message translates to:
  /// **'Spacer / Backdrop'**
  String get wsModuleSpacer;

  /// No description provided for @wsActionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss Player'**
  String get wsActionDismiss;

  /// No description provided for @wsActionRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get wsActionRepeat;

  /// No description provided for @wsActionSkipBack15.
  ///
  /// In en, this message translates to:
  /// **'Skip Back 15s'**
  String get wsActionSkipBack15;

  /// No description provided for @wsActionSkipForward15.
  ///
  /// In en, this message translates to:
  /// **'Skip Forward 15s'**
  String get wsActionSkipForward15;

  /// No description provided for @wsActionFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get wsActionFavorite;

  /// No description provided for @wsActionMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More Options'**
  String get wsActionMoreOptions;

  /// No description provided for @wsActionDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices & Sessions'**
  String get wsActionDevices;

  /// No description provided for @wsActionSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get wsActionSpeed;

  /// No description provided for @wsActionSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get wsActionSleepTimer;

  /// No description provided for @wsActionQuality.
  ///
  /// In en, this message translates to:
  /// **'Streaming Quality'**
  String get wsActionQuality;

  /// No description provided for @wsActionAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get wsActionAddToPlaylist;

  /// No description provided for @wsActionSwitchLayout.
  ///
  /// In en, this message translates to:
  /// **'Switch Layout'**
  String get wsActionSwitchLayout;

  /// No description provided for @wsActionBackLayout.
  ///
  /// In en, this message translates to:
  /// **'Back Layout'**
  String get wsActionBackLayout;

  /// No description provided for @wsActionEditLayout.
  ///
  /// In en, this message translates to:
  /// **'Edit Layout'**
  String get wsActionEditLayout;

  /// No description provided for @wsPresetStudio.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get wsPresetStudio;

  /// No description provided for @wsPresetStreamline.
  ///
  /// In en, this message translates to:
  /// **'Streamline'**
  String get wsPresetStreamline;

  /// No description provided for @wsPresetPocket.
  ///
  /// In en, this message translates to:
  /// **'Pocket'**
  String get wsPresetPocket;

  /// No description provided for @wsPresetDeck.
  ///
  /// In en, this message translates to:
  /// **'Deck'**
  String get wsPresetDeck;

  /// No description provided for @wsPresetLyricsFocus.
  ///
  /// In en, this message translates to:
  /// **'Lyrics Focus'**
  String get wsPresetLyricsFocus;

  /// No description provided for @wsPresetAudioEngineer.
  ///
  /// In en, this message translates to:
  /// **'Audio Engineer'**
  String get wsPresetAudioEngineer;

  /// No description provided for @wsPresetMinimal.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get wsPresetMinimal;

  /// No description provided for @wsPresetCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get wsPresetCustom;

  /// No description provided for @wsPresetImmersive.
  ///
  /// In en, this message translates to:
  /// **'Immersive'**
  String get wsPresetImmersive;

  /// No description provided for @wsPresetDockedSpecs.
  ///
  /// In en, this message translates to:
  /// **'Docked + Specs'**
  String get wsPresetDockedSpecs;

  /// No description provided for @wsSavedLayout.
  ///
  /// In en, this message translates to:
  /// **'Saved Layout'**
  String get wsSavedLayout;

  /// No description provided for @wsLayoutDescSavedNamed.
  ///
  /// In en, this message translates to:
  /// **'Saved custom player layout \"{name}\".'**
  String wsLayoutDescSavedNamed(String name);

  /// No description provided for @wsLayoutDescSavedGeneric.
  ///
  /// In en, this message translates to:
  /// **'Saved custom modular player layout.'**
  String get wsLayoutDescSavedGeneric;

  /// No description provided for @wsLayoutDescImmersive.
  ///
  /// In en, this message translates to:
  /// **'Large centered artwork with spacious immersive playback controls.'**
  String get wsLayoutDescImmersive;

  /// No description provided for @wsLayoutDescDockedSpecs.
  ///
  /// In en, this message translates to:
  /// **'Compact artwork paired with inline audio specs and docked controls.'**
  String get wsLayoutDescDockedSpecs;

  /// No description provided for @wsLayoutDescStreamline.
  ///
  /// In en, this message translates to:
  /// **'Familiar streaming-style layout with big cover art, quick Lyrics button, and docked controls.'**
  String get wsLayoutDescStreamline;

  /// No description provided for @wsLayoutDescPocket.
  ///
  /// In en, this message translates to:
  /// **'Clean mobile-first layout with bold cover art, crisp typography, and quick layout buttons.'**
  String get wsLayoutDescPocket;

  /// No description provided for @wsLayoutDescDeck.
  ///
  /// In en, this message translates to:
  /// **'Audiophile desktop deck with library sidebar, overlaid artwork, spectrum visualizer, and queue.'**
  String get wsLayoutDescDeck;

  /// No description provided for @wsLayoutDescStudio.
  ///
  /// In en, this message translates to:
  /// **'Multi-pane studio grid with cover, queue, lyrics, specs, and visualizer.'**
  String get wsLayoutDescStudio;

  /// No description provided for @wsLayoutDescLyricsFocus.
  ///
  /// In en, this message translates to:
  /// **'Lyrics-first modular layout with compact controls and artwork.'**
  String get wsLayoutDescLyricsFocus;

  /// No description provided for @wsLayoutDescAudioEngineer.
  ///
  /// In en, this message translates to:
  /// **'Visualizer, equalizer, and audio specs front and center.'**
  String get wsLayoutDescAudioEngineer;

  /// No description provided for @wsLayoutDescMinimal.
  ///
  /// In en, this message translates to:
  /// **'Clean modular artwork and transport controls without extra panels.'**
  String get wsLayoutDescMinimal;

  /// No description provided for @wsLayoutDescCustom.
  ///
  /// In en, this message translates to:
  /// **'Your custom modular player layout from the layout editor.'**
  String get wsLayoutDescCustom;

  /// No description provided for @wsStyleAmbientBlur.
  ///
  /// In en, this message translates to:
  /// **'Ambient Blur'**
  String get wsStyleAmbientBlur;

  /// No description provided for @wsStyleCoverBlur.
  ///
  /// In en, this message translates to:
  /// **'Cover Blur'**
  String get wsStyleCoverBlur;

  /// No description provided for @wsStyleAmbientGradient.
  ///
  /// In en, this message translates to:
  /// **'Ambient Gradient'**
  String get wsStyleAmbientGradient;

  /// No description provided for @wsStyleCoverDominant.
  ///
  /// In en, this message translates to:
  /// **'Cover Dominant'**
  String get wsStyleCoverDominant;

  /// No description provided for @wsStyleCoverSecondary.
  ///
  /// In en, this message translates to:
  /// **'Cover Secondary'**
  String get wsStyleCoverSecondary;

  /// No description provided for @wsStyleStaticColor.
  ///
  /// In en, this message translates to:
  /// **'Static Color'**
  String get wsStyleStaticColor;

  /// No description provided for @wsStyleCoverTinted.
  ///
  /// In en, this message translates to:
  /// **'Cover Tinted'**
  String get wsStyleCoverTinted;

  /// No description provided for @wsStyleTransparent.
  ///
  /// In en, this message translates to:
  /// **'Transparent'**
  String get wsStyleTransparent;

  /// No description provided for @wsStyleAutoContrast.
  ///
  /// In en, this message translates to:
  /// **'Auto Contrast'**
  String get wsStyleAutoContrast;

  /// No description provided for @wsStyleStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get wsStyleStandard;

  /// No description provided for @wsStyleHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get wsStyleHidden;

  /// No description provided for @wsStyleAlways.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get wsStyleAlways;

  /// No description provided for @wsStyleCustomColor.
  ///
  /// In en, this message translates to:
  /// **'Custom Color'**
  String get wsStyleCustomColor;

  /// No description provided for @wsStyleCoverAccent.
  ///
  /// In en, this message translates to:
  /// **'Cover Accent'**
  String get wsStyleCoverAccent;

  /// No description provided for @wsHeaderNowPlaying.
  ///
  /// In en, this message translates to:
  /// **'NOW PLAYING'**
  String get wsHeaderNowPlaying;

  /// No description provided for @wsHeaderPlayingFromAlbum.
  ///
  /// In en, this message translates to:
  /// **'PLAYING FROM ALBUM'**
  String get wsHeaderPlayingFromAlbum;

  /// No description provided for @wsRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove favorite'**
  String get wsRemoveFavorite;

  /// No description provided for @wsFavoriteTrack.
  ///
  /// In en, this message translates to:
  /// **'Favorite track'**
  String get wsFavoriteTrack;

  /// No description provided for @wsMoreTrackOptions.
  ///
  /// In en, this message translates to:
  /// **'More track options'**
  String get wsMoreTrackOptions;

  /// No description provided for @wsCouldNotUpdateFavorite.
  ///
  /// In en, this message translates to:
  /// **'Could not update favorite: {error}'**
  String wsCouldNotUpdateFavorite(String error);

  /// No description provided for @wsActionShortPrev.
  ///
  /// In en, this message translates to:
  /// **'Prev'**
  String get wsActionShortPrev;

  /// No description provided for @wsActionShortRepeat1.
  ///
  /// In en, this message translates to:
  /// **'Repeat 1'**
  String get wsActionShortRepeat1;

  /// No description provided for @wsActionShortSkipBack15.
  ///
  /// In en, this message translates to:
  /// **'-15s'**
  String get wsActionShortSkipBack15;

  /// No description provided for @wsActionShortSkipForward15.
  ///
  /// In en, this message translates to:
  /// **'+15s'**
  String get wsActionShortSkipForward15;

  /// No description provided for @wsActionShortLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get wsActionShortLike;

  /// No description provided for @wsActionShortMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get wsActionShortMore;

  /// No description provided for @wsActionShortUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up Next'**
  String get wsActionShortUpNext;

  /// No description provided for @wsActionShortDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get wsActionShortDevices;

  /// No description provided for @wsActionShortSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get wsActionShortSleep;

  /// No description provided for @wsActionShortQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get wsActionShortQuality;

  /// No description provided for @wsActionShortEq.
  ///
  /// In en, this message translates to:
  /// **'EQ'**
  String get wsActionShortEq;

  /// No description provided for @wsActionShortPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get wsActionShortPlaylist;

  /// No description provided for @wsActionShortLayout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get wsActionShortLayout;

  /// No description provided for @wsSpeedLockedBySession.
  ///
  /// In en, this message translates to:
  /// **'Playback speed is locked to 1.0× during shared sessions.'**
  String get wsSpeedLockedBySession;

  /// No description provided for @wsBackSteps.
  ///
  /// In en, this message translates to:
  /// **'Back {steps}'**
  String wsBackSteps(int steps);

  /// No description provided for @wsQueueWithCount.
  ///
  /// In en, this message translates to:
  /// **'Queue ({count})'**
  String wsQueueWithCount(int count);

  /// No description provided for @wsQuickChipLiked.
  ///
  /// In en, this message translates to:
  /// **'Liked'**
  String get wsQuickChipLiked;

  /// No description provided for @wsSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get wsSpeed;

  /// No description provided for @wsEndOfQueue.
  ///
  /// In en, this message translates to:
  /// **'End of queue'**
  String get wsEndOfQueue;

  /// No description provided for @wsUpNextUpper.
  ///
  /// In en, this message translates to:
  /// **'UP NEXT'**
  String get wsUpNextUpper;

  /// No description provided for @wsSkipToNextTrack.
  ///
  /// In en, this message translates to:
  /// **'Skip to next track'**
  String get wsSkipToNextTrack;

  /// No description provided for @wsSignalSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get wsSignalSource;

  /// No description provided for @wsSignalEq10Band.
  ///
  /// In en, this message translates to:
  /// **'10-Band EQ'**
  String get wsSignalEq10Band;

  /// No description provided for @wsSignalOutput.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get wsSignalOutput;

  /// No description provided for @wsSignalPathLossless.
  ///
  /// In en, this message translates to:
  /// **'SIGNAL PATH · LOSSLESS'**
  String get wsSignalPathLossless;

  /// No description provided for @wsSignalPath.
  ///
  /// In en, this message translates to:
  /// **'SIGNAL PATH'**
  String get wsSignalPath;

  /// No description provided for @wsCouldNotUpdateRating.
  ///
  /// In en, this message translates to:
  /// **'Could not update rating: {error}'**
  String wsCouldNotUpdateRating(String error);

  /// No description provided for @wsClearRating.
  ///
  /// In en, this message translates to:
  /// **'Clear rating'**
  String get wsClearRating;

  /// No description provided for @wsRateOfFive.
  ///
  /// In en, this message translates to:
  /// **'Rate {stars} of 5'**
  String wsRateOfFive(int stars);

  /// No description provided for @wsNoAlbumPlaying.
  ///
  /// In en, this message translates to:
  /// **'No album playing'**
  String get wsNoAlbumPlaying;

  /// No description provided for @wsAlbumTracksUpper.
  ///
  /// In en, this message translates to:
  /// **'ALBUM TRACKS'**
  String get wsAlbumTracksUpper;

  /// No description provided for @wsWeekdayMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get wsWeekdayMon;

  /// No description provided for @wsWeekdayTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get wsWeekdayTue;

  /// No description provided for @wsWeekdayWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get wsWeekdayWed;

  /// No description provided for @wsWeekdayThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get wsWeekdayThu;

  /// No description provided for @wsWeekdayFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get wsWeekdayFri;

  /// No description provided for @wsWeekdaySat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get wsWeekdaySat;

  /// No description provided for @wsWeekdaySun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get wsWeekdaySun;

  /// No description provided for @wsMonthJan.
  ///
  /// In en, this message translates to:
  /// **'Jan'**
  String get wsMonthJan;

  /// No description provided for @wsMonthFeb.
  ///
  /// In en, this message translates to:
  /// **'Feb'**
  String get wsMonthFeb;

  /// No description provided for @wsMonthMar.
  ///
  /// In en, this message translates to:
  /// **'Mar'**
  String get wsMonthMar;

  /// No description provided for @wsMonthApr.
  ///
  /// In en, this message translates to:
  /// **'Apr'**
  String get wsMonthApr;

  /// No description provided for @wsMonthMay.
  ///
  /// In en, this message translates to:
  /// **'May'**
  String get wsMonthMay;

  /// No description provided for @wsMonthJun.
  ///
  /// In en, this message translates to:
  /// **'Jun'**
  String get wsMonthJun;

  /// No description provided for @wsMonthJul.
  ///
  /// In en, this message translates to:
  /// **'Jul'**
  String get wsMonthJul;

  /// No description provided for @wsMonthAug.
  ///
  /// In en, this message translates to:
  /// **'Aug'**
  String get wsMonthAug;

  /// No description provided for @wsMonthSep.
  ///
  /// In en, this message translates to:
  /// **'Sep'**
  String get wsMonthSep;

  /// No description provided for @wsMonthOct.
  ///
  /// In en, this message translates to:
  /// **'Oct'**
  String get wsMonthOct;

  /// No description provided for @wsMonthNov.
  ///
  /// In en, this message translates to:
  /// **'Nov'**
  String get wsMonthNov;

  /// No description provided for @wsMonthDec.
  ///
  /// In en, this message translates to:
  /// **'Dec'**
  String get wsMonthDec;

  /// No description provided for @wsClockAm.
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get wsClockAm;

  /// No description provided for @wsClockPm.
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get wsClockPm;

  /// No description provided for @wsClockDateFormat.
  ///
  /// In en, this message translates to:
  /// **'{weekday}, {month} {day}'**
  String wsClockDateFormat(String weekday, String month, int day);

  /// No description provided for @wsTileTab.
  ///
  /// In en, this message translates to:
  /// **'Tile'**
  String get wsTileTab;

  /// No description provided for @wsCanvasTab.
  ///
  /// In en, this message translates to:
  /// **'Canvas'**
  String get wsCanvasTab;

  /// No description provided for @wsHidePanel.
  ///
  /// In en, this message translates to:
  /// **'Hide panel'**
  String get wsHidePanel;

  /// No description provided for @wsNoTileSelected.
  ///
  /// In en, this message translates to:
  /// **'No tile selected'**
  String get wsNoTileSelected;

  /// No description provided for @wsNoTileSelectedHint.
  ///
  /// In en, this message translates to:
  /// **'Tap any tile on the canvas to adjust its size, background, and module options.'**
  String get wsNoTileSelectedHint;

  /// No description provided for @wsAddModule.
  ///
  /// In en, this message translates to:
  /// **'Add module'**
  String get wsAddModule;

  /// No description provided for @wsAddModuleTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Module'**
  String get wsAddModuleTitle;

  /// No description provided for @wsPasteTileNamed.
  ///
  /// In en, this message translates to:
  /// **'Paste {label}'**
  String wsPasteTileNamed(String label);

  /// No description provided for @wsPaletteMediaVisuals.
  ///
  /// In en, this message translates to:
  /// **'Media & Visuals'**
  String get wsPaletteMediaVisuals;

  /// No description provided for @wsPaletteTrackInfoSpecs.
  ///
  /// In en, this message translates to:
  /// **'Track Info & Specs'**
  String get wsPaletteTrackInfoSpecs;

  /// No description provided for @wsPalettePlaybackControls.
  ///
  /// In en, this message translates to:
  /// **'Playback Controls'**
  String get wsPalettePlaybackControls;

  /// No description provided for @wsPaletteActionsButtons.
  ///
  /// In en, this message translates to:
  /// **'Actions & Buttons'**
  String get wsPaletteActionsButtons;

  /// No description provided for @wsModuleSizeSpec.
  ///
  /// In en, this message translates to:
  /// **'Default {defaultCols}×{defaultRows} · Min {minCols}×{minRows}'**
  String wsModuleSizeSpec(
    int defaultCols,
    int defaultRows,
    int minCols,
    int minRows,
  );

  /// No description provided for @wsTileCoordsSummary.
  ///
  /// In en, this message translates to:
  /// **'{colSpan}×{rowSpan} at ({col}, {row})'**
  String wsTileCoordsSummary(int colSpan, int rowSpan, int col, int row);

  /// No description provided for @wsPositionAndSize.
  ///
  /// In en, this message translates to:
  /// **'Position & Size'**
  String get wsPositionAndSize;

  /// No description provided for @wsDimWidthShort.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get wsDimWidthShort;

  /// No description provided for @wsDimHeightShort.
  ///
  /// In en, this message translates to:
  /// **'H'**
  String get wsDimHeightShort;

  /// No description provided for @wsDimColShort.
  ///
  /// In en, this message translates to:
  /// **'Col'**
  String get wsDimColShort;

  /// No description provided for @wsDimRowShort.
  ///
  /// In en, this message translates to:
  /// **'Row'**
  String get wsDimRowShort;

  /// No description provided for @wsLayerAndFraming.
  ///
  /// In en, this message translates to:
  /// **'Layer & Framing'**
  String get wsLayerAndFraming;

  /// No description provided for @wsLayerLabel.
  ///
  /// In en, this message translates to:
  /// **'Layer'**
  String get wsLayerLabel;

  /// No description provided for @wsZIndexValue.
  ///
  /// In en, this message translates to:
  /// **'z: {zIndex}'**
  String wsZIndexValue(int zIndex);

  /// No description provided for @wsSendToBack.
  ///
  /// In en, this message translates to:
  /// **'Send to Back'**
  String get wsSendToBack;

  /// No description provided for @wsBackward.
  ///
  /// In en, this message translates to:
  /// **'Backward'**
  String get wsBackward;

  /// No description provided for @wsBringToFront.
  ///
  /// In en, this message translates to:
  /// **'Bring to Front'**
  String get wsBringToFront;

  /// No description provided for @wsFullBleed.
  ///
  /// In en, this message translates to:
  /// **'Full bleed (edge-to-edge)'**
  String get wsFullBleed;

  /// No description provided for @wsFullBleedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ignore canvas padding & tile gap on outer edges'**
  String get wsFullBleedSubtitle;

  /// No description provided for @wsTileOpacity.
  ///
  /// In en, this message translates to:
  /// **'Tile opacity'**
  String get wsTileOpacity;

  /// No description provided for @wsCornerRadius.
  ///
  /// In en, this message translates to:
  /// **'Corner radius'**
  String get wsCornerRadius;

  /// No description provided for @wsPxValue.
  ///
  /// In en, this message translates to:
  /// **'{value} px'**
  String wsPxValue(String value);

  /// No description provided for @wsPxCompact.
  ///
  /// In en, this message translates to:
  /// **'{value}px'**
  String wsPxCompact(int value);

  /// No description provided for @wsHexColorHint.
  ///
  /// In en, this message translates to:
  /// **'Hex color (#RRGGBB)'**
  String get wsHexColorHint;

  /// No description provided for @wsShowBorder.
  ///
  /// In en, this message translates to:
  /// **'Show border'**
  String get wsShowBorder;

  /// No description provided for @wsColorsSection.
  ///
  /// In en, this message translates to:
  /// **'Colors'**
  String get wsColorsSection;

  /// No description provided for @wsColorForegroundText.
  ///
  /// In en, this message translates to:
  /// **'Foreground / Text'**
  String get wsColorForegroundText;

  /// No description provided for @wsColorAccent.
  ///
  /// In en, this message translates to:
  /// **'Accent'**
  String get wsColorAccent;

  /// No description provided for @wsColorIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get wsColorIcon;

  /// No description provided for @wsColorBorder.
  ///
  /// In en, this message translates to:
  /// **'Border'**
  String get wsColorBorder;

  /// No description provided for @wsAutoHexHint.
  ///
  /// In en, this message translates to:
  /// **'Auto (#RRGGBB)'**
  String get wsAutoHexHint;

  /// No description provided for @wsDisplaySection.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get wsDisplaySection;

  /// No description provided for @wsNearEndOnly.
  ///
  /// In en, this message translates to:
  /// **'Only show near end of track'**
  String get wsNearEndOnly;

  /// No description provided for @wsNearEndOnlySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fade in as the current track is about to finish'**
  String get wsNearEndOnlySubtitle;

  /// No description provided for @wsShowInLast.
  ///
  /// In en, this message translates to:
  /// **'Show in last'**
  String get wsShowInLast;

  /// No description provided for @wsSecondsShort.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String wsSecondsShort(int seconds);

  /// No description provided for @wsShowHeader.
  ///
  /// In en, this message translates to:
  /// **'Show header'**
  String get wsShowHeader;

  /// No description provided for @wsCompactControls.
  ///
  /// In en, this message translates to:
  /// **'Compact controls'**
  String get wsCompactControls;

  /// No description provided for @wsCompactRows.
  ///
  /// In en, this message translates to:
  /// **'Compact rows'**
  String get wsCompactRows;

  /// No description provided for @wsRowLayout.
  ///
  /// In en, this message translates to:
  /// **'Row layout'**
  String get wsRowLayout;

  /// No description provided for @wsRowLayoutExpanded.
  ///
  /// In en, this message translates to:
  /// **'Expanded'**
  String get wsRowLayoutExpanded;

  /// No description provided for @wsRowLayoutCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get wsRowLayoutCompact;

  /// No description provided for @wsCollapsibleSidePanel.
  ///
  /// In en, this message translates to:
  /// **'Collapsible side panel'**
  String get wsCollapsibleSidePanel;

  /// No description provided for @wsCollapsibleSidePanelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Allow player header to hide this panel and center remaining tiles'**
  String get wsCollapsibleSidePanelSubtitle;

  /// No description provided for @wsArtworkSection.
  ///
  /// In en, this message translates to:
  /// **'Artwork'**
  String get wsArtworkSection;

  /// No description provided for @wsArtworkCoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Cover + Title'**
  String get wsArtworkCoverTitle;

  /// No description provided for @wsArtworkTitleOverlay.
  ///
  /// In en, this message translates to:
  /// **'Title Overlay'**
  String get wsArtworkTitleOverlay;

  /// No description provided for @wsArtworkCoverOnly.
  ///
  /// In en, this message translates to:
  /// **'Cover Only'**
  String get wsArtworkCoverOnly;

  /// No description provided for @wsArtworkTitleOnly.
  ///
  /// In en, this message translates to:
  /// **'Title Only'**
  String get wsArtworkTitleOnly;

  /// No description provided for @wsArtworkFit.
  ///
  /// In en, this message translates to:
  /// **'Artwork Fit'**
  String get wsArtworkFit;

  /// No description provided for @wsArtworkFitContain.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get wsArtworkFitContain;

  /// No description provided for @wsArtworkFitFill.
  ///
  /// In en, this message translates to:
  /// **'Fill Tile'**
  String get wsArtworkFitFill;

  /// No description provided for @wsArtworkShape.
  ///
  /// In en, this message translates to:
  /// **'Artwork Shape'**
  String get wsArtworkShape;

  /// No description provided for @wsShapeRounded.
  ///
  /// In en, this message translates to:
  /// **'Rounded'**
  String get wsShapeRounded;

  /// No description provided for @wsShapeSquare.
  ///
  /// In en, this message translates to:
  /// **'Square'**
  String get wsShapeSquare;

  /// No description provided for @wsShapeCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get wsShapeCircle;

  /// No description provided for @wsShapeVinyl.
  ///
  /// In en, this message translates to:
  /// **'Vinyl'**
  String get wsShapeVinyl;

  /// No description provided for @wsEdgeFadeTitle.
  ///
  /// In en, this message translates to:
  /// **'Edge Fade'**
  String get wsEdgeFadeTitle;

  /// No description provided for @wsEdgeFadeBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get wsEdgeFadeBottom;

  /// No description provided for @wsEdgeFadeRadial.
  ///
  /// In en, this message translates to:
  /// **'Radial'**
  String get wsEdgeFadeRadial;

  /// No description provided for @wsElevatedShadow.
  ///
  /// In en, this message translates to:
  /// **'Elevated shadow'**
  String get wsElevatedShadow;

  /// No description provided for @wsElevatedShadowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Soft drop shadow behind cover art'**
  String get wsElevatedShadowSubtitle;

  /// No description provided for @wsAlignment.
  ///
  /// In en, this message translates to:
  /// **'Alignment'**
  String get wsAlignment;

  /// No description provided for @wsAlignLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get wsAlignLeft;

  /// No description provided for @wsAlignCenter.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get wsAlignCenter;

  /// No description provided for @wsAlignRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get wsAlignRight;

  /// No description provided for @wsTextScale.
  ///
  /// In en, this message translates to:
  /// **'Text scale'**
  String get wsTextScale;

  /// No description provided for @wsShowArtist.
  ///
  /// In en, this message translates to:
  /// **'Show artist'**
  String get wsShowArtist;

  /// No description provided for @wsShowAlbum.
  ///
  /// In en, this message translates to:
  /// **'Show album'**
  String get wsShowAlbum;

  /// No description provided for @wsCombineArtistAlbum.
  ///
  /// In en, this message translates to:
  /// **'Combine artist & album'**
  String get wsCombineArtistAlbum;

  /// No description provided for @wsCombineArtistAlbumSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display on one line separated by a dot'**
  String get wsCombineArtistAlbumSubtitle;

  /// No description provided for @wsAccentArtistName.
  ///
  /// In en, this message translates to:
  /// **'Accent artist name'**
  String get wsAccentArtistName;

  /// No description provided for @wsShowTrailingActions.
  ///
  /// In en, this message translates to:
  /// **'Show trailing actions'**
  String get wsShowTrailingActions;

  /// No description provided for @wsShowTrailingActionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Favorite & menu buttons alongside title'**
  String get wsShowTrailingActionsSubtitle;

  /// No description provided for @wsHeaderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Header subtitle'**
  String get wsHeaderSubtitle;

  /// No description provided for @wsFromAlbum.
  ///
  /// In en, this message translates to:
  /// **'From Album'**
  String get wsFromAlbum;

  /// No description provided for @wsCustomSubtitleHint.
  ///
  /// In en, this message translates to:
  /// **'Custom subtitle (optional)'**
  String get wsCustomSubtitleHint;

  /// No description provided for @wsCustomSubtitleExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. NOW PLAYING'**
  String get wsCustomSubtitleExample;

  /// No description provided for @wsStyleLabel.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get wsStyleLabel;

  /// No description provided for @wsSeekbarSlider.
  ///
  /// In en, this message translates to:
  /// **'Slider'**
  String get wsSeekbarSlider;

  /// No description provided for @wsSeekbarThickPill.
  ///
  /// In en, this message translates to:
  /// **'Thick Pill'**
  String get wsSeekbarThickPill;

  /// No description provided for @wsSeekbarWaveform.
  ///
  /// In en, this message translates to:
  /// **'Waveform'**
  String get wsSeekbarWaveform;

  /// No description provided for @wsSeekbarMinimalLine.
  ///
  /// In en, this message translates to:
  /// **'Minimal Line'**
  String get wsSeekbarMinimalLine;

  /// No description provided for @wsTimestampPosition.
  ///
  /// In en, this message translates to:
  /// **'Timestamp position'**
  String get wsTimestampPosition;

  /// No description provided for @wsPosBelow.
  ///
  /// In en, this message translates to:
  /// **'Below'**
  String get wsPosBelow;

  /// No description provided for @wsPosInline.
  ///
  /// In en, this message translates to:
  /// **'Inline'**
  String get wsPosInline;

  /// No description provided for @wsPosAbove.
  ///
  /// In en, this message translates to:
  /// **'Above'**
  String get wsPosAbove;

  /// No description provided for @wsShowRemainingTime.
  ///
  /// In en, this message translates to:
  /// **'Show remaining time'**
  String get wsShowRemainingTime;

  /// No description provided for @wsShowRemainingTimeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display countdown (-mm:ss) instead of total duration'**
  String get wsShowRemainingTimeSubtitle;

  /// No description provided for @wsButtonSet.
  ///
  /// In en, this message translates to:
  /// **'Button set'**
  String get wsButtonSet;

  /// No description provided for @wsButtonSetPlayOnly.
  ///
  /// In en, this message translates to:
  /// **'Play Only'**
  String get wsButtonSetPlayOnly;

  /// No description provided for @wsButtonSetTransport3.
  ///
  /// In en, this message translates to:
  /// **'Prev / Play / Next'**
  String get wsButtonSetTransport3;

  /// No description provided for @wsButtonSetFull5.
  ///
  /// In en, this message translates to:
  /// **'Full 5'**
  String get wsButtonSetFull5;

  /// No description provided for @wsButtonSetSkip15.
  ///
  /// In en, this message translates to:
  /// **'Skip 15s'**
  String get wsButtonSetSkip15;

  /// No description provided for @wsPlayButtonStyle.
  ///
  /// In en, this message translates to:
  /// **'Play button style'**
  String get wsPlayButtonStyle;

  /// No description provided for @wsBtnStyleFilledCircle.
  ///
  /// In en, this message translates to:
  /// **'Filled Circle'**
  String get wsBtnStyleFilledCircle;

  /// No description provided for @wsBtnStyleWhiteCircle.
  ///
  /// In en, this message translates to:
  /// **'White Circle'**
  String get wsBtnStyleWhiteCircle;

  /// No description provided for @wsBtnStyleSquircle.
  ///
  /// In en, this message translates to:
  /// **'Squircle'**
  String get wsBtnStyleSquircle;

  /// No description provided for @wsBtnStylePlainIcon.
  ///
  /// In en, this message translates to:
  /// **'Plain Icon'**
  String get wsBtnStylePlainIcon;

  /// No description provided for @wsBtnStyleOutlined.
  ///
  /// In en, this message translates to:
  /// **'Outlined'**
  String get wsBtnStyleOutlined;

  /// No description provided for @wsSpacing.
  ///
  /// In en, this message translates to:
  /// **'Spacing'**
  String get wsSpacing;

  /// No description provided for @wsSpacingSpread.
  ///
  /// In en, this message translates to:
  /// **'Spread'**
  String get wsSpacingSpread;

  /// No description provided for @wsSpacingClustered.
  ///
  /// In en, this message translates to:
  /// **'Clustered'**
  String get wsSpacingClustered;

  /// No description provided for @wsButtonScale.
  ///
  /// In en, this message translates to:
  /// **'Button scale'**
  String get wsButtonScale;

  /// No description provided for @wsOrientation.
  ///
  /// In en, this message translates to:
  /// **'Orientation'**
  String get wsOrientation;

  /// No description provided for @wsHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Horizontal'**
  String get wsHorizontal;

  /// No description provided for @wsVertical.
  ///
  /// In en, this message translates to:
  /// **'Vertical'**
  String get wsVertical;

  /// No description provided for @wsShowVolumeIcons.
  ///
  /// In en, this message translates to:
  /// **'Show volume icons'**
  String get wsShowVolumeIcons;

  /// No description provided for @wsTransportOverrides.
  ///
  /// In en, this message translates to:
  /// **'Transport Overrides'**
  String get wsTransportOverrides;

  /// No description provided for @wsShowSeekbar.
  ///
  /// In en, this message translates to:
  /// **'Show Seekbar'**
  String get wsShowSeekbar;

  /// No description provided for @wsShowVolume.
  ///
  /// In en, this message translates to:
  /// **'Show Volume'**
  String get wsShowVolume;

  /// No description provided for @wsShowShuffleRepeat.
  ///
  /// In en, this message translates to:
  /// **'Show Shuffle / Repeat'**
  String get wsShowShuffleRepeat;

  /// No description provided for @wsActionBarIcons.
  ///
  /// In en, this message translates to:
  /// **'Icons'**
  String get wsActionBarIcons;

  /// No description provided for @wsActionBarIconLabel.
  ///
  /// In en, this message translates to:
  /// **'Icon + Label'**
  String get wsActionBarIconLabel;

  /// No description provided for @wsActionBarPills.
  ///
  /// In en, this message translates to:
  /// **'Pills'**
  String get wsActionBarPills;

  /// No description provided for @wsActionBarSegmented.
  ///
  /// In en, this message translates to:
  /// **'Segmented'**
  String get wsActionBarSegmented;

  /// No description provided for @wsDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get wsDirection;

  /// No description provided for @wsPrimaryLayout.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get wsPrimaryLayout;

  /// No description provided for @wsSelectLayout.
  ///
  /// In en, this message translates to:
  /// **'Select layout'**
  String get wsSelectLayout;

  /// No description provided for @wsActionItems.
  ///
  /// In en, this message translates to:
  /// **'Action Items'**
  String get wsActionItems;

  /// No description provided for @wsConfigureAction.
  ///
  /// In en, this message translates to:
  /// **'Configure action'**
  String get wsConfigureAction;

  /// No description provided for @wsMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get wsMoveUp;

  /// No description provided for @wsMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get wsMoveDown;

  /// No description provided for @wsRemoveAction.
  ///
  /// In en, this message translates to:
  /// **'Remove action'**
  String get wsRemoveAction;

  /// No description provided for @wsTargetLayout.
  ///
  /// In en, this message translates to:
  /// **'Target layout'**
  String get wsTargetLayout;

  /// No description provided for @wsGoBackPreviousLayout.
  ///
  /// In en, this message translates to:
  /// **'Go Back (previous layout)'**
  String get wsGoBackPreviousLayout;

  /// No description provided for @wsSubBadge.
  ///
  /// In en, this message translates to:
  /// **'SUB'**
  String get wsSubBadge;

  /// No description provided for @wsBackStepsLabel.
  ///
  /// In en, this message translates to:
  /// **'Back steps'**
  String get wsBackStepsLabel;

  /// No description provided for @wsBackStepsTitle.
  ///
  /// In en, this message translates to:
  /// **'Back Steps'**
  String get wsBackStepsTitle;

  /// No description provided for @wsLabelOptional.
  ///
  /// In en, this message translates to:
  /// **'Label (optional)'**
  String get wsLabelOptional;

  /// No description provided for @wsItemColor.
  ///
  /// In en, this message translates to:
  /// **'Item Color'**
  String get wsItemColor;

  /// No description provided for @wsClosePicker.
  ///
  /// In en, this message translates to:
  /// **'Close picker'**
  String get wsClosePicker;

  /// No description provided for @wsAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add Action'**
  String get wsAddAction;

  /// No description provided for @wsActionLabel.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get wsActionLabel;

  /// No description provided for @wsButtonStyleLabel.
  ///
  /// In en, this message translates to:
  /// **'Button style'**
  String get wsButtonStyleLabel;

  /// No description provided for @wsButtonStyleTitle.
  ///
  /// In en, this message translates to:
  /// **'Button Style'**
  String get wsButtonStyleTitle;

  /// No description provided for @wsBtnStyleIconOnly.
  ///
  /// In en, this message translates to:
  /// **'Icon Only'**
  String get wsBtnStyleIconOnly;

  /// No description provided for @wsBtnStylePill.
  ///
  /// In en, this message translates to:
  /// **'Pill'**
  String get wsBtnStylePill;

  /// No description provided for @wsBtnStyleTextTab.
  ///
  /// In en, this message translates to:
  /// **'Text Tab'**
  String get wsBtnStyleTextTab;

  /// No description provided for @wsBtnStyleFab.
  ///
  /// In en, this message translates to:
  /// **'FAB'**
  String get wsBtnStyleFab;

  /// No description provided for @wsCustomIcon.
  ///
  /// In en, this message translates to:
  /// **'Custom Icon'**
  String get wsCustomIcon;

  /// No description provided for @wsButtonLabelOptional.
  ///
  /// In en, this message translates to:
  /// **'Button label (optional)'**
  String get wsButtonLabelOptional;

  /// No description provided for @wsAudioSpecsSection.
  ///
  /// In en, this message translates to:
  /// **'Audio Specs'**
  String get wsAudioSpecsSection;

  /// No description provided for @wsDisplayStyle.
  ///
  /// In en, this message translates to:
  /// **'Display style'**
  String get wsDisplayStyle;

  /// No description provided for @wsSpecsInlineLine.
  ///
  /// In en, this message translates to:
  /// **'Inline Line'**
  String get wsSpecsInlineLine;

  /// No description provided for @wsSpecsBadgePill.
  ///
  /// In en, this message translates to:
  /// **'Badge Pill'**
  String get wsSpecsBadgePill;

  /// No description provided for @wsSpecsTable.
  ///
  /// In en, this message translates to:
  /// **'Table'**
  String get wsSpecsTable;

  /// No description provided for @wsSpacerEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get wsSpacerEmpty;

  /// No description provided for @wsSpacerHorizontalDivider.
  ///
  /// In en, this message translates to:
  /// **'Horizontal Divider'**
  String get wsSpacerHorizontalDivider;

  /// No description provided for @wsSpacerVerticalDivider.
  ///
  /// In en, this message translates to:
  /// **'Vertical Divider'**
  String get wsSpacerVerticalDivider;

  /// No description provided for @wsSpacerGlassCard.
  ///
  /// In en, this message translates to:
  /// **'Glass Card'**
  String get wsSpacerGlassCard;

  /// No description provided for @wsClock24Hour.
  ///
  /// In en, this message translates to:
  /// **'24-hour format'**
  String get wsClock24Hour;

  /// No description provided for @wsClockShowDate.
  ///
  /// In en, this message translates to:
  /// **'Show date'**
  String get wsClockShowDate;

  /// No description provided for @wsLyricsScrolling.
  ///
  /// In en, this message translates to:
  /// **'Scrolling'**
  String get wsLyricsScrolling;

  /// No description provided for @wsLyricsSpotlight.
  ///
  /// In en, this message translates to:
  /// **'Spotlight'**
  String get wsLyricsSpotlight;

  /// No description provided for @wsLyricsCaption.
  ///
  /// In en, this message translates to:
  /// **'Caption'**
  String get wsLyricsCaption;

  /// No description provided for @wsTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get wsTextSize;

  /// No description provided for @wsKaraokeWordHighlight.
  ///
  /// In en, this message translates to:
  /// **'Karaoke word highlight'**
  String get wsKaraokeWordHighlight;

  /// No description provided for @wsKaraokeWordHighlightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sweep active words in time with playback'**
  String get wsKaraokeWordHighlightSubtitle;

  /// No description provided for @wsEdgeFadeLabel.
  ///
  /// In en, this message translates to:
  /// **'Edge fade'**
  String get wsEdgeFadeLabel;

  /// No description provided for @wsEdgeFadeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fade lines softly at top and bottom edges'**
  String get wsEdgeFadeSubtitle;

  /// No description provided for @wsLyricsOnlyMode.
  ///
  /// In en, this message translates to:
  /// **'Lyrics-only mode'**
  String get wsLyricsOnlyMode;

  /// No description provided for @wsHideProviderToolbar.
  ///
  /// In en, this message translates to:
  /// **'Hide provider toolbar'**
  String get wsHideProviderToolbar;

  /// No description provided for @wsHideBgInFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Hide background in fullscreen'**
  String get wsHideBgInFullscreen;

  /// No description provided for @wsHideBgInFullscreenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Float lyrics directly over the player backdrop in fullscreen'**
  String get wsHideBgInFullscreenSubtitle;

  /// No description provided for @wsLyricsTabBackground.
  ///
  /// In en, this message translates to:
  /// **'Lyrics tab background'**
  String get wsLyricsTabBackground;

  /// No description provided for @wsLyricsBgInherit.
  ///
  /// In en, this message translates to:
  /// **'Inherit'**
  String get wsLyricsBgInherit;

  /// No description provided for @wsLyricsBgFrostedBlur.
  ///
  /// In en, this message translates to:
  /// **'Frosted Blur'**
  String get wsLyricsBgFrostedBlur;

  /// No description provided for @wsLyricsBgPanel.
  ///
  /// In en, this message translates to:
  /// **'Panel'**
  String get wsLyricsBgPanel;

  /// No description provided for @wsLyricsTabHexHint.
  ///
  /// In en, this message translates to:
  /// **'Lyrics tab hex (#RRGGBB)'**
  String get wsLyricsTabHexHint;

  /// No description provided for @wsOnTap.
  ///
  /// In en, this message translates to:
  /// **'On tap'**
  String get wsOnTap;

  /// No description provided for @wsSeekLine.
  ///
  /// In en, this message translates to:
  /// **'Seek line'**
  String get wsSeekLine;

  /// No description provided for @wsOpenFullLyrics.
  ///
  /// In en, this message translates to:
  /// **'Open full lyrics'**
  String get wsOpenFullLyrics;

  /// No description provided for @wsFullLyricsLayoutTarget.
  ///
  /// In en, this message translates to:
  /// **'Full lyrics layout target'**
  String get wsFullLyricsLayoutTarget;

  /// No description provided for @wsAutoDefaultLyrics.
  ///
  /// In en, this message translates to:
  /// **'Auto (Default _Lyrics)'**
  String get wsAutoDefaultLyrics;

  /// No description provided for @wsAutoHideNoLyrics.
  ///
  /// In en, this message translates to:
  /// **'Auto-hide when no lyrics'**
  String get wsAutoHideNoLyrics;

  /// No description provided for @wsFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get wsFullscreen;

  /// No description provided for @wsVisualizerSection.
  ///
  /// In en, this message translates to:
  /// **'Visualizer'**
  String get wsVisualizerSection;

  /// No description provided for @wsVisBars.
  ///
  /// In en, this message translates to:
  /// **'Bars'**
  String get wsVisBars;

  /// No description provided for @wsVisArea.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get wsVisArea;

  /// No description provided for @wsVisLed.
  ///
  /// In en, this message translates to:
  /// **'LED'**
  String get wsVisLed;

  /// No description provided for @wsVisMirrored.
  ///
  /// In en, this message translates to:
  /// **'Mirrored'**
  String get wsVisMirrored;

  /// No description provided for @wsVisLine.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get wsVisLine;

  /// No description provided for @wsVisRadial.
  ///
  /// In en, this message translates to:
  /// **'Radial'**
  String get wsVisRadial;

  /// No description provided for @wsColorMode.
  ///
  /// In en, this message translates to:
  /// **'Color mode'**
  String get wsColorMode;

  /// No description provided for @wsColorModeAmbience.
  ///
  /// In en, this message translates to:
  /// **'Ambience'**
  String get wsColorModeAmbience;

  /// No description provided for @wsColorModeSpectrum.
  ///
  /// In en, this message translates to:
  /// **'Spectrum'**
  String get wsColorModeSpectrum;

  /// No description provided for @wsColorModeHeat.
  ///
  /// In en, this message translates to:
  /// **'Heat'**
  String get wsColorModeHeat;

  /// No description provided for @wsVisBands.
  ///
  /// In en, this message translates to:
  /// **'Bands'**
  String get wsVisBands;

  /// No description provided for @wsVisSensitivity.
  ///
  /// In en, this message translates to:
  /// **'Sensitivity'**
  String get wsVisSensitivity;

  /// No description provided for @wsVisSmoothing.
  ///
  /// In en, this message translates to:
  /// **'Smoothing'**
  String get wsVisSmoothing;

  /// No description provided for @wsVisBarGap.
  ///
  /// In en, this message translates to:
  /// **'Bar gap'**
  String get wsVisBarGap;

  /// No description provided for @wsVisPeakHold.
  ///
  /// In en, this message translates to:
  /// **'Peak hold'**
  String get wsVisPeakHold;

  /// No description provided for @wsVisReflection.
  ///
  /// In en, this message translates to:
  /// **'Reflection'**
  String get wsVisReflection;

  /// No description provided for @wsButtonAction.
  ///
  /// In en, this message translates to:
  /// **'Button Action'**
  String get wsButtonAction;

  /// No description provided for @wsGoBack.
  ///
  /// In en, this message translates to:
  /// **'Go Back'**
  String get wsGoBack;

  /// No description provided for @wsOnlyMatchingAspectHint.
  ///
  /// In en, this message translates to:
  /// **'Only layouts matching {aspect} can be linked.'**
  String wsOnlyMatchingAspectHint(String aspect);

  /// No description provided for @wsButtonIcon.
  ///
  /// In en, this message translates to:
  /// **'Button Icon'**
  String get wsButtonIcon;

  /// No description provided for @wsStackGroup.
  ///
  /// In en, this message translates to:
  /// **'Stack Group'**
  String get wsStackGroup;

  /// No description provided for @wsStackGroupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Group tiles into a responsive vertical or horizontal flex stack in live mode'**
  String get wsStackGroupSubtitle;

  /// No description provided for @wsGroupA.
  ///
  /// In en, this message translates to:
  /// **'Group A'**
  String get wsGroupA;

  /// No description provided for @wsGroupB.
  ///
  /// In en, this message translates to:
  /// **'Group B'**
  String get wsGroupB;

  /// No description provided for @wsGroupC.
  ///
  /// In en, this message translates to:
  /// **'Group C'**
  String get wsGroupC;

  /// No description provided for @wsStackGap.
  ///
  /// In en, this message translates to:
  /// **'Stack gap'**
  String get wsStackGap;

  /// No description provided for @wsExpandWhenSidePanelHides.
  ///
  /// In en, this message translates to:
  /// **'Expand when side panel hides'**
  String get wsExpandWhenSidePanelHides;

  /// No description provided for @wsExpandWhenSidePanelHidesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Grow to fill the canvas when a collapsible side panel is hidden'**
  String get wsExpandWhenSidePanelHidesSubtitle;

  /// No description provided for @wsVisibilitySection.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get wsVisibilitySection;

  /// No description provided for @wsAutoHideInactivity.
  ///
  /// In en, this message translates to:
  /// **'Auto-hide on inactivity'**
  String get wsAutoHideInactivity;

  /// No description provided for @wsHideAfter.
  ///
  /// In en, this message translates to:
  /// **'Hide after'**
  String get wsHideAfter;

  /// No description provided for @wsCopyTileTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy tile (Ctrl+C)'**
  String get wsCopyTileTooltip;

  /// No description provided for @wsCutTileTooltip.
  ///
  /// In en, this message translates to:
  /// **'Cut tile (Ctrl+X)'**
  String get wsCutTileTooltip;

  /// No description provided for @wsCut.
  ///
  /// In en, this message translates to:
  /// **'Cut'**
  String get wsCut;

  /// No description provided for @wsPasteTileWithShortcut.
  ///
  /// In en, this message translates to:
  /// **'Paste \"{label}\" (Ctrl+V)'**
  String wsPasteTileWithShortcut(String label);

  /// No description provided for @wsPasteTileTooltip.
  ///
  /// In en, this message translates to:
  /// **'Paste tile (Ctrl+V)'**
  String get wsPasteTileTooltip;

  /// No description provided for @wsPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get wsPaste;

  /// No description provided for @wsPasteStyleFromTooltip.
  ///
  /// In en, this message translates to:
  /// **'Paste style from \"{label}\" (Ctrl+Shift+V)'**
  String wsPasteStyleFromTooltip(String label);

  /// No description provided for @wsPasteStyleEmptyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy a tile first to paste its style (Ctrl+Shift+V)'**
  String get wsPasteStyleEmptyTooltip;

  /// No description provided for @wsPasteStyleNamed.
  ///
  /// In en, this message translates to:
  /// **'Paste Style ({label})'**
  String wsPasteStyleNamed(String label);

  /// No description provided for @wsPasteStyle.
  ///
  /// In en, this message translates to:
  /// **'Paste Style'**
  String get wsPasteStyle;

  /// No description provided for @wsDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get wsDuplicate;

  /// No description provided for @wsTileRemoved.
  ///
  /// In en, this message translates to:
  /// **'Tile removed'**
  String get wsTileRemoved;

  /// No description provided for @wsCanvasAndTheme.
  ///
  /// In en, this message translates to:
  /// **'Canvas & Theme'**
  String get wsCanvasAndTheme;

  /// No description provided for @wsBackgroundSection.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get wsBackgroundSection;

  /// No description provided for @wsBlurStrength.
  ///
  /// In en, this message translates to:
  /// **'Blur strength'**
  String get wsBlurStrength;

  /// No description provided for @wsScrimIntensity.
  ///
  /// In en, this message translates to:
  /// **'Scrim / Intensity'**
  String get wsScrimIntensity;

  /// No description provided for @wsCanvasAndGrid.
  ///
  /// In en, this message translates to:
  /// **'Canvas & Grid'**
  String get wsCanvasAndGrid;

  /// No description provided for @wsBucketDefaultGrid.
  ///
  /// In en, this message translates to:
  /// **'{bucket} default: {aspect} ({grid} grid)'**
  String wsBucketDefaultGrid(String bucket, String aspect, String grid);

  /// No description provided for @wsAllowOverlappingTiles.
  ///
  /// In en, this message translates to:
  /// **'Allow overlapping tiles'**
  String get wsAllowOverlappingTiles;

  /// No description provided for @wsAllowOverlappingTilesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Layer tiles freely using Z-order and full bleed'**
  String get wsAllowOverlappingTilesSubtitle;

  /// No description provided for @wsSnapGridDensity.
  ///
  /// In en, this message translates to:
  /// **'Snap grid density'**
  String get wsSnapGridDensity;

  /// No description provided for @wsCanvasPadding.
  ///
  /// In en, this message translates to:
  /// **'Canvas padding'**
  String get wsCanvasPadding;

  /// No description provided for @wsTileGap.
  ///
  /// In en, this message translates to:
  /// **'Tile gap'**
  String get wsTileGap;

  /// No description provided for @wsSurfacesAndPanels.
  ///
  /// In en, this message translates to:
  /// **'Surfaces & Panels'**
  String get wsSurfacesAndPanels;

  /// No description provided for @wsAccentAndButtons.
  ///
  /// In en, this message translates to:
  /// **'Accent & Buttons'**
  String get wsAccentAndButtons;

  /// No description provided for @wsTextAndIcons.
  ///
  /// In en, this message translates to:
  /// **'Text & Icons'**
  String get wsTextAndIcons;

  /// No description provided for @wsPlayerChrome.
  ///
  /// In en, this message translates to:
  /// **'Player Chrome'**
  String get wsPlayerChrome;

  /// No description provided for @wsHeaderStyle.
  ///
  /// In en, this message translates to:
  /// **'Header Style'**
  String get wsHeaderStyle;

  /// No description provided for @wsBottomQueueBar.
  ///
  /// In en, this message translates to:
  /// **'Bottom Queue Bar'**
  String get wsBottomQueueBar;

  /// No description provided for @wsPulloutDrawerStyling.
  ///
  /// In en, this message translates to:
  /// **'Pullout Drawer & Bar Styling'**
  String get wsPulloutDrawerStyling;

  /// No description provided for @wsDrawerBackground.
  ///
  /// In en, this message translates to:
  /// **'Drawer Background'**
  String get wsDrawerBackground;

  /// No description provided for @wsDrawerTextColor.
  ///
  /// In en, this message translates to:
  /// **'Drawer Text Color'**
  String get wsDrawerTextColor;

  /// No description provided for @wsDrawerAccentColor.
  ///
  /// In en, this message translates to:
  /// **'Drawer Accent Color'**
  String get wsDrawerAccentColor;

  /// No description provided for @wsDrawerOpacity.
  ///
  /// In en, this message translates to:
  /// **'Drawer Opacity'**
  String get wsDrawerOpacity;

  /// No description provided for @wsDrawerCornerRadius.
  ///
  /// In en, this message translates to:
  /// **'Drawer Corner Radius'**
  String get wsDrawerCornerRadius;

  /// No description provided for @wsTriShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get wsTriShow;

  /// No description provided for @wsTriHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get wsTriHide;

  /// No description provided for @wsNoRoomToAddModule.
  ///
  /// In en, this message translates to:
  /// **'No room to add module on this grid.'**
  String get wsNoRoomToAddModule;

  /// No description provided for @wsNoRoomToDuplicateTile.
  ///
  /// In en, this message translates to:
  /// **'No room to duplicate tile on this grid.'**
  String get wsNoRoomToDuplicateTile;

  /// No description provided for @wsCopiedTile.
  ///
  /// In en, this message translates to:
  /// **'Copied \"{label}\"'**
  String wsCopiedTile(String label);

  /// No description provided for @wsCutTile.
  ///
  /// In en, this message translates to:
  /// **'Cut \"{label}\"'**
  String wsCutTile(String label);

  /// No description provided for @wsNoRoomToPasteTile.
  ///
  /// In en, this message translates to:
  /// **'No room to paste tile on this grid.'**
  String get wsNoRoomToPasteTile;

  /// No description provided for @wsPastedTile.
  ///
  /// In en, this message translates to:
  /// **'Pasted \"{label}\"'**
  String wsPastedTile(String label);

  /// No description provided for @wsPastedStyleOnto.
  ///
  /// In en, this message translates to:
  /// **'Pasted style onto \"{label}\"'**
  String wsPastedStyleOnto(String label);

  /// No description provided for @wsShortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Layout Editor Shortcuts'**
  String get wsShortcutsTitle;

  /// No description provided for @wsShortcutsClipboardEditing.
  ///
  /// In en, this message translates to:
  /// **'Clipboard & Editing'**
  String get wsShortcutsClipboardEditing;

  /// No description provided for @wsShortcutCopyTile.
  ///
  /// In en, this message translates to:
  /// **'Copy selected tile'**
  String get wsShortcutCopyTile;

  /// No description provided for @wsShortcutCutTile.
  ///
  /// In en, this message translates to:
  /// **'Cut selected tile'**
  String get wsShortcutCutTile;

  /// No description provided for @wsShortcutPasteTile.
  ///
  /// In en, this message translates to:
  /// **'Paste tile (works across layouts)'**
  String get wsShortcutPasteTile;

  /// No description provided for @wsShortcutPasteStyle.
  ///
  /// In en, this message translates to:
  /// **'Paste style onto selected tile'**
  String get wsShortcutPasteStyle;

  /// No description provided for @wsShortcutDuplicateTile.
  ///
  /// In en, this message translates to:
  /// **'Duplicate selected tile'**
  String get wsShortcutDuplicateTile;

  /// No description provided for @wsShortcutDeleteTile.
  ///
  /// In en, this message translates to:
  /// **'Delete selected tile'**
  String get wsShortcutDeleteTile;

  /// No description provided for @wsShortcutsPositionSizeLayers.
  ///
  /// In en, this message translates to:
  /// **'Position, Size & Layers'**
  String get wsShortcutsPositionSizeLayers;

  /// No description provided for @wsShortcutNudgeTile.
  ///
  /// In en, this message translates to:
  /// **'Nudge selected tile'**
  String get wsShortcutNudgeTile;

  /// No description provided for @wsShortcutResizeTile.
  ///
  /// In en, this message translates to:
  /// **'Resize selected tile'**
  String get wsShortcutResizeTile;

  /// No description provided for @wsShortcutLayerStep.
  ///
  /// In en, this message translates to:
  /// **'Bring forward / Send backward'**
  String get wsShortcutLayerStep;

  /// No description provided for @wsShortcutLayerExtreme.
  ///
  /// In en, this message translates to:
  /// **'Bring to front / Send to back'**
  String get wsShortcutLayerExtreme;

  /// No description provided for @wsShortcutCycleTile.
  ///
  /// In en, this message translates to:
  /// **'Cycle selected tile'**
  String get wsShortcutCycleTile;

  /// No description provided for @wsShortcutsEditorHistory.
  ///
  /// In en, this message translates to:
  /// **'Editor & History'**
  String get wsShortcutsEditorHistory;

  /// No description provided for @wsShortcutRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get wsShortcutRedo;

  /// No description provided for @wsShortcutSaveLayout.
  ///
  /// In en, this message translates to:
  /// **'Save layout'**
  String get wsShortcutSaveLayout;

  /// No description provided for @wsShortcutTogglePreview.
  ///
  /// In en, this message translates to:
  /// **'Toggle live preview'**
  String get wsShortcutTogglePreview;

  /// No description provided for @wsShortcutExitPreview.
  ///
  /// In en, this message translates to:
  /// **'Exit preview / Deselect tile'**
  String get wsShortcutExitPreview;

  /// No description provided for @wsShortcutKeyArrowKeys.
  ///
  /// In en, this message translates to:
  /// **'Arrow Keys'**
  String get wsShortcutKeyArrowKeys;

  /// No description provided for @wsShortcutKeyShiftArrows.
  ///
  /// In en, this message translates to:
  /// **'Shift + Arrows'**
  String get wsShortcutKeyShiftArrows;

  /// No description provided for @wsShortcutKeyDeleteBackspace.
  ///
  /// In en, this message translates to:
  /// **'Delete / Backspace'**
  String get wsShortcutKeyDeleteBackspace;

  /// No description provided for @wsSavedName.
  ///
  /// In en, this message translates to:
  /// **'Saved \"{name}\"'**
  String wsSavedName(String name);

  /// No description provided for @wsMyLayout.
  ///
  /// In en, this message translates to:
  /// **'My Layout'**
  String get wsMyLayout;

  /// No description provided for @wsNameCopy.
  ///
  /// In en, this message translates to:
  /// **'{name} Copy'**
  String wsNameCopy(String name);

  /// No description provided for @wsUnsavedChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get wsUnsavedChangesTitle;

  /// No description provided for @wsUnsavedChangesBody.
  ///
  /// In en, this message translates to:
  /// **'Save your edits to \"{name}\" before leaving?'**
  String wsUnsavedChangesBody(String name);

  /// No description provided for @wsDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get wsDiscard;

  /// No description provided for @wsExitPreview.
  ///
  /// In en, this message translates to:
  /// **'Exit Preview'**
  String get wsExitPreview;

  /// No description provided for @wsEmptyPlayerLayout.
  ///
  /// In en, this message translates to:
  /// **'Empty player layout'**
  String get wsEmptyPlayerLayout;

  /// No description provided for @wsAddModules.
  ///
  /// In en, this message translates to:
  /// **'Add modules'**
  String get wsAddModules;

  /// No description provided for @wsInspect.
  ///
  /// In en, this message translates to:
  /// **'Inspect'**
  String get wsInspect;

  /// No description provided for @wsSwitchEditedLayout.
  ///
  /// In en, this message translates to:
  /// **'Switch layout being edited'**
  String get wsSwitchEditedLayout;

  /// No description provided for @wsUndoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Undo (Ctrl+Z)'**
  String get wsUndoTooltip;

  /// No description provided for @wsRedoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Redo (Ctrl+Shift+Z)'**
  String get wsRedoTooltip;

  /// No description provided for @wsPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get wsPreview;

  /// No description provided for @wsLivePreview.
  ///
  /// In en, this message translates to:
  /// **'Live Preview'**
  String get wsLivePreview;

  /// No description provided for @wsMoreOptionsLower.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get wsMoreOptionsLower;

  /// No description provided for @wsSaveAsEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Save As…'**
  String get wsSaveAsEllipsis;

  /// No description provided for @wsExportImport.
  ///
  /// In en, this message translates to:
  /// **'Export / Import'**
  String get wsExportImport;

  /// No description provided for @wsShowInspectorPanel.
  ///
  /// In en, this message translates to:
  /// **'Show inspector panel'**
  String get wsShowInspectorPanel;

  /// No description provided for @wsSwitchScreenBucket.
  ///
  /// In en, this message translates to:
  /// **'Switch screen size bucket'**
  String get wsSwitchScreenBucket;

  /// No description provided for @wsPasteTileQuoted.
  ///
  /// In en, this message translates to:
  /// **'Paste \"{label}\"'**
  String wsPasteTileQuoted(String label);

  /// No description provided for @wsInspectTile.
  ///
  /// In en, this message translates to:
  /// **'Inspect tile'**
  String get wsInspectTile;

  /// No description provided for @wsSpectrumUpper.
  ///
  /// In en, this message translates to:
  /// **'SPECTRUM'**
  String get wsSpectrumUpper;

  /// No description provided for @wsIdleUpper.
  ///
  /// In en, this message translates to:
  /// **'IDLE'**
  String get wsIdleUpper;

  /// No description provided for @wsStandbyUpper.
  ///
  /// In en, this message translates to:
  /// **'STANDBY'**
  String get wsStandbyUpper;

  /// No description provided for @wsEq10BandUpper.
  ///
  /// In en, this message translates to:
  /// **'10-BAND EQ'**
  String get wsEq10BandUpper;

  /// No description provided for @wsRgPill.
  ///
  /// In en, this message translates to:
  /// **'RG: {mode}'**
  String wsRgPill(String mode);

  /// No description provided for @wsSpecCodecFormat.
  ///
  /// In en, this message translates to:
  /// **'Codec / Format'**
  String get wsSpecCodecFormat;

  /// No description provided for @wsSpecSourceBitrate.
  ///
  /// In en, this message translates to:
  /// **'Source Bitrate'**
  String get wsSpecSourceBitrate;

  /// No description provided for @wsSpecStreamOutput.
  ///
  /// In en, this message translates to:
  /// **'Stream Output'**
  String get wsSpecStreamOutput;

  /// No description provided for @wsSpecQualityPreset.
  ///
  /// In en, this message translates to:
  /// **'Quality Preset'**
  String get wsSpecQualityPreset;

  /// No description provided for @wsSpecRgPreAmp.
  ///
  /// In en, this message translates to:
  /// **'RG Pre-Amp'**
  String get wsSpecRgPreAmp;

  /// No description provided for @wsAudioSpecsUpper.
  ///
  /// In en, this message translates to:
  /// **'AUDIO SPECS'**
  String get wsAudioSpecsUpper;

  /// No description provided for @wsCastingToDevice.
  ///
  /// In en, this message translates to:
  /// **'Casting to {device}'**
  String wsCastingToDevice(String device);

  /// No description provided for @wsChromecast.
  ///
  /// In en, this message translates to:
  /// **'Chromecast'**
  String get wsChromecast;

  /// No description provided for @wsControllingDevice.
  ///
  /// In en, this message translates to:
  /// **'Controlling {device}'**
  String wsControllingDevice(String device);

  /// No description provided for @wsDeviceFallback.
  ///
  /// In en, this message translates to:
  /// **'device'**
  String get wsDeviceFallback;

  /// No description provided for @wsSessionActiveDevices.
  ///
  /// In en, this message translates to:
  /// **'Session active ({count} devices)'**
  String wsSessionActiveDevices(int count);

  /// No description provided for @wsLocalOutputSolo.
  ///
  /// In en, this message translates to:
  /// **'Local output · Solo listening'**
  String get wsLocalOutputSolo;

  /// No description provided for @wsOutputs.
  ///
  /// In en, this message translates to:
  /// **'Outputs'**
  String get wsOutputs;

  /// No description provided for @wsSessionsOutputsUpper.
  ///
  /// In en, this message translates to:
  /// **'SESSIONS & OUTPUTS'**
  String get wsSessionsOutputsUpper;

  /// No description provided for @wsJoinCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Join code: {code}'**
  String wsJoinCodeLabel(String code);

  /// No description provided for @wsManageSessions.
  ///
  /// In en, this message translates to:
  /// **'Manage sessions'**
  String get wsManageSessions;

  /// No description provided for @wsSearchLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'Search library…'**
  String get wsSearchLibraryHint;

  /// No description provided for @wsTracksTab.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get wsTracksTab;

  /// No description provided for @wsLibraryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Library unavailable'**
  String get wsLibraryUnavailable;

  /// No description provided for @wsNoAlbums.
  ///
  /// In en, this message translates to:
  /// **'No albums'**
  String get wsNoAlbums;

  /// No description provided for @wsOpenAlbum.
  ///
  /// In en, this message translates to:
  /// **'Open album'**
  String get wsOpenAlbum;

  /// No description provided for @wsNoArtists.
  ///
  /// In en, this message translates to:
  /// **'No artists'**
  String get wsNoArtists;

  /// No description provided for @wsNoStarredTracks.
  ///
  /// In en, this message translates to:
  /// **'No starred tracks'**
  String get wsNoStarredTracks;

  /// No description provided for @wsNoMatchingTracks.
  ///
  /// In en, this message translates to:
  /// **'No matching tracks'**
  String get wsNoMatchingTracks;

  /// No description provided for @wsSaveLayoutPresetTitle.
  ///
  /// In en, this message translates to:
  /// **'Save Layout Preset'**
  String get wsSaveLayoutPresetTitle;

  /// No description provided for @wsSaveLayoutPresetDesc.
  ///
  /// In en, this message translates to:
  /// **'Save your current layout across all screen sizes so you can switch to it anytime or export it.'**
  String get wsSaveLayoutPresetDesc;

  /// No description provided for @wsPresetNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get wsPresetNameLabel;

  /// No description provided for @wsPresetNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Desk Lyrics, Compact Studio'**
  String get wsPresetNameHint;

  /// No description provided for @wsEnterPresetName.
  ///
  /// In en, this message translates to:
  /// **'Enter a preset name.'**
  String get wsEnterPresetName;

  /// No description provided for @wsCustomLayout.
  ///
  /// In en, this message translates to:
  /// **'Custom Layout'**
  String get wsCustomLayout;

  /// No description provided for @wsInvalidLayoutCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid layout code — paste a valid base64 or JSON layout.'**
  String get wsInvalidLayoutCode;

  /// No description provided for @wsExportImportLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Export / Import Layout'**
  String get wsExportImportLayoutTitle;

  /// No description provided for @wsExportTab.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get wsExportTab;

  /// No description provided for @wsSubLayoutCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 sub-layout} other{+{count} sub-layouts}}'**
  String wsSubLayoutCountBadge(int count);

  /// No description provided for @wsPasteLayoutCodePrompt.
  ///
  /// In en, this message translates to:
  /// **'Paste a Kikite base64 or JSON layout code below.'**
  String get wsPasteLayoutCodePrompt;

  /// No description provided for @wsClipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Clipboard is empty.'**
  String get wsClipboardEmpty;

  /// No description provided for @wsBundledSubLayoutCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 bundled sub-layout} other{+{count} bundled sub-layouts}}'**
  String wsBundledSubLayoutCountBadge(int count);

  /// No description provided for @wsLayoutBase64Copied.
  ///
  /// In en, this message translates to:
  /// **'Layout base64 copied to clipboard'**
  String get wsLayoutBase64Copied;

  /// No description provided for @wsCopyBase64.
  ///
  /// In en, this message translates to:
  /// **'Copy Base64'**
  String get wsCopyBase64;

  /// No description provided for @wsImportedName.
  ///
  /// In en, this message translates to:
  /// **'Imported \"{name}\"'**
  String wsImportedName(String name);

  /// No description provided for @wsFailedToImportLayout.
  ///
  /// In en, this message translates to:
  /// **'Failed to import layout. Check the code and try again.'**
  String get wsFailedToImportLayout;

  /// No description provided for @wsConfirmImport.
  ///
  /// In en, this message translates to:
  /// **'Confirm Import'**
  String get wsConfirmImport;

  /// No description provided for @wsEnterLayoutName.
  ///
  /// In en, this message translates to:
  /// **'Enter a layout name.'**
  String get wsEnterLayoutName;

  /// No description provided for @wsSaveLayoutAsTitle.
  ///
  /// In en, this message translates to:
  /// **'Save Layout As'**
  String get wsSaveLayoutAsTitle;

  /// No description provided for @wsSaveLayoutAsDesc.
  ///
  /// In en, this message translates to:
  /// **'Create a new saved layout from this draft without changing the original.'**
  String get wsSaveLayoutAsDesc;

  /// No description provided for @wsSubLayoutHintExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. _Lyrics Drawer'**
  String get wsSubLayoutHintExample;

  /// No description provided for @wsLayoutHintExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. Desk Studio'**
  String get wsLayoutHintExample;

  /// No description provided for @wsSubLayoutToggle.
  ///
  /// In en, this message translates to:
  /// **'Sub-layout (_)'**
  String get wsSubLayoutToggle;

  /// No description provided for @wsSubLayoutToggleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prefix with \"_\" to group as a helper layout for Layout Buttons'**
  String get wsSubLayoutToggleSubtitle;

  /// No description provided for @wsSaveAsButton.
  ///
  /// In en, this message translates to:
  /// **'Save As'**
  String get wsSaveAsButton;

  /// No description provided for @finMixForYou.
  ///
  /// In en, this message translates to:
  /// **'For you'**
  String get finMixForYou;

  /// No description provided for @finMixFresh.
  ///
  /// In en, this message translates to:
  /// **'Fresh'**
  String get finMixFresh;

  /// No description provided for @finMixRewind.
  ///
  /// In en, this message translates to:
  /// **'Rewind'**
  String get finMixRewind;

  /// No description provided for @finMixDeepCuts.
  ///
  /// In en, this message translates to:
  /// **'Deep cuts'**
  String get finMixDeepCuts;

  /// No description provided for @finMixChillFocus.
  ///
  /// In en, this message translates to:
  /// **'Chill / Focus'**
  String get finMixChillFocus;

  /// No description provided for @finMixPlaysFavorites.
  ///
  /// In en, this message translates to:
  /// **'Plays & favorites'**
  String get finMixPlaysFavorites;

  /// No description provided for @finMixColdStart.
  ///
  /// In en, this message translates to:
  /// **'Cold-start mix'**
  String get finMixColdStart;

  /// No description provided for @finMixNewlyAddedPicks.
  ///
  /// In en, this message translates to:
  /// **'Newly added picks'**
  String get finMixNewlyAddedPicks;

  /// No description provided for @finMixMoodGenreBlend.
  ///
  /// In en, this message translates to:
  /// **'Mood & genre blend'**
  String get finMixMoodGenreBlend;

  /// No description provided for @finThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get finThemeDark;

  /// No description provided for @finThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get finThemeLight;

  /// No description provided for @finThemeAmoled.
  ///
  /// In en, this message translates to:
  /// **'AMOLED'**
  String get finThemeAmoled;

  /// No description provided for @finThemeMidnight.
  ///
  /// In en, this message translates to:
  /// **'Midnight'**
  String get finThemeMidnight;

  /// No description provided for @finThemeNordic.
  ///
  /// In en, this message translates to:
  /// **'Nordic'**
  String get finThemeNordic;

  /// No description provided for @finThemeEspresso.
  ///
  /// In en, this message translates to:
  /// **'Espresso'**
  String get finThemeEspresso;

  /// No description provided for @finThemeSakura.
  ///
  /// In en, this message translates to:
  /// **'Sakura'**
  String get finThemeSakura;

  /// No description provided for @finThemeForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get finThemeForest;

  /// No description provided for @finThemeMaterialYou.
  ///
  /// In en, this message translates to:
  /// **'Material You'**
  String get finThemeMaterialYou;

  /// No description provided for @finThemeMaterialYouAmoled.
  ///
  /// In en, this message translates to:
  /// **'Material You AMOLED'**
  String get finThemeMaterialYouAmoled;

  /// No description provided for @finThemeMaterialYouSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-follows system Material You / matugen / OS accent colors'**
  String get finThemeMaterialYouSubtitle;

  /// No description provided for @finThemeMaterialYouAmoledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'True-black AMOLED surfaces with live Material You / matugen / OS accent colors'**
  String get finThemeMaterialYouAmoledSubtitle;

  /// No description provided for @finAccentTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get finAccentTeal;

  /// No description provided for @finAccentGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get finAccentGreen;

  /// No description provided for @finAccentBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get finAccentBlue;

  /// No description provided for @finAccentPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get finAccentPurple;

  /// No description provided for @finAccentOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get finAccentOrange;

  /// No description provided for @finAccentPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get finAccentPink;

  /// No description provided for @finPlaybackCouldNotPlayNamed.
  ///
  /// In en, this message translates to:
  /// **'Could not play \"{name}\": {error}'**
  String finPlaybackCouldNotPlayNamed(String name, String error);

  /// No description provided for @finPlaybackCouldNotPlayAlbum.
  ///
  /// In en, this message translates to:
  /// **'Could not play album: {error}'**
  String finPlaybackCouldNotPlayAlbum(String error);

  /// No description provided for @finPlaybackCouldNotPlayPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Could not play playlist: {error}'**
  String finPlaybackCouldNotPlayPlaylist(String error);

  /// No description provided for @coreAShortcutSeekBack5s.
  ///
  /// In en, this message translates to:
  /// **'Seek -5s'**
  String get coreAShortcutSeekBack5s;

  /// No description provided for @coreAShortcutSeekForward5s.
  ///
  /// In en, this message translates to:
  /// **'Seek +5s'**
  String get coreAShortcutSeekForward5s;

  /// No description provided for @coreAShortcutSeekBack10s.
  ///
  /// In en, this message translates to:
  /// **'Seek -10s'**
  String get coreAShortcutSeekBack10s;

  /// No description provided for @coreAShortcutSeekForward10s.
  ///
  /// In en, this message translates to:
  /// **'Seek +10s'**
  String get coreAShortcutSeekForward10s;

  /// No description provided for @coreAShortcutVolumeUp.
  ///
  /// In en, this message translates to:
  /// **'Volume +5%'**
  String get coreAShortcutVolumeUp;

  /// No description provided for @coreAShortcutVolumeDown.
  ///
  /// In en, this message translates to:
  /// **'Volume -5%'**
  String get coreAShortcutVolumeDown;

  /// No description provided for @coreAShortcutToggleQueuePanel.
  ///
  /// In en, this message translates to:
  /// **'Toggle queue panel'**
  String get coreAShortcutToggleQueuePanel;

  /// No description provided for @coreAShortcutToggleExpandedPlayer.
  ///
  /// In en, this message translates to:
  /// **'Toggle expanded / fullscreen player'**
  String get coreAShortcutToggleExpandedPlayer;

  /// No description provided for @coreAShortcutCommandCenter.
  ///
  /// In en, this message translates to:
  /// **'Command Center / Search'**
  String get coreAShortcutCommandCenter;

  /// No description provided for @coreAShortcutStepBackPlayerView.
  ///
  /// In en, this message translates to:
  /// **'Step back player view'**
  String get coreAShortcutStepBackPlayerView;

  /// No description provided for @coreAUpdateDownloadAndRestart.
  ///
  /// In en, this message translates to:
  /// **'Download & Restart'**
  String get coreAUpdateDownloadAndRestart;

  /// No description provided for @coreAUpdateDownloadAndInstall.
  ///
  /// In en, this message translates to:
  /// **'Download & Install'**
  String get coreAUpdateDownloadAndInstall;

  /// No description provided for @coreAUpdateDownloadAndOpenDmg.
  ///
  /// In en, this message translates to:
  /// **'Download & Open DMG'**
  String get coreAUpdateDownloadAndOpenDmg;

  /// No description provided for @coreAUpdateViewRelease.
  ///
  /// In en, this message translates to:
  /// **'View Release'**
  String get coreAUpdateViewRelease;

  /// No description provided for @coreAUpdateReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get coreAUpdateReload;

  /// No description provided for @coreATrayNotPlaying.
  ///
  /// In en, this message translates to:
  /// **'Not Playing'**
  String get coreATrayNotPlaying;

  /// No description provided for @coreATrayAddToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to Favorites'**
  String get coreATrayAddToFavorites;

  /// No description provided for @coreATrayRemoveFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from Favorites'**
  String get coreATrayRemoveFromFavorites;

  /// No description provided for @coreATrayShowKikite.
  ///
  /// In en, this message translates to:
  /// **'Show Kikite'**
  String get coreATrayShowKikite;

  /// No description provided for @coreATrayHideKikite.
  ///
  /// In en, this message translates to:
  /// **'Hide Kikite'**
  String get coreATrayHideKikite;

  /// No description provided for @coreATrayQuit.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get coreATrayQuit;

  /// No description provided for @coreATrayTooltipDefault.
  ///
  /// In en, this message translates to:
  /// **'Kikite Music Player'**
  String get coreATrayTooltipDefault;

  /// No description provided for @coreBSessionLinuxDesktop.
  ///
  /// In en, this message translates to:
  /// **'Linux Desktop'**
  String get coreBSessionLinuxDesktop;

  /// No description provided for @coreBSessionWeb.
  ///
  /// In en, this message translates to:
  /// **'Web'**
  String get coreBSessionWeb;

  /// No description provided for @coreBSessionErrUnsupportedOrOffline.
  ///
  /// In en, this message translates to:
  /// **'Server does not support sessions or is offline.'**
  String get coreBSessionErrUnsupportedOrOffline;

  /// No description provided for @coreBSessionErrCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a 6-character session code.'**
  String get coreBSessionErrCodeRequired;

  /// No description provided for @coreBSessionErrDeviceOffline.
  ///
  /// In en, this message translates to:
  /// **'Device is offline.'**
  String get coreBSessionErrDeviceOffline;

  /// No description provided for @coreBSessionErrInvalidServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid server URL.'**
  String get coreBSessionErrInvalidServerUrl;

  /// No description provided for @coreBSessionErrInvalidGuestToken.
  ///
  /// In en, this message translates to:
  /// **'Server did not return a valid guest session token.'**
  String get coreBSessionErrInvalidGuestToken;

  /// No description provided for @coreBSessionErrNotFound.
  ///
  /// In en, this message translates to:
  /// **'Session not found.'**
  String get coreBSessionErrNotFound;

  /// No description provided for @coreBSessionErrNoControlPermission.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to control this session.'**
  String get coreBSessionErrNoControlPermission;

  /// No description provided for @coreBSessionErrPrivateOrUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This session is private or cannot be joined.'**
  String get coreBSessionErrPrivateOrUnavailable;

  /// No description provided for @coreBEqPresetFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get coreBEqPresetFlat;

  /// No description provided for @coreBEqPresetBassBoost.
  ///
  /// In en, this message translates to:
  /// **'Bass Boost'**
  String get coreBEqPresetBassBoost;

  /// No description provided for @coreBEqPresetVocal.
  ///
  /// In en, this message translates to:
  /// **'Vocal'**
  String get coreBEqPresetVocal;

  /// No description provided for @coreBEqPresetElectronic.
  ///
  /// In en, this message translates to:
  /// **'Electronic'**
  String get coreBEqPresetElectronic;

  /// No description provided for @coreBEqPresetRock.
  ///
  /// In en, this message translates to:
  /// **'Rock'**
  String get coreBEqPresetRock;

  /// No description provided for @coreBEqPresetAcoustic.
  ///
  /// In en, this message translates to:
  /// **'Acoustic'**
  String get coreBEqPresetAcoustic;

  /// No description provided for @coreBEqPresetLateNight.
  ///
  /// In en, this message translates to:
  /// **'Late Night'**
  String get coreBEqPresetLateNight;

  /// No description provided for @coreBSmartRuleAllTracks.
  ///
  /// In en, this message translates to:
  /// **'All tracks'**
  String get coreBSmartRuleAllTracks;

  /// No description provided for @coreBSmartRuleAnd.
  ///
  /// In en, this message translates to:
  /// **'AND'**
  String get coreBSmartRuleAnd;

  /// No description provided for @coreBSmartRuleOr.
  ///
  /// In en, this message translates to:
  /// **'OR'**
  String get coreBSmartRuleOr;

  /// No description provided for @coreBSmartFieldPlays.
  ///
  /// In en, this message translates to:
  /// **'plays'**
  String get coreBSmartFieldPlays;

  /// No description provided for @coreBSmartFieldNeverPlayed.
  ///
  /// In en, this message translates to:
  /// **'never played'**
  String get coreBSmartFieldNeverPlayed;

  /// No description provided for @coreBSmartFieldAddedWithinDays.
  ///
  /// In en, this message translates to:
  /// **'added within (days)'**
  String get coreBSmartFieldAddedWithinDays;

  /// No description provided for @coreBSmartFieldPlayedWithinDays.
  ///
  /// In en, this message translates to:
  /// **'played within (days)'**
  String get coreBSmartFieldPlayedWithinDays;

  /// No description provided for @coreBSmartFieldSampleRate.
  ///
  /// In en, this message translates to:
  /// **'sample rate'**
  String get coreBSmartFieldSampleRate;

  /// No description provided for @coreBSmartFieldBitDepth.
  ///
  /// In en, this message translates to:
  /// **'bit depth'**
  String get coreBSmartFieldBitDepth;

  /// No description provided for @coreBSmartFieldHasLyrics.
  ///
  /// In en, this message translates to:
  /// **'has lyrics'**
  String get coreBSmartFieldHasLyrics;

  /// No description provided for @coreBSmartFieldExplicit.
  ///
  /// In en, this message translates to:
  /// **'explicit'**
  String get coreBSmartFieldExplicit;

  /// No description provided for @coreBSmartFieldInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'in playlist'**
  String get coreBSmartFieldInPlaylist;

  /// No description provided for @coreBSmartFieldNotInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'not in playlist'**
  String get coreBSmartFieldNotInPlaylist;

  /// No description provided for @coreBSmartFieldLibrary.
  ///
  /// In en, this message translates to:
  /// **'library'**
  String get coreBSmartFieldLibrary;

  /// No description provided for @coreBSmartOpNotContains.
  ///
  /// In en, this message translates to:
  /// **'not contains'**
  String get coreBSmartOpNotContains;

  /// No description provided for @coreBMbOAuthReceivedTitle.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz login received'**
  String get coreBMbOAuthReceivedTitle;

  /// No description provided for @coreBMbOAuthFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz login could not be completed'**
  String get coreBMbOAuthFailedTitle;

  /// No description provided for @coreBMbOAuthReceivedDetail.
  ///
  /// In en, this message translates to:
  /// **'You can close this browser tab and return to Kikite.'**
  String get coreBMbOAuthReceivedDetail;

  /// No description provided for @coreBMbOAuthFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Please return to Kikite and try signing in again.'**
  String get coreBMbOAuthFailedDetail;

  /// No description provided for @coreBMbOAuthMissingStateOrCode.
  ///
  /// In en, this message translates to:
  /// **'Missing OAuth state or authorization code.'**
  String get coreBMbOAuthMissingStateOrCode;

  /// No description provided for @coreBMbOAuthErrConfigureClientId.
  ///
  /// In en, this message translates to:
  /// **'Configure a MetaBrainz OAuth Client ID first.'**
  String get coreBMbOAuthErrConfigureClientId;

  /// No description provided for @coreBMbOAuthErrNoClientId.
  ///
  /// In en, this message translates to:
  /// **'No MetaBrainz OAuth Client ID is configured. Register an Installed application on metabrainz.org and enter its Client ID.'**
  String get coreBMbOAuthErrNoClientId;

  /// No description provided for @coreBMbOAuthErrLoopbackListener.
  ///
  /// In en, this message translates to:
  /// **'Could not start a local loopback listener to receive the MusicBrainz login redirect.'**
  String get coreBMbOAuthErrLoopbackListener;

  /// No description provided for @coreBMbOAuthErrOpenBrowser.
  ///
  /// In en, this message translates to:
  /// **'Could not open the MusicBrainz login page in your browser.'**
  String get coreBMbOAuthErrOpenBrowser;

  /// No description provided for @coreBMbOAuthErrStateMismatch.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz login state verification failed. Please try again.'**
  String get coreBMbOAuthErrStateMismatch;

  /// No description provided for @coreBMbOAuthErrRejected.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz login rejected: {reason}'**
  String coreBMbOAuthErrRejected(String reason);

  /// No description provided for @coreBMbOAuthErrNoCode.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz did not return an authorization code.'**
  String get coreBMbOAuthErrNoCode;

  /// No description provided for @coreBMbOAuthErrTimedOut.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz login timed out waiting for browser approval.'**
  String get coreBMbOAuthErrTimedOut;

  /// No description provided for @coreBMbOAuthErrCancelled.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz login was cancelled.'**
  String get coreBMbOAuthErrCancelled;

  /// No description provided for @coreBMbOAuthErrTokenExchangeFailed.
  ///
  /// In en, this message translates to:
  /// **'Token exchange failed'**
  String get coreBMbOAuthErrTokenExchangeFailed;

  /// No description provided for @coreBMbOAuthErrUnexpectedTokenResp.
  ///
  /// In en, this message translates to:
  /// **'Unexpected response from MetaBrainz token endpoint.'**
  String get coreBMbOAuthErrUnexpectedTokenResp;

  /// No description provided for @coreBMbOAuthErrMissingTokens.
  ///
  /// In en, this message translates to:
  /// **'MetaBrainz token response was missing access or refresh token.'**
  String get coreBMbOAuthErrMissingTokens;

  /// No description provided for @coreBMbOAuthErrMissingAccessToken.
  ///
  /// In en, this message translates to:
  /// **'Missing MusicBrainz access token.'**
  String get coreBMbOAuthErrMissingAccessToken;

  /// No description provided for @coreBMbOAuthErrFetchProfileFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to fetch MusicBrainz account profile'**
  String get coreBMbOAuthErrFetchProfileFailed;

  /// No description provided for @coreBMbOAuthErrUnexpectedUserinfoResp.
  ///
  /// In en, this message translates to:
  /// **'Unexpected response from MetaBrainz userinfo endpoint.'**
  String get coreBMbOAuthErrUnexpectedUserinfoResp;

  /// No description provided for @coreBMbOAuthErrMissingUsername.
  ///
  /// In en, this message translates to:
  /// **'MetaBrainz userinfo response did not include a username.'**
  String get coreBMbOAuthErrMissingUsername;

  /// No description provided for @coreBMbOAuthErrRevokeFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not revoke MusicBrainz token'**
  String get coreBMbOAuthErrRevokeFailed;

  /// No description provided for @coreBMbOAuthErrHttpStatus.
  ///
  /// In en, this message translates to:
  /// **'{message} (HTTP {statusCode})'**
  String coreBMbOAuthErrHttpStatus(String message, int statusCode);

  /// No description provided for @coreCAutoForYou.
  ///
  /// In en, this message translates to:
  /// **'For You'**
  String get coreCAutoForYou;

  /// No description provided for @coreCAutoQuickPicks.
  ///
  /// In en, this message translates to:
  /// **'Quick Picks'**
  String get coreCAutoQuickPicks;

  /// No description provided for @coreCAutoStarredTracks.
  ///
  /// In en, this message translates to:
  /// **'Starred Tracks'**
  String get coreCAutoStarredTracks;

  /// No description provided for @coreCAutoYourFavoriteSongs.
  ///
  /// In en, this message translates to:
  /// **'Your favorite songs'**
  String get coreCAutoYourFavoriteSongs;

  /// No description provided for @coreCAutoShuffleAll.
  ///
  /// In en, this message translates to:
  /// **'Shuffle All'**
  String get coreCAutoShuffleAll;

  /// No description provided for @coreCAutoShuffleDownloads.
  ///
  /// In en, this message translates to:
  /// **'Shuffle Downloads'**
  String get coreCAutoShuffleDownloads;

  /// No description provided for @coreCAutoDownloadedAlbums.
  ///
  /// In en, this message translates to:
  /// **'Downloaded Albums'**
  String get coreCAutoDownloadedAlbums;

  /// No description provided for @coreCUnknownAlbum.
  ///
  /// In en, this message translates to:
  /// **'Unknown Album'**
  String get coreCUnknownAlbum;

  /// No description provided for @coreCCarPlayNoOfflineTracksYet.
  ///
  /// In en, this message translates to:
  /// **'No offline tracks yet'**
  String get coreCCarPlayNoOfflineTracksYet;

  /// No description provided for @coreCCarPlayDownloadedTracksCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 downloaded track} other{{count} downloaded tracks}}'**
  String coreCCarPlayDownloadedTracksCount(int count);

  /// No description provided for @coreCCarPlayTracksAvailableOffline.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track available offline} other{{count} tracks available offline}}'**
  String coreCCarPlayTracksAvailableOffline(int count);

  /// No description provided for @coreCCarPlayDailyOnzokuPicks.
  ///
  /// In en, this message translates to:
  /// **'Daily Onzoku picks'**
  String get coreCCarPlayDailyOnzokuPicks;

  /// No description provided for @coreCCarPlayInstantPersonalMix.
  ///
  /// In en, this message translates to:
  /// **'Instant personal mix'**
  String get coreCCarPlayInstantPersonalMix;

  /// No description provided for @coreCCarPlayInstantLibraryRadio.
  ///
  /// In en, this message translates to:
  /// **'Instant library radio'**
  String get coreCCarPlayInstantLibraryRadio;

  /// No description provided for @coreCCarPlayTracksReadyOffline.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track ready offline} other{{count} tracks ready offline}}'**
  String coreCCarPlayTracksReadyOffline(int count);

  /// No description provided for @coreCCarPlayQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get coreCCarPlayQuickActions;

  /// No description provided for @coreCCarPlayForYouEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect to your server or download music for offline listening.'**
  String get coreCCarPlayForYouEmptySubtitle;

  /// No description provided for @coreCCarPlayNoAlbums.
  ///
  /// In en, this message translates to:
  /// **'No Albums'**
  String get coreCCarPlayNoAlbums;

  /// No description provided for @coreCCarPlayNoAlbumsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your albums will appear here.'**
  String get coreCCarPlayNoAlbumsSubtitle;

  /// No description provided for @coreCCarPlayNoArtists.
  ///
  /// In en, this message translates to:
  /// **'No Artists'**
  String get coreCCarPlayNoArtists;

  /// No description provided for @coreCCarPlayNoArtistsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your artists will appear here.'**
  String get coreCCarPlayNoArtistsSubtitle;

  /// No description provided for @coreCCarPlayNoPlaylists.
  ///
  /// In en, this message translates to:
  /// **'No Playlists'**
  String get coreCCarPlayNoPlaylists;

  /// No description provided for @coreCCarPlayNoPlaylistsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your playlists will appear here.'**
  String get coreCCarPlayNoPlaylistsSubtitle;

  /// No description provided for @coreCCarPlayArtistNoAlbumsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No albums found for this artist.'**
  String get coreCCarPlayArtistNoAlbumsSubtitle;

  /// No description provided for @coreCCarPlayNoTracks.
  ///
  /// In en, this message translates to:
  /// **'No Tracks'**
  String get coreCCarPlayNoTracks;

  /// No description provided for @coreCCarPlayNoTracksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No tracks available to play.'**
  String get coreCCarPlayNoTracksSubtitle;

  /// No description provided for @coreCAutoShuffleDownloadsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play downloaded music in random order'**
  String get coreCAutoShuffleDownloadsSubtitle;

  /// No description provided for @coreCAutoQuickPicksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Daily mixes & recommendations'**
  String get coreCAutoQuickPicksSubtitle;

  /// No description provided for @coreCAutoShuffleAllSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play random songs from your library'**
  String get coreCAutoShuffleAllSubtitle;

  /// No description provided for @coreCAutoAvailableOffline.
  ///
  /// In en, this message translates to:
  /// **'Available offline'**
  String get coreCAutoAvailableOffline;

  /// No description provided for @coreCAutoShuffleAlbum.
  ///
  /// In en, this message translates to:
  /// **'Shuffle Album'**
  String get coreCAutoShuffleAlbum;

  /// No description provided for @coreCAutoShufflePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Shuffle Playlist'**
  String get coreCAutoShufflePlaylist;

  /// No description provided for @coreCMobileUnfavorite.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get coreCMobileUnfavorite;

  /// No description provided for @coreCMobileStartMix.
  ///
  /// In en, this message translates to:
  /// **'Start Mix'**
  String get coreCMobileStartMix;

  /// No description provided for @coreCMobileNotificationChannelName.
  ///
  /// In en, this message translates to:
  /// **'Kikite Playback'**
  String get coreCMobileNotificationChannelName;

  /// No description provided for @coreCMobileNotificationChannelDesc.
  ///
  /// In en, this message translates to:
  /// **'Media playback controls and lock screen controls'**
  String get coreCMobileNotificationChannelDesc;

  /// No description provided for @coreCErrServerUrlEmpty.
  ///
  /// In en, this message translates to:
  /// **'Server URL is empty'**
  String get coreCErrServerUrlEmpty;

  /// No description provided for @coreCErrInvalidServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Invalid server URL: {url}'**
  String coreCErrInvalidServerUrl(String url);

  /// No description provided for @coreCErrShareNotFound.
  ///
  /// In en, this message translates to:
  /// **'Share not found'**
  String get coreCErrShareNotFound;

  /// No description provided for @coreCErrRequestTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Request timed out'**
  String get coreCErrRequestTimedOut;

  /// No description provided for @coreCErrRequestTimedOutAfter30s.
  ///
  /// In en, this message translates to:
  /// **'Request timed out after 30s'**
  String get coreCErrRequestTimedOutAfter30s;

  /// No description provided for @coreCErrServerUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable: {error}'**
  String coreCErrServerUnreachable(String error);

  /// No description provided for @coreCErrNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Network error: {error}'**
  String coreCErrNetworkError(String error);

  /// No description provided for @coreCErrHttpFromServer.
  ///
  /// In en, this message translates to:
  /// **'HTTP {statusCode} from server'**
  String coreCErrHttpFromServer(int statusCode);

  /// No description provided for @coreCErrHttpAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'HTTP {statusCode} authentication failed'**
  String coreCErrHttpAuthFailed(int statusCode);

  /// No description provided for @coreCErrInvalidServerResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid server response: {error}'**
  String coreCErrInvalidServerResponse(String error);

  /// No description provided for @coreCErrMissingSubsonicEnvelope.
  ///
  /// In en, this message translates to:
  /// **'Missing subsonic-response envelope'**
  String get coreCErrMissingSubsonicEnvelope;

  /// No description provided for @coreCErrUnknownOpenSubsonic.
  ///
  /// In en, this message translates to:
  /// **'Unknown OpenSubsonic error'**
  String get coreCErrUnknownOpenSubsonic;

  /// No description provided for @coreCErrAlbumNotFound.
  ///
  /// In en, this message translates to:
  /// **'Album not found'**
  String get coreCErrAlbumNotFound;

  /// No description provided for @coreCErrArtistNotFound.
  ///
  /// In en, this message translates to:
  /// **'Artist not found'**
  String get coreCErrArtistNotFound;

  /// No description provided for @coreCErrPlaylistNotFound.
  ///
  /// In en, this message translates to:
  /// **'Playlist not found'**
  String get coreCErrPlaylistNotFound;

  /// No description provided for @coreCErrSongNotFound.
  ///
  /// In en, this message translates to:
  /// **'Song not found'**
  String get coreCErrSongNotFound;

  /// No description provided for @coreCErrShareCreationEmpty.
  ///
  /// In en, this message translates to:
  /// **'Share creation returned empty response'**
  String get coreCErrShareCreationEmpty;

  /// No description provided for @coreCErrUploadTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Upload timed out'**
  String get coreCErrUploadTimedOut;

  /// No description provided for @coreCErrUploadNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Upload network error: {error}'**
  String coreCErrUploadNetworkError(String error);

  /// No description provided for @coreCErrUploadError.
  ///
  /// In en, this message translates to:
  /// **'Upload error: {error}'**
  String coreCErrUploadError(String error);

  /// No description provided for @coreCErrServerNoUpload.
  ///
  /// In en, this message translates to:
  /// **'Server does not support upload.view'**
  String get coreCErrServerNoUpload;

  /// No description provided for @coreCErrUploadAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload authentication failed (HTTP {statusCode})'**
  String coreCErrUploadAuthFailed(int statusCode);

  /// No description provided for @coreCErrUploadTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Upload rejected: file too large (HTTP 413)'**
  String get coreCErrUploadTooLarge;

  /// No description provided for @coreCErrUploadFailedHttpFromServer.
  ///
  /// In en, this message translates to:
  /// **'Upload failed: HTTP {statusCode} from server'**
  String coreCErrUploadFailedHttpFromServer(int statusCode);

  /// No description provided for @coreCErrUploadFailedHttp.
  ///
  /// In en, this message translates to:
  /// **'Upload failed (HTTP {statusCode})'**
  String coreCErrUploadFailedHttp(int statusCode);

  /// No description provided for @coreCErrInvalidUploadResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid upload response: {error}'**
  String coreCErrInvalidUploadResponse(String error);

  /// No description provided for @coreCErrUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get coreCErrUploadFailed;

  /// No description provided for @coreCErrUploadBatchFinalizeTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Upload batch finalize timed out'**
  String get coreCErrUploadBatchFinalizeTimedOut;

  /// No description provided for @coreCErrUploadBatchFinalizeNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Upload batch finalize network error: {error}'**
  String coreCErrUploadBatchFinalizeNetworkError(String error);

  /// No description provided for @coreCErrUploadBatchFinalizeError.
  ///
  /// In en, this message translates to:
  /// **'Upload batch finalize error: {error}'**
  String coreCErrUploadBatchFinalizeError(String error);

  /// No description provided for @coreCErrUploadBatchFinalizeFailedHttp.
  ///
  /// In en, this message translates to:
  /// **'Upload batch finalize failed (HTTP {statusCode})'**
  String coreCErrUploadBatchFinalizeFailedHttp(int statusCode);

  /// No description provided for @coreCErrInvalidUploadBatchFinalizeResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid upload batch finalize response: {error}'**
  String coreCErrInvalidUploadBatchFinalizeResponse(String error);

  /// No description provided for @coreCErrUploadBatchFinalizeFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload batch finalize failed'**
  String get coreCErrUploadBatchFinalizeFailed;

  /// No description provided for @coreCErrNoKeyReturned.
  ///
  /// In en, this message translates to:
  /// **'No key returned'**
  String get coreCErrNoKeyReturned;

  /// No description provided for @coreCLabelLogDownload.
  ///
  /// In en, this message translates to:
  /// **'Log download'**
  String get coreCLabelLogDownload;

  /// No description provided for @coreCLabelPlaylistExport.
  ///
  /// In en, this message translates to:
  /// **'Playlist export'**
  String get coreCLabelPlaylistExport;

  /// No description provided for @coreCErrLabeledTimedOut.
  ///
  /// In en, this message translates to:
  /// **'{label} timed out'**
  String coreCErrLabeledTimedOut(String label);

  /// No description provided for @coreCErrLabeledNetworkError.
  ///
  /// In en, this message translates to:
  /// **'{label} network error: {error}'**
  String coreCErrLabeledNetworkError(String label, String error);

  /// No description provided for @coreCErrLabeledError.
  ///
  /// In en, this message translates to:
  /// **'{label} error: {error}'**
  String coreCErrLabeledError(String label, String error);

  /// No description provided for @coreCErrLabeledFailedHttp.
  ///
  /// In en, this message translates to:
  /// **'{label} failed (HTTP {statusCode})'**
  String coreCErrLabeledFailedHttp(String label, int statusCode);

  /// No description provided for @coreCErrLabeledAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'{label} authentication failed (HTTP {statusCode})'**
  String coreCErrLabeledAuthFailed(String label, int statusCode);

  /// No description provided for @coreCErrLocalEndpointUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Endpoint \"{endpoint}\" is not supported in Local Folders mode'**
  String coreCErrLocalEndpointUnsupported(String endpoint);

  /// No description provided for @coreCLocalUntitledPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Untitled Playlist'**
  String get coreCLocalUntitledPlaylist;

  /// No description provided for @coreCErrLocalReadPlaylistFile.
  ///
  /// In en, this message translates to:
  /// **'Unable to read playlist file \"{path}\": {error}'**
  String coreCErrLocalReadPlaylistFile(String path, String error);

  /// Accessibility label and tooltip for the explicit content badge.
  ///
  /// In en, this message translates to:
  /// **'Explicit'**
  String get explicitBadgeLabel;

  /// Field label for explicit content status in tag editors.
  ///
  /// In en, this message translates to:
  /// **'Explicit content'**
  String get tagEditorExplicitStatus;

  /// Unset explicit status option in tag editors.
  ///
  /// In en, this message translates to:
  /// **'Unset'**
  String get tagEditorExplicitUnset;

  /// Explicit status option in tag editors.
  ///
  /// In en, this message translates to:
  /// **'Explicit'**
  String get tagEditorExplicitExplicit;

  /// Clean status option in tag editors.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get tagEditorExplicitClean;

  /// Settings heading for Onzoku's automatic explicit song tagger.
  ///
  /// In en, this message translates to:
  /// **'Explicit song tagger'**
  String get setATagExplicitHeading;

  /// Explanation of Onzoku's automatic explicit song tagger.
  ///
  /// In en, this message translates to:
  /// **'Automatically detect explicit and clean tracks via Deezer and iTunes, update Onzoku\'s database, and optionally write EXPLICIT and ITUNESADVISORY tags to audio files.'**
  String get setATagExplicitDescription;

  /// Confirmation message when explicit tagger starts.
  ///
  /// In en, this message translates to:
  /// **'Explicit song tagger started.'**
  String get setATagExplicitStarted;

  /// Confirmation message when explicit tagger is cancelled.
  ///
  /// In en, this message translates to:
  /// **'Explicit song tagger cancelled.'**
  String get setATagExplicitCancelled;

  /// No description provided for @setATagExplicitStatExplicit.
  ///
  /// In en, this message translates to:
  /// **'{count} explicit'**
  String setATagExplicitStatExplicit(int count);

  /// No description provided for @setATagExplicitStatClean.
  ///
  /// In en, this message translates to:
  /// **'{count} clean'**
  String setATagExplicitStatClean(int count);

  /// No description provided for @setATagExplicitStatUntagged.
  ///
  /// In en, this message translates to:
  /// **'{count} untagged'**
  String setATagExplicitStatUntagged(int count);

  /// No description provided for @setATagExplicitProgressRunning.
  ///
  /// In en, this message translates to:
  /// **'Scanning {processed} / {total} tracks…'**
  String setATagExplicitProgressRunning(int processed, int total);

  /// No description provided for @setATagExplicitProgressDone.
  ///
  /// In en, this message translates to:
  /// **'Processed {processed} / {total} tracks'**
  String setATagExplicitProgressDone(int processed, int total);

  /// No description provided for @setATagExplicitRunSummary.
  ///
  /// In en, this message translates to:
  /// **'{explicit} explicit · {clean} clean · {notFound} unmatched'**
  String setATagExplicitRunSummary(int explicit, int clean, int notFound);

  /// Toggle title for writing explicit tags into audio files.
  ///
  /// In en, this message translates to:
  /// **'Write tags to audio files'**
  String get setATagExplicitWriteTagsTitle;

  /// Toggle subtitle for writing explicit tags into audio files.
  ///
  /// In en, this message translates to:
  /// **'Embed EXPLICIT and ITUNESADVISORY tags into audio files on disk'**
  String get setATagExplicitWriteTagsSubtitle;

  /// Toggle title for re-tagging tracks that already have an explicit/clean status.
  ///
  /// In en, this message translates to:
  /// **'Re-tag already tagged tracks'**
  String get setATagExplicitForceTitle;

  /// Toggle subtitle for re-tagging tracks that already have an explicit/clean status.
  ///
  /// In en, this message translates to:
  /// **'Re-check tracks that already have an explicit or clean tag'**
  String get setATagExplicitForceSubtitle;

  /// Button label to start the explicit song tagger.
  ///
  /// In en, this message translates to:
  /// **'Run explicit tagger'**
  String get setATagExplicitRunButton;

  /// Button label to stop an active explicit song tagger run.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get setATagExplicitStopButton;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'ja',
    'ko',
    'pt',
    'ru',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.countryCode) {
          case 'TW':
            return AppLocalizationsZhTw();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
