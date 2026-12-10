#include "xue_hua_navite_accept_sharing_plugin.h"

#include <flutter/event_channel.h>
#include <flutter/event_stream_handler_functions.h>
#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <optional>
#include <string>
#include <utility>
#include <vector>

#include "parser/argument_payload_parser.h"

namespace xue_hua_navite_accept_sharing {

// static
void XueHuaNaviteAcceptSharingPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows *registrar) {
  auto method_channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          registrar->messenger(), "xue_hua_navite_accept_sharing",
          &flutter::StandardMethodCodec::GetInstance());

  auto event_channel =
      std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
          registrar->messenger(), "xue_hua_navite_accept_sharing/events",
          &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<XueHuaNaviteAcceptSharingPlugin>(registrar);
  auto *plugin_pointer = plugin.get();

  method_channel->SetMethodCallHandler(
      [plugin_pointer](const auto &call, auto result) {
        plugin_pointer->HandleMethodCall(call, std::move(result));
      });

  auto handler = std::make_unique<
      flutter::StreamHandlerFunctions<flutter::EncodableValue>>(
      [plugin_pointer](
          const flutter::EncodableValue *,
          std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> &&events)
          -> std::unique_ptr<
              flutter::StreamHandlerError<flutter::EncodableValue>> {
        plugin_pointer->event_sink_ = std::move(events);
        plugin_pointer->FlushPendingEvents();
        return nullptr;
      },
      [plugin_pointer](const flutter::EncodableValue *)
          -> std::unique_ptr<
              flutter::StreamHandlerError<flutter::EncodableValue>> {
        plugin_pointer->event_sink_.reset();
        return nullptr;
      });
  event_channel->SetStreamHandler(std::move(handler));

  registrar->AddPlugin(std::move(plugin));
}

XueHuaNaviteAcceptSharingPlugin::XueHuaNaviteAcceptSharingPlugin(
    flutter::PluginRegistrarWindows *registrar)
    : registrar_(registrar) {
  ParseInitialCommandLine();
  if (registrar_ != nullptr) {
    window_proc_id_ = registrar_->RegisterTopLevelWindowProcDelegate(
        [this](HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
          return HandleWindowProc(hwnd, message, wparam, lparam);
        });
  }
}

XueHuaNaviteAcceptSharingPlugin::~XueHuaNaviteAcceptSharingPlugin() {
  if (registrar_ != nullptr && window_proc_id_ != -1) {
    registrar_->UnregisterTopLevelWindowProcDelegate(window_proc_id_);
  }
  event_sink_.reset();
  pending_events_.clear();
  initial_payload_.reset();
}

void XueHuaNaviteAcceptSharingPlugin::ParseInitialCommandLine() {
  auto args = ArgumentPayloadParser::ReadProcessCommandLineArgs();
  initial_payload_ = ArgumentPayloadParser::BuildPayload(args);
}

// static
std::optional<flutter::EncodableMap>
XueHuaNaviteAcceptSharingPlugin::BuildPayloadFromArguments(
    const std::vector<std::string> &args) {
  return ArgumentPayloadParser::BuildPayload(args);
}

void XueHuaNaviteAcceptSharingPlugin::DeliverRuntimePayload(
    flutter::EncodableMap payload) {
  if (event_sink_) {
    event_sink_->Success(flutter::EncodableValue(payload));
    return;
  }
  if (!has_launched_ && !initial_payload_.has_value()) {
    initial_payload_ = std::move(payload);
    return;
  }
  pending_events_.push_back(std::move(payload));
}

void XueHuaNaviteAcceptSharingPlugin::FlushPendingEvents() {
  if (!event_sink_ || pending_events_.empty()) {
    return;
  }
  auto queued = std::move(pending_events_);
  pending_events_.clear();
  for (const auto &item : queued) {
    event_sink_->Success(flutter::EncodableValue(item));
  }
}

std::optional<LRESULT> XueHuaNaviteAcceptSharingPlugin::HandleWindowProc(
    HWND /*hwnd*/, UINT message, WPARAM /*wparam*/, LPARAM lparam) {
  if (message == WM_COPYDATA && lparam != 0) {
    const auto *cds = reinterpret_cast<const COPYDATASTRUCT *>(lparam);
    // Runners forward shares with dwData = kShareCopyDataMagic ('XHSH').
    // Leave every other WM_COPYDATA for the window procedure.
    constexpr DWORD kMaxShareBytes = 1024 * 1024;
    if (cds != nullptr && cds->dwData == kShareCopyDataMagic &&
        cds->cbData > 0 && cds->cbData <= kMaxShareBytes &&
        cds->lpData != nullptr) {
      auto args = ArgumentPayloadParser::SplitCopyDataArgs(
          static_cast<const char *>(cds->lpData), cds->cbData);
      auto payload = ArgumentPayloadParser::BuildPayload(args);
      if (payload.has_value()) {
        DeliverRuntimePayload(std::move(*payload));
        return 1;
      }
    }
  }
  return std::nullopt;
}

void XueHuaNaviteAcceptSharingPlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue> &method_call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string &method = method_call.method_name();
  if (method == "getInitialSharing") {
    has_launched_ = true;
    if (initial_payload_.has_value()) {
      result->Success(flutter::EncodableValue(*initial_payload_));
    } else {
      result->Success(flutter::EncodableValue());
    }
  } else if (method == "clearInitialSharing") {
    has_launched_ = true;
    initial_payload_.reset();
    result->Success(flutter::EncodableValue());
  } else if (method == "cleanupTempFiles") {
    result->Success(flutter::EncodableValue());
  } else {
    result->NotImplemented();
  }
}

}  // namespace xue_hua_navite_accept_sharing
