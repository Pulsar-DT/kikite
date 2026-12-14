#include "media_controls.h"

#include <flutter/standard_method_codec.h>

#include <string>
#include <variant>

#if defined(__has_include)
#if __has_include(<systemmediatransportcontrolsinterop.h>) && \
    __has_include(<windows.media.h>) && \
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
#include <windows.media.h>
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
  bool has_button_token = false;
#endif

  void Init(HWND target_hwnd, flutter::BinaryMessenger* messenger) {
    hwnd = target_hwnd;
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

    HWND target_hwnd = hwnd;
    auto handler = Microsoft::WRL::Callback<
        ABI::Windows::Foundation::ITypedEventHandler<
            ABI::Windows::Media::SystemMediaTransportControls*,
            ABI::Windows::Media::
                SystemMediaTransportControlsButtonPressedEventArgs*>>(
        [target_hwnd](
            ABI::Windows::Media::ISystemMediaTransportControls*,
            ABI::Windows::Media::
                ISystemMediaTransportControlsButtonPressedEventArgs* args)
            -> HRESULT {
          if (args == nullptr || target_hwnd == nullptr) return S_OK;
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
          PostMessage(target_hwnd, kMediaControlCommandMessage,
                      static_cast<WPARAM>(cmd), 0);
          return S_OK;
        });

    if (SUCCEEDED(smtc->add_ButtonPressed(handler.Get(), &button_token))) {
      has_button_token = true;
    }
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

    updater->Update();
#else
    (void)args;
#endif
  }

  void Clear() {
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (!smtc) return;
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

  void Dispose() {
    if (disposed) return;
    disposed = true;
    if (channel) {
      channel->SetMethodCallHandler(nullptr);
      channel.reset();
    }
#if defined(KIKITE_HAS_WINRT_SMTC)
    if (smtc) {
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

void WindowsMediaControls::Dispose() {
  if (impl_) {
    impl_->Dispose();
  }
}
