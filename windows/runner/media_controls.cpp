#include "media_controls.h"

#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <atomic>
#include <cctype>
#include <cstdint>
#include <memory>
#include <mutex>
#include <string>
#include <variant>

#if defined(__has_include)
#if __has_include(<systemmediatransportcontrolsinterop.h>) && \
    __has_include(<windows.media.h>) && \
    __has_include(<windows.foundation.h>) && \
    __has_include(<windows.storage.h>) && \
    __has_include(<windows.storage.streams.h>) && \
    __has_include(<wrl.h>) && \
    __has_include(<wrl/event.h>) && \
    __has_include(<wrl/wrappers/corewrappers.h>) && \
    __has_include(<roapi.h>) && \
    __has_include(<winstring.h>)
#define KIKITE_HAS_WINRT_SMTC 1
#endif
#endif

#if defined(KIKITE_HAS_WINRT_SMTC)
#include <roapi.h>
#include <systemmediatransportcontrolsinterop.h>
#include <windows.foundation.h>
#include <windows.media.h>
#include <windows.storage.h>
#include <windows.storage.streams.h>
#include <winstring.h>
#include <wrl.h>
#include <wrl/event.h>
#include <wrl/wrappers/corewrappers.h>
#endif

namespace {

enum class MediaCommandId : WPARAM {
  kPlay = 1,
  kPause = 2,
  kStop = 3,
  kNext = 4,
  kPrevious = 5,
};

#if defined(KIKITE_HAS_WINRT_SMTC)
constexpr int64_t kTicksPerMillisecond = 10000LL;

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  const int required = MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (required <= 0) return std::wstring();
  std::wstring wide(static_cast<size_t>(required), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                      wide.data(), required);
  return wide;
}

std::string GetStringArg(const flutter::EncodableMap& map, const char* key) {
  auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) return std::string();
  if (const auto* val = std::get_if<std::string>(&it->second)) {
    return *val;
  }
  return std::string();
}

bool GetBoolArg(const flutter::EncodableMap& map, const char* key) {
  auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) return false;
  if (const auto* val = std::get_if<bool>(&it->second)) {
    return *val;
  }
  return false;
}

int64_t GetInt64Arg(const flutter::EncodableMap& map, const char* key) {
  auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) return 0;
  if (const auto* val = std::get_if<int64_t>(&it->second)) {
    return *val;
  }
  if (const auto* val = std::get_if<int32_t>(&it->second)) {
    return static_cast<int64_t>(*val);
  }
  if (const auto* val = std::get_if<double>(&it->second)) {
    return static_cast<int64_t>(*val);
  }
  return 0;
}

bool StartsWithCaseInsensitive(const std::string& s, const char* prefix) {
  size_t i = 0;
  while (prefix[i] != '\0') {
    if (i >= s.size()) return false;
    if (std::tolower(static_cast<unsigned char>(s[i])) !=
        std::tolower(static_cast<unsigned char>(prefix[i]))) {
      return false;
    }
    ++i;
  }
  return true;
}

bool IsHttpUrl(const std::string& url) {
  return StartsWithCaseInsensitive(url, "http://") ||
         StartsWithCaseInsensitive(url, "https://");
}

int HexDigitValue(char c) {
  if (c >= '0' && c <= '9') return c - '0';
  if (c >= 'a' && c <= 'f') return c - 'a' + 10;
  if (c >= 'A' && c <= 'F') return c - 'A' + 10;
  return -1;
}

std::string PercentDecodeUtf8(const std::string& input) {
  std::string out;
  out.reserve(input.size());
  for (size_t i = 0; i < input.size(); ++i) {
    if (input[i] == '%' && i + 2 < input.size()) {
      const int hi = HexDigitValue(input[i + 1]);
      const int lo = HexDigitValue(input[i + 2]);
      if (hi >= 0 && lo >= 0) {
        out.push_back(static_cast<char>((hi << 4) | lo));
        i += 2;
        continue;
      }
    }
    out.push_back(input[i]);
  }
  return out;
}

std::wstring FileUrlOrPathToWindowsPath(const std::string& raw) {
  std::string path = raw;
  if (StartsWithCaseInsensitive(path, "file://")) {
    path = path.substr(7);
    if (StartsWithCaseInsensitive(path, "localhost/")) {
      path = path.substr(9);
    }
    if (path.size() >= 3 && path[0] == '/' &&
        std::isalpha(static_cast<unsigned char>(path[1])) && path[2] == ':') {
      path = path.substr(1);
    } else if (!path.empty() && path[0] != '/') {
      path = "\\\\" + path;
    }
    path = PercentDecodeUtf8(path);
  }
  std::replace(path.begin(), path.end(), '/', '\\');
  return Utf8ToWide(path);
}

struct AsyncBridge {
  std::mutex mutex;
  HWND hwnd = nullptr;
  std::atomic<bool> disposed{false};
  std::atomic<int64_t> pending_seek_ms{-1};
  std::atomic<int> pending_shuffle{-1};
  std::atomic<int> pending_repeat{-1};
  uint64_t art_gen = 0;
  uint64_t pending_thumb_gen = 0;
  Microsoft::WRL::ComPtr<
      ABI::Windows::Storage::Streams::IRandomAccessStreamReference>
      pending_thumb;
};
#endif

}  // namespace

struct WindowsMediaControls::Impl {
  HWND hwnd = nullptr;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel;
  bool disposed = false;

#if defined(KIKITE_HAS_WINRT_SMTC)
  Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControls>
      smtc;
  EventRegistrationToken button_token{};
  EventRegistrationToken seek_token{};
  EventRegistrationToken shuffle_token{};
  EventRegistrationToken repeat_token{};
  bool has_button_token = false;
  bool has_seek_token = false;
  bool has_shuffle_token = false;
  bool has_repeat_token = false;
  std::shared_ptr<AsyncBridge> bridge = std::make_shared<AsyncBridge>();
  std::string last_art_url;
#endif

  void Init(HWND target_hwnd, flutter::BinaryMessenger* messenger) {
    hwnd = target_hwnd;
#if defined(KIKITE_HAS_WINRT_SMTC)
    {
      std::lock_guard<std::mutex> lock(bridge->mutex);
      bridge->hwnd = target_hwnd;
    }
#endif
    if (messenger == nullptr) return;

    channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
        messenger, "kikite/media_controls",
        &flutter::StandardMethodCodec::GetInstance());

#if defined(KIKITE_HAS_WINRT_SMTC)
    InitSmtc();
#endif

    channel->SetMethodCallHandler(
        [this](const flutter::MethodCall<flutter::EncodableValue>& call,
               std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                   result) {
          const std::string& method = call.method_name();
          if (method == "updateMetadata") {
            if (call.arguments() != nullptr) {
              if (const auto* map =
                      std::get_if<flutter::EncodableMap>(call.arguments())) {
                UpdateMetadata(*map);
              }
            }
            result->Success(flutter::EncodableValue(true));
          } else if (method == "clear") {
            Clear();
            result->Success(flutter::EncodableValue(true));
          } else {
            result->NotImplemented();
          }
        });
  }

#if defined(KIKITE_HAS_WINRT_SMTC)
  void InitSmtc() {
    if (hwnd == nullptr) return;

    Microsoft::WRL::ComPtr<ISystemMediaTransportControlsInterop> interop;
    HRESULT hr = RoGetActivationFactory(
        Microsoft::WRL::Wrappers::HStringReference(
            RuntimeClass_Windows_Media_SystemMediaTransportControls)
            .Get(),
        IID_PPV_ARGS(&interop));
    if (FAILED(hr) || !interop) return;

    hr = interop->GetForWindow(hwnd, IID_PPV_ARGS(&smtc));
    if (FAILED(hr) || !smtc) {
      smtc.Reset();
      return;
    }

    smtc->put_IsEnabled(TRUE);
    smtc->put_IsPlayEnabled(TRUE);
    smtc->put_IsPauseEnabled(TRUE);
    smtc->put_IsStopEnabled(TRUE);
    smtc->put_IsNextEnabled(TRUE);
    smtc->put_IsPreviousEnabled(TRUE);
    smtc->put_PlaybackStatus(
        ABI::Windows::Media::MediaPlaybackStatus_Closed);

    std::weak_ptr<AsyncBridge> weak_bridge = bridge;
    auto handler = Microsoft::WRL::Callback<
        ABI::Windows::Foundation::ITypedEventHandler<
            ABI::Windows::Media::SystemMediaTransportControls*,
            ABI::Windows::Media::
                SystemMediaTransportControlsButtonPressedEventArgs*>>(
        [weak_bridge](
            ABI::Windows::Media::ISystemMediaTransportControls*,
            ABI::Windows::Media::
                ISystemMediaTransportControlsButtonPressedEventArgs* args)
            -> HRESULT {
          if (args == nullptr) return S_OK;
          ABI::Windows::Media::SystemMediaTransportControlsButton button;
          if (FAILED(args->get_Button(&button))) return S_OK;

          MediaCommandId cmd{};
          switch (button) {
            case ABI::Windows::Media::
                SystemMediaTransportControlsButton_Play:
              cmd = MediaCommandId::kPlay;
              break;
            case ABI::Windows::Media::
                SystemMediaTransportControlsButton_Pause:
              cmd = MediaCommandId::kPause;
              break;
            case ABI::Windows::Media::
                SystemMediaTransportControlsButton_Stop:
              cmd = MediaCommandId::kStop;
              break;
            case ABI::Windows::Media::
                SystemMediaTransportControlsButton_Next:
              cmd = MediaCommandId::kNext;
              break;
            case ABI::Windows::Media::
                SystemMediaTransportControlsButton_Previous:
              cmd = MediaCommandId::kPrevious;
              break;
            default:
              return S_OK;
          }
          auto locked_bridge = weak_bridge.lock();
          if (!locked_bridge || locked_bridge->disposed.load()) {
            return S_OK;
          }
          HWND post_hwnd = nullptr;
          {
            std::lock_guard<std::mutex> lock(locked_bridge->mutex);
            if (locked_bridge->disposed.load() ||
                locked_bridge->hwnd == nullptr) {
              return S_OK;
            }
            post_hwnd = locked_bridge->hwnd;
          }
          PostMessage(post_hwnd, kMediaControlCommandMessage,
                      static_cast<WPARAM>(cmd), 0);
          return S_OK;
        });

    if (SUCCEEDED(smtc->add_ButtonPressed(handler.Get(), &button_token))) {
      has_button_token = true;
    }

    Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControls2>
        smtc2;
    if (SUCCEEDED(smtc.As(&smtc2)) && smtc2) {
      auto seek_handler = Microsoft::WRL::Callback<
          ABI::Windows::Foundation::ITypedEventHandler<
              ABI::Windows::Media::SystemMediaTransportControls*,
              ABI::Windows::Media::
                  PlaybackPositionChangeRequestedEventArgs*>>(
          [weak_bridge](
              ABI::Windows::Media::ISystemMediaTransportControls*,
              ABI::Windows::Media::
                  IPlaybackPositionChangeRequestedEventArgs* args) -> HRESULT {
            if (args == nullptr) return S_OK;
            ABI::Windows::Foundation::TimeSpan requested{};
            if (FAILED(args->get_RequestedPlaybackPosition(&requested))) {
              return S_OK;
            }
            const int64_t ms = requested.Duration > 0
                                   ? (requested.Duration / kTicksPerMillisecond)
                                   : 0;
            auto locked_bridge = weak_bridge.lock();
            if (!locked_bridge || locked_bridge->disposed.load()) {
              return S_OK;
            }
            HWND post_hwnd = nullptr;
            {
              std::lock_guard<std::mutex> lock(locked_bridge->mutex);
              if (locked_bridge->disposed.load() ||
                  locked_bridge->hwnd == nullptr) {
                return S_OK;
              }
              locked_bridge->pending_seek_ms.store(ms);
              post_hwnd = locked_bridge->hwnd;
            }
            PostMessage(post_hwnd, kMediaControlSeekMessage, 0, 0);
            return S_OK;
          });
      if (SUCCEEDED(smtc2->add_PlaybackPositionChangeRequested(
              seek_handler.Get(), &seek_token))) {
        has_seek_token = true;
      }

      auto shuffle_handler = Microsoft::WRL::Callback<
          ABI::Windows::Foundation::ITypedEventHandler<
              ABI::Windows::Media::SystemMediaTransportControls*,
              ABI::Windows::Media::ShuffleEnabledChangeRequestedEventArgs*>>(
          [weak_bridge](
              ABI::Windows::Media::ISystemMediaTransportControls*,
              ABI::Windows::Media::IShuffleEnabledChangeRequestedEventArgs*
                  args) -> HRESULT {
            if (args == nullptr) return S_OK;
            boolean requested = FALSE;
            if (FAILED(args->get_RequestedShuffleEnabled(&requested))) {
              return S_OK;
            }
            auto locked_bridge = weak_bridge.lock();
            if (!locked_bridge || locked_bridge->disposed.load()) {
              return S_OK;
            }
            HWND post_hwnd = nullptr;
            {
              std::lock_guard<std::mutex> lock(locked_bridge->mutex);
              if (locked_bridge->disposed.load() ||
                  locked_bridge->hwnd == nullptr) {
                return S_OK;
              }
              locked_bridge->pending_shuffle.store(requested ? 1 : 0);
              post_hwnd = locked_bridge->hwnd;
            }
            PostMessage(post_hwnd, kMediaControlShuffleMessage, 0, 0);
            return S_OK;
          });
      if (SUCCEEDED(smtc2->add_ShuffleEnabledChangeRequested(
              shuffle_handler.Get(), &shuffle_token))) {
        has_shuffle_token = true;
      }

      auto repeat_handler = Microsoft::WRL::Callback<
          ABI::Windows::Foundation::ITypedEventHandler<
              ABI::Windows::Media::SystemMediaTransportControls*,
              ABI::Windows::Media::AutoRepeatModeChangeRequestedEventArgs*>>(
          [weak_bridge](
              ABI::Windows::Media::ISystemMediaTransportControls*,
              ABI::Windows::Media::IAutoRepeatModeChangeRequestedEventArgs*
                  args) -> HRESULT {
            if (args == nullptr) return S_OK;
            ABI::Windows::Media::MediaPlaybackAutoRepeatMode requested =
                ABI::Windows::Media::MediaPlaybackAutoRepeatMode_None;
            if (FAILED(args->get_RequestedAutoRepeatMode(&requested))) {
              return S_OK;
            }
            int mapped = 0;
            if (requested ==
                ABI::Windows::Media::MediaPlaybackAutoRepeatMode_Track) {
              mapped = 1;
            } else if (requested ==
                       ABI::Windows::Media::MediaPlaybackAutoRepeatMode_List) {
              mapped = 2;
            }
            auto locked_bridge = weak_bridge.lock();
            if (!locked_bridge || locked_bridge->disposed.load()) {
              return S_OK;
            }
            HWND post_hwnd = nullptr;
            {
              std::lock_guard<std::mutex> lock(locked_bridge->mutex);
              if (locked_bridge->disposed.load() ||
                  locked_bridge->hwnd == nullptr) {
                return S_OK;
              }
              locked_bridge->pending_repeat.store(mapped);
              post_hwnd = locked_bridge->hwnd;
            }
            PostMessage(post_hwnd, kMediaControlRepeatMessage, 0, 0);
            return S_OK;
          });
      if (SUCCEEDED(smtc2->add_AutoRepeatModeChangeRequested(
              repeat_handler.Get(), &repeat_token))) {
        has_repeat_token = true;
      }
    }
  }

  void UpdateTimeline(int64_t duration_ms, int64_t position_ms) {
    if (!smtc) return;
    Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControls2>
        smtc2;
    if (FAILED(smtc.As(&smtc2)) || !smtc2) return;

    Microsoft::WRL::ComPtr<IInspectable> insp;
    HRESULT hr = RoActivateInstance(
        Microsoft::WRL::Wrappers::HStringReference(
            RuntimeClass_Windows_Media_SystemMediaTransportControlsTimelineProperties)
            .Get(),
        &insp);
    if (FAILED(hr) || !insp) return;

    Microsoft::WRL::ComPtr<
        ABI::Windows::Media::ISystemMediaTransportControlsTimelineProperties>
        timeline;
    if (FAILED(insp.As(&timeline)) || !timeline) return;

    const int64_t safe_dur = duration_ms > 0 ? duration_ms : 0;
    const int64_t safe_pos =
        safe_dur > 0 ? std::clamp<int64_t>(position_ms, 0, safe_dur) : 0;
    timeline->put_StartTime(ABI::Windows::Foundation::TimeSpan{0});
    timeline->put_EndTime(
        ABI::Windows::Foundation::TimeSpan{safe_dur * kTicksPerMillisecond});
    timeline->put_MinSeekTime(ABI::Windows::Foundation::TimeSpan{0});
    timeline->put_MaxSeekTime(
        ABI::Windows::Foundation::TimeSpan{safe_dur * kTicksPerMillisecond});
    timeline->put_Position(
        ABI::Windows::Foundation::TimeSpan{safe_pos * kTicksPerMillisecond});
    smtc2->UpdateTimelineProperties(timeline.Get());
  }

  void ApplyArtwork(
      const std::string& art_url,
      ABI::Windows::Media::ISystemMediaTransportControlsDisplayUpdater*
          updater) {
    if (updater == nullptr || art_url == last_art_url) {
      return;
    }
    last_art_url = art_url;

    uint64_t gen = 0;
    {
      std::lock_guard<std::mutex> lock(bridge->mutex);
      gen = ++bridge->art_gen;
      bridge->pending_thumb.Reset();
      bridge->pending_thumb_gen = 0;
    }

    if (art_url.empty()) {
      updater->put_Thumbnail(nullptr);
      return;
    }

    if (IsHttpUrl(art_url)) {
      const std::wstring wide_url = Utf8ToWide(art_url);
      if (wide_url.empty()) {
        updater->put_Thumbnail(nullptr);
        return;
      }
      Microsoft::WRL::ComPtr<ABI::Windows::Foundation::IUriRuntimeClassFactory>
          uri_factory;
      HRESULT hr = RoGetActivationFactory(
          Microsoft::WRL::Wrappers::HStringReference(
              RuntimeClass_Windows_Foundation_Uri)
              .Get(),
          IID_PPV_ARGS(&uri_factory));
      if (FAILED(hr) || !uri_factory) return;

      Microsoft::WRL::Wrappers::HString h_uri;
      if (FAILED(h_uri.Set(wide_url.c_str(),
                           static_cast<UINT32>(wide_url.size())))) {
        return;
      }
      Microsoft::WRL::ComPtr<ABI::Windows::Foundation::IUriRuntimeClass>
          winrt_uri;
      if (FAILED(uri_factory->CreateUri(h_uri.Get(), &winrt_uri)) ||
          !winrt_uri) {
        return;
      }

      Microsoft::WRL::ComPtr<
          ABI::Windows::Storage::Streams::IRandomAccessStreamReferenceStatics>
          ras_statics;
      hr = RoGetActivationFactory(
          Microsoft::WRL::Wrappers::HStringReference(
              RuntimeClass_Windows_Storage_Streams_RandomAccessStreamReference)
              .Get(),
          IID_PPV_ARGS(&ras_statics));
      if (FAILED(hr) || !ras_statics) return;

      Microsoft::WRL::ComPtr<
          ABI::Windows::Storage::Streams::IRandomAccessStreamReference>
          thumb_ref;
      if (SUCCEEDED(ras_statics->CreateFromUri(winrt_uri.Get(), &thumb_ref)) &&
          thumb_ref) {
        updater->put_Thumbnail(thumb_ref.Get());
      }
      return;
    }

    // Local file path or file:// URI: resolve asynchronously via StorageFile.
    updater->put_Thumbnail(nullptr);
    const std::wstring wide_path = FileUrlOrPathToWindowsPath(art_url);
    if (wide_path.empty()) return;

    Microsoft::WRL::ComPtr<ABI::Windows::Storage::IStorageFileStatics>
        storage_statics;
    HRESULT hr = RoGetActivationFactory(
        Microsoft::WRL::Wrappers::HStringReference(
            RuntimeClass_Windows_Storage_StorageFile)
            .Get(),
        IID_PPV_ARGS(&storage_statics));
    if (FAILED(hr) || !storage_statics) return;

    Microsoft::WRL::Wrappers::HString h_path;
    if (FAILED(h_path.Set(wide_path.c_str(),
                          static_cast<UINT32>(wide_path.size())))) {
      return;
    }

    Microsoft::WRL::ComPtr<
        ABI::Windows::Foundation::IAsyncOperation<
            ABI::Windows::Storage::StorageFile*>>
        async_op;
    if (FAILED(storage_statics->GetFileFromPathAsync(h_path.Get(),
                                                     &async_op)) ||
        !async_op) {
      return;
    }

    std::weak_ptr<AsyncBridge> weak_bridge = bridge;
    auto completed = Microsoft::WRL::Callback<
        ABI::Windows::Foundation::IAsyncOperationCompletedHandler<
            ABI::Windows::Storage::StorageFile*>>(
        [weak_bridge, gen](
            ABI::Windows::Foundation::IAsyncOperation<
                ABI::Windows::Storage::StorageFile*>* op,
            ABI::Windows::Foundation::AsyncStatus status) -> HRESULT {
          if (status != ABI::Windows::Foundation::AsyncStatus::Completed ||
              op == nullptr) {
            return S_OK;
          }
          auto locked_bridge = weak_bridge.lock();
          if (!locked_bridge || locked_bridge->disposed.load()) {
            return S_OK;
          }
          Microsoft::WRL::ComPtr<ABI::Windows::Storage::IStorageFile> file;
          if (FAILED(op->GetResults(&file)) || !file) {
            return S_OK;
          }
          Microsoft::WRL::ComPtr<
              ABI::Windows::Storage::Streams::IRandomAccessStreamReferenceStatics>
              ras_statics;
          HRESULT ras_hr = RoGetActivationFactory(
              Microsoft::WRL::Wrappers::HStringReference(
                  RuntimeClass_Windows_Storage_Streams_RandomAccessStreamReference)
                  .Get(),
              IID_PPV_ARGS(&ras_statics));
          if (FAILED(ras_hr) || !ras_statics) {
            return S_OK;
          }
          Microsoft::WRL::ComPtr<
              ABI::Windows::Storage::Streams::IRandomAccessStreamReference>
              thumb_ref;
          if (FAILED(ras_statics->CreateFromFile(file.Get(), &thumb_ref)) ||
              !thumb_ref) {
            return S_OK;
          }
          HWND post_hwnd = nullptr;
          {
            std::lock_guard<std::mutex> lock(locked_bridge->mutex);
            if (locked_bridge->disposed.load() ||
                locked_bridge->art_gen != gen ||
                locked_bridge->hwnd == nullptr) {
              return S_OK;
            }
            locked_bridge->pending_thumb = thumb_ref;
            locked_bridge->pending_thumb_gen = gen;
            post_hwnd = locked_bridge->hwnd;
          }
          PostMessage(post_hwnd, kMediaControlArtworkMessage,
                      static_cast<WPARAM>(gen), 0);
          return S_OK;
        });
    async_op->put_Completed(completed.Get());
  }
#endif

  void UpdateMetadata(const flutter::EncodableMap& args) {
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (!smtc) return;

    const bool has_track = GetBoolArg(args, "hasTrack");
    if (!has_track) {
      Clear();
      return;
    }

    const bool playing = GetBoolArg(args, "playing");
    smtc->put_PlaybackStatus(
        playing ? ABI::Windows::Media::MediaPlaybackStatus_Playing
                : ABI::Windows::Media::MediaPlaybackStatus_Paused);

    const int64_t duration_ms = GetInt64Arg(args, "durationMs");
    const int64_t position_ms = GetInt64Arg(args, "positionMs");
    UpdateTimeline(duration_ms, position_ms);

    Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControls2>
        smtc2;
    if (SUCCEEDED(smtc.As(&smtc2)) && smtc2) {
      const bool shuffled = GetBoolArg(args, "shuffled");
      smtc2->put_ShuffleEnabled(shuffled ? TRUE : FALSE);
      const std::string repeat_mode = GetStringArg(args, "repeatMode");
      ABI::Windows::Media::MediaPlaybackAutoRepeatMode win_repeat =
          ABI::Windows::Media::MediaPlaybackAutoRepeatMode_None;
      if (repeat_mode == "Track") {
        win_repeat = ABI::Windows::Media::MediaPlaybackAutoRepeatMode_Track;
      } else if (repeat_mode == "Playlist") {
        win_repeat = ABI::Windows::Media::MediaPlaybackAutoRepeatMode_List;
      }
      smtc2->put_AutoRepeatMode(win_repeat);
    }

    Microsoft::WRL::ComPtr<
        ABI::Windows::Media::ISystemMediaTransportControlsDisplayUpdater>
        updater;
    if (FAILED(smtc->get_DisplayUpdater(&updater)) || !updater) return;

    updater->put_Type(ABI::Windows::Media::MediaPlaybackType_Music);

    Microsoft::WRL::ComPtr<ABI::Windows::Media::IMusicDisplayProperties>
        music_props;
    if (SUCCEEDED(updater->get_MusicProperties(&music_props)) && music_props) {
      const std::wstring title = Utf8ToWide(GetStringArg(args, "title"));
      const std::wstring artist = Utf8ToWide(GetStringArg(args, "artist"));
      const std::wstring album = Utf8ToWide(GetStringArg(args, "album"));

      Microsoft::WRL::Wrappers::HString h_title;
      Microsoft::WRL::Wrappers::HString h_artist;
      Microsoft::WRL::Wrappers::HString h_album;
      if (SUCCEEDED(h_title.Set(title.c_str(),
                                static_cast<UINT32>(title.size())))) {
        music_props->put_Title(h_title.Get());
      }
      if (SUCCEEDED(h_artist.Set(artist.c_str(),
                                 static_cast<UINT32>(artist.size())))) {
        music_props->put_Artist(h_artist.Get());
      }
      if (SUCCEEDED(h_album.Set(album.c_str(),
                                static_cast<UINT32>(album.size())))) {
        Microsoft::WRL::ComPtr<ABI::Windows::Media::IMusicDisplayProperties2>
            music_props2;
        if (SUCCEEDED(music_props.As(&music_props2)) && music_props2) {
          music_props2->put_AlbumTitle(h_album.Get());
        }
      }
    }

    ApplyArtwork(GetStringArg(args, "artUrl"), updater.Get());
    updater->Update();
#else
    (void)args;
#endif
  }

  void Clear() {
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (!smtc) return;
    last_art_url.clear();
    {
      std::lock_guard<std::mutex> lock(bridge->mutex);
      ++bridge->art_gen;
      bridge->pending_thumb.Reset();
      bridge->pending_thumb_gen = 0;
    }
    UpdateTimeline(0, 0);
    Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControls2>
        smtc2;
    if (SUCCEEDED(smtc.As(&smtc2)) && smtc2) {
      smtc2->put_ShuffleEnabled(FALSE);
      smtc2->put_AutoRepeatMode(
          ABI::Windows::Media::MediaPlaybackAutoRepeatMode_None);
    }
    smtc->put_PlaybackStatus(
        ABI::Windows::Media::MediaPlaybackStatus_Stopped);
    Microsoft::WRL::ComPtr<
        ABI::Windows::Media::ISystemMediaTransportControlsDisplayUpdater>
        updater;
    if (SUCCEEDED(smtc->get_DisplayUpdater(&updater)) && updater) {
      updater->ClearAll();
      updater->Update();
    }
#endif
  }

  void HandlePostedCommand(WPARAM wparam) {
    if (disposed || !channel) return;
    const char* method = nullptr;
    switch (static_cast<MediaCommandId>(wparam)) {
      case MediaCommandId::kPlay:
        method = "play";
        break;
      case MediaCommandId::kPause:
        method = "pause";
        break;
      case MediaCommandId::kStop:
        method = "stop";
        break;
      case MediaCommandId::kNext:
        method = "next";
        break;
      case MediaCommandId::kPrevious:
        method = "previous";
        break;
      default:
        return;
    }
    channel->InvokeMethod(method, nullptr);
  }

  void HandlePostedSeek() {
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (disposed || !channel || !bridge) return;
    const int64_t ms = bridge->pending_seek_ms.exchange(-1);
    if (ms < 0) return;
    channel->InvokeMethod("seek", std::make_unique<flutter::EncodableValue>(ms));
#endif
  }

  void HandlePostedArtwork(WPARAM wparam) {
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (disposed || !smtc || !bridge) return;
    const uint64_t gen = static_cast<uint64_t>(wparam);
    Microsoft::WRL::ComPtr<
        ABI::Windows::Storage::Streams::IRandomAccessStreamReference>
        thumb_ref;
    {
      std::lock_guard<std::mutex> lock(bridge->mutex);
      if (bridge->disposed.load() || bridge->art_gen != gen ||
          bridge->pending_thumb_gen != gen || !bridge->pending_thumb) {
        return;
      }
      thumb_ref = std::move(bridge->pending_thumb);
      bridge->pending_thumb_gen = 0;
    }
    Microsoft::WRL::ComPtr<
        ABI::Windows::Media::ISystemMediaTransportControlsDisplayUpdater>
        updater;
    if (SUCCEEDED(smtc->get_DisplayUpdater(&updater)) && updater) {
      updater->put_Thumbnail(thumb_ref.Get());
      updater->Update();
    }
#else
    (void)wparam;
#endif
  }

  void HandlePostedShuffle() {
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (disposed || !channel || !bridge) return;
    const int val = bridge->pending_shuffle.exchange(-1);
    if (val < 0) return;
    channel->InvokeMethod("setShuffle",
                          std::make_unique<flutter::EncodableValue>(val != 0));
#endif
  }

  void HandlePostedRepeat() {
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (disposed || !channel || !bridge) return;
    const int val = bridge->pending_repeat.exchange(-1);
    if (val < 0) return;
    const char* mode = "None";
    if (val == 1) {
      mode = "Track";
    } else if (val == 2) {
      mode = "Playlist";
    }
    channel->InvokeMethod("setRepeatMode",
                          std::make_unique<flutter::EncodableValue>(mode));
#endif
  }

  void Dispose() {
    if (disposed) return;
    disposed = true;
    if (channel) {
      channel->SetMethodCallHandler(nullptr);
      channel.reset();
    }
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (bridge) {
      bridge->disposed.store(true);
      std::lock_guard<std::mutex> lock(bridge->mutex);
      bridge->hwnd = nullptr;
      bridge->pending_thumb.Reset();
    }
    if (smtc) {
      if (has_seek_token || has_shuffle_token || has_repeat_token) {
        Microsoft::WRL::ComPtr<
            ABI::Windows::Media::ISystemMediaTransportControls2>
            smtc2;
        if (SUCCEEDED(smtc.As(&smtc2)) && smtc2) {
          if (has_seek_token) {
            smtc2->remove_PlaybackPositionChangeRequested(seek_token);
          }
          if (has_shuffle_token) {
            smtc2->remove_ShuffleEnabledChangeRequested(shuffle_token);
          }
          if (has_repeat_token) {
            smtc2->remove_AutoRepeatModeChangeRequested(repeat_token);
          }
        }
        has_seek_token = false;
        has_shuffle_token = false;
        has_repeat_token = false;
      }
      if (has_button_token) {
        smtc->remove_ButtonPressed(button_token);
        has_button_token = false;
      }
      Clear();
      smtc->put_IsEnabled(FALSE);
      smtc.Reset();
    }
#endif
    hwnd = nullptr;
  }
};

WindowsMediaControls::WindowsMediaControls(HWND hwnd,
                                           flutter::BinaryMessenger* messenger)
    : impl_(std::make_unique<Impl>()) {
  impl_->Init(hwnd, messenger);
}

WindowsMediaControls::~WindowsMediaControls() {
  Dispose();
}

void WindowsMediaControls::HandlePostedCommand(WPARAM wparam) {
  if (impl_) {
    impl_->HandlePostedCommand(wparam);
  }
}

void WindowsMediaControls::HandlePostedSeek() {
  if (impl_) {
    impl_->HandlePostedSeek();
  }
}

void WindowsMediaControls::HandlePostedArtwork(WPARAM wparam) {
  if (impl_) {
    impl_->HandlePostedArtwork(wparam);
  }
}

void WindowsMediaControls::HandlePostedShuffle() {
  if (impl_) {
    impl_->HandlePostedShuffle();
  }
}

void WindowsMediaControls::HandlePostedRepeat() {
  if (impl_) {
    impl_->HandlePostedRepeat();
  }
}

void WindowsMediaControls::Dispose() {
  if (impl_) {
    impl_->Dispose();
  }
}
