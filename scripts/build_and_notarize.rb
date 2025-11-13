#!/usr/bin/env ruby

require "fileutils"
require "json"
require "open3"
require "shellwords"

def read_plist_value(plist_path, key)
  stdout, stderr, status = Open3.capture3(
    "/usr/libexec/PlistBuddy",
    "-c",
    "Print :#{key}",
    plist_path
  )

  if status.success?
    value = stdout.strip
    abort("Plist key #{key} is empty in #{plist_path}.") if value.empty?
    value
  else
    warn stderr unless stderr.empty?
    abort("Failed to read #{key} from #{plist_path}. Ensure the plist path and key are correct.")
  end
end

def read_marketing_version(project_file)
  content = File.read(project_file)
  match = content.match(/MARKETING_VERSION\s*=\s*([^;\s]+)\s*;/)
  if match
    version = match[1].strip
    abort("MARKETING_VERSION in #{project_file} is empty.") if version.empty?
    version
  else
    abort("Could not find MARKETING_VERSION in #{project_file}. Configure MARKETING_VERSION or CFBundleShortVersionString to continue.")
  end
rescue Errno::ENOENT => e
  abort("Unable to read project file #{project_file}: #{e.message}")
end

# This script builds the macOS app, notarizes the .app bundle, creates a DMG,
# and notarizes the DMG. All generated artifacts live inside the build folder.

PROJECT_ROOT = File.expand_path("..", __dir__)
# The Xcode project lives inside the nested sparkupdatedemo directory.
WORKSPACE = File.join(PROJECT_ROOT, "sparkupdatedemo", "sparkupdatedemo.xcodeproj")
SCHEME = "sparkupdatedemo"
CONFIGURATION = "Release"
INFO_PLIST = File.join(PROJECT_ROOT, "sparkupdatedemo", "sparkupdatedemo", "Info.plist")
PROJECT_FILE = File.join(PROJECT_ROOT, "sparkupdatedemo", "sparkupdatedemo.xcodeproj", "project.pbxproj")
APP_VERSION =
  begin
    read_plist_value(INFO_PLIST, "CFBundleShortVersionString")
  rescue SystemExit
    read_marketing_version(PROJECT_FILE)
  end
BUILD_ROOT = File.join(PROJECT_ROOT, "build")
BUILD_DIR = File.join(BUILD_ROOT, APP_VERSION)
DERIVED_DATA = File.join(BUILD_DIR, "DerivedData")
ARCHIVE_PATH = File.join(BUILD_DIR, "#{SCHEME}.xcarchive")
APP_NAME = "#{SCHEME}.app"
APP_ARCHIVE_PATH = File.join(ARCHIVE_PATH, "Products/Applications/#{APP_NAME}")
APP_OUTPUT_PATH = File.join(BUILD_DIR, APP_NAME)
APP_ZIP_PATH = File.join(BUILD_DIR, "#{SCHEME}-app.zip")
DMG_BASENAME = "#{SCHEME}.dmg"
DMG_PATH = File.join(BUILD_DIR, DMG_BASENAME)
DMG_ZIP_PATH = File.join(BUILD_DIR, "#{SCHEME}-dmg.zip")
VOLUME_NAME = "#{SCHEME.capitalize}"
UPDATES_DIR = File.join(BUILD_DIR, "updates")
UPDATES_DMG_PATH = File.join(UPDATES_DIR, "#{SCHEME}-#{APP_VERSION}.dmg")
SPARKLE_GENERATE_APPCAST =
  ENV["SPARKLE_GENERATE_APPCAST_OVERRIDE"] ||
  File.join(PROJECT_ROOT, "artifacts", "Sparkle", "bin", "generate_appcast")
DERIVED_SPARKLE_GENERATE_APPCAST = File.join(
  DERIVED_DATA,
  "SourcePackages",
  "artifacts",
  "sparkle",
  "Sparkle",
  "bin",
  "generate_appcast"
)

ENV["FASTLANE_DONT_STORE_PASSWORD"] = "1"
ENV["FASTLANE_USER"] = "ttran@markany.com"
ENV["FASTLANE_APPLE_APPLICATION_SPECIFIC_PASSWORD"] = "nzxe-pxge-enfj-xbyb"
ENV["FL_NOTARIZE_USE_NOTARYTOOL"] = "true"
ENV["SIGNING_IDENTIFIER"] = "Developer ID Application: MarkAny Inc. (9N6VX5RKP7)"
ENV["TEAM_ID"] = "9N6VX5RKP7"

def log_step(title)
  puts "\n==> #{title}"
end

def run!(command, error_hint: nil)
  log_step("Running: #{command}")
  stdout, stderr, status = Open3.capture3(command)
  puts stdout unless stdout.empty?
  if status.success?
    stdout
  else
    warn stderr unless stderr.empty?
    warn "\nThe failure likely stems from: #{error_hint}" if error_hint
    abort("Command failed: #{command}")
  end
end

def ensure_codesign(target_path)
  run!(
    %(codesign --force --deep --options runtime --sign "#{ENV.fetch("SIGNING_IDENTIFIER")}" "#{target_path}"),
    error_hint: "Codesigning needs an installed Developer ID certificate that matches SIGNING_IDENTIFIER."
  )
  run!(
    %(codesign --verify --deep --strict --verbose=2 "#{target_path}"),
    error_hint: "Codesign verify failures usually mean an entitlement, resource rule, or signature mismatch."
  )
end

def notarize!(bundle_path, zip_path, display_name)
  FileUtils.rm_f(zip_path)
  run!(
    %(ditto -c -k --keepParent "#{bundle_path}" "#{zip_path}"),
    error_hint: "ditto will fail if the bundle path is missing or you lack read permissions."
  )

  args = [
    "xcrun notarytool submit",
    %("#{zip_path}"),
    "--apple-id #{ENV.fetch("FASTLANE_USER")}",
    "--team-id #{ENV.fetch("TEAM_ID")}",
    "--password #{ENV.fetch("FASTLANE_APPLE_APPLICATION_SPECIFIC_PASSWORD")}",
    "--wait",
    "--output-format json"
  ].join(" ")

  stdout = run!(
    args,
    error_hint: "Make sure the Apple ID, team ID, and app-specific password are correct and notarization is enabled for the account."
  )

  summary = JSON.parse(stdout)
  if summary.dig("status") == "Invalid"
    log_step("#{display_name} notarization returned 'Invalid'. Dumping response:")
    puts JSON.pretty_generate(summary)
    abort("#{display_name} failed notarization. Inspect the logURL above for details.")
  end

  run!(
    %(xcrun stapler staple "#{bundle_path}"),
    error_hint: "The stapler step requires the bundle to have a successful notarization ticket."
  )
end

FileUtils.mkdir_p(BUILD_DIR)
log_step("Detected app version #{APP_VERSION}")

log_step("Cleaning previous artifacts")
FileUtils.rm_rf([ARCHIVE_PATH, APP_OUTPUT_PATH, APP_ZIP_PATH, DMG_PATH, DMG_ZIP_PATH])

log_step("Archiving scheme #{SCHEME}")
run!(
  %(xcodebuild archive -project "#{WORKSPACE}" -scheme "#{SCHEME}" -configuration "#{CONFIGURATION}" -archivePath "#{ARCHIVE_PATH}" -derivedDataPath "#{DERIVED_DATA}" CODE_SIGN_IDENTITY="#{ENV.fetch("SIGNING_IDENTIFIER")}" CODE_SIGN_STYLE=Manual),
  error_hint: "Ensure the scheme exists, has a shared build configuration, and provisioning profiles are configured."
)

log_step("Exporting .app bundle")
FileUtils.cp_r(APP_ARCHIVE_PATH, APP_OUTPUT_PATH, remove_destination: true)
ensure_codesign(APP_OUTPUT_PATH)
notarize!(APP_OUTPUT_PATH, APP_ZIP_PATH, ".app bundle")

# hdiutil automatically appends ".dmg" when the destination lacks that extension,
# so we include it up front to keep the later rename consistent.
log_step("Creating DMG container")
tmp_dmg = "#{DMG_PATH}.tmp.dmg"
FileUtils.rm_f(tmp_dmg)
run!(
  %(hdiutil create -fs HFS+ -format UDZO -volname "#{VOLUME_NAME}" -srcfolder "#{APP_OUTPUT_PATH}" "#{tmp_dmg}"),
  error_hint: "hdiutil errors typically indicate the srcfolder path is wrong or the destination is unwritable."
)
# Strip the temporary suffix so the final artifact is sparkupdatedemo.dmg.
FileUtils.mv(tmp_dmg, DMG_PATH)
ensure_codesign(DMG_PATH)
notarize!(DMG_PATH, DMG_ZIP_PATH, "DMG")

log_step("Preparing Sparkle updates directory at #{UPDATES_DIR}")
FileUtils.rm_rf(UPDATES_DIR)
FileUtils.mkdir_p(UPDATES_DIR)
FileUtils.cp(DMG_PATH, UPDATES_DMG_PATH)

# Tìm generate_appcast binary
candidate = nil
if File.executable?(SPARKLE_GENERATE_APPCAST)
  candidate = SPARKLE_GENERATE_APPCAST
elsif File.executable?(DERIVED_SPARKLE_GENERATE_APPCAST)
  candidate = DERIVED_SPARKLE_GENERATE_APPCAST
else
  # Thử các path khác (case variations)
  [
    File.join(BUILD_DIR, "DerivedData", "SourcePackages", "artifacts", "sparkle", "Sparkle", "bin", "generate_appcast"),
    File.join(BUILD_DIR, "DerivedData", "SourcePackages", "artifacts", "Sparkle", "bin", "generate_appcast"),
  ].each do |path|
    if File.executable?(path)
      candidate = path
      break
    end
  end
end

if candidate
  log_step("Signing DMG with Sparkle generate_appcast")
  
  # generate_appcast chỉ hỗ trợ keychain, không có --private-key-path option
  # Cần đảm bảo keychain được unlock và accessible
  keychain_path = ENV["KEYCHAIN_PATH"]
  if !keychain_path && ENV["RUNNER_TEMP"]
    keychain_path = "#{ENV["RUNNER_TEMP"]}/build.keychain"
  end
  
  # Sparkle service name chính thức
  SPARKLE_SERVICE_NAME = "https://sparkle-project.org"
  
  if keychain_path && File.exist?(keychain_path)
    puts "\n🔐 Setting up keychain for generate_appcast"
    puts "  Keychain: #{keychain_path}"
    
    # Setup keychain: unlock, set as default, configure settings
    system("security", "unlock-keychain", "-p", "", keychain_path)
    system("security", "list-keychains", "-s", keychain_path)
    system("security", "default-keychain", "-s", keychain_path)
    system("security", "set-keychain-settings", "-t", "3600", "-u", keychain_path)
    
    # Thêm generate_appcast vào trusted applications
    if File.exist?(candidate)
      candidate_abs = File.expand_path(candidate)
      puts "  Adding generate_appcast to trusted apps: #{candidate_abs}"
      
      # Lấy key value
      key_value = `security find-generic-password -a "ed25519" -s "#{SPARKLE_SERVICE_NAME}" -w "#{keychain_path}" 2>&1`.strip
      
      if key_value && !key_value.empty? && !key_value.include?("could not be found")
        # Delete và add lại với generate_appcast trong trusted apps
        system("security", "delete-generic-password", "-a", "ed25519", "-s", SPARKLE_SERVICE_NAME, keychain_path) rescue nil
        system("security", "add-generic-password",
          "-a", "ed25519",
          "-s", SPARKLE_SERVICE_NAME,
          "-w", key_value,
          "-U",
          "-T", candidate_abs,
          "-T", "/usr/bin/security",
          "-T", "/usr/bin/codesign",
          keychain_path)
        puts "  ✅ Key updated with generate_appcast as trusted app"
      else
        warn "  ⚠️  Could not read key to update trusted apps"
      end
    end
    
    # Verify key accessible
    test_key = `security find-generic-password -a "ed25519" -s "#{SPARKLE_SERVICE_NAME}" -w "#{keychain_path}" 2>&1`.strip
    if test_key && !test_key.empty? && !test_key.include?("could not be found") && $?.exitstatus == 0
      puts "  ✅ EdDSA key verified (#{test_key.length} chars)"
    else
      abort("❌ EdDSA key not accessible")
    end
  else
    warn "⚠️  Keychain not found: #{keychain_path}"
  end
  
  command = %(#{candidate} "#{UPDATES_DIR}")
  puts "\n🚀 Running: #{command}"
  start_time = Time.now
  
  # Run với timeout
  result = nil
  error = nil
  thread = Thread.new do
    begin
      result = Open3.capture3(command)
    rescue => e
      error = e
    end
  end
  
  if thread.join(120)
    elapsed = Time.now - start_time
    puts "✅ Completed in #{elapsed.round(2)}s"
    
    if error
      abort("Error: #{error.message}")
    end
    
    stdout, stderr, status = result
    puts stdout unless stdout.empty?
    warn stderr unless stderr.empty?
    
    if status.success?
      puts "✅ generate_appcast succeeded"
      appcast_path = File.join(UPDATES_DIR, "appcast.xml")
      if File.exist?(appcast_path)
        puts "✅ appcast.xml created (#{File.size(appcast_path)} bytes)"
      end
    else
      abort("generate_appcast failed (exit: #{status.exitstatus})")
    end
  else
    elapsed = Time.now - start_time
    warn "❌ Timeout after #{elapsed.round(2)}s"
    warn "Keychain: #{keychain_path}"
    warn "Binary: #{candidate}"
    thread.kill
    abort("Command timed out")
  end
else
  warn <<~MSG

    Sparkle generate_appcast tool not found or not executable at:
      #{SPARKLE_GENERATE_APPCAST}
    nor at:
      #{DERIVED_SPARKLE_GENERATE_APPCAST}
    Set SPARKLE_GENERATE_APPCAST_OVERRIDE or install Sparkle to enable EdDSA signing.
  MSG
end

log_step("All artifacts ready in #{BUILD_DIR}")

