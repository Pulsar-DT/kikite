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
  /// **'Requests exclusive hardware access via mpv audio-exclusive'**
  String get eqExclusiveModeSubtitle;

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
