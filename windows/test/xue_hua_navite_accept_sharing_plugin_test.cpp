#include <flutter/method_call.h>
#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>
#include <gtest/gtest.h>
#include <windows.h>

#include <filesystem>
#include <fstream>
#include <memory>
#include <string>
#include <variant>
#include <vector>

#include "parser/argument_payload_parser.h"
#include "xue_hua_navite_accept_sharing_plugin.h"

namespace xue_hua_navite_accept_sharing {
namespace test {

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;
using flutter::MethodCall;
using flutter::MethodResultFunctions;

}  // namespace

TEST(XueHuaNaviteAcceptSharingPlugin, BuildPayloadFromArgumentsAndClear) {
  std::vector<std::string> args = {"--text", "https://flutter.dev"};
  auto payload =
      XueHuaNaviteAcceptSharingPlugin::BuildPayloadFromArguments(args);
  ASSERT_TRUE(payload.has_value());

  XueHuaNaviteAcceptSharingPlugin plugin;
  plugin.SetInitialPayload(payload);

  EncodableValue returned_value;
  plugin.HandleMethodCall(
      MethodCall("getInitialSharing", std::make_unique<EncodableValue>()),
      std::make_unique<MethodResultFunctions<>>(
          [&returned_value](const EncodableValue* result) {
            if (result != nullptr) {
              returned_value = *result;
            }
          },
          nullptr, nullptr));

  ASSERT_TRUE(std::holds_alternative<EncodableMap>(returned_value));
  const auto& result_map = std::get<EncodableMap>(returned_value);
  auto text_it = result_map.find(EncodableValue("text"));
  ASSERT_NE(text_it, result_map.end());
  EXPECT_EQ(std::get<std::string>(text_it->second), "https://flutter.dev");

  // Clear initial sharing and verify subsequent call returns null.
  plugin.HandleMethodCall(
      MethodCall("clearInitialSharing", std::make_unique<EncodableValue>()),
      std::make_unique<MethodResultFunctions<>>(
          [](const EncodableValue*) {}, nullptr, nullptr));

  bool is_null_after_clear = false;
  plugin.HandleMethodCall(
      MethodCall("getInitialSharing", std::make_unique<EncodableValue>()),
      std::make_unique<MethodResultFunctions<>>(
          [&is_null_after_clear](const EncodableValue* result) {
            is_null_after_clear = (result == nullptr || result->IsNull());
          },
          nullptr, nullptr));
  EXPECT_TRUE(is_null_after_clear);
}

TEST(XueHuaNaviteAcceptSharingPlugin, BuildPayloadFromFileUri) {
  std::error_code ec;
  auto temp_dir =
      std::filesystem::temp_directory_path(ec) / L"xue_hua_share_uri_test";
  ASSERT_FALSE(ec);
  std::filesystem::create_directories(temp_dir, ec);
  ASSERT_FALSE(ec);

  auto temp_file = temp_dir / L"hello world.txt";
  {
    std::ofstream out(temp_file, std::ios::binary);
    ASSERT_TRUE(out.is_open());
    out << "hello file uri";
  }

  std::string generic_utf8 =
      ArgumentPayloadParser::WideToUtf8(temp_file.generic_wstring());
  // Encode spaces as %20 in file:/// URI.
  std::string uri = "file:///";
  for (char c : generic_utf8) {
    if (c == ' ') {
      uri += "%20";
    } else {
      uri.push_back(c);
    }
  }

  auto payload =
      XueHuaNaviteAcceptSharingPlugin::BuildPayloadFromArguments({uri});
  ASSERT_TRUE(payload.has_value());

  auto items_it = payload->find(EncodableValue("items"));
  ASSERT_NE(items_it, payload->end());
  const auto& items = std::get<EncodableList>(items_it->second);
  ASSERT_EQ(items.size(), 1u);

  const auto& first_item = std::get<EncodableMap>(items[0]);
  EXPECT_EQ(
      std::get<std::string>(first_item.at(EncodableValue("type"))), "file");
  EXPECT_EQ(std::get<std::string>(first_item.at(EncodableValue("fileName"))),
            "hello world.txt");
  EXPECT_EQ(std::get<std::string>(first_item.at(EncodableValue("mimeType"))),
            "text/plain");
  EXPECT_EQ(std::get<int64_t>(first_item.at(EncodableValue("fileSize"))), 14);

  std::filesystem::remove_all(temp_dir, ec);
}

}  // namespace test
}  // namespace xue_hua_navite_accept_sharing
