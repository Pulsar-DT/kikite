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
