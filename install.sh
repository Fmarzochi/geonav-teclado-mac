#!/bin/sh
set -e
DIR="$HOME/Library/Application Support/GeonavTeclado"
PLIST="$HOME/Library/LaunchAgents/local.geonav.teclado.plist"
mkdir -p "$DIR"
cp "$(dirname "$0")/main.swift" "$DIR/main.swift"
[ -f "$DIR/config.json" ] || cp "$(dirname "$0")/config.example.json" "$DIR/config.json"
swiftc -O -o "$DIR/geonav-teclado" "$DIR/main.swift"
codesign -s - -f --identifier local.geonav.teclado "$DIR/geonav-teclado"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key><string>local.geonav.teclado</string>
	<key>ProgramArguments</key><array><string>$DIR/geonav-teclado</string></array>
	<key>RunAtLoad</key><true/>
	<key>KeepAlive</key><true/>
	<key>ThrottleInterval</key><integer>10</integer>
	<key>LimitLoadToSessionType</key><string>Aqua</string>
	<key>StandardOutPath</key><string>/dev/null</string>
	<key>StandardErrorPath</key><string>/dev/null</string>
</dict>
</plist>
PL
launchctl bootout "gui/$(id -u)/local.geonav.teclado" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "Installed. Edit $DIR/config.json if needed, then turn on geonav-teclado in System Settings > Privacy & Security > Accessibility."
echo "Instalado. Ajuste $DIR/config.json se precisar e ligue geonav-teclado em Ajustes do Sistema > Privacidade e Segurança > Acessibilidade."
