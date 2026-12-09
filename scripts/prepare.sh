#!/usr/bin/env bash
set -euo pipefail

platforms="${1:-android,ios}"
if [[ ! -d android && "$platforms" == *android* ]] || [[ ! -d ios && "$platforms" == *ios* ]]; then
  generated_test=test/widget_test.dart
  keep_test=false
  if [[ -e "$generated_test" ]]; then keep_test=true; fi
  flutter create --platforms="$platforms" --org br.com.brasilmobilidade --project-name brasil_mobilidade --no-pub .
  if [[ "$keep_test" == false ]]; then rm -f "$generated_test"; fi
fi

python3 - <<'PY'
from pathlib import Path
import plistlib
import shutil

manifest = Path('android/app/src/main/AndroidManifest.xml')
if manifest.exists():
    source = manifest.read_text()
    permissions = ('ACCESS_COARSE_LOCATION', 'ACCESS_FINE_LOCATION', 'INTERNET')
    missing = [
        f'    <uses-permission android:name="android.permission.{name}" />'
        for name in permissions if f'android.permission.{name}"' not in source
    ]
    if missing:
        manifest.write_text(source.replace('    <application', '\n'.join(missing) + '\n    <application', 1))

gradle = Path('android/settings.gradle.kts')
wrapper = Path('android/gradle/wrapper/gradle-wrapper.properties')
if gradle.exists() and wrapper.exists():
    source = gradle.read_text()
    upgraded = source.replace('version "8.7.3"', 'version "8.12.1"').replace(
        'version "2.1.0"', 'version "2.2.0"'
    )
    if upgraded != source:
        gradle.write_text(upgraded)
    source = wrapper.read_text()
    upgraded = source.replace('gradle-8.12-all.zip', 'gradle-8.13-all.zip')
    if upgraded != source:
        wrapper.write_text(upgraded)

app_gradle = Path('android/app/build.gradle.kts')
if app_gradle.exists():
    source = app_gradle.read_text()
    upgraded = source.replace('ndkVersion = flutter.ndkVersion', 'ndkVersion = "27.0.12077973"')
    # Firebase Auth 23.2.1 requires Android API 23.
    upgraded = upgraded.replace('minSdk = flutter.minSdkVersion', 'minSdk = 23')
    if upgraded != source:
        app_gradle.write_text(upgraded)

project = Path('ios/Runner.xcodeproj/project.pbxproj')
if project.exists():
    source = project.read_text()
    upgraded = source.replace('IPHONEOS_DEPLOYMENT_TARGET = 12.0;', 'IPHONEOS_DEPLOYMENT_TARGET = 13.0;')
    if upgraded != source:
        project.write_text(upgraded)

    podfile = Path('ios/Podfile')
    if not podfile.exists():
        flutter = Path(shutil.which('flutter')).resolve().parents[1]
        template = flutter / 'packages/flutter_tools/templates/cocoapods/Podfile-ios-swift'
        source = template.read_text().replace("# platform :ios, '12.0'", "platform :ios, '13.0'")
        source = source.replace(
            '    flutter_additional_ios_build_settings(target)',
            '''    flutter_additional_ios_build_settings(target)
    if target.name == 'geolocator_apple'
      target.build_configurations.each do |config|
        definitions = config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)']
        definitions << 'BYPASS_PERMISSION_LOCATION_ALWAYS=1'
      end
    end''',
        )
        podfile.write_text(source)

plist = Path('ios/Runner/Info.plist')
if plist.exists():
    key = 'NSLocationWhenInUseUsageDescription'
    data = plistlib.loads(plist.read_bytes())
    if key not in data:
        data[key] = 'O Brasil Mobilidade usa sua localização para informar o embarque ou compartilhar sua posição na corrida.'
        plist.write_bytes(plistlib.dumps(data, sort_keys=False))
PY

flutter pub get
