#!/bin/zsh
# Archives the iPhone app and the Mac app in Release, against the production relay that project.yml
# names for Release (https://app.buccanet.com), and exports each for App Store Connect. With --upload,
# the export goes to App Store Connect instead of a file; with --validate, App Store Connect checks the
# exported file as it would an upload, and keeps nothing (store/APPSTORE.md).
#
#   store/archive.sh [ios|mac|all] [--validate|--upload]
#
# The version is MARKETING_VERSION of project.yml. The build number is the count of commits on HEAD,
# so each commit archives under a higher number; BUILD_NUMBER=<n> overrides it to upload the same
# commit again. Development builds sign automatically; these archives sign with the Apple Distribution
# certificate and the App Store profiles that store/signing.mjs installs, since the team registers no
# device that a development profile of the iPhone app needs. The Mac package signs with the Mac
# Installer Distribution certificate. Both certificates sit in SIGNING_KEYCHAIN, which the script
# unlocks with SIGNING_KEYCHAIN_PASSWORD; the upload uses the App Store Connect API key (ASC_ISSUER_ID,
# ASC_KEY_ID, ASC_KEY_PATH), all from ~/.config/appstoreconnect/.env. The archives and exports go to
# store/build/, which git ignores.
set -euo pipefail
APP=$(cd "$(dirname "$0")/.." && pwd)
OUT=$APP/store/build
RELAY=https://app.buccanet.com
TEAM=77W88N7P38
PLATFORMS=(ios mac)
UPLOAD=0
VALIDATE=0

parse_arguments() {
  for argument in "$@"; do
    case $argument in
      ios | mac) PLATFORMS=($argument) ;;
      all) PLATFORMS=(ios mac) ;;
      --upload) UPLOAD=1 ;;
      --validate) VALIDATE=1 ;;
      *) print -u2 "usage: store/archive.sh [ios|mac|all] [--validate|--upload]"; exit 2 ;;
    esac
  done
}

# Reads the API key and the signing keychain from the env file without printing them.
load_credentials() {
  local file=$HOME/.config/appstoreconnect/.env
  local name
  for name in ASC_ISSUER_ID ASC_KEY_ID ASC_KEY_PATH SIGNING_KEYCHAIN SIGNING_KEYCHAIN_PASSWORD; do
    local value=$(sed -n "s/^$name=//p" $file | sed 's/^"//;s/"$//')
    [[ -n $value ]] || { print -u2 "$name is missing from $file"; exit 1; }
    typeset -g $name=${value/#\~/$HOME}
  done
  security unlock-keychain -p "$SIGNING_KEYCHAIN_PASSWORD" "$SIGNING_KEYCHAIN"
  AUTH=(-authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID"
    -authenticationKeyIssuerID "$ASC_ISSUER_ID")
}

prepare_project() {
  [[ -d $APP/Core/BuccanetCore.xcframework ]] || { print -u2 "Core is missing: run ./build-core.sh"; exit 1; }
  (cd $APP && xcodegen generate --quiet)
  VERSION=$(sed -n 's/^ *MARKETING_VERSION: "\(.*\)"$/\1/p' $APP/project.yml)
  BUILD=${BUILD_NUMBER:-$(git -C $APP rev-list --count HEAD)}
  mkdir -p $OUT
  print "Buccanet $VERSION ($BUILD)"
}

# The export options of App Store Connect: to a file in $OUT, or straight to App Store Connect.
export_options() {
  local plist=$OUT/ExportOptions-$1.plist profile=$2
  local destination=export
  (( UPLOAD )) && destination=upload
  cat > $plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>$destination</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Apple Distribution</string>
  <key>installerSigningCertificate</key><string>3rd Party Mac Developer Installer</string>
  <key>provisioningProfiles</key><dict><key>chat.buccanet</key><string>$profile</string></dict>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>uploadSymbols</key><true/>
</dict>
</plist>
PLIST
  print $plist
}

# Fails unless the archived app talks to the production relay and carries its privacy manifest.
check_archive() {
  local app=$(print $1/Products/Applications/*.app(N[1]))
  local info=$app/Info.plist resources=$app
  [[ -f $app/Contents/Info.plist ]] && info=$app/Contents/Info.plist resources=$app/Contents/Resources
  local relay=$(/usr/libexec/PlistBuddy -c 'Print :BuccanetRelayURL' $info)
  [[ $relay == $RELAY ]] || { print -u2 "the archive talks to $relay instead of $RELAY"; exit 1; }
  [[ -f $resources/PrivacyInfo.xcprivacy ]] || { print -u2 "the archive has no privacy manifest"; exit 1; }
  local read=(/usr/libexec/PlistBuddy -c)
  local id=$($read 'Print :CFBundleIdentifier' $info) version=$($read 'Print :CFBundleShortVersionString' $info)
  print "  $id $version ($($read 'Print :CFBundleVersion' $info)), relay $relay"
}

# Has App Store Connect check the exported file as it checks an upload, without keeping it.
validate() {
  local platform=$1 file
  file=$(print $OUT/export-$platform/*.(ipa|pkg)(N[1]))
  local type=ios
  [[ $platform == mac ]] && type=macos
  print "$platform: validating ${file:t} with App Store Connect"
  PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH xcrun altool --validate-app -f $file -t $type --api-key "$ASC_KEY_ID" \
    --api-issuer "$ASC_ISSUER_ID" --p8-file-path "$ASC_KEY_PATH" >> $OUT/$platform-$BUILD.log 2>&1 \
    || { grep -E 'ERROR|error' $OUT/$platform-$BUILD.log | tail -5; exit 1; }
  print '  valid'
}

archive() {
  local platform=$1 scheme destination profile
  case $platform in
    ios) scheme=BuccanetiOS destination=generic/platform=iOS profile='Buccanet App Store iOS' ;;
    mac) scheme=BuccanetMac destination=generic/platform=macOS profile='Buccanet App Store Mac' ;;
  esac
  local archive=$OUT/Buccanet-$platform-$VERSION-$BUILD.xcarchive log=$OUT/$platform-$BUILD.log
  rm -rf $archive $OUT/export-$platform
  print "$platform: archiving (log in $log)"
  xcodebuild archive -project $APP/Buccanet.xcodeproj -scheme $scheme -configuration Release \
    -destination $destination -archivePath $archive CURRENT_PROJECT_VERSION=$BUILD CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY='Apple Distribution' "PROVISIONING_PROFILE_SPECIFIER=$profile" > $log 2>&1 \
    || { tail -20 $log; exit 1; }
  check_archive $archive
  print "$platform: exporting for App Store Connect$( (( UPLOAD )) && print ' and uploading')"
  # The export copies with /usr/bin/rsync, which fails when it starts a Homebrew rsync found first on PATH.
  PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH xcodebuild -exportArchive -archivePath $archive \
    -exportPath $OUT/export-$platform -exportOptionsPlist "$(export_options $platform $profile)" $AUTH >> $log 2>&1 \
    || { tail -20 $log; exit 1; }
  # An upload sends the file to App Store Connect and writes no export folder.
  if (( UPLOAD )); then
    print '  uploaded, App Store Connect is processing it'
  else
    ls $OUT/export-$platform | sed 's/^/  /'
  fi
}

parse_arguments "$@"
load_credentials
prepare_project
for platform in $PLATFORMS; do
  archive $platform
  if (( VALIDATE && ! UPLOAD )); then validate $platform; fi
done
