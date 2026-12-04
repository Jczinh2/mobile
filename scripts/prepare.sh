#!/usr/bin/env bash
set -euo pipefail
flutter create --platforms=android,ios --org br.com.brasilmobilidade --project-name brasil_mobilidade --no-pub .
rm -f test/widget_test.dart
flutter pub get
